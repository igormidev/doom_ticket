import SwiftUI

struct HabitSchedule: Equatable {
  var weekdays: Set<Int>
  var period: String
  var quota: Int

  init(_ goal: Goal? = nil) {
    let selected = Set(goal?.weekdays ?? []).intersection(1...7)
    weekdays = selected.isEmpty ? Set(1...7) : selected
    period = goal?.period ?? "week"
    quota = goal?.quota ?? 0
  }

  var fields: [String: Any] {
    ["weekdays": weekdays.sorted(), "period": period, "quota": quota]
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

  var perPeriod: String {
    period == "month" ? L("per month", "por mês") : L("per week", "por semana")
  }

  var summary: String {
    quota > 0 ? "\(days) · \(quota)× \(perPeriod)" : days
  }
}

extension Goal {
  var quotaReached: Bool { (quota ?? 0) > 0 && (periodDone ?? 0) >= (quota ?? 0) }

  var habitStatus: String {
    let schedule = HabitSchedule(self)
    var parts = [schedule.days]
    if carried == true { parts.append(L("Carried over", "Pendente de outro dia")) }
    if schedule.quota > 0 {
      let when = schedule.period == "month" ? L("this month", "neste mês") : L("this week", "nesta semana")
      parts.append("\(periodDone ?? 0)/\(schedule.quota) \(when)")
    }
    if availableToday == false && !quotaReached && !complete {
      parts.append(L("Not due today", "Fora da agenda de hoje"))
    }
    return parts.joined(separator: " · ")
  }
}

struct HabitScheduleEditor: View {
  @Binding var value: HabitSchedule
  let timed: Bool
  @State private var expanded = false

  private var maximum: Int { (value.period == "month" ? 31 : 7) * (timed ? 1 : 100) }

  var body: some View {
    Section {
      DisclosureGroup(isExpanded: $expanded) {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 3) {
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
                  .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.75)
                  .frame(maxWidth: .infinity, minHeight: 38)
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
          if value.weekdays.count != 7 {
            Text(L("Missed days carry over until the next scheduled day.",
                   "Se perder um dia, o hábito fica pendente até o próximo dia marcado."))
              .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button(L("Select every day", "Marcar todos os dias")) {
              value.weekdays = Set(1...7)
            }.buttonStyle(.borderless)
          }
          Toggle(L("Limit by period", "Limitar por período"), isOn: Binding(
            get: { value.quota > 0 },
            set: { value.quota = $0 ? 1 : 0 }
          )).toggleStyle(.switch).accessibilityIdentifier("habit.quota.toggle")
          if value.quota > 0 {
            Picker(L("Period", "Período"), selection: $value.period) {
              Text(L("Weekly", "Semanal")).tag("week")
              Text(L("Monthly", "Mensal")).tag("month")
            }
            .pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("habit.period")
            .onChange(of: value.period) { value.quota = min(maximum, value.quota) }
            Stepper(value: $value.quota, in: 1...maximum) {
              Text("\(value.quota)× \(value.perPeriod)").monospacedDigit()
            }.accessibilityIdentifier("habit.quota")
            Text(timed
                 ? L("Each day you earn time counts once. At the limit, the habit moves to Other habits.",
                     "Cada dia em que você ganha tempo conta uma vez. Ao atingir o limite, o hábito vai para Outros hábitos.")
                 : L("After this many completions, the habit moves to Other habits until the next period.",
                     "Após esse número de conclusões, o hábito fica em Outros hábitos até o próximo período."))
              .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
        }.padding(.vertical, 6)
      } label: {
        VStack(alignment: .leading, spacing: 4) {
          Text(L("Schedule and limits", "Frequência e limites")).fontWeight(.medium)
            .accessibilityIdentifier("habit.schedule")
          Text(value.summary).font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }
}
