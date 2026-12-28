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
    case .api: L("API integration", "Integração com API")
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
      L("Let an automation report your progress.", "Deixe uma automação registrar seu progresso.")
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
struct RewardInput: View {
  @Binding var reward: Int
  @ScaledMetric(relativeTo: .body) private var presetWidth: CGFloat = 56

  private func preset(_ minutes: Int) -> some View {
    let selected = reward == minutes * 60
    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    return Button {
      reward = minutes * 60
    } label: {
      Text(verbatim: "\(minutes)m")
        .font(.system(.body, design: .rounded, weight: .bold)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.85)
        .foregroundStyle(selected ? Color.ink : .white)
        .padding(.horizontal, 6).padding(.vertical, 10)
        .frame(minWidth: presetWidth, maxWidth: .infinity, minHeight: 44)
        .background(selected ? Color.gold : Color.ink, in: shape)
        .overlay { shape.strokeBorder(.white.opacity(selected ? 0 : 0.2)) }
        .contentShape(shape)
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("\(minutes)m")
    .accessibilityLabel(L("\(minutes) minutes", "\(minutes) minutos"))
    .accessibilityAddTraits(selected ? .isSelected : [])
  }

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) {
        ForEach([5, 10, 15, 30], id: \.self) { preset($0) }
      }
      VStack(spacing: 8) {
        HStack(spacing: 8) {
          preset(5)
          preset(10)
        }
        HStack(spacing: 8) {
          preset(15)
          preset(30)
        }
      }
      VStack(spacing: 8) {
        ForEach([5, 10, 15, 30], id: \.self) { preset($0) }
      }
    }.padding(.vertical, 4)
    Stepper(
      "\(reward/60) min",
      value: Binding(
        get: { reward / 60 }, set: { reward = min(1800, max(1, $0 * 60 + (reward % 60))) }),
      in: 0...30)
      .monospacedDigit()
    Stepper(
      "\(reward%60) s",
      value: Binding(get: { reward % 60 }, set: { reward = max(1, reward / 60 * 60 + $0) }),
      in: (reward < 60 ? 1 : 0)...(reward >= 1800 ? 0 : 59)
    )
    .monospacedDigit().disabled(reward >= 1800)
  }
}

struct NewGoal: View {
  @EnvironmentObject var account: Account
  @Environment(\.dismiss) var dismiss
  @State private var method: Method = .photo
  @State private var step = 0
  @State private var title = ""
  @State private var details = ""
  @State private var question = ""
  @State private var reward = 300
  @State private var timed = false
  @State private var limit = 1
  @State private var minutes = 30
  @State private var unit = 1
  @State private var minimum = 10
  @State private var lat = 0.0
  @State private var lon = 0.0
  @State private var radius = 150.0
  @State private var apps: [String] = []
  @State private var saving = false
  @State private var failure: String?
  @State private var requestID = UUID().uuidString
  var ready: Bool {
    guard !saving, (1...1800).contains(reward),
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      title.utf16.count <= 120, details.utf16.count <= 2048, question.utf16.count <= 2048
    else { return false }
    if method.needsAI && question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return false
    }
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
                  method = item
                  timed = false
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
                    "Open Doom Ticket on your Mac to enable AI tasks.",
                    "Abra o Doom Ticket no Mac para ativar tarefas de IA.")
                ).foregroundStyle(Color.gold)
              }
            }.padding(.horizontal, 20)
          }
        } else {
          Form {
            if step == 1 { criteria } else { rewards }
            if let failure { Text(failure).foregroundStyle(Color.berry) }
          }.formStyle(.grouped)
          HStack {
            Button(L("Back", "Voltar")) {
              failure = nil
              withAnimation { step -= 1 }
            }.disabled(saving)
            Spacer()
            Button {
              if step == 1 { step = 2 } else { save() }
            } label: {
              if saving {
                ProgressView()
              } else {
                Text(step == 1 ? L("Continue", "Continuar") : L("Create task", "Criar tarefa"))
              }
            }.buttonStyle(Primary()).frame(maxWidth: 200).disabled(!ready)
              .accessibilityIdentifier("task.next")
          }.padding(20)
        }
      }
      .navigationTitle(
        step == 0
          ? L("New task", "Nova tarefa") : step == 1 ? method.name : L("Reward", "Recompensa")
      )
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Cancel", "Cancelar")) { dismiss() }.disabled(saving)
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
    Section(L("Task", "Tarefa")) {
      TextField(L("Title", "Título"), text: $title)
      TextField(
        L("Description (optional)", "Descrição (opcional)"), text: $details, axis: .vertical
      ).lineLimit(2...6)
      if title.utf16.count > 120 || details.utf16.count > 2048 {
        Text(
          L(
            "Up to 120 characters for the title and 2048 for the description.",
            "Até 120 caracteres no título e 2048 na descrição.")
        ).foregroundStyle(Color.berry)
      }
    }
    if method.needsAI {
      Section(L("What should AI verify?", "O que a IA precisa conferir?")) {
        TextField(
          L(
            "Is the desk tidy, with no tangled cables?",
            "A mesa está arrumada e sem cabos embolados?"), text: $question, axis: .vertical
        )
        .lineLimit(3...7)
        Text(
          L(
            "Describe visible details. Only AI can approve this task.",
            "Descreva detalhes visíveis. Só a IA pode aprovar esta tarefa.")
        ).font(.footnote)
      }
    }
    if method == .usage {
      Section(L("Tracked apps", "Apps monitorados")) {
        #if os(macOS)
          MacAppPicker(selection: $apps)
        #else
          PhoneUsagePicker(taskID: nil) { apps = $0 }
        #endif
        Text(
          L(
            "Add apps from your other device after creating the task.",
            "Depois de criar a tarefa, inclua apps do outro dispositivo por lá.")
        ).font(.caption)
      }
    }
    #if os(iOS)
      if method == .place {
        Section(L("Location", "Local")) {
          PlacePicker(latitude: $lat, longitude: $lon, radius: $radius)
        }
      }
    #endif
    if method == .api {
      Text(
        L(
          "Describe what your agent should check. After creation, copy the private task ID from its details.",
          "Explique o que o agente deve conferir. Depois de criar, copie o ID privado nos detalhes da tarefa."
        ))
    }
  }
  @ViewBuilder var rewards: some View {
    if method != .photo {
      Section(L("How to earn", "Como ganhar")) {
        Picker(L("Mode", "Modo"), selection: $timed) {
          Text(method == .place ? L("Check in", "Chegada") : L("Fixed", "Fixa")).tag(false)
          Text(L("By time", "Por tempo")).tag(true)
        }.pickerStyle(.segmented)
        if timed {
          Stepper(
            L("Every \(unit) min of work", "A cada \(unit) min de atividade"), value: $unit,
            in: 1...1440)
        } else if method == .usage {
          Stepper(
            L("Goal · \(minimum) min", "Meta · \(minimum) min"), value: $minimum, in: 1...1440)
        }
      }
    }
    Section(
      timed ? L("Earn per interval", "Ganhe por intervalo") : L("Per completion", "Por conclusão")
    ) {
      RewardInput(reward: $reward)
    }
    Section(L("Daily limit", "Limite diário")) {
      if timed {
        Stepper("\(minutes) min", value: $minutes, in: 1...1440)
      } else {
        Stepper(
          limit == 1 ? L("1 ticket", "1 bilhete") : L("\(limit) tickets", "\(limit) bilhetes"),
          value: $limit, in: 1...100)
      }
      Text(
        L(
          "Reward changes take 24 hours to take effect.",
          "Alterações na recompensa demoram 24 horas para valer.")
      ).font(.caption)
    }
  }
  func save() {
    saving = true
    var fields: [String: Any] = [
      "requestId": requestID, "kind": method.rawValue, "title": title, "description": details,
      "rewardSeconds": reward, "unitSeconds": timed ? unit * 60 : 0,
      "dailyLimit": timed ? minutes * 60 : limit,
    ]
    if method == .place {
      fields["latitude"] = lat
      fields["longitude"] = lon
      fields["radius"] = radius
    }
    if method.needsAI { fields["question"] = question }
    if method == .usage {
      fields["goalSeconds"] = timed ? 0 : minimum * 60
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
                && $0.title == title.trimmingCharacters(in: .whitespacesAndNewlines)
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
  @State private var chosen: String?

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
    if state.tasks.isEmpty {
      Text(L("What do you want to make time for?", "Para que você quer reservar tempo?")).font(
        .title2.bold())
      Button(L("Create a task", "Criar tarefa")) { adding = true }.buttonStyle(Primary())
    } else {
      ForEach(Array(state.tasks.enumerated()), id: \.element.id) { idx, goal in
        let method = Method(rawValue: goal.kind) ?? .api
        let color = [Color.gold, .sea, .berry, .iris, .orange, .cyan][idx % 6]
        Button {
          chosen = goal.id
        } label: {
          VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
              Image(systemName: goal.complete ? "checkmark.circle.fill" : method.icon)
                .font(.title2).foregroundStyle(color).frame(width: 44, height: 44)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
              headline(goal, method: method, color: color)
            }
            ProgressView(value: Double(goal.done), total: Double(goal.dailyLimit)).tint(color)
            LabeledContent(
              goal.complete ? L("Limit reached", "Limite atingido") : L("Today", "Hoje"),
              value: goal.progress
            ).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            if let pending = goal.pending { ChangeTimer(change: pending) }
          }.panel()
        }.buttonStyle(.plain)
      }
      .sheet(isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } })) {
        if let chosen, let goal = state.goal(chosen) { GoalDetail(goal: goal) }
      }
    }
  }
}
struct ChangeTimer: View {
  let change: Goal.Change
  @EnvironmentObject var account: Account
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      Label(
        duration(change.rewardSeconds) + " · "
          + clockText(change.at.timeIntervalSince(account.now)),
        systemImage: "clock.arrow.circlepath"
      )
      .font(.subheadline.bold()).monospacedDigit().foregroundStyle(Color.gold)
    }
  }
}
