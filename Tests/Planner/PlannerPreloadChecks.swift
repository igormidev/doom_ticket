import Foundation

/// A deterministic transport for the same store used by Account, without
/// touching the user's app, Keychain, device settings, or the network.
@MainActor final class Account {
  struct Owner { let userId: String }
  var state: Owner? = Owner(userId: "first")
  var requests = 0
  var fail = false
  var repeatCursor = false
  var pause = false
  var paused: CheckedContinuation<Void, Never>?

  func request<T: Decodable>(_ action: String, _ fields: [String: Any]) async throws -> T {
    precondition(action == "plannerWindow")
    requests += 1
    let second = fields["cursor"] as? String == "next"
    if second { precondition(fields["day"] as? String == "2026-12-30") }
    if pause { await withCheckedContinuation { paused = $0 } }
    if fail { throw URLError(.timedOut) }
    let item = PlannerItem(
      id: second ? "second" : "first", seriesId: "test", title: "Plan", description: "",
      createdAt: .distantPast, start: .distantPast, deadline: nil, expiresAt: nil, end: nil,
      status: "open", schedule: .init(mode: "daily", weekdays: nil, monthDays: nil, dates: nil),
      carry: "keep", dueDays: nil, dueTime: nil, stopped: false, question: "",
      rewardSeconds: 180, unitSeconds: 0, minutes: nil, awardedSeconds: 0,
      reviewStatus: nil, reviewMessage: nil, reviewId: nil)
    return PlannerWindow(timezone: "UTC", today: "2026-12-30", now: Date(), items: [item],
                         nextCursor: second && !repeatCursor ? nil : "next") as! T
  }
}

@main struct PlannerPreloadChecks {
  @MainActor static func main() async {
    let account = Account()
    let planner = PlannerStore()
    account.pause = true
    let first = Task { await planner.preload(account) }
    while account.paused == nil { await Task.yield() }
    let shared = Task { await planner.preload(account) }
    await Task.yield()
    precondition(planner.today == nil)
    account.pause = false
    account.paused?.resume()
    account.paused = nil
    await first.value
    await shared.value
    precondition(account.requests == 2 && planner.today?.items.map(\.id) == ["first", "second"])
    let original = planner.today?.now
    account.fail = true
    await planner.preload(account)
    precondition(planner.today?.now == original && planner.failure != nil)
    account.fail = false
    account.repeatCursor = true
    await planner.preload(account)
    precondition(planner.today?.now == original && planner.failure != nil)
    account.repeatCursor = false
    account.pause = true
    let late = Task { await planner.preload(account) }
    while account.paused == nil { await Task.yield() }
    planner.reset()
    account.state = .init(userId: "second")
    account.paused?.resume()
    await late.value
    precondition(planner.today == nil && planner.failure == nil)
    account.pause = false
    await planner.preload(account)
    precondition(planner.today != nil && planner.failure == nil)
    print("PASS planner preload, shared requests, cursor loops, transient failures and logout")

    var movement = WorkspaceMotion()
    precondition(!movement.headerHidden(from: 0, to: 24, hidden: false))
    precondition(movement.headerHidden(from: 24, to: 38, hidden: false))
    precondition(movement.headerHidden(from: 38, to: 32, hidden: true))
    precondition(!movement.headerHidden(from: 32, to: 22, hidden: true))
    precondition(!movement.headerHidden(from: 38, to: 0, hidden: true))
    precondition(WorkspaceMotion.offset(-84, content: 1000, viewport: 700) == 0)
    precondition(WorkspaceMotion.offset(399, content: 1000, viewport: 700) == 300)
    precondition(WorkspaceMotion.offset(45, content: 250, viewport: 700) == 0)
    print("PASS header hysteresis, reverse scroll and overscroll")
  }
}
