import SwiftUI

struct GoalDetail: View {
  let goal: Goal
  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var deleting = false
  @State private var apps = [String]()
  @State private var editingTask = false
  @State private var edit = false
  @State private var cancel = false
  @State private var busy = false
  @State private var failure: String?
  @State private var capture = false
  @State private var loggedSeconds = 60
  var body: some View {
    let current = account.state?.goal(goal.id) ?? goal
    let canLog = current.canRecord ?? (!current.complete && (current.availableToday != false
      || (current.timed && current.done > 0 && current.quotaReached)))
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          summary(current)
          registration(current, canLog: canLog)
          HabitHistoryCard(goal: current)
          if current.kind == "api" { automation(current) }
          management(current)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 20)
      }
        .background(Color.ink.ignoresSafeArea())
        .disabled(busy)
        #if os(iOS)
          .navigationTitle(current.title)
          .navigationBarTitleDisplayMode(.inline)
          .accessibilityAction(.escape, close)
        #else
          .safeAreaInset(edge: .top, spacing: 0) {
            ZStack(alignment: .trailing) {
              Text(current.title).font(.system(size: 24, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center).padding(.horizontal, 34).frame(maxWidth: .infinity)
                .lineLimit(2).accessibilityAddTraits(.isHeader)
              Button(action: close) {
                Image(systemName: "xmark.circle.fill").font(.title2)
                  .foregroundStyle(.secondary).frame(width: 26, height: 26).contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel(L("Close", "Fechar"))
              .keyboardShortcut(.cancelAction).disabled(busy)
            }
            .padding(.horizontal, 18).padding(.top, 12).background(Color.ink)
          }
        #endif
        .onAppear {
          apps = current.apps[platform] ?? []
          loggedSeconds = max(1, current.unitSeconds)
        }
        .confirmationDialog(
          L("Keep the original reward?", "Manter a recompensa original?"), isPresented: $cancel,
          titleVisibility: .visible
        ) {
          Button(L("Keep original", "Manter original"), role: .destructive) { perform("cancel") }
          Button(L("Back", "Voltar"), role: .cancel) {}
        }
        .alert(L("Delete “\(current.title)”?", "Excluir “\(current.title)”?"), isPresented: $deleting) {
          Button(L("Delete", "Excluir"), role: .destructive) {
            perform("deleteTask", ["confirm": true])
          }
          Button(L("Keep habit", "Manter hábito"), role: .cancel) {}
        } message: {
          Text(
            L(
              "The habit and pending reviews will be deleted on all devices. You keep your tickets.",
              "O hábito e as análises pendentes serão excluídos em todos os dispositivos. Você mantém seus bilhetes."
            ))
        }
        .sheet(isPresented: $editingTask) {
          TaskEditor(goal: current)
        }
        .sheet(isPresented: $edit) {
          RewardEditor(goal: current)
        }
        .capturePresentation(isPresented: $capture) {
          CaptureView(goal: current) { images, seconds in
            if current.kind == "photo", let jpeg = images.first {
              try await account.update(
                "photo", ["taskId": current.id, "image": jpeg.base64EncodedString()])
            }
            #if os(macOS)
              if current.kind == "video" {
                try await account.reviewVideo(goal: current, images: images, seconds: seconds)
              }
            #endif
            capture = false
            dismiss()
            #if os(macOS)
              account.page = .queue
            #else
              account.page = .settings
              account.showReviews = true
            #endif
          }
        }
    }
    .interactiveDismissDisabled(busy)
    #if os(iOS)
      .presentationDragIndicator(.visible)
    #else
      .frame(width: 530, height: 590)
    #endif
  }

  private func close() {
    if !busy { dismiss() }
  }

  private func summary(_ current: Goal) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      if !current.description.isEmpty {
        Text(current.description).fixedSize(horizontal: false, vertical: true)
      }
      if let target = current.targetLabel {
        metric(current.targetReached ? L("Target met", "Meta batida") : L("Daily target", "Meta diária"),
               target, color: current.targetReached ? .sea : .primary)
      }
      metric(current.timed ? L("Time earned", "Tempo ganho") : L("Daily progress", "Progresso diário"),
             current.progress)
      metric(L("Reward", "Recompensa"), current.reward, color: TicketMetal.nearest(current.rewardSeconds).color)
      let streak = HabitStreak(current)
      HStack(spacing: 12) {
        HabitFlame(streak: streak, size: 46).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(L("Bonus today · \(streak.percent)%", "Bônus de hoje · \(streak.percent)%"))
            .font(.subheadline.bold())
          Text(streak.summary).font(.callout).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
      }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("habit.bonus")
      Label(current.habitStatus, systemImage: current.quotaReached ? "checkmark.circle" : "calendar")
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if current.kind == "usage" {
        Divider()
        metric(L("Time today", "Tempo hoje"), duration(current.progressSeconds ?? 0))
        if !current.timed { metric(L("Goal", "Meta"), duration(current.goalSeconds)) }
      }
      if !current.question.isEmpty && (current.kind == "photo" || current.kind == "video") {
        Divider()
        Text(current.question).fixedSize(horizontal: false, vertical: true)
      }
      if let failure { Text(failure).foregroundStyle(Color.berry) }
    }
    .padding(14).ticketSurface(radius: 20)
  }

  private func metric(_ label: String, _ value: String, color: Color = .primary) -> some View {
    let amount = Text(value).fontWeight(.semibold).monospacedDigit().foregroundStyle(color)
    return ViewThatFits(in: .horizontal) {
      HStack {
        Text(label).fixedSize()
        Spacer(minLength: 10)
        amount.fixedSize()
      }
      VStack(alignment: .leading, spacing: 4) {
        Text(label)
        amount.fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder private func registration(_ current: Goal, canLog: Bool) -> some View {
    switch current.kind {
    case "api":
      if canLog {
        if current.timed {
          VStack(alignment: .leading, spacing: 8) {
            Text(L("Time spent", "Tempo dedicado")).font(.headline)
            RewardInput(reward: $loggedSeconds, isInterval: true)
          }.panel()
        }
        let title = current.timed ? L("Log time", "Registrar tempo")
          : current.done >= current.dailyLimit ? L("Log without a ticket", "Registrar sem bilhete")
          : L("Mark complete", "Registrar conclusão")
        Button {
          account.logHabit(current.id, fields: current.timed ? ["seconds": loggedSeconds] : [:])
          dismiss()
        } label: {
          if busy { ProgressView().tint(Color.ink) }
          else { Label(title, systemImage: current.timed ? "stopwatch" : "checkmark.circle.fill") }
        }
        .buttonStyle(Primary())
        .disabled(current.timed && loggedSeconds < 1)
        .accessibilityLabel(title)
        .accessibilityIdentifier("habit.check")
      }
    case "usage":
      usage(current)
    case "place":
      #if os(iOS)
        if let lat = current.latitude, let lon = current.longitude, let radius = current.radius {
          PlaceVerification(
            latitude: lat, longitude: lon, radius: radius, timed: current.timed, taskID: current.id,
            startedAt: current.startedAt
          ) { id, action, lat, lon in
            try await account.update(
              "place", ["taskId": id, "action": action, "latitude": lat, "longitude": lon])
          }.disabled(!canLog && current.startedAt == nil)
        }
      #else
        Label(L("Verify this visit on iPhone.", "Confirme a visita no iPhone."), systemImage: "iphone")
          .foregroundStyle(.secondary)
      #endif
    default:
      if current.kind == "video" && platform == "ios" {
        Label(L("Start the webcam on Mac.", "Inicie a webcam no Mac."), systemImage: "macbook")
          .foregroundStyle(.secondary)
      } else {
        let photo = current.kind == "photo"
        Button { capture = true } label: {
          Label(
            photo ? L("Take a photo", "Tirar Foto") : L("Start webcam", "Iniciar webcam"),
            systemImage: photo ? "camera.fill" : "video.fill")
        }
        .buttonStyle(Primary())
        .disabled(!canLog || !account.photoReviewerReady || account.reviewing)
        .accessibilityIdentifier("habit.capture")
        if canLog && !account.photoReviewerReady {
          Text(L("To enable photos, open Doom Ticket on your Mac or have your agent check the queue.",
                 "Para liberar fotos, abra o Doom Ticket no Mac ou peça ao agente para consultar a fila."))
            .font(.callout).foregroundStyle(.secondary)
        }
      }
    }
  }

  @ViewBuilder private func usage(_ current: Goal) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      #if os(macOS)
        MacAppPicker(selection: $apps).buttonStyle(Primary())
        Label((current.apps["ios"] ?? []).joined(separator: ", ").orDash, systemImage: "iphone")
      #else
        PhoneUsagePicker(taskID: current.id) { values in
          try await account.update("apps", ["taskId": current.id, "apps": values])
        }.buttonStyle(Primary())
        Label((current.apps["mac"] ?? []).joined(separator: ", ").orDash, systemImage: "macbook")
      #endif
    }.panel()
    #if os(macOS)
      if apps != (current.apps[platform] ?? []) {
        Button(L("Save selection", "Salvar seleção")) { perform("apps", ["apps": apps]) }
          .buttonStyle(Primary())
      }
    #endif
  }

  private func automation(_ current: Goal) -> some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 12) {
        Text(L("Use this private ID to report completion from an automation.",
               "Use este ID privado para registrar o progresso por automação."))
        PrivateID(value: current.id).controlSize(.large)
        APIEndpoint(method: "POST", path: current.timed ? "duration" : "complete")
        VStack(alignment: .leading, spacing: 6) {
          Text(L("Example request body", "Exemplo de corpo da requisição"))
            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
          Text(verbatim: current.timed ? #"{"taskId":"…","seconds":240}"# : #"{"taskId":"…"}"#)
            .font(.footnote.monospaced()).textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }
      }.padding(.top, 12).frame(maxWidth: .infinity, alignment: .leading)
    } label: {
      Label(L("Automation", "Automação"), systemImage: "chevron.left.forwardslash.chevron.right")
        .font(.headline)
    }.panel()
  }

  private func management(_ current: Goal) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let change = current.pending {
        ChangeTimer(change: change, unit: current.unitSeconds)
          .padding(.horizontal, 18).padding(.top, 16)
        action(L("Cancel change", "Cancelar alteração"), icon: "clock.arrow.circlepath") {
          cancel = true
        }
        Divider().padding(.horizontal, 18)
      }
      action(L("Edit habit", "Editar hábito"), icon: "pencil") { editingTask = true }
        .accessibilityIdentifier("task.edit")
      Divider().padding(.horizontal, 18)
      action(L("Edit reward", "Editar recompensa"), icon: "ticket") { edit = true }
      Divider().padding(.horizontal, 18)
      Button(role: .destructive) { deleting = true } label: {
        actionLabel(L("Delete habit", "Excluir hábito"), icon: "trash").foregroundStyle(.red)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("task.delete")
    }
    .ticketSurface(radius: 22)
  }

  private func action(_ title: String, icon: String, perform: @escaping () -> Void) -> some View {
    Button(action: perform) { actionLabel(title, icon: icon) }.buttonStyle(.plain)
  }

  private func actionLabel(_ title: String, icon: String) -> some View {
    HStack(spacing: 12) {
      Image(systemName: icon).frame(width: 22).accessibilityHidden(true)
      Text(title).fontWeight(.medium).multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, 18).padding(.vertical, 10)
    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    .contentShape(Rectangle())
    .modifier(RowHighlight())
  }

  func perform(_ action: String, _ body: [String: Any] = [:]) {
    guard !busy else { return }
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
  var isKey = false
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
    .onChange(of: value) { copied = false }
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
        copied ? L("Copied", "Copiado")
          : (isKey ? L("Copy key", "Copiar chave") : L("Copy ID", "Copiar ID")),
        systemImage: copied ? "checkmark" : "doc.on.doc")
    }
  }
}

private struct RewardEditor: View {
  @State private var goal: Goal
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @State private var reward: Int
  @State private var custom: Bool
  @State private var unit: Int
  @State private var limit: Int
  @State private var saving = false
  @State private var failure: String?

  init(goal: Goal) {
    _goal = State(initialValue: goal)
    let seconds = goal.pending?.rewardSeconds ?? goal.rewardSeconds
    _reward = State(initialValue: seconds)
    _custom = State(initialValue: !TicketMetal.presets.contains { $0.seconds == seconds })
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
      && (rateChanged || limit != goal.dailyLimit) && limitIssue == nil
  }

  private var limitIssue: String? {
    guard limit != goal.dailyLimit else { return nil }
    return DailyMilestones(limit: limit, quota: goal.dailyQuota ?? 0, target: goal.dailyTarget ?? 0,
                           unit: unit, reward: reward).issue
  }

  private var saveTitle: String {
    delayed ? L("Schedule change", "Agendar alteração") : L("Save changes", "Salvar alterações")
  }

  var body: some View {
    HabitEditSheet(title: L("Edit reward", "Editar recompensa"), saveTitle: saveTitle,
                   enabled: valid, saving: saving, id: "reward.save", save: save) {
      RewardForm(custom: custom) {
        if goal.timed {
          Section {
            RewardInput(reward: $unit, isInterval: true)
          } header: {
            Question(intervalQuestion)
          }
        }
        if !goal.timed {
          TicketChoices(reward: $reward, custom: $custom)
        }
        if goal.timed || custom {
          Section {
            RewardInput(reward: $reward).id("reward.duration")
          } header: {
            Question(rewardQuestion(timed: goal.timed))
          }
        }
        DailyLimit(timed: goal.timed, limit: $limit)
        Section {
          #if os(iOS)
            RewardButton(title: saveTitle, saving: saving, action: save)
              .disabled(!valid).accessibilityIdentifier("reward.save")
          #endif
        } header: {
          VStack(alignment: .leading, spacing: 6) {
            Text(L("Current reward", "Recompensa atual") + " · " + goal.reward)
              .monospacedDigit()
            if delayed {
              Text(L("Increases take effect in 24 hours.", "O aumento entra em vigor em 24 horas."))
            } else if rateChanged && valid {
              Text(L("The new reward takes effect now.", "A nova recompensa vale na hora."))
            }
            if let limitIssue {
              Text(limitIssue).foregroundStyle(Color.berry)
            } else if limit != goal.dailyLimit {
              Text(L("The daily limit changes now.", "O limite diário muda na hora."))
            }
            if let failure { Text(failure).foregroundStyle(Color.berry) }
          }.textCase(nil).fixedSize(horizontal: false, vertical: true)
        }
      }
      #if os(iOS)
        .listSectionSpacing(.custom(8))
      #endif
      .disabled(saving)
    }
  }

  private func save() {
    guard valid else { return }
    saving = true
    failure = nil
    Task {
      defer { saving = false }
      do {
        // Keep a concurrent rate proposal when only the daily budget changed,
        // and preserve a newer budget when only the rate changed.
        var fields: [String: Any] = ["taskId": goal.id]
        if rateChanged {
          fields["rewardSeconds"] = reward
          fields["unitSeconds"] = unit
        }
        if limit != goal.dailyLimit { fields["dailyLimit"] = limit }
        try await account.update(rateChanged ? "reward" : "editTask", fields)
        dismiss()
      } catch { failure = error.localizedDescription }
    }
  }
}

private extension View {
  @ViewBuilder func capturePresentation<Content: View>(
    isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
  ) -> some View {
    #if os(iOS)
      fullScreenCover(isPresented: isPresented, content: content)
    #else
      sheet(isPresented: isPresented, content: content)
    #endif
  }
}
