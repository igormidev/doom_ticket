import Foundation

struct Chest: Decodable, Identifiable, Equatable {
  let id, source: String
  let target: Int
  let habitId, day: String?
}

struct Milestone: Decodable, Equatable {
  let target, count, claimed: Int
}

struct Objective: Decodable, Equatable, Identifiable {
  let id: String
  let value: Int
  let stages: [Milestone]
  let daily: Bool
}

struct GameState: Decodable, Equatable {
  let now: Date
  let day: String
  let objectives: [Objective]
  let chests: [Chest]
  var inventory: [String: Int]
  var unseen: [String: Int]
  var nextBonus: Int?
  var forge: String?
  var forgeUntil: Date?
  var unseenVersion: Int?
  var item: String?
  var claimedHabits: [String: [String]]?

  var notificationCount: Int { chests.count + unseen.values.reduce(0, +) }

  // Daily goals reset at midnight. Older grants stay in Pending rewards.
  // A streak milestone, unlike a daily goal, belongs to the full trail.
  func habitChests(on today: String) -> [Chest] {
    chests.filter { $0.habitId != nil && ($0.source == "streak" || $0.day == today) }
  }

  func collected(_ source: String, for id: String, on today: String?) -> Bool {
    day == today && claimedHabits?[id]?.contains(source) == true
  }

  func activeForge(at date: Date) -> String? {
    (forgeUntil ?? .distantPast) > date ? forge : nil
  }
}
