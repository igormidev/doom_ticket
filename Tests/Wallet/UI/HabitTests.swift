#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testTicketChoicesAndConcurrentLimits() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let name = "Praticar violão"
      tab("Hábitos", in: app).tap()
      app.buttons["habit.create"].firstMatch.tap()
      func tap(_ id: String, up: Bool = false) throws {
        let button = app.buttons[id]
        try reveal(button, in: app, towardTop: up)
        button.tap()
      }
      try tap("method.api")
      let field = app.textFields["task.title"]
      XCTAssertTrue(field.waitForExistence(timeout: 4))
      field.tap()
      field.typeText(name)
      try tap("task.next")
      try tap("mode.fixed")
      XCTAssertFalse(app.pickerWheels.firstMatch.exists)
      for value in [180, 300, 600, 900, 1800] {
        XCTAssertTrue(app.buttons["reward.ticket.\(value)"].waitForExistence(timeout: 3))
      }
      snap("Five ticket metals", in: app)
      try tap("reward.ticket.180")
      let slider = app.sliders["daily.limit"]
      try reveal(slider, in: app)
      slider.adjust(toNormalizedSliderPosition: 1)
      let amount = app.buttons["daily.value"]
      XCTAssertEqual(amount.label, "10 bilhetes")
      amount.tap()
      let dialog = app.alerts.firstMatch
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("101")
      XCTAssertFalse(dialog.buttons["Salvar"].isEnabled)
      dialog.buttons["Cancelar"].tap()
      amount.tap()
      dialog.textFields.firstMatch.typeText("100")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(amount.wait(for: \.label, toEqual: "100 bilhetes", timeout: 4))
      slider.adjust(toNormalizedSliderPosition: 0)
      XCTAssertTrue(amount.wait(for: \.label, toEqual: "0 bilhetes", timeout: 4))
      amount.tap()
      dialog.textFields.firstMatch.typeText("2")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(amount.wait(for: \.label, toEqual: "2 bilhetes", timeout: 4))
      snap("Daily ticks and weekday alignment", in: app)
      for (period, number) in [("daily", 2), ("weekly", 3), ("monthly", 5)] {
        try tap("habit.\(period).toggle")
        try tap("habit.\(period).value")
        dialog.textFields.firstMatch.typeText(String(number))
        dialog.buttons["Salvar"].tap()
        XCTAssertTrue(dialog.waitForNonExistence(timeout: 3))
      }
      try reveal(app.buttons["task.next"], in: app)
      snap("Concurrent completion limits", in: app)
      try tap("task.next")
      let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
      guard row.waitForExistence(timeout: 12) else { return XCTFail("Missing saved habit") }

      func saved() async throws -> [String: Any] {
        let state = try await post("state")
        return try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      }
      let created = try await saved()
      for (key, n) in ["rewardSeconds": 180, "dailyLimit": 2, "dailyQuota": 2, "weeklyQuota": 3, "monthlyQuota": 5] {
        XCTAssertEqual(created[key] as? Int, n, key)
      }
      row.tap()
      try tap("task.edit")
      try tap("habit.weekly.toggle")
      try tap("task.save")
      XCTAssertTrue(app.buttons["task.save"].waitForNonExistence(timeout: 12))
      try tap("Editar recompensa")
      try tap("reward.ticket.300")
      try tap("reward.save")
      XCTAssertTrue(app.buttons["Cancelar alteração"].waitForExistence(timeout: 10))
      let edited = try await saved()
      XCTAssertEqual(edited["dailyQuota"] as? Int, 2)
      XCTAssertEqual(edited["weeklyQuota"] as? Int, 0)
      XCTAssertEqual(edited["monthlyQuota"] as? Int, 5)
      XCTAssertEqual(edited["rewardSeconds"] as? Int, 180)
      XCTAssertEqual((edited["pending"] as? [String: Any])?["rewardSeconds"] as? Int, 300)
      app.buttons["OK"].tap()
      tab("Ajustes", in: app).tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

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
