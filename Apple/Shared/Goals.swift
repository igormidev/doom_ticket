import SwiftUI

enum Method: String, CaseIterable, Identifiable {
  case place, photo, video, usage, api
  var id: String { rawValue }
  var name: String {
    switch self {
    case .place: L("Visit a place", "Ir a um local")
    case .photo: L("Do something · Photo", "Fazer algo · Foto")
    case .video: L("Do something · Video", "Fazer algo · Vídeo")
    case .usage: L("Use an app", "Usar um app")
    case .api: L("Manual or API", "Manual ou API")
    }
  }
  var detail: String {
    switch self {
    case .place:
      L(
        "Check in or earn while you stay. iPhone only.",
        "Registre a chegada ou conte o tempo no local. Só no iPhone.")
    case .photo:
      L("Take a photo for the AI review queue.", "Tire uma foto para a fila de análise por IA.")
    case .video:
      L(
        "Review a webcam session right away. Mac only.",
        "Avalie uma sessão de webcam na hora. Só no Mac.")
    case .usage: L("Earn from time in selected apps.", "Ganhe pelo tempo em apps escolhidos.")
    case .api:
      L("Log it yourself or use an automation.", "Registre você mesmo ou use uma automação.")
    }
  }
  var icon: String {
    switch self {
    case .place: "mappin.and.ellipse"
    case .photo: "camera.fill"
    case .video: "video.fill"
    case .usage: "hourglass"
    case .api: "point.3.connected.trianglepath.dotted"
    }
  }
  var color: Color {
    switch self {
    case .place: .sea
    case .photo: .berry
    case .video: .orange
    case .usage: .iris
    case .api: .gold
    }
  }
  var needsAI: Bool { self == .photo || self == .video }
}

struct TaskText {
  var title = ""
  var details = ""
  var question = ""

  func valid(needsAI: Bool) -> Bool {
    !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && title.utf16.count <= 120 && details.utf16.count <= 2048
      && (!needsAI || (!question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && question.utf16.count <= 2048))
  }
}

struct TaskFields: View {
  @Binding var text: TaskText
  let needsAI: Bool
  var editing = false

  var body: some View {
    Section(L("Habit", "Hábito")) {
      TextField(L("Title", "Título"), text: $text.title)
        .accessibilityIdentifier("task.title")
      TextField(
        L("Description (optional)", "Descrição (opcional)"), text: $text.details, axis: .vertical
      ).lineLimit(2...6).accessibilityIdentifier("task.description")
      if text.title.utf16.count > 120 || text.details.utf16.count > 2048 {
        Text(
          L(
            "Up to 120 characters for the title and 2048 for the description.",
            "Até 120 caracteres no título e 2048 na descrição.")
        ).foregroundStyle(Color.berry)
      }
    }
    if needsAI {
      Section {
        TextField(
          L("Question", "Pergunta"), text: $text.question,
          prompt: Text(L(
            "Is the desk tidy, with no tangled cables?",
            "A mesa está arrumada e sem cabos embolados?")), axis: .vertical
        )
        .lineLimit(3...7).accessibilityIdentifier("task.question")
        #if os(macOS)
          .labelsHidden()
          .multilineTextAlignment(.leading)
        #endif
        if text.question.utf16.count > 2048 {
          Text(L("Up to 2048 characters.", "Use até 2048 caracteres.")).foregroundStyle(Color.berry)
        }
      } header: {
        Text(L("What should AI verify?", "O que a IA precisa conferir?"))
      } footer: {
        Text(editing
          ? L("Applies to new submissions.", "Vale para os próximos envios.")
          : L("Describe visible details.", "Descreva detalhes visíveis."))
      }
    }
  }
}

struct NewGoal: View {
  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var method: Method = .photo
  @State private var step = 0
  @State private var text = TaskText()
  @State private var schedule = HabitSchedule()
  private enum Answer { case interval, reward, limit }
  @State private var answer: Answer = .reward
  @State private var mode: EarningMode?
  private var timed: Bool { mode == .timed }
  @State private var reward = 20
  @State private var custom = false
  @State private var limit = 1
  @State private var timeLimit = 1800
  @State private var unit = 60
  @State private var minimum = 600
  @State private var placeQuery = ""
  @State private var lat = 0.0
  @State private var lon = 0.0
  @State private var radius = 150.0
  @State private var apps: [String] = []
  @State private var saving = false
  @State private var failure: String?
  @State private var requestID = UUID().uuidString
  var ready: Bool {
    guard !saving, text.valid(needsAI: method.needsAI) else { return false }
    if method == .usage && apps.isEmpty { return false }
    if method == .place && lat == 0 && lon == 0 { return false }
    return true
  }
  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        HStack(spacing: 5) {
          ForEach(0..<3, id: \.self) { i in
            Capsule().fill(i <= step ? Color.gold : Color.secondary.opacity(0.3)).frame(height: 4)
          }
        }.padding(.horizontal, 22).padding(.vertical, 14)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(L("Step \(step + 1) of 3", "Passo \(step + 1) de 3"))
        if step == 0 {
          ScrollView {
            VStack(spacing: 12) {
              ForEach(Method.allCases) { item in
                let disabled =
                  (item == .place && platform == "mac") || (item == .video && platform == "ios")
                  || (item.needsAI && !account.desktopReady)
                Button {
                  if method != item || mode == nil {
                    mode = item == .photo ? .fixed : nil
                    answer = .reward
                    reward = 20
                    custom = false
                  }
                  method = item
                  withAnimation { step = 1 }
                } label: {
                  HStack(spacing: 12) {
                    Image(systemName: item.icon).font(.title2).foregroundStyle(item.color)
                      .frame(width: 44, height: 44)
                      .background(item.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 6) {
                      Text(item.name).font(.headline)
                      Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: disabled ? "lock" : "chevron.right").foregroundStyle(
                      .secondary)
                  }.panel()
                }.buttonStyle(.plain).disabled(disabled)
                  .accessibilityIdentifier("method." + item.rawValue)
              }
              if !account.desktopReady {
                Text(
                  L(
                    "Open Doom Ticket on your Mac to enable AI reviews.",
                    "Abra o Doom Ticket no Mac para ativar as análises de IA.")
                ).foregroundStyle(Color.gold)
              }
            }.padding(.horizontal, 20)
          }
        } else {
          RewardForm(custom: custom) {
            if step == 1 {
              criteria
              Section {
                RewardButton(title: L("Continue", "Continuar")) { step = 2 }
                  .disabled(!ready).accessibilityIdentifier("task.next")
              }
            } else {
              rewards
            }
          }
          .scrollDismissesKeyboard(.interactively)
          .disabled(saving)
          .id(step)
        }
      }
      .navigationTitle(
        step == 0
          ? L("New habit", "Novo hábito") : step == 1 ? method.name : L("Reward", "Recompensa")
      )
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          if step == 0 {
            Button(L("Close", "Fechar")) { dismiss() }
          } else {
            Button {
              failure = nil
              withAnimation { step -= 1 }
            } label: {
              Image(systemName: "chevron.backward").fontWeight(.semibold)
            }
            .accessibilityLabel(L("Back", "Voltar"))
            .accessibilityIdentifier("task.back")
            .disabled(saving)
          }
        }
      }
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
    }
    .interactiveDismissDisabled(saving)
    #if os(macOS)
      .frame(width: 530, height: 610)
    #else
      .onAppear { PhoneControls.shared.stageUsage(nil) }
    #endif
  }
  @ViewBuilder var criteria: some View {
    TaskFields(text: $text, needsAI: method.needsAI)
    if method == .usage {
      Section(L("Tracked apps", "Apps monitorados")) {
        #if os(macOS)
          MacAppPicker(selection: $apps)
        #else
          PhoneUsagePicker(taskID: nil) { apps = $0 }
        #endif
        Text(
          L(
            "Add apps from your other device after creating the habit.",
            "Depois de criar o hábito, inclua apps do outro dispositivo por lá.")
        ).font(.caption)
      }
    }
    #if os(iOS)
      if method == .place {
        Section(L("Location", "Local")) {
          PlacePicker(latitude: $lat, longitude: $lon, radius: $radius, query: $placeQuery)
        }
      }
    #endif
    if method == .api {
      Text(
        L(
          "Log progress here or share the private habit ID with your automation.",
          "Registre seu progresso aqui ou compartilhe o ID privado do hábito com sua automação."
        ))
    }
  }
  private var needsInterval: Bool { timed || method == .usage }
  private var work: Binding<Int> { timed ? $unit : $minimum }
  private var canSave: Bool {
    ready && mode != nil && answer == .limit && (1...1800).contains(reward)
      && (!needsInterval || (1...86400).contains(work.wrappedValue))
  }

  @ViewBuilder var rewards: some View {
    if method != .photo {
      EarningChoice(method: method, selection: mode) { choice in
        withAnimation {
          mode = choice
          answer = needsInterval ? .interval : .reward
          reward = 20
          custom = false
          if timed && method == .usage {
            schedule.daily = min(schedule.daily, 1)
            schedule.weekly = min(schedule.weekly, 7)
            schedule.monthly = min(schedule.monthly, 31)
          }
          failure = nil
        }
      }
    }
    if mode != nil {
      if needsInterval {
        if answer == .interval {
          Section {
            RewardInput(reward: work, isInterval: true)
            advance(to: .reward, value: work.wrappedValue, id: "interval.next")
          } header: {
            Question(
              timed ? intervalQuestion : L("How long is your goal?", "Qual é a meta de uso?"))
          }
        } else {
          summary(
            timed ? L("Interval", "Intervalo") : L("Goal", "Meta"),
            value: work.wrappedValue, edit: .interval)
        }
      }
      if answer == .reward {
        if !timed {
          TicketChoices(reward: $reward, custom: $custom) {
            withAnimation { answer = .limit }
          }
        }
        if timed || custom {
          Section {
            RewardInput(reward: $reward).id("reward.duration")
            advance(to: .limit, value: reward, id: "reward.next")
          } header: {
            Question(rewardQuestion(timed: timed))
          }
        }
      } else if answer == .limit {
        summary(
          timed ? L("Per interval", "Por intervalo") : L("Reward", "Recompensa"),
          value: reward, edit: .reward)
        DailyLimit(timed: timed, limit: timed ? $timeLimit : $limit)
        HabitScheduleEditor(value: $schedule, countsDays: timed && method == .usage)
        if let failure { Text(failure).foregroundStyle(Color.berry) }
        Section {
          RewardButton(title: L("Create habit", "Criar hábito"), saving: saving) { save() }
            .disabled(!canSave)
            .accessibilityIdentifier("task.next")
        }
      }
    }
  }

  private func advance(to next: Answer, value: Int, id: String) -> some View {
    Button {
      withAnimation { answer = next }
    } label: {
      HStack {
        Text(L("Use ", "Usar ") + duration(value)).fontWeight(.medium)
        Image(systemName: "chevron.down").font(.caption.bold())
      }
      .frame(maxWidth: .infinity, minHeight: 32)
      .contentShape(Rectangle())
    }
    .buttonStyle(.borderless).disabled(value == 0).accessibilityIdentifier(id)
  }

  private func summary(_ title: String, value: Int, edit: Answer) -> some View {
    Button {
      withAnimation { answer = edit }
    } label: {
      HStack {
        Text(title).foregroundStyle(.primary)
        Spacer()
        Text(duration(value)).monospacedDigit()
          .foregroundStyle(edit == .reward ? TicketMetal.nearest(value).color : Color.gold)
        Image(systemName: "pencil").foregroundStyle(.secondary).accessibilityHidden(true)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityHint(L("Change this duration", "Alterar esta duração"))
  }

  func save() {
    guard canSave else { return }
    saving = true
    var fields: [String: Any] = [
      "requestId": requestID, "kind": method.rawValue, "title": text.title, "description": text.details,
      "rewardSeconds": reward, "unitSeconds": timed ? unit : 0,
      "dailyLimit": timed ? timeLimit : limit,
    ]
    fields.merge(schedule.fields()) { _, new in new }
    if method == .place {
      fields["latitude"] = lat
      fields["longitude"] = lon
      fields["radius"] = radius
    }
    if method.needsAI { fields["question"] = text.question }
    if method == .usage {
      fields["goalSeconds"] = timed ? 0 : minimum
      fields["apps"] = [platform: apps]
    }
    Task {
      defer { saving = false }
      do {
        #if os(macOS)
          try await account.update("create", fields)
        #else
          let previous = Set(account.state?.tasks.map(\.id) ?? [])
          let snapshot = try await account.update("create", fields)
          if method == .usage,
            let id = snapshot.tasks.last(where: {
              !previous.contains($0.id) && $0.kind == "usage"
                && $0.title == text.title.trimmingCharacters(in: .whitespacesAndNewlines)
            })?.id
          {
            do { try PhoneControls.shared.finalizeUsage(taskID: id) } catch {
              account.problem = error.localizedDescription
            }
          }
        #endif
        account.page = .goals
        dismiss()
      } catch {
        if error is ServerError { requestID = UUID().uuidString }
        failure = error.localizedDescription
      }
    }
  }
}

struct GoalList: View {
  let state: Snapshot
  @Binding var adding: Bool
  @State private var chosen: Goal?
  @State private var showOther = false

  private func headline(_ goal: Goal, method: Method, color: Color) -> some View {
    let name = VStack(alignment: .leading, spacing: 4) {
      Text(goal.title).font(.headline)
      Text(method.name).foregroundStyle(.secondary).font(.caption)
    }.fixedSize(horizontal: false, vertical: true)
    let amount = Text(goal.reward).font(.headline).monospacedDigit().foregroundStyle(color)
    return ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) {
        name
        Spacer(minLength: 0)
        amount
      }
      VStack(alignment: .leading, spacing: 6) {
        name
        amount.fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .multilineTextAlignment(.leading)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if state.tasks.isEmpty {
        Text(L("What do you want to make time for?", "Para que você quer reservar tempo?")).font(
          .title2.bold())
        Button(L("Create a habit", "Criar hábito")) { adding = true }.buttonStyle(Primary())
      } else {
        let active = state.tasks.filter { $0.availableToday != false || $0.startedAt != nil }
        let other = state.tasks.filter { $0.availableToday == false && $0.startedAt == nil }
        if active.isEmpty {
          Label(L("No habits due today", "Nenhum hábito para hoje"), systemImage: "checkmark.circle")
            .font(.headline).foregroundStyle(Color.sea)
        }
        cards(active)
        if !other.isEmpty {
          DisclosureGroup(isExpanded: $showOther) {
            VStack(spacing: 12) { cards(other) }.padding(.top, 12)
          } label: {
            Text(L("Other habits (\(other.count))", "Outros hábitos (\(other.count))"))
              .font(.headline).accessibilityIdentifier("habit.other")
          }
        }
      }
    }
    .onChange(of: state.tasks.map(\.id)) { _, ids in
      if let chosen, !ids.contains(chosen.id) { self.chosen = nil }
    }
    .sheet(item: $chosen) { goal in GoalDetail(goal: goal) }
  }

  private func cards(_ goals: [Goal]) -> some View {
    ForEach(goals) { goal in
      let method = Method(rawValue: goal.kind) ?? .api
      let color = TicketMetal.nearest(goal.rewardSeconds).color
      Button {
        chosen = goal
      } label: {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            Image(systemName: goal.complete || goal.quotaReached ? "checkmark.circle.fill" : method.icon)
              .font(.title2).foregroundStyle(color).frame(width: 44, height: 44)
              .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            headline(goal, method: method, color: color)
          }
          if (goal.weekdays?.count ?? 7) != 7 || HabitSchedule(goal).hasLimits {
            Text(goal.habitStatus).font(.caption).foregroundStyle(.secondary)
              .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
          }
          if goal.dailyLimit > 0 {
            ProgressView(
              value: Double(min(goal.done, goal.dailyLimit)), total: Double(goal.dailyLimit)
            ).tint(color)
          }
          LabeledContent(
            goal.complete ? L("Limit reached", "Limite atingido") : L("Today", "Hoje"),
            value: goal.progress
          ).font(.caption).monospacedDigit().foregroundStyle(.secondary)
          if let pending = goal.pending { ChangeTimer(change: pending, unit: goal.unitSeconds) }
        }.panel()
      }.buttonStyle(.plain)
    }
  }
}
struct ChangeTimer: View {
  let change: Goal.Change
  let unit: Int
  @EnvironmentObject var account: Account
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      Label(
        rewardText(change.rewardSeconds, per: change.unitSeconds ?? unit) + " · "
          + clockText(change.at.timeIntervalSince(account.now)),
        systemImage: "clock.arrow.circlepath"
      )
      .font(.subheadline.bold()).monospacedDigit().foregroundStyle(TicketMetal.nearest(change.rewardSeconds).color)
    }
  }
}
