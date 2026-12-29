import Foundation

extension Goal {
  // This is a display goal. The server separately decides whether another
  // registration is permitted, including when the target has been met.
  var targetReached: Bool {
    guard let target = dailyTarget, target > 0 else { return false }
    return (dailyTargetProgress ?? 0) >= target
  }

  var targetLabel: String? {
    guard let target = dailyTarget, target > 0 else { return nil }
    let value = dailyTargetProgress ?? 0
    if timed { return "\(duration(value)) / \(duration(target))" }
    return "\(value) / \(target)"
  }

  var completedToday: Bool {
    // A weekly cap can stop registrations before today's personal target.
    (dailyTarget ?? 0) > 0 ? targetReached : reachedLimitToday
  }

  /// Ignore reservations for pending reviews and caps reached yesterday.
  var reachedLimitToday: Bool {
    guard startedAt == nil, canRecord != true else { return false }
    let today = history?.last.flatMap { $0.day == historyDay ? $0 : nil }
    let count = today?.completions ?? dailyDone ?? (timed ? 0 : done)
    let earned = today?.done ?? (history == nil ? done : 0)
    guard count > 0 || (timed && earned > 0) else { return false }
    if dailyLimit > 0 && earned >= dailyLimit && (timed || (dailyQuota ?? 0) == 0) { return true }
    if let cap = dailyQuota, cap > 0, count >= cap { return true }
    if let cap = weeklyQuota, cap > 0, (weeklyDone ?? 0) >= cap { return true }
    if let cap = monthlyQuota, cap > 0, (monthlyDone ?? 0) >= cap { return true }
    if let cap = quota, cap > 0, (periodDone ?? 0) >= cap { return true }
    return !timed && dailyLimit == 0 && (dailyQuota ?? 0) == 0 && count >= 100
  }

  // The server supplies civil dates in the account's zone. UTC here only
  // indexes day labels, so travel or DST can't shift a dot into another day.
  func recentDays(_ limit: Int) -> [HabitDay] {
    let calendar = PlannerCalendar(zone: "UTC")
    guard let end = historyDay, let date = calendar.date(end), let start = createdDay,
      start <= end, limit > 0
    else { return [] }
    var days: [HabitDay] = []
    var records = (history ?? [])[...]
    for offset in 0..<min(30, limit) {
      let key = calendar.day(calendar.adding(-offset, to: date))
      if key < start { break }
      while let record = records.last, record.day > key { records.removeLast() }
      if let record = records.last, record.day == key {
        days.append(record)
        records.removeLast()
      } else {
        days.append(HabitDay(day: key, completions: 0, done: 0, progressSeconds: 0, started: false))
      }
    }
    return days.reversed()
  }

  /// Scale each day independently, so days with more activity are darker
  /// regardless of their position within the week.
  func intensity(on day: HabitDay) -> Double {
    let count = day.completions
    guard day.started || count > 0 || day.done > 0 || day.progressSeconds > 0 else { return 0 }
    if timed {
      // dailyLimit is earned time. Convert even a partial interval of work
      // into the same unit, without awarding or rounding a ticket.
      let earned = Double(day.progressSeconds) * Double(rewardSeconds) / Double(unitSeconds)
      let fraction = max(earned, Double(day.done)) / Double(max(1, dailyLimit))
      return 0.4 + 0.6 * min(1, fraction)
    }

    let daily = (dailyQuota ?? 0) > 0 ? dailyQuota : dailyLimit
    let maximum = [daily, weeklyQuota, monthlyQuota, quota].compactMap { $0 }
      .filter { $0 > 0 }.min()
    if kind == "usage", goalSeconds > 0 {
      let target = Double(goalSeconds) * Double(maximum ?? 1)
      return 0.4 + 0.6 * min(1, Double(day.progressSeconds) / target)
    }
    guard count > 1 else { return 0.4 }
    let steps = max(1, (maximum ?? 2) - 1)
    return 0.4 + 0.6 * min(1, Double(count - 1) / Double(steps))
  }
}
