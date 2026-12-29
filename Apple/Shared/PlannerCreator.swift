import SwiftUI

private struct PlannerDraft: Equatable {
  var title = ""
  var description = ""
  var question = ""
  var modeOfEarning = EarningMode.fixed
  var fixedReward = 300
  var custom = false
  var minuteReward = 20
  var timed: Bool { modeOfEarning == .timed }
  var reward: Int { timed ? minuteReward : fixedReward }
  var mode = "today"
  var weekdays = Set<Int>()
  var monthDays = Set<Int>()
  var dates = Set<String>()
  var carry = "stack"
  var deadline = false
  var includeTime = false
  var due: Date
  var dueDays = 0
  var time: Date

  var oneOff: Bool { mode == "today" || (mode == "dates" && dates.count == 1) }

  func fields(_ cal: PlannerCalendar, today: Date) -> [String: Any] {
    var schedule: [String: Any] = ["mode": mode]
    switch mode {
    case "today": schedule = ["mode": "dates", "dates": [cal.day(today)]]
    case "weekly": schedule["weekdays"] = weekdays.sorted()
    case "monthly": schedule["monthDays"] = monthDays.sorted()
    case "dates": schedule["dates"] = dates.sorted()
    default: break
    }
    var fields: [String: Any] = [
      "title": title.trimmingCharacters(in: .whitespacesAndNewlines),
      "description": description.trimmingCharacters(in: .whitespacesAndNewlines),
      "question": question.trimmingCharacters(in: .whitespacesAndNewlines),
      "rewardSeconds": reward, "unitSeconds": timed ? 60 : 0,
      "schedule": schedule, "carry": oneOff && carry == "replace" ? "stack" : carry,
    ]
    if deadline {
      if oneOff, let day = mode == "today" ? today : dates.first.flatMap(cal.date) {
        fields["dueDays"] = cal.distance(from: day, to: due)
      } else {
        fields["dueDays"] = dueDays
      }
      if includeTime {
        fields["dueTime"] = String(
          format: "%02d:%02d",
          cal.calendar.component(.hour, from: time), cal.calendar.component(.minute, from: time))
      }
    }
    return fields
  }
}

struct PlannerCreator: View {
  private enum Step: Int, CaseIterable {
    case details, reward, schedule
    var title: String {
      switch self {
      case .details: L("New task", "Nova tarefa")
      case .reward: L("Reward", "Recompensa")
      case .schedule: L("Schedule", "Agenda")
      }
    }
  }
  @State private var step = Step.details
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let calendar: PlannerCalendar
  let today: Date
  let created: (PlannerItem) -> Void
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @State private var draft: PlannerDraft
  @State private var saving = false
  @State private var failure: String?
  @State private var requestID = UUID().uuidString

  init(calendar: PlannerCalendar, today: Date, created: @escaping (PlannerItem) -> Void) {
    self.calendar = calendar
    self.today = calendar.calendar.startOfDay(for: today)
    self.created = created
    _draft = State(initialValue: PlannerDraft(due: today, time: today.addingTimeInterval(3600)))
  }

  private var first: Date {
    draft.mode == "dates" ? draft.dates.min().flatMap(calendar.date) ?? today : today
  }

  private var selectionValid: Bool {
    switch draft.mode {
    case "dates": return (1...366).contains(draft.dates.count)
    case "weekly": return !draft.weekdays.isEmpty
    case "monthly": return !draft.monthDays.isEmpty
    default: return true
    }
  }

  private var detailsValid: Bool {
    [draft.title, draft.description, draft.question].allSatisfy {
      !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    } && draft.title.utf16.count <= 120 && draft.description.utf16.count <= 2048
      && draft.question.utf16.count <= 2048
  }

  private var valid: Bool {
    detailsValid && (1...1800).contains(draft.reward)
      && selectionValid && (!draft.deadline || draft.oneOff || (0...3650).contains(draft.dueDays))
      && !saving
  }

  private var primaryTitle: String {
    step == .schedule ? L("Create task", "Criar tarefa") : L("Continue", "Continuar")
  }

  private var primaryID: String { step == .schedule ? "planner.save" : "planner.next" }

  private var enabled: Bool {
    switch step {
    case .details: detailsValid
    case .reward: (1...1800).contains(draft.reward)
    case .schedule: valid
    }
  }

  private func advance() {
    guard enabled && !saving else { return }
    if step == .schedule { save() } else { step = step == .details ? .reward : .schedule }
  }

  private func back() {
    if step == .details { dismiss() } else { step = step == .reward ? .details : .reward }
  }

  private var content: some View {
    VStack(spacing: 0) {
      #if os(macOS)
        MacCreationHeader(title: step.title, index: step.rawValue, count: Step.allCases.count)
      #else
        CreationProgress(index: step.rawValue, count: Step.allCases.count)
      #endif
      RewardForm(custom: step == .reward && !draft.timed && draft.custom) {
        switch step {
        case .details: details
        case .reward: rewards
        case .schedule:
          schedule
          if selectionValid { carry }
          deadline
        }
        #if os(iOS)
          Section {
            RewardButton(title: primaryTitle, saving: saving, action: advance)
              .disabled(!enabled).accessibilityIdentifier(primaryID)
          }
        #endif
      }
      .scrollDismissesKeyboard(.interactively)
      .id(step)
      .transition(.opacity)
      #if os(macOS)
        MacCreationFooter(
          first: step == .details, title: primaryTitle, enabled: enabled, saving: saving,
          id: primaryID, back: back, action: advance)
      #endif
    }
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: step)
    .disabled(saving)
  }

  var body: some View {
    Group {
      #if os(macOS)
        content
      #else
        NavigationStack {
          content
            .navigationTitle(step.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                if step == .details {
                  Button(L("Close", "Fechar"), action: back)
                } else {
                  Button(action: back) {
                    Image(systemName: "chevron.backward").fontWeight(.semibold)
                  }
                  .accessibilityLabel(L("Back", "Voltar"))
                  .accessibilityIdentifier("planner.back")
                  .disabled(saving)
                }
              }
            }
        }
      #endif
    }
    .alert(
      L("Couldn't create task", "Não foi possível criar a tarefa"),
      isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
    ) {
      Button("OK") { failure = nil }
    } message: {
      Text(failure ?? "")
    }
    .interactiveDismissDisabled(saving)
    .onChange(of: draft) { _, _ in requestID = UUID().uuidString }
    .onChange(of: draft.oneOff) { _, oneOff in
      if oneOff && draft.carry == "replace" { draft.carry = "stack" }
    }
    .onChange(of: first) { _, newDate in
      if draft.due < newDate || calendar.distance(from: newDate, to: draft.due) > 3650 {
        draft.due = newDate
      }
    }
    #if os(macOS)
      .frame(width: 530, height: 620)
    #endif
  }

  @ViewBuilder private var details: some View {
    Section {
      TextField(L("Title", "Título"), text: $draft.title).accessibilityIdentifier("planner.title")
      TextField(L("Description", "Descrição"), text: $draft.description, axis: .vertical)
        .lineLimit(2...6).accessibilityIdentifier("planner.description")
      if draft.title.utf16.count > 120 || draft.description.utf16.count > 2048 {
        Text(
          L(
            "Use up to 120 characters for the title and 2048 for the description.",
            "Use até 120 caracteres no título e 2048 na descrição.")
        ).foregroundStyle(Color.berry)
      }
    }
    Section {
      TextField(
        L("Review criteria (required)", "Critério de validação (obrigatório)"),
        text: $draft.question,
        prompt: Text(
          L(
            "For example, does the receipt show the payment date and amount?",
            "O comprovante mostra a data e o valor do pagamento?")), axis: .vertical
      )
      .labelsHidden().lineLimit(3...7).accessibilityIdentifier("planner.question")
      if draft.question.utf16.count > 2048 {
        Text(L("Up to 2048 characters.", "Use até 2048 caracteres.")).foregroundStyle(Color.berry)
      }
    } header: {
      Question(L("What should AI verify? (required)", "O que a IA precisa conferir? (obrigatório)"))
    } footer: {
      Text(
        L(
          "When you finish, submit text, an image or both for review.",
          "Ao concluir, envie um texto, uma imagem ou os dois para análise."))
    }
  }

  @ViewBuilder private var rewards: some View {
    EarningChoice(method: .api, selection: draft.modeOfEarning, perMinute: true) { mode in
      withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { draft.modeOfEarning = mode }
    }
    if !draft.timed {
      TicketChoices(reward: $draft.fixedReward, custom: $draft.custom)
    }
    if draft.timed || draft.custom {
      Section {
        RewardInput(reward: draft.timed ? $draft.minuteReward : $draft.fixedReward)
          .id("reward.duration")
      } header: {
        Question(
          draft.timed
            ? L("How much do you earn per minute?", "Quanto você ganha por minuto?")
            : rewardQuestion(timed: false))
      }
    }
  }

  @ViewBuilder private var schedule: some View {
    Section(L("When", "Quando")) {
      radio("today", L("Today", "Hoje"), selection: $draft.mode)
      radio("daily", L("Every day", "Todos os dias"), selection: $draft.mode)
      radio("weekly", L("Days of the week", "Dias da semana"), selection: $draft.mode)
      radio("monthly", L("Days of the month", "Dias do mês"), selection: $draft.mode)
      radio("dates", L("Specific dates", "Datas específicas"), selection: $draft.mode)
    }
    if draft.mode == "dates" {
      Section {
        PlannerDateGrid(calendar: calendar, today: today, dates: $draft.dates)
          .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
      } footer: {
        Text(
          L(
            "Select one or more dates, including dates in other months.",
            "Marque uma ou mais datas, inclusive de outros meses."))
      }
    } else if draft.mode == "weekly" || draft.mode == "monthly" {
      let weekly = draft.mode == "weekly"
      Section {
        LazyVGrid(columns: PlannerDateGrid.columns, spacing: 2) {
          ForEach(1..<(weekly ? 8 : 32), id: \.self) { day in
            let index = day % 7
            let label = weekly ? Self.weekday(calendar.calendar, index) : String(day)
            let name = weekly ? calendar.calendar.weekdaySymbols[index] : String(day)
            let binding = weekly ? $draft.weekdays : $draft.monthDays
            PlannerCircle(label: label, selected: binding.wrappedValue.contains(day)) {
              if binding.wrappedValue.contains(day) {
                binding.wrappedValue.remove(day)
              } else {
                binding.wrappedValue.insert(day)
              }
            }
            .accessibilityLabel(name).accessibilityIdentifier("planner.day.\(day)")
          }
        }.listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
      } footer: {
        Text(
          weekly
            ? L("Select at least one weekday.", "Marque pelo menos um dia da semana.")
            : L(
              "Months without a selected day skip that occurrence.",
              "Se o dia não existir em um mês, a ocorrência será pulada."))
      }
    }
  }

  fileprivate static func weekday(_ calendar: Calendar, _ index: Int) -> String {
    calendar.shortStandaloneWeekdaySymbols[index].replacingOccurrences(of: ".", with: "")
      .capitalized
  }

  private var carry: some View {
    Section(L("If a task is left open", "Se uma tarefa ficar em aberto")) {
      radio(
        "stack",
        draft.oneOff
          ? L("Carry forward", "Manter pendente")
          : L("Keep each occurrence", "Acumular ocorrências"),
        draft.oneOff
          ? L(
            "Keep the task open across days unless a deadline is set.",
            "A tarefa continua em aberto nos próximos dias, a menos que tenha um prazo.")
          : L(
            "A new one starts even if the previous one is unfinished.",
            "Cada nova ocorrência começa mesmo que a anterior esteja pendente."),
        selection: $draft.carry)
      radio(
        "day", L("Until the end of the day", "Até o fim do dia"),
        L("Unfinished tasks fail at midnight.", "Se não concluir, a tarefa vence à meia-noite."),
        selection: $draft.carry)
      if !draft.oneOff {
        radio(
          "replace", L("Until the next occurrence", "Até a próxima ocorrência"),
          L(
            "The previous one expires when the next one starts.",
            "A anterior vence quando a próxima começa."), selection: $draft.carry)
      }
    }
  }

  private func radio(
    _ value: String, _ title: String, _ detail: String? = nil,
    selection: Binding<String>
  ) -> some View {
    let selected = selection.wrappedValue == value
    return Button {
      withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { selection.wrappedValue = value }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: selected ? "circle.inset.filled" : "circle")
          .foregroundStyle(selected ? Color.gold : .secondary).font(.title3).accessibilityHidden(
            true)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).fontWeight(.medium)
          if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }.fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
      }
      #if os(macOS)
        .padding(.horizontal, 10).padding(.vertical, 6)
      #endif
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
      .accessibilityIdentifier((detail == nil ? "planner.mode." : "planner.carry.") + value)
  }

  private var deadline: some View {
    Section {
      Toggle(L("Deadline", "Prazo"), isOn: $draft.deadline)
        .accessibilityIdentifier("planner.deadline")
      if draft.deadline {
        if draft.oneOff {
          DatePicker(
            L("Due date", "Data limite"), selection: $draft.due,
            in: first...calendar.adding(3650, to: first), displayedComponents: .date
          )
          .accessibilityIdentifier("planner.dueDate")
        } else {
          HStack {
            Text(L("Days after each start", "Dias após cada início"))
            Spacer()
            TextField("0", value: $draft.dueDays, format: .number.grouping(.never))
              .multilineTextAlignment(.trailing).frame(width: 52)
              #if os(iOS)
                .keyboardType(.numberPad)
              #endif
              .accessibilityIdentifier("planner.dueDays")
            Stepper(L("Days", "Dias"), value: $draft.dueDays, in: 0...3650).labelsHidden()
          }
          if !(0...3650).contains(draft.dueDays) {
            Text(L("Enter 0 to 3650 days.", "Informe de 0 a 3650 dias.")).foregroundStyle(
              Color.berry)
          }
        }
        Toggle(L("Set a time", "Definir horário"), isOn: $draft.includeTime)
          .accessibilityIdentifier("planner.time")
        if draft.includeTime {
          DatePicker(
            L("Time", "Horário"), selection: $draft.time, displayedComponents: .hourAndMinute
          )
          .accessibilityIdentifier("planner.dueTime")
        }
      }
    } footer: {
      Text(
        L("Dates use ", "Datas no fuso de ")
          + calendar.calendar.timeZone.identifier
          .replacingOccurrences(of: "_", with: " ")
          + (draft.deadline && !draft.includeTime
            ? L(
              ". Without a time, the deadline is the end of the day.",
              ". Sem horário, o prazo termina no fim do dia.") : ""))
    }
  }

  private func save() {
    guard valid else { return }
    saving = true
    Task {
      defer { saving = false }
      do {
        let response: PlannerResult = try await account.plannerMutation(
          "plannerCreate", draft.fields(calendar, today: account.now), requestID: requestID)
        created(response.item)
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

private struct PlannerCircle: View {
  let label: String
  let selected: Bool
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(label).font(.system(.body, design: .rounded, weight: .semibold))
        .lineLimit(1).minimumScaleFactor(0.6)
        .foregroundStyle(selected ? Color.ink : .primary)
        .frame(maxWidth: .infinity, minHeight: 40)
        .background {
          Circle().fill(selected ? Color.gold : .white.opacity(0.075)).frame(maxWidth: 40)
        }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }
}

private struct PlannerDateGrid: View {
  static let columns = Array(repeating: GridItem(.flexible(minimum: 20), spacing: 3), count: 7)
  let calendar: PlannerCalendar
  let today: Date
  @Binding var dates: Set<String>
  @State private var month: Int
  @State private var year: Int
  @State private var yearText: String
  @FocusState private var enteringYear: Bool

  init(calendar: PlannerCalendar, today: Date, dates: Binding<Set<String>>) {
    self.calendar = calendar
    self.today = today
    _dates = dates
    _month = State(initialValue: calendar.calendar.component(.month, from: today))
    _year = State(initialValue: calendar.calendar.component(.year, from: today))
    _yearText = State(initialValue: String(calendar.calendar.component(.year, from: today)))
  }

  private var first: Date {
    calendar.calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? today
  }

  var body: some View {
    let cal = calendar.calendar
    let start = first
    let minYear = cal.component(.year, from: today)
    let minMonth = cal.component(.month, from: today)
    let leading = (cal.component(.weekday, from: start) + 5) % 7
    let count = cal.range(of: .day, in: .month, for: start)?.count ?? 0
    VStack(spacing: 8) {
      HStack(spacing: 4) {
        Button {
          move(-1)
        } label: {
          Image(systemName: "chevron.left").frame(width: 34, height: 40)
        }.disabled(cal.isDate(start, equalTo: today, toGranularity: .month))
          .accessibilityLabel(L("Previous month", "Mês anterior"))
        Spacer(minLength: 0)
        Menu {
          Picker(L("Month", "Mês"), selection: $month) {
            ForEach(1..<13, id: \.self) { index in
              Text(cal.standaloneMonthSymbols[index - 1].capitalized).tag(index)
                .disabled(year == minYear && index < minMonth)
            }
          }.pickerStyle(.inline)
        } label: {
          HStack(spacing: 5) {
            ViewThatFits(in: .horizontal) {
              Text(cal.standaloneMonthSymbols[month - 1].capitalized).fixedSize()
              Text(cal.shortStandaloneMonthSymbols[month - 1].capitalized)
                .lineLimit(1).minimumScaleFactor(0.75)
            }
            Image(systemName: "chevron.down").font(.caption2.bold())
          }
          .font(.headline).padding(.horizontal, 10).frame(minHeight: 40)
          .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 12))
        }.menuStyle(.button).buttonStyle(.plain).layoutPriority(1)
          .accessibilityIdentifier("planner.month")
        TextField(L("Year", "Ano"), text: $yearText)
          .labelsHidden().font(.headline).monospacedDigit().multilineTextAlignment(.center)
          .textFieldStyle(.plain).frame(width: 66).frame(minHeight: 40)
          .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 12))
          .focused($enteringYear)
          #if os(iOS)
            .keyboardType(.numberPad)
          #endif
          .accessibilityIdentifier("planner.year")
          .onChange(of: yearText) { _, value in
            if let newYear = Int(value), (minYear...9999).contains(newYear) {
              year = newYear
              if newYear == minYear { month = max(month, minMonth) }
            }
          }
          .onChange(of: enteringYear) { _, focused in
            if !focused { yearText = String(year) }
          }
        Spacer(minLength: 0)
        Button {
          move(1)
        } label: {
          Image(systemName: "chevron.right").frame(width: 34, height: 40)
        }.disabled(month == 12 && year == 9999).accessibilityLabel(L("Next month", "Próximo mês"))
      }.buttonStyle(.plain).dynamicTypeSize(...DynamicTypeSize.xLarge)
      Grid(horizontalSpacing: 3, verticalSpacing: 3) {
        GridRow {
          ForEach(1..<8, id: \.self) { day in
            Text(PlannerCreator.weekday(cal, day % 7))
              .font(.caption.bold()).foregroundStyle(.secondary).lineLimit(1)
              .minimumScaleFactor(0.65)
          }
        }
        ForEach(0..<((leading + count + 6) / 7), id: \.self) { row in
          GridRow {
            ForEach(0..<7, id: \.self) { column in
              let offset = row * 7 + column - leading
              if (0..<count).contains(offset) {
                let date = calendar.adding(offset, to: start)
                let key = calendar.day(date)
                let chosen = dates.contains(key)
                PlannerCircle(label: String(offset + 1), selected: chosen) {
                  if chosen { dates.remove(key) } else { dates.insert(key) }
                }
                .disabled(date < today || (!chosen && dates.count >= 366))
                .opacity(date < today ? 0.5 : 1)
                .accessibilityLabel(calendar.label(date))
                .accessibilityIdentifier("planner.date." + key)
              } else {
                Color.clear.frame(height: 1)
              }
            }
          }
        }
      }
      HStack {
        Text(
          dates.count == 1
            ? L("1 date selected", "1 data selecionada")
            : L("\(dates.count) dates selected", "\(dates.count) datas selecionadas")
        )
        .font(.subheadline).foregroundStyle(.secondary)
        Spacer()
        Button(L("Clear", "Limpar")) { dates.removeAll() }.disabled(dates.isEmpty)
          .buttonStyle(.borderless)
      }.padding(.horizontal, 4)
      if !dates.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          LazyHStack(spacing: 6) {
            ForEach(dates.sorted(), id: \.self) { key in
              if let selected = calendar.date(key) {
                Button {
                  dates.remove(key)
                } label: {
                  HStack(spacing: 5) {
                    Text(calendar.label(selected)).lineLimit(1)
                    Image(systemName: "xmark.circle.fill")
                  }.font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 8)
                    .background(Color.gold.opacity(0.12), in: Capsule())
                    .fixedSize().frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(Color.gold)
                .accessibilityLabel(L("Remove ", "Remover ") + calendar.label(selected))
              }
            }
          }.frame(minHeight: 44)
        }.frame(height: 48).dynamicTypeSize(...DynamicTypeSize.xxLarge)
      }
    }
  }

  private func move(_ offset: Int) {
    if let next = calendar.calendar.date(byAdding: .month, value: offset, to: first) { jump(next) }
  }
  private func jump(_ date: Date) {
    month = calendar.calendar.component(.month, from: date)
    year = calendar.calendar.component(.year, from: date)
    yearText = String(year)
  }
}
