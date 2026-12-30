import SwiftUI

private struct HabitDot: View {
  let level: Double
  let color: Color

  var body: some View {
    Circle()
      .fill(color.opacity(level))
      .overlay {
        if level == 0 {
          Circle().strokeBorder(color.opacity(0.45), lineWidth: 1.25)
        }
      }
  }
}

struct HabitHistoryCard: View {
  let goal: Goal
  @State private var selected: String?

  var body: some View {
    let days = goal.recentDays(30)
    if let today = days.last {
      let choice = days.first { $0.day == selected } ?? today
      let color = TicketMetal.nearest(goal.rewardSeconds).color
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .firstTextBaseline) {
          Text(L("History", "Histórico")).font(.headline)
          Spacer()
          if days.count > 1 {
            Text(L("Last \(days.count) days", "Últimos \(days.count) dias"))
              .font(.subheadline).foregroundStyle(.secondary)
          }
        }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
          ForEach(days) { day in
            let level = goal.intensity(on: day)
            Button {
              selected = day.id
            } label: {
              HabitDot(level: level, color: color)
                .frame(width: 22, height: 22)
                .padding(4)
                .overlay {
                  if choice.id == day.id { Circle().strokeBorder(color, lineWidth: 1.5) }
                }
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label(day))
            .accessibilityValue(value(day))
            .accessibilityAddTraits(choice.id == day.id ? .isSelected : [])
            .accessibilityIdentifier("habit.day.\(day.id)")
          }
        }
        HStack(alignment: .firstTextBaseline, spacing: 12) {
          Text(label(choice)).foregroundStyle(.secondary)
          Spacer(minLength: 0)
          Text(value(choice)).fontWeight(.semibold).monospacedDigit().multilineTextAlignment(.trailing)
        }.font(.subheadline).fixedSize(horizontal: false, vertical: true)
      }.panel()
    }
  }

  private func label(_ day: HabitDay) -> String {
    if day.day == goal.historyDay { return L("Today", "Hoje") }
    let calendar = PlannerCalendar("UTC")
    guard let date = calendar.date(day.day) else { return day.day }
    return date.formatted(
      Date.FormatStyle(locale: calendar.calendar.locale ?? .current, timeZone: .gmt)
        .weekday(.abbreviated).day().month(.abbreviated))
  }

  private func value(_ day: HabitDay) -> String {
    if goal.timed || goal.kind == "usage" {
      if day.progressSeconds > 0 { return duration(day.progressSeconds) }
      if goal.timed && day.done > 0 {
        return L("\(duration(day.done)) earned", "\(duration(day.done)) de recompensa")
      }
      if day.started { return L("Started", "Iniciado") }
    }
    if day.completions == 0 { return L("No activity", "Sem registro") }
    if day.completions == 1 { return L("1 completion", "1 conclusão") }
    return L("\(day.completions) completions", "\(day.completions) conclusões")
  }
}
