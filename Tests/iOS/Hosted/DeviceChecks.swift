import DeviceActivity
import FamilyControls
import Foundation
import Security
import XCTest

@testable import PhoneIntegrationHost

// These checks run in a temporary, inert app host, never the user's normal app session.
final class DeviceChecks: XCTestCase {
  private struct Grant: Decodable { let done, remaining, awardedSeconds: Int }
  private struct Failure: LocalizedError {
    let note: String
    var errorDescription: String? { note }
  }

  private func ensure(_ ok: Bool, _ note: String) throws {
    guard ok else { throw Failure(note: note) }
  }

  func testHabitCounterRespectsAvailableSlotsWithoutMovingChestMilestones() {
    func habit(unit: Int = 0, limit: Int = 3) -> Goal {
      Goal(id: "reading", title: "", description: "", kind: "api", question: "",
           rewardSeconds: 20, unitSeconds: unit, dailyLimit: limit, goalSeconds: 0,
           done: 0, progressSeconds: nil, latitude: nil, longitude: nil, radius: nil,
           apps: [:], pending: nil, startedAt: nil)
    }
    var fixed = habit()
    fixed.dailyTarget = 2
    fixed.weeklyQuota = 5
    fixed.weeklyDone = 4
    XCTAssertEqual(fixed.todayRecordLimit, 1)
    XCTAssertEqual(DailyTrail(fixed).stops.map(\.amount), [2, 3])
    fixed.dailyDone = 1
    fixed.weeklyDone = 5
    fixed.remaining = 0
    XCTAssertEqual(fixed.todayRecordLimit, 1)
    fixed.dailyDone = 0
    fixed.quotaRest = true
    XCTAssertEqual(fixed.todayRecordLimit, 0)

    var monthly = habit()
    monthly.monthlyQuota = 20
    monthly.monthlyDone = 18
    XCTAssertEqual(monthly.todayRecordLimit, 2)
    monthly.remaining = 1 // One more slot is reserved for a pending review.
    XCTAssertEqual(monthly.todayRecordLimit, 1)
    XCTAssertEqual(habit(limit: 0).todayRecordLimit, 100)

    var timed = habit(unit: 60, limit: 300)
    timed.remaining = 280
    timed.weeklyQuota = 5
    timed.weeklyDone = 4
    XCTAssertEqual(timed.todayRecordLimit, 1)
    XCTAssertEqual(DailyTrail(timed).cap, 900)
    timed.quotaUnit = "day"
    XCTAssertNil(timed.todayRecordLimit)
  }

  @MainActor func testSignedGroupAndReadOnlyAuthorization() throws {
    let identifier = try XCTUnwrap(Bundle.main.bundleIdentifier)
    try ensure(TicketGroup.id == "group." + identifier, "Wrong signed host or App Group")
    let url = try XCTUnwrap(
      FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TicketGroup.id))
    var directory: ObjCBool = false
    try ensure(
      FileManager.default.fileExists(atPath: url.path, isDirectory: &directory)
        && directory.boolValue && FileManager.default.isReadableFile(atPath: url.path),
      "App Group inaccessible")
    // Read only. Do not start monitoring, read app choices, change shields or ask for permissions.
    let status = AuthorizationCenter.shared.authorizationStatus
    print(
      "Phone integration – signed app group accessible. Screen Time status (read only) \(status)")
  }

  func testClockAndDeviceActivityScheduleValues() throws {
    let utc = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
    let ny = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
    let iso = ISO8601DateFormatter()
    let spring = try XCTUnwrap(iso.date(from: "2026-03-09T04:10:00Z"))
    let autumn = try XCTUnwrap(iso.date(from: "2026-11-02T04:10:00Z"))
    XCTAssertEqual(TicketClock.recentDays(at: spring, in: ny), ["2026-03-08", "2026-03-09"])
    XCTAssertEqual(TicketClock.recentDays(at: autumn, in: ny), ["2026-10-31", "2026-11-01"])
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = utc
    let base = try XCTUnwrap(iso.date(from: "2026-09-15T23:54:59Z"))
    for seconds in [1, 60, 300, 900, 1800] {
      let expiry = base.addingTimeInterval(Double(seconds) + 0.12)
      let parts = TicketClock.deadlineComponents(expiry)
      let schedule = DeviceActivitySchedule(
        intervalStart: parts.start, intervalEnd: parts.end, repeats: true)
      XCTAssertTrue(schedule.repeats)
      XCTAssertEqual(schedule.intervalEnd.timeZone, utc)
      let end = try XCTUnwrap(
        calendar.nextDate(after: base, matching: schedule.intervalEnd, matchingPolicy: .strict))
      let start = try XCTUnwrap(
        calendar.nextDate(after: end, matching: schedule.intervalStart, matchingPolicy: .strict))
      XCTAssertEqual(end.timeIntervalSince(expiry), 0.88, accuracy: 0.001)
      XCTAssertEqual(start.timeIntervalSince(end), 1, accuracy: 0.001)
    }
    XCTAssertEqual(clockText(0.01), "00:01")
    XCTAssertEqual(clockText(1800), "30:00")
    XCTAssertEqual(clockText(-0.1), "00:00")
  }

  private func isolatedStore() throws {
    let service = Keychain.key[kSecAttrService as String] as? String
    try ensure(
      service == HostedKeychain.service,
      "No isolated Keychain service")
    try ensure(
      Keychain.key[kSecAttrAccount as String] as? String == HostedKeychain.account,
      "No isolated Keychain item")
    try ensure(Keychain.read() == nil, "Unexpected item in temporary Keychain service")
  }

  func testTemporaryKeychainAddUpdateDelete() throws {
    try isolatedStore()
    defer { try? Keychain.save(nil) }
    let one = UUID().uuidString
    let two = UUID().uuidString
    try Keychain.save(one)
    try ensure(Keychain.read() == one, "Temporary Keychain add")
    try Keychain.save(two)
    try ensure(Keychain.read() == two, "Temporary Keychain update")
    try Keychain.save(nil)
    try ensure(Keychain.read() == nil, "Temporary Keychain delete")
  }

  @MainActor private func rejects(_ code: String, _ operation: () async throws -> Void)
    async throws
  {
    do { try await operation() } catch let error as ServerError where error.error == code {
      return
    }
    throw Failure(note: "Expected server rejection " + code)
  }

  @MainActor private func checkRewards(_ client: Account, peer: String) async throws {
    let fields: [String: Any] = [
      "kind": "api", "title": "Temporary device integration", "rewardSeconds": 300,
      "dailyLimit": 2, "requestId": UUID().uuidString,
    ]
    let created = try await client.update("create", fields)
    let repeated = try await client.update("create", fields)
    guard let goal = created.tasks.first, repeated.tasks.count == 1,
      repeated.tasks.first?.id == goal.id
    else { throw Failure(note: "Idempotent task creation") }
    let changed = try await client.update("reward", ["taskId": goal.id, "rewardSeconds": 600])
    guard let original = changed.goal(goal.id), original.rewardSeconds == 300,
      let pending = original.pending, pending.rewardSeconds == 600,
      abs(pending.at.timeIntervalSince(changed.now) - 86400) < 0.01
    else { throw Failure(note: "24-hour reward change") }
    let canceled = try await client.update("cancel", ["taskId": goal.id])
    try ensure(canceled.goal(goal.id)?.pending == nil, "Cancel reward change")
    let earn = ["taskId": goal.id, "requestId": UUID().uuidString]
    let first: Grant = try await API.post("complete", earn)
    let retry: Grant = try await API.post("complete", earn)
    let second: Grant = try await API.post(
      "complete", ["taskId": goal.id, "requestId": UUID().uuidString])
    try ensure(
      first.done == 1 && first.awardedSeconds == 300 && retry.done == 1 && second.done == 2
        && second.remaining == 0, "Award and duplicate receipt")
    try await rejects("daily_limit") {
      let _: Grant = try await API.post(
        "complete", ["taskId": goal.id, "requestId": UUID().uuidString])
    }
    let wallet = try await client.update("state")
    guard wallet.available.count == 2, wallet.goal(goal.id)?.complete == true,
      let a = wallet.available.first, let b = wallet.available.last, a.id != b.id,
      wallet.available.allSatisfy({
        $0.platform == "api" && $0.seconds == 300 && $0.taskId == goal.id
      })
    else { throw Failure(note: "Wallet issuance") }
    // Only the test account's server ledger changes. Never call a Screen Time unlock API.
    let spend = ["ticketId": a.id, "requestId": UUID().uuidString]
    let used = try await client.update("use", spend)
    let replay = try await client.update("use", spend)
    guard let active = used.active(at: used.now), active.id == a.id, active.usedOn == "ios",
      let start = active.usedAt, let end = active.expiresAt,
      abs(end.timeIntervalSince(start) - 300) < 0.01, replay.active(at: replay.now)?.id == a.id,
      replay.available.count == 1, replay.active(at: end.addingTimeInterval(-0.01)) != nil,
      replay.active(at: end) == nil, replay.events.filter({ $0.kind == "used" }).count == 1
    else { throw Failure(note: "Redemption, expiration and replay") }
    try await rejects("already_used") {
      try await client.update("use", ["ticketId": a.id])
    }
    try await rejects("active_ticket") {
      try await client.update("use", ["ticketId": b.id])
    }
    let readback: Snapshot = try await API.post("state", token: peer)
    try ensure(
      readback.active(at: readback.now)?.id == a.id && readback.available.first?.id == b.id,
      "Second session reads the active ticket")
    print(
      "Phone integration – delayed reward, grant idempotency, daily limit, redemption and expiration passed"
    )
  }

  @MainActor private func checkRateEdits(_ client: Account, peer: String) async throws {
    let created = try await client.update(
      "create",
      [
        "kind": "api", "title": "Temporary interval", "rewardSeconds": 20,
        "unitSeconds": 60, "dailyLimit": 1800,
      ])
    guard let goal = created.tasks.first(where: { $0.timed }) else {
      throw Failure(note: "Expected timed task")
    }
    try ensure(!goal.increasesRate(reward: 40, unit: 120), "Equal rates")
    try ensure(!goal.increasesRate(reward: 30, unit: 120), "Lower rate with larger reward")
    try ensure(goal.increasesRate(reward: 15, unit: 30), "Higher rate with smaller reward")
    let equal = try await client.update(
      "reward",
      [
        "taskId": goal.id, "rewardSeconds": 40, "unitSeconds": 120,
      ])
    try ensure(
      equal.goal(goal.id)?.rewardSeconds == 40 && equal.goal(goal.id)?.pending == nil,
      "Equal rate applied now")
    let lower = try await client.update(
      "reward",
      [
        "taskId": goal.id, "rewardSeconds": 45, "unitSeconds": 180,
      ])
    try ensure(
      lower.goal(goal.id)?.unitSeconds == 180 && lower.goal(goal.id)?.pending == nil,
      "Lower rate applied now")
    let higher = try await client.update(
      "reward",
      [
        "taskId": goal.id, "rewardSeconds": 15, "unitSeconds": 30, "dailyLimit": 600,
      ])
    guard let saved = higher.goal(goal.id), let pending = saved.pending,
      saved.rewardSeconds == 45, saved.unitSeconds == 180, saved.dailyLimit == 600,
      pending.rewardSeconds == 15, pending.unitSeconds == 30,
      abs(pending.at.timeIntervalSince(higher.now) - 86400) < 0.01
    else { throw Failure(note: "Only the rate increase waits 24 hours") }
    let grant: Grant = try await API.post(
      "duration",
      [
        "taskId": goal.id, "seconds": 60, "requestId": UUID().uuidString,
      ])
    try ensure(grant.awardedSeconds == 15, "Old rate during waiting period")
    try await rejects("confirmation_required") {
      try await client.update("deleteTask", ["taskId": goal.id])
    }
    let remove: [String: Any] = [
      "taskId": goal.id, "confirm": true, "requestId": UUID().uuidString,
    ]
    let removed = try await client.update("deleteTask", remove)
    let replay = try await client.update("deleteTask", remove)
    let other: Snapshot = try await API.post("state", token: peer)
    for state in [removed, replay, other] {
      try ensure(
        state.goal(goal.id) == nil && state.tasks.count == 1
          && state.available.contains { $0.taskId == goal.id && $0.seconds == 15 },
        "Task removed on both sessions and ticket retained")
    }
    print("Phone integration – timed rates, limits, deletion and ticket retention passed")
  }

  @MainActor private func checkTaskEdits(_ client: Account, peer: String) async throws {
    // Synthetic check-ins exercise the Cloud ledger, never Core Location or a real visit.
    let created = try await client.update(
      "create",
      [
        "kind": "place", "title": "Temporary gym", "rewardSeconds": 20, "dailyLimit": 2,
        "latitude": 37, "longitude": -122, "radius": 150,
      ])
    guard let id = created.tasks.first(where: { $0.kind == "place" })?.id else {
      throw Failure(note: "Expected place task")
    }
    let old: [String: Any] = ["action": "check", "taskId": id, "latitude": 37, "longitude": -122]
    let first = try await client.update("place", old)
    guard let ticket = first.tickets.first(where: { $0.taskId == id }),
      let event = first.events.first(where: { $0.ticketId == ticket.id })
    else { throw Failure(note: "Original check-in") }
    let renamed = try await client.update(
      "editTask", ["taskId": id, "title": "Moved gym", "description": "South entrance"])
    guard let task = renamed.goal(id), task.pending == nil, task.done == 1,
      task.title == "Moved gym", task.description == "South entrance", task.latitude == 37
    else { throw Failure(note: "Immediate text edit") }
    let scheduled = try await client.update("reward", ["taskId": id, "rewardSeconds": 30])
    guard let deadline = scheduled.goal(id)?.pending?.at else {
      throw Failure(note: "Pending increase")
    }
    let move: [String: Any] = [
      "taskId": id, "description": "", "latitude": 38, "longitude": -121,
      "radius": 75, "requestId": UUID().uuidString,
    ]
    let updated = try await client.update("editTask", move)
    let replay = try await client.update("editTask", move)
    let remote: Snapshot = try await API.post("state", token: peer)
    for state in [updated, replay, remote] {
      guard let moved = state.goal(id), moved.title == task.title, moved.description.isEmpty,
        moved.latitude == 38, moved.longitude == -121, moved.radius == 75,
        moved.pending?.at == deadline, moved.pending?.rewardSeconds == 30, moved.rewardSeconds == 20,
        moved.done == 1, state.tasks.count == created.tasks.count,
        state.available.contains(where: { $0.id == ticket.id }),
        state.events.contains(where: { $0.id == event.id })
      else { throw Failure(note: "Location edit lost progress or changed the timer") }
      let stats = TicketInsights(state, device: "", period: 7)
      try ensure(stats.tasks[id] == 20 && stats.titles[id] == task.title, "Analytics after edit")
    }
    try await rejects("outside") { try await client.update("place", old) }
    let second = try await client.update(
      "place", ["action": "check", "taskId": id, "latitude": 38, "longitude": -121])
    let stats = TicketInsights(second, device: "", period: 7)
    try ensure(
      second.goal(id)?.done == 2 && stats.tasks[id] == 40 && stats.titles[id] == task.title,
      "Both visits count toward the same task")
    print("Phone integration – task edits, move, analytics, rewards and two sessions passed")
  }

  @MainActor private func checkPlanner(_ client: Account, peer: String) async throws {
    let tickets = client.state?.tickets.map(\.id)
    let createID = UUID().uuidString
    let fields: [String: Any] = [
      "title": "Temporary reading plan", "description": "Read two chapters",
      "question": "Is there a summary of both chapters?", "rewardSeconds": 300,
      "schedule": ["mode": "daily"], "carry": "stack", "dueDays": 10,
    ]
    let created: PlannerResult = try await client.plannerMutation(
      "plannerCreate", fields, requestID: createID)
    let repeated: PlannerResult = try await client.plannerMutation(
      "plannerCreate", fields, requestID: createID)
    let item = created.item
    try ensure(item.id == repeated.item.id && item.status == "open" && item.schedule.recurring,
      "Planner create retry")
    let window: PlannerWindow = try await API.post("plannerWindow", token: peer)
    let calendar = PlannerCalendar(zone: window.timezone)
    guard let today = calendar.date(window.today) else { throw Failure(note: "Planner day") }
    let axis = PlannerAxis(center: today, calendar: calendar)
    let layout = PlannerLayout(items: window.items, axis: axis, now: window.now, dayWidth: 220)
    let bars = layout.lanes.flatMap(\.bars)
    guard let first = bars.first(where: { $0.id == item.id }),
      let future = window.items.last(where: { $0.status == "scheduled" }),
      axis.days.count == 13, first.continues, first.tail == layout.width,
      bars.count == window.items.count, layout.now != nil
    else { throw Failure(note: "Planner window and deadline clipping") }
    let removed: PlannerResult = try await client.plannerMutation(
      "plannerSet", ["id": item.id, "status": "dismissed"], requestID: UUID().uuidString)
    let check: PlannerResult = try await API.post("plannerGet", ["id": item.id], token: peer)
    try ensure(removed.item.status == "dismissed" && check.item.end == removed.item.end
      && check.item.end != nil, "Planner removal in both sessions")
    let undone: PlannerResult = try await client.plannerMutation(
      "plannerSet", ["id": item.id, "status": "open"], requestID: UUID().uuidString)
    try ensure(undone.item.status == "open" && undone.item.end == nil, "Planner undo")
    let _: Empty = try await client.plannerMutation(
      "plannerStop", ["id": item.id], requestID: UUID().uuidString)
    let stopped: PlannerResult = try await API.post("plannerGet", ["id": item.id], token: peer)
    try ensure(stopped.item.stopped && stopped.item.status == "open", "Retained active task")
    try await rejects("unknown_item") {
      let _: PlannerResult = try await client.request("plannerGet", ["id": future.id])
    }
    let submissionID = UUID().uuidString
    let submission = ["id": item.id, "status": "completed",
                      "evidence": "Chapter one introduces a puzzle. Chapter two solves it."]
    let submitted: PlannerResult = try await client.plannerMutation(
      "plannerSet", submission, requestID: submissionID)
    let retried: PlannerResult = try await client.plannerMutation(
      "plannerSet", submission, requestID: submissionID)
    let latest: PlannerResult = try await API.post("plannerGet", ["id": item.id], token: peer)
    try ensure(submitted.item.reviewing && submitted.item.reviewId != nil
      && submitted.item.reviewId == retried.item.reviewId && latest.item.reviewing
      && latest.item.rewardSeconds == 300 && latest.item.awardedSeconds == 0,
      "Planner proof submitted once and pending in both sessions")
    let state = try await client.update("state")
    try ensure(state.tickets.map(\.id) == tickets, "Unapproved proof changed the ticket ledger")
    print("Phone integration – planner window, retry, dismissal, undo, stop and pending review passed")
  }

  @MainActor private func checkMonthlyHabit(_ client: Account, peer: String) async throws {
    let state = try await client.update("create", [
      "kind": "api", "title": "Temporary monthly habit", "rewardSeconds": 20,
      "dailyLimit": 2, "period": "month", "quota": 1, "weekdays": Array(1...7),
    ])
    guard let habit = state.tasks.first(where: { $0.period == "month" }),
      habit.quota == 1, habit.periodDone == 0, habit.availableToday == true
    else { throw Failure(note: "Monthly habit creation") }
    let check = ["taskId": habit.id, "requestId": UUID().uuidString]
    _ = try await client.update("habitCheck", check)
    let repeated = try await client.update("habitCheck", check)
    try await rejects("period_limit") {
      _ = try await client.update("habitCheck", ["taskId": habit.id])
    }
    let other: Snapshot = try await API.post("state", token: peer)
    for result in [repeated, other] {
      let issued = result.tickets.filter { $0.taskId == habit.id }
      guard let capped = result.goal(habit.id), capped.periodDone == 1,
        capped.done == 1, capped.done < capped.dailyLimit, capped.availableToday == false,
        issued.count == 1, issued.first?.seconds == 20
      else { throw Failure(note: "Monthly limit and single ticket on both sessions") }
    }
    print("Phone integration – monthly habit, retry and period limit passed")
  }

  @MainActor private func checkTicketLimits(_ client: Account, peer: String) async throws {
    let title = "Temporary simultaneous quotas"
    let created = try await client.update("create", [
      "kind": "api", "title": title, "rewardSeconds": 180, "dailyLimit": 1,
      "dailyQuota": 2, "weeklyQuota": 3, "monthlyQuota": 5, "requestId": UUID().uuidString,
    ])
    guard let habit = created.tasks.first(where: { $0.title == title }),
      habit.canRecord == true, habit.dailyQuota == 2, habit.weeklyQuota == 3, habit.monthlyQuota == 5
    else { throw Failure(note: "Three independent limits") }
    for n in 1...2 {
      let update = try await client.update("habitCheck", ["taskId": habit.id, "requestId": UUID().uuidString])
      guard let changed = update.goal(habit.id), changed.dailyDone == n,
        changed.weeklyDone == n, changed.monthlyDone == n, changed.done == 1,
        changed.canRecord == (n == 1), changed.availableToday == (n == 1)
      else { throw Failure(note: "Separate completion and ticket totals") }
    }
    try await rejects("daily_limit") {
      _ = try await client.update("habitCheck", ["taskId": habit.id, "requestId": UUID().uuidString])
    }
    _ = try await client.update("editTask", ["taskId": habit.id, "dailyQuota": 3])
    _ = try await client.update("reward", ["taskId": habit.id, "rewardSeconds": 270, "dailyLimit": 100])
    let snapshot: Snapshot = try await API.post("state", token: peer)
    let earned = snapshot.tickets.filter { $0.taskId == habit.id }
    guard let result = snapshot.goal(habit.id), result.canRecord == true,
      result.weeklyQuota == 3, result.monthlyQuota == 5, result.dailyQuota == 3, result.dailyLimit == 100,
      result.rewardSeconds == 180, result.pending?.rewardSeconds == 270,
      earned.count == 1, earned.first?.seconds == 180, TicketMetal.nearest(270) == .bronze,
      TicketMetal.nearest(240) == .bronze, TicketMetal.nearest(180) == .copper
    else { throw Failure(note: "Edited quotas, ticket and custom duration") }
    print("Phone integration – simultaneous quotas, unpaid completion, metal and cross-device rate edit passed")
  }

  private func cleanup(email: String, password: String) async throws {
    // Recovery for interrupted register, login, Keychain or account requests.
    // Only fresh credentials generated by this invocation can reach this helper.
    for attempt in 0..<3 {
      do {
        let reply: TokenReply = try await API.post(
          "login", ["email": email, "password": password])
        let snapshot: Snapshot = try await API.post("state", token: reply.token)
        try ensure(snapshot.email == email, "Temporary account identity did not match")
        let _: Empty = try await API.post("delete", ["confirm": true], token: reply.token)
        print("Phone integration – temporary account deleted during recovery")
        return
      } catch let error as ServerError where error.error == "invalid_credentials" {
        if attempt > 0 { return }
      } catch {
        if attempt == 2 {
          throw Failure(note: "Temporary cloud account cleanup could not be confirmed")
        }
      }
      try? await Task.sleep(nanoseconds: 1_000_000_000)
    }
  }

  @MainActor private func runCloudChecks() async throws {
    try ensure(
      API.base == "https://doomticket.serverpod.space/v1/" && platform == "ios",
      "Unexpected API origin")
    try isolatedStore()
    defer { try? Keychain.save(nil) }
    let client = Account()
    try ensure(client.token == nil && client.state == nil, "Host already had a session")
    let email = "physical-" + UUID().uuidString.lowercased() + "@example.com"
    let password = UUID().uuidString + UUID().uuidString
    var registered = false
    var deleted = false
    do {
      try await client.connect(email: email, password: password, register: true)
      registered = true
      guard let registration = client.token, let initial = client.state, initial.email == email,
        initial.tasks.isEmpty, initial.tickets.isEmpty, initial.events.isEmpty,
        Keychain.read() == registration, Account().token == registration
      else {
        throw Failure(note: "Fresh account registration and Keychain session restoration")
      }
      let peer: TokenReply = try await API.post("login", ["email": email, "password": password])
      try ensure(peer.token != registration, "Expected independent sessions")
      try await client.forget(delete: false)
      try ensure(
        client.token == nil && client.state == nil && Keychain.read() == nil,
        "Logout clears local session")
      try await rejects("unauthorized") {
        let _: Snapshot = try await API.post("state", token: registration)
      }
      let remaining: Snapshot = try await API.post("state", token: peer.token)
      try ensure(
        remaining.userId == initial.userId && remaining.email == email, "Surviving session")
      try await client.connect(email: email, password: password, register: false)
      guard let current = client.token, current != peer.token, current != registration,
        client.state?.email == email, client.state?.userId == initial.userId
      else { throw Failure(note: "Second login") }
      print(
        "Phone integration – registration, parallel logins, Keychain restoration and single-session logout passed"
      )
      try await checkRewards(client, peer: peer.token)
      try await checkRateEdits(client, peer: peer.token)
      try await checkTaskEdits(client, peer: peer.token)
      try await checkPlanner(client, peer: peer.token)
      try await checkMonthlyHabit(client, peer: peer.token)
      try await checkTicketLimits(client, peer: peer.token)
      try ensure(
        client.state?.userId == initial.userId && client.state?.email == email
          && client.token == current,
        "Delete guard refused unverified identity")
      let _: Empty = try await client.request("delete", ["confirm": true])
      deleted = true
      await client.refresh()
      try ensure(
        client.token == nil && client.state == nil && Keychain.read() == nil,
        "Automatic reset of revoked session")
      try await rejects("unauthorized") {
        let _: Snapshot = try await API.post("state", token: peer.token)
      }
      print("Phone integration – temporary cloud account deleted, both sessions revoked")
    } catch {
      if !deleted && (registered || !(error is ServerError)) {
        try await cleanup(email: email, password: password)
      }
      // Never put credentials, tokens, user or task IDs or response bodies in XCTest reports.
      if let known = error as? Failure { throw known }
      if let server = error as? ServerError { throw Failure(note: "Cloud error " + server.error) }
      if let network = error as? URLError {
        throw Failure(note: "Network error " + String(network.errorCode))
      }
      throw Failure(
        note: "Unexpected integration error of type " + String(describing: type(of: error)))
    }
  }

  @MainActor func testCloudLoginLifecycleIssuanceAndRedemption() async throws {
    #if HOSTED_CLOUD && !targetEnvironment(simulator)
      try await runCloudChecks()
    #else
      throw XCTSkip("Run the optional device suite with --cloud to test a temporary account.")
    #endif
  }
}
