#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testManualHabitReachesWeeklyQuota() async throws {
      let (email, password) = try await register()
      let title = "Treino de força"
      // The daily limit remains open, so only the weekly quota can hide this row.
      let created = try await post("create", [
        "kind": "api", "title": title, "rewardSeconds": 45, "dailyLimit": 3,
        "period": "week", "quota": 1, "requestId": UUID().uuidString,
      ])
      let tasks = try XCTUnwrap(created["tasks"] as? [[String: Any]])
      let id = try XCTUnwrap(tasks.first?["id"] as? String)
      let apiID = try XCTUnwrap(created["apiId"] as? String)
      let initial = try await post("list", ["apiId": apiID])
      XCTAssertEqual((initial["tasks"] as? [[String: Any]])?.first?["id"] as? String, id)

      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let habits = tab("Hábitos", in: app)
      guard habits.wait(for: \.isHittable, toEqual: true, timeout: 8) else {
        return XCTFail("The Habits tab is covered")
      }
      habits.tap()
      let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
      guard row.waitForExistence(timeout: 8) else { return XCTFail("Missing active habit") }
      snap("Weekly habit due today", in: app)
      row.tap()
      let check = app.buttons["habit.check"]
      try reveal(check, in: app)
      XCTAssertTrue(check.isEnabled)
      check.tap()

      let other = app.descendants(matching: .any).matching(
        NSPredicate(format: "identifier == %@ OR label CONTAINS %@", "habit.other", "Outros hábitos")
      ).firstMatch
      guard other.wait(for: \.isHittable, toEqual: true, timeout: 15) else {
        snap("Weekly quota after manual check-in", in: app)
        return XCTFail("Missing Other habits after the manual check-in")
      }
      XCTAssertTrue(row.waitForNonExistence(timeout: 5))
      XCTAssertTrue(app.descendants(matching: .any).matching(
        NSPredicate(format: "label CONTAINS %@", "Nenhum hábito para hoje")
      ).firstMatch.exists)
      snap("Weekly quota reached", in: app)
      other.tap()
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 6))
      snap("Habit remains manageable under Other habits", in: app)
      row.tap()
      XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
      XCTAssertFalse(check.exists)
      try reveal(app.buttons["task.edit"], in: app)
      app.buttons["OK"].tap()

      // The independent Mac session should still see the habit and its ticket.
      let state = try await post("state")
      let saved = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(saved["id"] as? String, id)
      XCTAssertEqual(saved["period"] as? String, "week")
      XCTAssertEqual(saved["periodDone"] as? Int, 1)
      XCTAssertEqual(saved["done"] as? Int, 1)
      XCTAssertEqual(saved["dailyLimit"] as? Int, 3)
      XCTAssertEqual(saved["availableToday"] as? Bool, false)
      let tickets = try XCTUnwrap(state["tickets"] as? [[String: Any]])
      XCTAssertEqual(tickets.count, 1)
      XCTAssertEqual(tickets.first?["taskId"] as? String, id)
      XCTAssertEqual(tickets.first?["seconds"] as? Int, 45)
      XCTAssertEqual(tickets.first?["platform"] as? String, "ios")
      let today = try await post("list", ["apiId": apiID])
      XCTAssertEqual((today["tasks"] as? [Any])?.count, 0)

      tab("Ajustes", in: app).tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }
  }
#endif
