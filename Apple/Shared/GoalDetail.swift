import SwiftUI

struct GoalDetail: View {
  let goal: Goal
  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var reward = 300
  @State private var apps = [String]()
  @State private var edit = false
  @State private var cancel = false
  @State private var busy = false
  @State private var failure: String?
  @State private var capture = false
  var current: Goal { account.state?.goal(goal.id) ?? goal }
  var body: some View {
    NavigationStack {
      Form {
        Section {
          if !goal.description.isEmpty {
            Text(goal.description).fixedSize(horizontal: false, vertical: true)
          }
          LabeledContent(L("Daily progress", "Progresso diário"), value: current.progress)
            .monospacedDigit()
          LabeledContent(L("Reward", "Recompensa"), value: current.reward)
            .monospacedDigit()
          if let failure { Text(failure).foregroundStyle(Color.berry) }
        }
        Section {
          switch goal.kind {
          case "usage":
            LabeledContent(
              L("Time today", "Tempo hoje"), value: duration(current.progressSeconds ?? 0))
            if !goal.timed { LabeledContent(L("Goal", "Meta"), value: duration(goal.goalSeconds)) }
            #if os(macOS)
              MacAppPicker(selection: $apps)
              if apps != current.apps[platform] {
                Button(L("Save selection", "Salvar seleção")) { perform("apps", ["apps": apps]) }
                  .disabled(busy)
              }
              Label(
                (current.apps["ios"] ?? []).joined(separator: ", ").orDash, systemImage: "iphone")
            #else
              PhoneUsagePicker(taskID: goal.id) { values in
                try await account.update("apps", ["taskId": goal.id, "apps": values])
              }
              Label(
                (current.apps["mac"] ?? []).joined(separator: ", ").orDash, systemImage: "macbook")
            #endif
          case "api":
            Text(
              L(
                "Use this private ID to report completion from an automation.",
                "Use este ID privado para registrar o progresso por automação."))
            PrivateID(value: goal.id)
            APIEndpoint(method: "POST", path: goal.timed ? "duration" : "complete")
            VStack(alignment: .leading, spacing: 6) {
              Text(L("Example request body", "Exemplo de corpo da requisição"))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
              Text(verbatim: goal.timed ? #"{"taskId":"…","seconds":240}"# : #"{"taskId":"…"}"#)
                .font(.footnote.monospaced()).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            }
          case "place":
            #if os(iOS)
              if let lat = goal.latitude, let lon = goal.longitude, let radius = goal.radius {
                PlaceVerification(
                  latitude: lat, longitude: lon, radius: radius, timed: goal.timed, taskID: goal.id,
                  startedAt: current.startedAt
                ) { id, action, lat, lon in
                  try await account.update(
                    "place", ["taskId": id, "action": action, "latitude": lat, "longitude": lon])
                }.disabled(current.complete && current.startedAt == nil)
              }
            #else
              Label(
                L("Verify this visit on iPhone.", "Confirme a visita no iPhone."),
                systemImage: "iphone")
            #endif
          default:
            Text(goal.question)
            if goal.kind == "video" && platform == "ios" {
              Text(L("Start the webcam on Mac.", "Inicie a webcam no Mac."))
            } else {
              Button(
                goal.kind == "photo"
                  ? L("Take a photo", "Tirar foto") : L("Start webcam", "Iniciar webcam")
              ) { capture = true }
              .disabled(current.complete || !account.desktopReady || account.reviewing)
            }
          }
        }
        Section(L("Reward changes", "Alteração da recompensa")) {
          if let change = current.pending {
            ChangeTimer(change: change)
            Button(L("Cancel change", "Cancelar alteração")) { cancel = true }.disabled(busy)
          } else if edit {
            RewardInput(reward: $reward)
            Text(
              L(
                "This new amount will apply in 24 hours. You can cancel until then.",
                "O novo valor entrará em vigor após 24 horas. Você pode cancelar até lá."))
              .font(.footnote).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
            Button(L("Schedule change", "Agendar alteração")) {
              perform("reward", ["rewardSeconds": reward])
            }
            .disabled(busy || reward == current.rewardSeconds)
          } else {
            Button(L("Edit reward", "Editar recompensa")) {
              reward = current.rewardSeconds
              edit = true
            }
          }
        }
      }.formStyle(.grouped)
        .navigationTitle(goal.title)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) { Button(L("Done", "OK")) { dismiss() } }
        }
        .onAppear { apps = goal.apps[platform] ?? [] }
        .confirmationDialog(
          L("Keep the original reward?", "Manter a recompensa original?"), isPresented: $cancel,
          titleVisibility: .visible
        ) {
          Button(L("Keep original", "Manter original"), role: .destructive) { perform("cancel") }
          Button(L("Back", "Voltar"), role: .cancel) {}
        }
        .sheet(isPresented: $capture) {
          CaptureView(goal: goal) { images, seconds in
            if goal.kind == "photo", let jpeg = images.first {
              try await account.update(
                "photo", ["taskId": goal.id, "image": jpeg.base64EncodedString()])
            }
            #if os(macOS)
              if goal.kind == "video" {
                try await account.reviewVideo(goal: goal, images: images, seconds: seconds)
              }
            #endif
            capture = false
            dismiss()
            account.page = .queue
          }
        }
    }
    #if os(macOS)
      .frame(width: 530, height: 590)
    #endif
  }
  func perform(_ action: String, _ body: [String: Any] = [:]) {
    busy = true
    failure = nil
    Task {
      defer { busy = false }
      do {
        try await account.update(action, body.merging(["taskId": goal.id]) { $1 })
        edit = false
      } catch { failure = error.localizedDescription }
    }
  }
}
extension String { fileprivate var orDash: String { isEmpty ? "—" : self } }

struct PrivateID: View {
  let value: String
  @State private var copied = false
  var body: some View {
    let masked = Text(String(value.prefix(6)) + " ••••••")
      .font(.callout.monospaced()).lineLimit(1).minimumScaleFactor(0.7)
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 12) {
        masked
        Spacer(minLength: 0)
        copyButton
      }
      VStack(alignment: .leading, spacing: 8) {
        masked
        copyButton
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var copyButton: some View {
    Button {
      #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
      #else
        UIPasteboard.general.setItems(
          [["public.utf8-plain-text": value]],
          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(180)])
      #endif
      copied = true
    } label: {
      Label(
        copied ? L("Copied", "Copiado") : L("Copy ID", "Copiar ID"),
        systemImage: copied ? "checkmark" : "doc.on.doc")
    }
  }
}
