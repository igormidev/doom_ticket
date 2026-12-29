import Foundation

@main
struct HabitHistoryChecks {
  static func main() {
    let now = "2028-03-02"
    func record(_ n: Int, day: String = now, seconds: Int = 0, started: Bool = false) -> HabitDay {
      HabitDay(day: day, completions: n, done: n, progressSeconds: seconds, started: started)
    }

    func make(_ limit: Int, timed: Bool = false) -> Goal {
      Goal(id: "example", title: "Read", description: "", kind: "api", question: "",
           rewardSeconds: 20, unitSeconds: timed ? 60 : 0, dailyLimit: limit, goalSeconds: 0,
           done: 0, progressSeconds: nil, createdDay: now, historyDay: now,
           hasHistory: false, history: [], latitude: nil, longitude: nil, radius: nil,
           apps: [:], pending: nil, startedAt: nil)
    }

    var habit = make(8)
    precondition(habit.recentDays(30).map(\.day) == [now])
    precondition(habit.intensity(on: habit.recentDays(7)[0]) == 0)
    habit.createdDay = "2028-02-28"
    habit.history = [record(2, day: "2028-02-29")]
    habit.hasHistory = true
    precondition(habit.recentDays(7).map(\.completions) == [0, 2, 0, 0])
    habit.createdDay = "2027-12-31"
    precondition(habit.recentDays(7).count == 7)
    precondition(habit.recentDays(30).count == 30)
    precondition(habit.recentDays(30).first?.day == "2028-02-02")
    habit.weeklyQuota = 5
    habit.monthlyQuota = 10
    for (n, expected) in [0, 0.40, 0.55, 0.70, 0.85, 1.0, 1.0].enumerated() {
      precondition(abs(habit.intensity(on: record(n)) - expected) < 0.0001)
    }
    habit.history = [record(1)]
    habit.weeklyDone = 4
    habit.canRecord = true
    precondition(!habit.completedToday)
    habit.weeklyDone = 5
    habit.canRecord = false
    precondition(habit.completedToday)
    habit.dailyTarget = 2
    habit.dailyTargetProgress = 1
    precondition(habit.reachedLimitToday && !habit.completedToday)
    habit.dailyTarget = nil
    habit.historyDay = "2028-03-03"
    precondition(!habit.completedToday)

    var manual = make(1)
    manual.history = [record(1)]
    manual.canRecord = false
    precondition(manual.completedToday)
    manual.dailyQuota = 3  // Still allows two more unpaid records.
    manual.canRecord = true
    precondition(!manual.completedToday)
    manual.history = [record(3)]
    manual.canRecord = false
    precondition(manual.completedToday)

    var clock = make(100, timed: true)
    precondition(clock.intensity(on: record(0, started: true)) == 0.4)
    precondition(clock.intensity(on: record(0, seconds: 150)) == 0.7)
    precondition(clock.intensity(on: record(0, seconds: 400)) == 1)
    clock.history = [HabitDay(day: now, completions: 1, done: 100, progressSeconds: 300, started: true)]
    precondition(clock.completedToday)
    clock.canRecord = true
    precondition(!clock.completedToday)

    // A second submission is pending. Only one of the two rewards is final.
    let review = try! JSONDecoder().decode(Goal.self, from: Data(#"""
      {"id":"1","title":"Brush","description":"","question":"","kind":"photo","apps":{},
       "rewardSeconds":180,"unitSeconds":0,"dailyLimit":2,"goalSeconds":0,"done":2,"canRecord":false,
       "createdDay":"2028-03-02","historyDay":"2028-03-02","hasHistory":true,
       "history":[{"day":"2028-03-02","completions":1,"done":1,"progressSeconds":0,"started":false}]}
      """#.utf8))
    precondition(!review.completedToday)
    precondition(review.recentDays(30).count == 1)
    var fixed = make(3)
    fixed.canRecord = true
    fixed.dailyTarget = 2
    fixed.dailyTargetProgress = 1
    precondition(!fixed.completedToday)
    fixed.dailyTargetProgress = 2
    precondition(fixed.completedToday && fixed.canRecord == true)
    fixed.dailyTargetProgress = 3
    precondition(fixed.completedToday && fixed.targetLabel == "3 / 2")
    fixed.dailyTarget = nil
    precondition(!fixed.completedToday && fixed.targetLabel == nil)

    clock.dailyTarget = 45 * 60
    clock.dailyTargetProgress = 2699
    clock.canRecord = false
    precondition(clock.reachedLimitToday && !clock.completedToday)
    clock.canRecord = true
    precondition(!clock.completedToday)
    clock.dailyTargetProgress = 2700
    precondition(clock.completedToday && clock.canRecord == true)
    clock.dailyTargetProgress = 0
    precondition(!clock.completedToday)
    print("PASS editable count and activity targets independent of recording limits")
    print("PASS habit history, intensity, pending reviews, quotas and day rollover")
  }
}
