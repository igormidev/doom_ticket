import AppKit
import Foundation

@main enum ReviewSmoke {
  static func main() async throws {
    let reviewer = Reviewer.current
    let goal = Goal(
      id: "test", title: "Tidy the desk", description: "No piles of clutter or loose wiring",
      kind: "photo", question: "Is the desk tidy, with no clutter or tangled cables?",
      rewardSeconds: 300, unitSeconds: 0, dailyLimit: 2, goalSeconds: 0, done: 0,
      progressSeconds: nil, latitude: nil, longitude: nil, radius: nil, apps: [:], pending: nil,
      startedAt: nil)
    guard await reviewer.status() == .ready else { throw Problem("Sign into Codex CLI first") }
    var success = true
    for (file, expected) in [("01", true), ("02", false)] {
      let bytes = try Data(contentsOf: URL(fileURLWithPath: "Tests/Fixtures/\(file).png"))
      guard
        let image = NSBitmapImageRep(data: bytes)?.representation(
          using: .jpeg, properties: [.compressionFactor: 0.7])
      else { throw Problem("Bad fixture") }
      do {
        let result = try await reviewer.judge(goal: goal, images: [image])
        print(file, result.approved, result.reason)
        success = success && result.approved == expected
      } catch {
        print(error.localizedDescription)
        success = false
      }
    }
    if !success { exit(1) }
  }
}
