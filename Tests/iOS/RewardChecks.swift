import AVFoundation
import Foundation

@main struct RewardChecks {
  @MainActor static func main() throws {
    try checkInventory()
    checkTrails()
    checkRouting()
    try checkCues()
    print("PASS reward routing, retroactive grants, daily thresholds, 26 item types and cue timing")
  }

  static func checkRouting() {
    let tab = PrizeTab.modifiers
    precondition(tab.readableVersion(2, onPage: true, active: false, visible: true, covered: false) == nil)
    precondition(tab.readableVersion(3, onPage: true, active: true, visible: false, covered: false) == nil)
    precondition(tab.readableVersion(3, onPage: false, active: true, visible: true, covered: false) == nil)
    precondition(tab.readableVersion(3, onPage: true, active: true, visible: true, covered: true) == nil)
    precondition(tab.readableVersion(3, onPage: true, active: true, visible: true, covered: false) == 3)
    precondition(PrizeTab.objectives.readableVersion(3, onPage: true, active: true, visible: true, covered: false) == nil)
    for last in PrizeTab.allCases {
      precondition(PrizeTab.preferred(chests: 0, unseen: 0, last: last) == last)
      precondition(PrizeTab.preferred(chests: 1, unseen: 4, last: last) == .objectives)
      precondition(PrizeTab.preferred(chests: 1, unseen: 0, last: last) == .objectives)
      precondition(PrizeTab.preferred(chests: 0, unseen: 2, last: last) == .modifiers)
    }
    let today = "2026-12-30"
    let one = Milestone(target: 1, count: 1, claimed: 0)
    let objectives = [
      Objective(id: "free", value: 1, stages: [one], daily: true),
      Objective(
        id: "login", value: 2, stages: [Milestone(target: 3, count: 1, claimed: 0)], daily: false),
      Objective(
        id: "opened", value: 1, stages: [Milestone(target: 1, count: 1, claimed: 1)], daily: false),
      Objective(
        id: "streak", value: 3, stages: [Milestone(target: 3, count: 2, claimed: 0)], daily: false),
    ]
    var chests = [
      Chest(id: "previous", source: "free", target: 1, habitId: nil, day: "2026-12-28"),
      Chest(id: "free", source: "free", target: 1, habitId: nil, day: today),
      Chest(id: "habit", source: "streak", target: 3, habitId: "habit1", day: today),
      Chest(id: "streak0", source: "streak", target: 3, habitId: nil, day: nil),
      Chest(id: "streak1", source: "streak", target: 3, habitId: nil, day: nil),
    ]
    func game() -> GameState {
      GameState(
        now: Date(), day: today, objectives: objectives, chests: chests,
        inventory: ["boost1": 5], unseen: ["boost1": 3], nextBonus: nil, forge: nil, forgeUntil: nil
      )
    }
    precondition(game().notificationCount == 8)
    let board = PrizeBoard(game())
    precondition(board.ready.map(\.id) == ["free", "streak"])
    precondition(board.ready.first?.pending.first?.id == "free")
    precondition(board.ready.last?.pending.count == 2)
    precondition(board.outstanding.map(\.first.id) == ["habit", "previous"])
    precondition(board.upcoming.map(\.id) == ["login"])
    precondition(board.badges.count == 4 && board.badges.first?.objective.id == "free")
    chests.append(Chest(id: "old", source: "goal", target: 1, habitId: "habit1", day: "2026-12-29"))
    chests.append(Chest(id: "new", source: "goal", target: 1, habitId: "habit1", day: today))
    precondition(game().habitChests(on: today).map(\.id) == ["habit", "new"])
    precondition(game().habitChests(on: "2026-12-31").map(\.id) == ["habit"])
    var paid = game()
    precondition(!paid.collected("goal", for: "habit1", on: today))
    paid.claimedHabits = ["habit1": ["goal"]]
    precondition(paid.collected("goal", for: "habit1", on: today))
    precondition(!paid.collected("limit", for: "habit1", on: today))
    precondition(!paid.collected("goal", for: "habit1", on: "2026-12-31"))
    chests = []
    let empty = PrizeBoard(game())
    precondition(empty.ready.isEmpty && empty.outstanding.isEmpty && empty.upcoming.count == 1)
  }

  static func checkInventory() throws {
    let names = Prize.allCases.map(\.rawValue)
    precondition(names.count == 26)
    precondition(Set(Prize.allCases.map(\.title)).count == 26)
    precondition(Prize.allCases.allSatisfy { !$0.detail.isEmpty })
    precondition(Prize.boost5.permits(streak: 25, lowest: 20))
    precondition(!Prize.boost1.permits(streak: 26, lowest: 20))
    precondition(Prize.shieldBronze.permits(streak: 27, lowest: 0))
    precondition(Prize.shieldSilver.targetLimit == 3 && Prize.shieldGold.targetLimit == 0)
    precondition(Prize.extend1x48.targetLimit == 1 && Prize.extend3x168.targetLimit == 3)
    precondition(Prize.current150.projectedBalance(1, seconds: 0) == 2)
    precondition(Prize.current150.projectedBalance(30000, seconds: 0) == 45000)
    precondition(Prize.current200.projectedBalance(30000, seconds: 0) == 60000)
    precondition(Prize.current300.projectedBalance(30000, seconds: 0) == 90000)
    precondition(Prize.convert.projectedBalance(2345, seconds: 180) == 20345)
  }

  static func checkTrails() {
    let uneven = RewardScale(stops: [5, 10, 20, 40, 75, 100, 150])
    precondition(uneven.progress(-1) == 0 && uneven.progress(999) == 1)
    precondition(uneven.positions.last == 1 && uneven.positions.first == 1.0 / 7.0)
    precondition(abs(uneven.progress(80) - 5.2 / 7) < 1e-8)
    precondition(
      uneven.progress(90) > uneven.progress(80) && uneven.progress(90) < uneven.progress(100))
    let scale = RewardScale(stops: [3, 6, 10, 15, 20, 21])
    for (index, milestone) in scale.stops.enumerated() {
      precondition(scale.progress(milestone) == scale.positions[index])
    }
    func goal(timed: Bool, limit: Int, target: Int?, progress: Int) -> Goal {
      Goal(
        id: "a", title: "", description: "", kind: "api", question: "", rewardSeconds: 20,
        unitSeconds: timed ? 60 : 0, dailyLimit: limit, goalSeconds: 0, done: 0,
        progressSeconds: 0, latitude: nil, longitude: nil, radius: nil, apps: [:], pending: nil,
        startedAt: nil, dailyTarget: target, dailyTargetProgress: progress)
    }
    let timed = DailyTrail(goal(timed: true, limit: 300, target: 600, progress: 450))
    precondition(timed.end == 900 && timed.stops.first?.amount == 600 && timed.progress == 0.5)
    let single = DailyTrail(goal(timed: true, limit: 300, target: 900, progress: 900))
    precondition(single.stops.count == 1 && single.stops.first?.kind == "goal")
    let fixed = DailyTrail(goal(timed: false, limit: 4, target: 1, progress: 3))
    precondition(fixed.stops.map(\.amount) == [1, 4] && fixed.progress == 0.75)
    precondition(
      DailyTrail(goal(timed: false, limit: 4, target: nil, progress: 0)).stops.count == 1)
    precondition(DailyTrail(goal(timed: false, limit: 0, target: 4, progress: 2)).stops.count == 1)
    let none = DailyTrail(goal(timed: false, limit: 0, target: nil, progress: 0))
    precondition(none.stops.isEmpty && none.progress == 0)
    precondition(DailyTrail.activityLimit(limit: 100, unit: 60, reward: 13) == 462)

    // A goal can be a stepping stone to the cap, or today's final milestone.
    precondition(timed.status == .started && single.status == .limit)
    precondition(fixed.status == .goal)
    precondition(DailyTrail(goal(timed: false, limit: 0, target: 4, progress: 4)).status == .complete)
    precondition(DailyTrail(goal(timed: false, limit: 2, target: nil, progress: 2)).status == .limit)
    var rest = goal(timed: false, limit: 2, target: 1, progress: 0)
    precondition(DailyTrail(rest).status == .empty)
    rest.quotaRest = true
    precondition(DailyTrail(rest).status == .rest)
    rest.quotaRest = false
    rest.availableToday = false
    precondition(DailyTrail(rest).status == .rest)

    for width: CGFloat in [248, 268, 321, 408] {
      let rail = HabitRailLayout(width: width, targets: scale.stops, streak: true)
      let radius = rail.chestSize / 2
      precondition(rail.position(0) == rail.start && rail.position(30) == rail.end)
      // Measure the exposed part of each interval, including the first one
      // between the flame and 3. No fraction should vanish beneath an icon.
      for (lower, upper) in zip([0] + scale.stops, scale.stops) {
        let left = rail.position(lower) + radius
        let right = rail.position(upper) - radius
        precondition(right > left)
        for value in (lower + 1)..<upper {
          let filled = (rail.position(value) - left) / (right - left)
          precondition(abs(filled - CGFloat(value - lower) / CGFloat(upper - lower)) < 1e-8)
        }
      }
      for limit in 1...8 {
        for target in 1...limit {
          let thresholds = target == limit ? [limit] : [target, limit]
          let daily = HabitRailLayout(width: width, targets: thresholds, streak: false)
          let marks = daily.intermediateValues(timed: false) + thresholds
          precondition(marks.sorted() == Array(1...limit))
          precondition(daily.position(limit) == rail.end)
        }
      }
      for (targets, timed) in [([99, 100], false), ([2700, 10800], true), ([60, 61], true)] {
        let layout = HabitRailLayout(width: width, targets: targets, streak: false)
        let marks = (layout.intermediateValues(timed: timed) + targets).sorted()
        precondition(marks.count <= 10)
        precondition(layout.centers[1] - layout.centers[0] >= layout.cell)
        for (first, second) in zip(marks, marks.dropFirst()) {
          precondition(layout.position(second) - layout.position(first) >= (timed ? 39 : 25))
        }
      }
    }
  }

  @MainActor static func checkCues() throws {
    var sounds = Set<Data>()
    for cue in RewardSound.Cue.allCases {
      let pcm = cue.wave()
      let player = try AVAudioPlayer(data: pcm)
      precondition(abs(player.duration - cue.length) < 0.001)
      precondition(pcm.suffix(2) == Data([0, 0]))
      precondition(sounds.insert(pcm).inserted)
    }
    precondition(RewardSound.Cue.tap3.length <= 0.17)
    precondition(0.17 + RewardSound.Cue.reveal.length <= 1)
    precondition(0.64 + RewardSound.Cue.forge.length <= 1.42)
    precondition(RewardSound.Cue.transfer.length <= 0.96)
  }
}
