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
  private enum Step: Int, CaseIterable {
    case method, details, reward, frequency
  }

  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var method: Method = .photo
  @State private var step: Step = .method
  @State private var text = TaskText()
  @State private var schedule = HabitSchedule()
  @State private var choosingInterval = false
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
  private var title: String {
    switch step {
    case .method: L("New habit", "Novo hábito")
    case .details: method.name
    case .reward: L("Reward", "Recompensa")
    case .frequency: L("Frequency", "Frequência")
    }
  }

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
          ForEach(Step.allCases, id: \.self) { item in
            Capsule().fill(item.rawValue <= step.rawValue ? Color.gold : Color.secondary.opacity(0.3))
              .frame(height: 4)
          }
        }.padding(.horizontal, 22).padding(.vertical, 14)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(L("Step \(step.rawValue + 1) of \(Step.allCases.count)",
                                "Passo \(step.rawValue + 1) de \(Step.allCases.count)"))
        if step == .method {
          ScrollView {
            VStack(spacing: 16) {
              ForEach(Method.allCases) { item in
                let disabled =
                  (item == .place && platform == "mac") || (item == .video && platform == "ios")
                  || (item.needsAI && !account.desktopReady)
                Button {
                  if method != item || mode == nil {
                    mode = item == .photo ? .fixed : nil
                    choosingInterval = false
                    reward = 20
                    custom = false
                  }
                  method = item
                  withAnimation { step = .details }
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
          RewardForm(custom: step == .reward && custom) {
            if step == .details {
              criteria
              Section {
                RewardButton(title: L("Continue", "Continuar")) { step = .reward }
                  .disabled(!ready).accessibilityIdentifier("task.next")
              }
            } else if step == .reward {
              rewards
            } else {
              frequency
            }
          }
          #if os(iOS)
            .listSectionSpacing(step == .frequency ? .custom(16) : .default)
          #endif
          .scrollDismissesKeyboard(.interactively)
          .disabled(saving)
          .id(step)
        }
      }
      .navigationTitle(title)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          if step == .method {
            Button(L("Close", "Fechar")) { dismiss() }
          } else {
            Button {
              failure = nil
              withAnimation { step = Step(rawValue: step.rawValue - 1) ?? .method }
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
  private var validReward: Bool {
    mode != nil && !choosingInterval && (1...1800).contains(reward)
      && (!needsInterval || (1...86400).contains(work.wrappedValue))
  }
  private var canSave: Bool { ready && step == .frequency && validReward }

  @ViewBuilder var rewards: some View {
    if method != .photo {
      EarningChoice(method: method, selection: mode) { choice in
        withAnimation {
          mode = choice
          choosingInterval = needsInterval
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
        if choosingInterval {
          Section {
            RewardInput(reward: work, isInterval: true)
            confirmInterval
          } header: {
            Question(
              timed ? intervalQuestion : L("How long is your goal?", "Qual é a meta de uso?"))
          }
        } else {
          intervalSummary
        }
      }
      if !choosingInterval {
        if !timed {
          TicketChoices(reward: $reward, custom: $custom) {
            step = .frequency
          }
        }
        if timed || custom {
          Section {
            RewardInput(reward: $reward).id("reward.duration")
          } header: {
            Question(rewardQuestion(timed: timed))
          }
          Section {
            RewardButton(title: L("Continue", "Continuar")) { step = .frequency }
              .disabled(!validReward).accessibilityIdentifier("reward.next")
          }
        }
      }
    }
  }

  private var confirmInterval: some View {
    Button {
      withAnimation { choosingInterval = false }
    } label: {
      HStack {
        Text(L("Use ", "Usar ") + duration(work.wrappedValue)).fontWeight(.medium)
        Image(systemName: "chevron.down").font(.caption.bold())
      }
      .frame(maxWidth: .infinity, minHeight: 32)
      .contentShape(Rectangle())
    }
    .buttonStyle(.borderless).disabled(work.wrappedValue == 0).accessibilityIdentifier("interval.next")
  }

  private var intervalSummary: some View {
    Button {
      withAnimation { choosingInterval = true }
    } label: {
      HStack {
        Text(timed ? L("Interval", "Intervalo") : L("Goal", "Meta")).foregroundStyle(.primary)
        Spacer()
        Text(duration(work.wrappedValue)).monospacedDigit().foregroundStyle(Color.gold)
        Image(systemName: "pencil").foregroundStyle(.secondary).accessibilityHidden(true)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityHint(L("Change this duration", "Alterar esta duração"))
  }

  private var separateDailyLimit: Bool {
    HabitSchedule.needsDailyQuota(timed: timed, usage: method == .usage, limit: limit)
  }

  @ViewBuilder private var frequency: some View {
    DailyLimit(timed: timed, limit: timed ? $timeLimit : $limit)
    HabitScheduleEditor(value: $schedule, countsDays: timed && method == .usage,
                        showDailyQuota: separateDailyLimit)
    if let failure { Text(failure).foregroundStyle(Color.berry) }
    Section {
      RewardButton(title: L("Create habit", "Criar hábito"), saving: saving) { save() }
        .disabled(!canSave)
        .accessibilityIdentifier("task.next")
    }
  }

  func save() {
    guard canSave else { return }
    saving = true
    var fields: [String: Any] = [
      "requestId": requestID, "kind": method.rawValue, "title": text.title, "description": text.details,
      "rewardSeconds": reward, "unitSeconds": timed ? unit : 0,
      "dailyLimit": timed ? timeLimit : limit,
    ]
    // Keep the draft if the user moves the slider through zero and back.
    // Never submit a completion cap that isn't visible on the final step.
    var finalSchedule = schedule
    if !separateDailyLimit { finalSchedule.daily = 0 }
    fields.merge(finalSchedule.fields()) { _, new in new }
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

#if os(macOS)
  struct MacCardGrid<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 300, maximum: 440), spacing: 16, alignment: .topLeading)],
        alignment: .leading, spacing: 16, content: content
      )
    }
  }
#endif

struct GoalList: View {
  let state: Snapshot
  @Binding var adding: Bool
  @State private var chosen: Goal?
  @State private var showOther = false
  @State private var showCompleted = false

  private struct Sections {
    var active: [Goal] = []
    var other: [Goal] = []
    var completed: [Goal] = []

    init(_ tasks: [Goal]) {
      for goal in tasks {
        // A running visit must remain reachable until the user ends it.
        if goal.startedAt != nil {
          active.append(goal)
        } else if goal.completedToday {
          completed.append(goal)
        } else if goal.availableToday == false {
          other.append(goal)
        } else {
          active.append(goal)
        }
      }
    }
  }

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
          #if os(macOS)
            .frame(maxWidth: 360)
          #endif
      } else {
        let sections = Sections(state.tasks)
        if sections.active.isEmpty {
          Label(L("No habits due today", "Nenhum hábito para hoje"), systemImage: "checkmark.circle")
            .font(.headline).foregroundStyle(Color.sea)
        } else {
          cards(sections.active)
        }
        group(sections.other, title: L("Other habits", "Outros hábitos"),
              id: "habit.other", expanded: $showOther)
        group(sections.completed, title: L("Completed today", "Concluídos hoje"),
              id: "habit.completed", expanded: $showCompleted)
      }
    }
    .onChange(of: PlannerCalendar(zone: state.timezone).day(state.now)) {
      showCompleted = false
    }
    .onChange(of: state.tasks.map(\.id)) { _, ids in
      if let chosen, !ids.contains(chosen.id) { self.chosen = nil }
    }
    .sheet(item: $chosen) { goal in GoalDetail(goal: goal) }
  }

  @ViewBuilder private func group(
    _ goals: [Goal], title: String, id: String, expanded: Binding<Bool>
  ) -> some View {
    if !goals.isEmpty {
      DisclosureGroup(isExpanded: expanded) {
        VStack(spacing: 12) { cards(goals) }.padding(.top, 12)
      } label: {
        Text("\(title) (\(goals.count))").font(.headline).accessibilityIdentifier(id)
      }
    }
  }

  @ViewBuilder private func cards(_ goals: [Goal]) -> some View {
    #if os(macOS)
      MacCardGrid { rows(goals) }
    #else
      rows(goals)
    #endif
  }

  private func rows(_ goals: [Goal]) -> some View {
    ForEach(goals) { goal in
      let method = Method(rawValue: goal.kind) ?? .api
      let color = TicketMetal.nearest(goal.rewardSeconds).color
      Button {
        chosen = goal
      } label: {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            Image(systemName: goal.completedToday || goal.quotaReached ? "checkmark.circle.fill" : method.icon)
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
            goal.completedToday ? L("Limit reached", "Limite atingido") : L("Today", "Hoje"),
            value: goal.progress
          ).font(.caption).monospacedDigit().foregroundStyle(.secondary)
          if let pending = goal.pending { ChangeTimer(change: pending, unit: goal.unitSeconds) }
          if goal.hasHistory == true {
            HabitDots(goal: goal)
              #if os(macOS)
                .frame(maxHeight: .infinity, alignment: .bottomLeading)
              #endif
          }
        }
        #if os(macOS)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #else
          .frame(maxWidth: .infinity, alignment: .leading)
        #endif
        .panel()
        .modifier(RowHighlight(radius: 22))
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
