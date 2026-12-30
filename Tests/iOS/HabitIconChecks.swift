import Foundation

@main
struct HabitIconChecks {
  static func main() {
    precondition(Set(habitIconIndex.map(\.id)).count == habitIconIndex.count)
    precondition(HabitIcon.search(" ").count >= 80)
    for (query, symbol) in [
      ("Ir na academia", "dumbbell.fill"),
      ("weight lifting", "dumbbell.fill"),
      ("Escovar os dentes", "mouth.fill"),
      ("brush my teeth", "mouth.fill"),
      ("trocar o lixo", "trash.fill"),
      ("take out the trash", "trash.fill"),
      ("  MUSCULACAO  ", "dumbbell.fill"),
      ("ÁGUA", "drop.fill"),
      ("hydr", "drop.fill"),
      ("violao", "guitars.fill")
    ] {
      precondition(HabitIcon.search(query).contains { $0.id == symbol }, query)
    }
    precondition(HabitIcon.search("abracadabra").isEmpty)
    precondition(HabitIcon.selected("made.up.symbol") == nil && HabitIcon.selected(nil) == nil)
    print("PASS habit icon availability, bilingual search, accents and unknown symbol fallback")

    let today = "2028-03-02"
    func fixture(_ completions: Int, earned: Int, seconds: Int = 0, timed: Bool = false) -> Goal {
      let day = HabitDay(day: today, completions: completions, done: earned, progressSeconds: seconds, started: false)
      return Goal(id: "example", title: "Read", description: "", kind: timed ? "video" : "photo",
                  question: "", rewardSeconds: 20, unitSeconds: timed ? 60 : 0,
                  dailyLimit: timed ? 40 : 2, goalSeconds: 0, done: timed ? 40 : 2,
                  progressSeconds: nil, historyDay: today, history: [day],
                  latitude: nil, longitude: nil, radius: nil, apps: [:], pending: nil,
                  startedAt: nil, streakPercent: 7)
    }

    // done includes pending reviews. Only approved work affects the flame.
    precondition(HabitStreak(fixture(0, earned: 0)).state == .idle)
    var habit = fixture(1, earned: 1)
    precondition(HabitStreak(habit).state == .retained)
    habit.dailyTarget = 1
    habit.dailyTargetProgress = 1
    let full = HabitStreak(habit)
    precondition(full.state == .increased && full.percent == 7 && full.summary.contains("8%"))
    habit.streakPercent = 21
    precondition(HabitStreak(habit).state == .maximum)
    habit.streakPercent = 26
    let boosted = HabitStreak(habit)
    precondition(boosted.state == .maximum && boosted.percent == 26 && boosted.summary.contains("26%"))
    precondition(boosted.days == 21)
    habit.streakDays = 39
    let extended = HabitStreak(habit)
    precondition(extended.days == 39 && extended.detail.contains("39") && extended.detail.contains("26%"))
    precondition(HabitStreak(fixture(2, earned: 2)).state == .increased)
    var timed = fixture(0, earned: 0, seconds: 30, timed: true)
    precondition(HabitStreak(timed).state == .retained)
    timed.availableToday = false
    precondition(HabitStreak(timed).state == .idle)
    timed.quotaRest = true
    timed.streakDays = 12
    let rest = HabitStreak(timed)
    precondition(rest.state == .rest && rest.percent == 7 && rest.days == 12)
    precondition(rest.detail.contains(rest.summary))
    timed = fixture(1, earned: 20, seconds: 60, timed: true)
    precondition(HabitStreak(timed).state == .retained)
    timed.dailyTarget = 60
    timed.dailyTargetProgress = 60
    timed.availableToday = false // Today's work filled the last slot.
    timed.quotaRest = false
    precondition(HabitStreak(timed).state == .increased)
    timed = fixture(2, earned: 40, seconds: 120, timed: true)
    precondition(HabitStreak(timed).state == .increased)
    timed.historyDay = "2028-03-03"
    precondition(HabitStreak(timed).state == .idle)
    print("PASS habit streak preview, pending work, target vs budget, rollover and 21% cap")
  }
}
