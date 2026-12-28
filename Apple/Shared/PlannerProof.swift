import CoreImage
import SwiftUI
import UniformTypeIdentifiers

#if os(iOS)
  import PhotosUI
#endif

struct PlannerProof: View {
  let item: PlannerItem
  let submitted: (PlannerItem) -> Void
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var proof = PlannerEvidence()
  @State private var preview: CGImage?
  @State private var loading = false
  @State private var sending = false
  @State private var failure: String?
  @State private var requestID = UUID().uuidString
  #if os(iOS)
    @State private var selection: PhotosPickerItem?
  #else
    @State private var selectingFile = false
  #endif

  var body: some View {
    NavigationStack {
      Form {
        Section {
          VStack(alignment: .leading, spacing: 8) {
            Text(item.title).font(.headline)
            if !item.question.isEmpty && item.question != item.title {
              Text(item.question).foregroundStyle(.secondary)
            }
          }.fixedSize(horizontal: false, vertical: true)
        }
        if item.timed { durationInput }
        Section {
          attachment
          TextField(
            L("Written proof", "Comprovante em texto"), text: $proof.text,
            prompt: Text(
              item.timed
                ? L("Describe how you tracked the time", "Descreva como mediu o tempo")
                : L("Describe what you did", "Descreva o que você fez")), axis: .vertical
          )
          .labelsHidden().lineLimit(3...8).privacySensitive()
          .accessibilityIdentifier("planner.evidence")
          if proof.text.utf16.count > 2048 {
            Text(L("Up to 2048 characters.", "Use até 2048 caracteres."))
              .font(.footnote).foregroundStyle(Color.berry)
          }
        } header: {
          Question(
            item.timed
              ? L("Show the duration with text, an image or both", "Comprove a duração com texto, imagem ou ambos")
              : L("Image, text or both", "Imagem, texto ou ambos"))
        } footer: {
          Text(
            L(
              "Your Mac sends the proof to your AI provider. You earn the reward only after approval.",
              "O Mac envia a prova ao provedor de IA configurado. A recompensa só é liberada após a aprovação."
            ))
        }
        if let failure {
          Text(failure).foregroundStyle(Color.berry)
        }
        Section {
          RewardButton(
            title: L("Submit for review", "Enviar para análise"), saving: sending, action: send
          )
          .disabled(!proof.valid(for: item) || loading).accessibilityIdentifier("planner.send")
        }
      }
      .formStyle(.grouped)
      .scrollDismissesKeyboard(.interactively)
      .disabled(sending)
      .navigationTitle(L("Proof of completion", "Comprovar conclusão"))
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Back", "Voltar")) { dismiss() }
            .disabled(sending).accessibilityIdentifier("planner.proof.back")
        }
      }
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: selection) {
          guard let selection else { return }
          await attach { try await selection.loadTransferable(type: Data.self) }
          self.selection = nil
        }
      #else
        .fileImporter(isPresented: $selectingFile, allowedContentTypes: [.image]) { result in
          Task {
            await attach {
              let url = try result.get()
              return try await Task.detached(priority: .userInitiated) {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                return try Data(contentsOf: url, options: .mappedIfSafe)
              }.value
            }
          }
        }
      #endif
    }
    .interactiveDismissDisabled(sending)
    .onChange(of: proof) { _, _ in
      requestID = UUID().uuidString
      failure = nil
    }
    #if os(macOS)
      .frame(width: 480, height: 590)
    #endif
  }

  private var durationInput: some View {
    Section {
      HStack {
        Text(L("Minutes spent", "Minutos de atividade"))
        Spacer()
        TextField(L("Minutes", "Minutos"), text: $proof.minutes, prompt: Text("0"))
          .labelsHidden().multilineTextAlignment(.trailing).monospacedDigit()
          .frame(width: 72).accessibilityLabel(L("Duration in minutes", "Duração em minutos"))
          .accessibilityIdentifier("planner.minutes")
          #if os(iOS)
            .keyboardType(.numberPad)
          #endif
      }
      if let minutes = proof.durationMinutes {
        LabeledContent(L("Reward if approved", "Recompensa se aprovada")) {
          Text(duration(minutes * item.rewardSeconds)).monospacedDigit()
            .foregroundStyle(Color.gold)
        }
      } else if !proof.minutes.isEmpty {
        Text(L("Enter 1 to 1440 whole minutes.", "Informe de 1 a 1440 minutos inteiros."))
          .font(.footnote).foregroundStyle(Color.berry)
      }
    }
  }

  private var attachment: some View {
    VStack(spacing: 4) {
      if let preview {
        Image(decorative: preview, scale: 1).resizable().scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: 235)
          .clipShape(RoundedRectangle(cornerRadius: 12))
          .privacySensitive().opacity(phase == .background ? 0 : 1)
      }
      HStack(spacing: 12) {
        #if os(iOS)
          PhotosPicker(selection: $selection, matching: .images) { attachLabel }
            .buttonStyle(.plain).accessibilityIdentifier("planner.attach")
        #else
          Button {
            selectingFile = true
          } label: {
            attachLabel
          }
          .buttonStyle(.plain).accessibilityIdentifier("planner.attach")
        #endif
        if loading {
          ProgressView().controlSize(.small)
        } else if preview != nil {
          Button(role: .destructive) {
            preview = nil
            proof.image = nil
          } label: {
            Image(systemName: "trash").frame(width: 44, height: 44).contentShape(Rectangle())
          }
          .accessibilityLabel(L("Remove image", "Remover imagem")).buttonStyle(.borderless)
        }
      }.disabled(loading)
    }
  }

  private var attachLabel: some View {
    Label(
      preview == nil ? L("Attach image", "Anexar imagem") : L("Replace image", "Trocar imagem"),
      systemImage: "photo"
    )
    .font(.headline).foregroundStyle(Color.gold)
    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    .contentShape(Rectangle())
  }

  private func attach(_ load: () async throws -> Data?) async {
    guard !loading && !sending else { return }
    loading = true
    failure = nil
    defer { loading = false }
    do {
      guard let source = try await load(),
        let pixels = await EvidenceImage.decode(source)
      else { throw ServerError(error: "invalid_image") }
      // Send only a bounded, correctly oriented JPEG. Strip the source metadata.
      let bytes = await Task.detached(priority: .userInitiated) {
        EvidenceJPEG().encode(CIImage(cgImage: pixels), photo: true)
      }.value
      guard let bytes else { throw ServerError(error: "invalid_image") }
      try Task.checkCancellation()
      proof.image = bytes
      preview = pixels
    } catch is CancellationError {
      return
    } catch {
      failure = L(
        "Couldn't read this image. Try another one.",
        "Não foi possível ler a imagem. Escolha outra.")
    }
  }

  private func send() {
    guard !loading && !sending, let fields = proof.fields(for: item) else { return }
    sending = true
    failure = nil
    Task {
      defer { sending = false }
      do {
        let result: PlannerResult = try await account.plannerMutation(
          "plannerSet", fields, requestID: requestID)
        submitted(result.item)
        dismiss()
      } catch is CancellationError {
        dismiss()
      } catch {
        if error is ServerError { requestID = UUID().uuidString }
        failure = error.localizedDescription
      }
    }
  }
}
