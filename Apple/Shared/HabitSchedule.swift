import SwiftUI

struct HabitSchedule: Equatable {
  var weekdays: Set<Int>
  var daily, weekly, monthly: Int

  init(_ goal: Goal? = nil) {
    let selected = Set(goal?.weekdays ?? []).intersection(1...7)
    weekdays = selected.isEmpty ? Set(1...7) : selected
    // Older servers return one quota and its period.
    let legacy = goal?.quota ?? 0
    daily = goal?.dailyQuota ?? 0
    weekly = goal?.weeklyQuota ?? (goal?.period == "month" ? 0 : legacy)
    monthly = goal?.monthlyQuota ?? (goal?.period == "month" ? legacy : 0)
  }

  var hasLimits: Bool { daily > 0 || weekly > 0 || monthly > 0 }

  // A paid fixed habit already stops at the ticket budget. A timed session
  // can earn several tickets, while continuous app usage is counted by day.
  // Always keep an explicit cap editable, including those set via the API.
  static func needsDailyQuota(timed: Bool, usage: Bool, limit: Int, existing: Int = 0) -> Bool {
    existing > 0 || (timed ? !usage : limit == 0)
  }

  // Keep the draft when the slider crosses zero, but never submit a hidden cap.
  func forSubmission(includeDaily: Bool) -> HabitSchedule {
    var result = self
    if !includeDaily { result.daily = 0 }
    return result
  }

  // Only patch fields changed by this editor. Editing the weekdays alone must
  // preserve old timed habits that count credited days instead of sessions.
  func fields(changedFrom old: HabitSchedule? = nil) -> [String: Any] {
    var result: [String: Any] = [:]
    if weekdays != old?.weekdays { result["weekdays"] = weekdays.sorted() }
    if daily != old?.daily { result["dailyQuota"] = daily }
    if weekly != old?.weekly { result["weeklyQuota"] = weekly }
    if monthly != old?.monthly { result["monthlyQuota"] = monthly }
    return result
  }

  var days: String {
    weekdays.count == 7
      ? L("Every day", "Todos os dias")
      : weekdays.sorted().map(Self.shortDay).joined(separator: " · ")
  }

  static func shortDay(_ day: Int) -> String {
    L(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day - 1],
      ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"][day - 1])
  }

  static func fullDay(_ day: Int) -> String {
    L(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][day - 1],
      ["Segunda-feira", "Terça-feira", "Quarta-feira", "Quinta-feira", "Sexta-feira", "Sábado", "Domingo"][day - 1])
  }
}

extension Goal {
  private var habitCounts: [(Int, Int, String)] {
    let schedule = HabitSchedule(self)
    let legacy = periodDone ?? 0
    return [
      (dailyDone ?? 0, schedule.daily, L("today", "hoje")),
      (weeklyDone ?? (period == "month" ? 0 : legacy), schedule.weekly, L("this week", "na semana")),
      (monthlyDone ?? (period == "month" ? legacy : 0), schedule.monthly, L("this month", "no mês"))
    ].filter { $0.1 > 0 }
  }

  var quotaReached: Bool { habitCounts.contains { $0.0 >= $0.1 } }

  var habitStatus: String { scheduleSummary(includeDaily: true) }

  func scheduleSummary(includeDaily: Bool) -> String {
    var parts = [HabitSchedule(self).days]
    if carried == true { parts.append(L("Carried over", "Pendente de outro dia")) }
    let periods = habitCounts.dropFirst(!includeDaily && HabitSchedule(self).daily > 0 ? 1 : 0)
    for (count, limit, when) in periods {
      parts.append("\(count)/\(limit) \(when)")
    }
    if availableToday == false && !quotaReached && !complete {
      parts.append(L("Not due today", "Fora da agenda de hoje"))
    }
    return parts.joined(separator: " · ")
  }
}

struct HabitScheduleEditor: View {
  @Binding var value: HabitSchedule
  let countsDays: Bool
  let showDailyQuota: Bool
  var legacyDays = false

  var body: some View {
    Section {
      HStack(spacing: 4) {
        ForEach(1...7, id: \.self) { day in
          let selected = value.weekdays.contains(day)
          Button {
            if selected {
              if value.weekdays.count > 1 { value.weekdays.remove(day) }
            } else {
              value.weekdays.insert(day)
            }
          } label: {
            Text(HabitSchedule.shortDay(day))
              .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.65)
              .frame(maxWidth: .infinity, minHeight: 40)
              .foregroundStyle(selected ? Color.ink : Color.primary)
              .background(selected ? Color.gold : Color.secondary.opacity(0.15),
                          in: RoundedRectangle(cornerRadius: 10))
          }
          .buttonStyle(.plain)
          .accessibilityLabel(HabitSchedule.fullDay(day))
          .accessibilityAddTraits(selected ? .isSelected : [])
          .accessibilityIdentifier("habit.weekday.\(day)")
        }
      }
      .listRowBackground(Color.clear.ticketSurface(radius: 14))
      if value.weekdays.count != 7 {
        Button(L("Select every day", "Marcar todos os dias")) {
          value.weekdays = Set(1...7)
        }.buttonStyle(.borderless)
      }
    } header: {
      Question(L("Which days?", "Em quais dias?"))
    } footer: {
      if value.weekdays.count != 7 {
        Text(L("Missed habits carry over until the next scheduled day.",
               "Fica pendente até o próximo dia marcado."))
      }
      if legacyDays {
        Text(L("Editing these limits switches the count from days to sessions.",
               "Ao editar os limites, a contagem muda de dias para sessões."))
      } else if countsDays {
        Text(L("All usage on one day counts once.", "Todo o uso do dia conta uma vez."))
      }
    }
    Section {
      VStack(spacing: 4) {
        if showDailyQuota {
          QuotaRow(title: L("Daily check-in limit", "Limite diário de registros"),
                   id: "daily", count: $value.daily,
                   maximum: countsDays ? 1 : 100, countsDays: countsDays)
          Divider()
        }
        QuotaRow(title: L("Weekly limit", "Limite por semana"), id: "weekly", count: $value.weekly,
                 maximum: countsDays ? 7 : 700, countsDays: countsDays)
        Divider()
        QuotaRow(title: L("Monthly limit", "Limite por mês"), id: "monthly", count: $value.monthly,
                 maximum: countsDays ? 31 : 3100, countsDays: countsDays)
      }
      .listRowBackground(Color.clear.ticketSurface(radius: 14))
    }
  }
}

private struct HabitOption: View {
  let title: String
  let enabled: Bool
  let action: () -> Void

  var body: some View {
    Button {
      withAnimation(.easeInOut(duration: 0.18)) { action() }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: enabled ? "checkmark.square.fill" : "square")
          .font(.title3).foregroundStyle(enabled ? Color.gold : Color.secondary)
          .accessibilityHidden(true)
        Text(title).fontWeight(.medium)
      }
      #if os(macOS)
        .padding(.horizontal, 10)
      #endif
      .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(enabled ? .isSelected : [])
  }
}

private struct QuotaRow: View {
  let title, id: String
  @Binding var count: Int
  let maximum: Int
  let countsDays: Bool
  @State private var remembered = 1

  private var enabled: Bool { count > 0 }
  private var label: String {
    if countsDays { return count == 1 ? L("1 day", "1 dia") : L("\(count) days", "\(count) dias") }
    return count == 1 ? L("1 time", "1 vez") : L("\(count) times", "\(count) vezes")
  }

  var body: some View {
    VStack(spacing: 0) {
      HabitOption(title: title, enabled: enabled) {
        if enabled { remembered = count; count = 0 }
        else { count = min(maximum, remembered) }
      }
      .accessibilityValue(enabled ? label : L("Off", "Desativado"))
      .accessibilityIdentifier("habit.\(id).toggle")
      if enabled {
        HStack {
          CountEntry(title: title, label: label, count: $count, range: 1...maximum,
                     id: "habit.\(id).value")
          Spacer()
          if maximum > 1 {
            Stepper(title, value: $count, in: 1...maximum)
              .labelsHidden().fixedSize().accessibilityValue(label)
              .accessibilityIdentifier("habit.\(id).stepper")
          }
        }
      }
    }
  }
}

struct TargetDraft {
  var enabled: Bool
  var amount: Int
  var value: Int { enabled ? amount : 0 }

  init(_ goal: Goal? = nil) {
    let target = goal?.dailyTarget ?? 0
    enabled = target > 0
    amount = target
  }

  static func capacity(limit: Int, dailyQuota: Int) -> Int {
    dailyQuota > 0 ? dailyQuota : (limit > 0 ? limit : 100)
  }
}

/// The ticket budget and a separate recording quota may differ. Only the
/// latter sets the chest threshold when both exist on a fixed habit.
struct DailyMilestones {
  let limit, quota, target, unit, reward: Int
  var timed: Bool { unit > 0 }
  var capacity: Int { TargetDraft.capacity(limit: limit, dailyQuota: quota) }
  private var cap: Int {
    if timed { return DailyTrail.activityLimit(limit: limit, unit: unit, reward: reward) }
    return quota > 0 ? quota : limit
  }

  var issue: String? {
    if target == 0 && cap == 0 {
      return L("Set a daily target or a daily limit.", "Defina uma meta ou um limite diário.")
    }
    if !timed && target > capacity {
      return L("Your daily target cannot exceed \(capacity).", "A meta diária não pode passar de \(capacity).")
    }
    return nil
  }

  var chestHint: String {
    func amount(_ n: Int) -> String {
      if timed { return L("\(duration(n)) of activity", "\(duration(n)) de atividade") }
      return n == 1 ? L("1 check-in", "1 registro") : L("\(n) check-ins", "\(n) registros")
    }
    if target > 0 && cap > 0 && target != cap {
      return L("One chest for \(amount(target)) and another for \(amount(cap)).",
               "Um baú com \(amount(target)) e outro com \(amount(cap)).")
    }
    let threshold = amount(max(target, cap))
    return L("One chest for \(threshold).", "Um baú com \(threshold).")
  }
}

struct HabitTargetEditor: View {
  @Binding var draft: TargetDraft
  let milestones: DailyMilestones
  private var capacity: Int { milestones.capacity }
  private var title: String {
    milestones.timed ? L("Daily activity target", "Meta diária de atividade") : L("Daily target", "Meta diária")
  }

  var body: some View {
    Section {
      VStack(spacing: 0) {
        HabitOption(title: title, enabled: draft.enabled) {
          if draft.amount == 0 { draft.amount = milestones.timed ? 900 : 1 }
          draft.enabled.toggle()
        }
        .accessibilityIdentifier("habit.target.toggle")
        if draft.enabled {
          if milestones.timed {
            RewardInput(reward: $draft.amount, isInterval: true, isTarget: true)
          } else {
            HStack {
              let label = draft.amount == 1 ? L("1 time", "1 vez")
                : L("\(draft.amount) times", "\(draft.amount) vezes")
              CountEntry(title: title, label: label, count: $draft.amount, range: 1...capacity,
                         id: "habit.target.value")
              Spacer()
              Stepper(title, value: $draft.amount, in: 1...capacity)
                .labelsHidden().fixedSize().accessibilityValue(label)
                .accessibilityIdentifier("habit.target.stepper")
            }
          }
        }
      }
      .listRowBackground(Color.clear.ticketSurface(radius: 14))
    } footer: {
      if let issue = milestones.issue {
        Text(issue).foregroundStyle(Color.berry)
      } else {
        Text(milestones.chestHint)
      }
    }
  }
}
