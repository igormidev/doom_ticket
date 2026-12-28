import SwiftUI

struct GoalDetail: View {
  let goal: Goal
  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var deleting = false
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
        Section {
          if let change = current.pending {
            ChangeTimer(change: change, unit: current.unitSeconds)
            Button(L("Cancel change", "Cancelar alteração")) { cancel = true }
          }
          Button(L("Edit reward", "Editar recompensa")) { edit = true }
        }
        Section {
          Button(L("Delete task", "Excluir tarefa"), role: .destructive) { deleting = true }
            .accessibilityIdentifier("task.delete")
        }
      }.formStyle(.grouped)
        .disabled(busy)
        .navigationTitle(goal.title)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button(L("Done", "OK")) { dismiss() }.disabled(busy)
          }
        }
        .interactiveDismissDisabled(busy)
        .onAppear { apps = goal.apps[platform] ?? [] }
        .confirmationDialog(
          L("Keep the original reward?", "Manter a recompensa original?"), isPresented: $cancel,
          titleVisibility: .visible
        ) {
          Button(L("Keep original", "Manter original"), role: .destructive) { perform("cancel") }
          Button(L("Back", "Voltar"), role: .cancel) {}
        }
        .alert(L("Delete “\(goal.title)”?", "Excluir “\(goal.title)”?"), isPresented: $deleting) {
          Button(L("Delete", "Excluir"), role: .destructive) {
            perform("deleteTask", ["confirm": true])
          }
          Button(L("Keep task", "Manter tarefa"), role: .cancel) {}
        } message: {
          Text(
            L(
              "The task and pending reviews will be deleted on all devices. You keep your tickets.",
              "A tarefa e as análises pendentes serão excluídas em todos os dispositivos. Você mantém seus bilhetes."
            ))
        }
        .sheet(isPresented: $edit) {
          RewardEditor(goal: current)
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
        if action == "deleteTask" { dismiss() }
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

private struct RewardEditor: View {
  let goal: Goal
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @State private var reward: Int
  @State private var unit: Int
  @State private var limit: Int
  @State private var saving = false
  @State private var failure: String?

  init(goal: Goal) {
    self.goal = goal
    _reward = State(initialValue: goal.pending?.rewardSeconds ?? goal.rewardSeconds)
    _unit = State(initialValue: goal.pending?.unitSeconds ?? goal.unitSeconds)
    _limit = State(initialValue: goal.dailyLimit)
  }

  private var rateChanged: Bool {
    reward != (goal.pending?.rewardSeconds ?? goal.rewardSeconds)
      || unit != (goal.pending?.unitSeconds ?? goal.unitSeconds)
  }

  private var delayed: Bool {
    rateChanged && goal.increasesRate(reward: reward, unit: unit)
  }

  private var valid: Bool {
    !saving && reward > 0 && (!goal.timed || unit > 0)
      && (rateChanged || limit != goal.dailyLimit)
  }

  var body: some View {
    NavigationStack {
      Form {
        if goal.timed {
          Section {
            RewardInput(reward: $unit, isInterval: true)
          } header: {
            Question(intervalQuestion)
          }
        }
        Section {
          RewardInput(reward: $reward)
        } header: {
          Question(rewardQuestion(timed: goal.timed))
        }
        DailyLimit(timed: goal.timed, limit: $limit)
        Section {
          RewardButton(
            title: delayed
              ? L("Schedule change", "Agendar alteração") : L("Save changes", "Salvar alterações"),
            saving: saving, action: save
          )
          .disabled(!valid).accessibilityIdentifier("reward.save")
        } header: {
          VStack(alignment: .leading, spacing: 6) {
            Text(L("Current reward", "Recompensa atual") + " · " + goal.reward)
              .monospacedDigit()
            if delayed {
              Text(L("Increases take effect in 24 hours.", "O aumento entra em vigor em 24 horas."))
            } else if rateChanged && valid {
              Text(L("The new reward takes effect now.", "A nova recompensa vale na hora."))
            }
            if limit != goal.dailyLimit {
              Text(L("The daily limit changes now.", "O limite diário muda na hora."))
            }
            if let failure { Text(failure).foregroundStyle(Color.berry) }
          }.textCase(nil).fixedSize(horizontal: false, vertical: true)
        }
      }
      .formStyle(.grouped)
      .disabled(saving)
      .navigationTitle(L("Edit reward", "Editar recompensa"))
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Close", "Fechar")) { dismiss() }.disabled(saving)
        }
      }
    }
    .interactiveDismissDisabled(saving)
    #if os(macOS)
      .frame(width: 480, height: 570)
    #endif
  }

  private func save() {
    guard valid else { return }
    saving = true
    failure = nil
    Task {
      defer { saving = false }
      do {
        try await account.update(
          "reward",
          [
            "taskId": goal.id, "rewardSeconds": reward, "unitSeconds": unit, "dailyLimit": limit,
          ])
        dismiss()
      } catch { failure = error.localizedDescription }
    }
  }
}
