#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testPlannerScheduleChoices() async throws {
      let (email, password) = try await register()
      let page = try await post("plannerToday")
      let today = try XCTUnwrap(page["today"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func select(_ identifier: String) throws {
        let button = app.buttons["planner." + identifier]
        if !button.wait(for: \.isHittable, toEqual: true, timeout: 4) {
          try reveal(button, in: app)
        }
        button.tap()
      }
      let tabButton = tab("Tarefas", in: app)
      XCTAssertTrue(tabButton.wait(for: \.isHittable, toEqual: true, timeout: 10))
      tabButton.tap()
      try select("create")
      let date = app.buttons["planner.date." + today]
      try reveal(date, in: app)
      snap("Planner date selection", in: app)
      date.tap()
      date.tap()
      let months = app.buttons["planner.mode.monthly"]
      try reveal(months, in: app, towardTop: true)
      months.tap()
      try select("day.15")
      try select("day.31")
      snap("Planner month days", in: app)
      let weeks = app.buttons["planner.mode.weekly"]
      try reveal(weeks, in: app, towardTop: true)
      weeks.tap()
      try select("day.1")
      try select("day.4")
      try select("carry.replace")
      snap("Planner weekdays", in: app)
      let title = app.textFields["planner.title"]
      try reveal(title, in: app, towardTop: true)
      title.tap()
      title.typeText("Limpar a cozinha")
      try select("save")
      XCTAssertTrue(title.waitForNonExistence(timeout: 15))
      let result = try await post("plannerWindow")
      let rows = try XCTUnwrap(result["items"] as? [[String: Any]])
      let first = try XCTUnwrap(rows.first)
      XCTAssertEqual(first["title"] as? String, "Limpar a cozinha")
      XCTAssertEqual(first["carry"] as? String, "replace")
      let schedule = try XCTUnwrap(first["schedule"] as? [String: Any])
      XCTAssertEqual(schedule["mode"] as? String, "weekly")
      XCTAssertEqual(schedule["weekdays"] as? [Int], [1, 4])
      tab("Ajustes", in: app).tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
    }

    @MainActor func testPlannerTimelineAndActions() async throws {
      let (email, password) = try await register()
      let first = try await post("plannerCreate", [
        "title": "Pagar a luz", "description": "Conferir o valor antes de pagar.",
        "dueDays": 10, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((first["item"] as? [String: Any])?["id"] as? String)
      for (title, status) in [
        ("Limpar a cozinha", "open"), ("Lavar o carro", "completed"),
        ("Retirar a encomenda", "failed"), ("Comprar aliança", "dismissed"),
      ] {
        let result = try await post("plannerCreate", [
          "title": title, "requestId": UUID().uuidString,
          "schedule": ["mode": "daily"], "carry": "replace",
        ])
        if status != "open" {
          let item = try XCTUnwrap((result["item"] as? [String: Any])?["id"] as? String)
          _ = try await post("plannerSet", [
            "id": item, "status": status, "requestId": UUID().uuidString,
          ])
        }
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func tap(_ button: XCUIElement) throws {
        _ = try XCTUnwrap(button.wait(for: \.isHittable, toEqual: true, timeout: 12) ? button : nil)
        button.tap()
      }
      try tap(tab("Tarefas", in: app))
      let item = app.buttons["planner.item." + id]
      XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 15))
      snap("Planner timeline", in: app)
      app.swipeLeft()
      try tap(app.buttons["planner.today"])
      try tap(item)
      XCTAssertTrue(app.staticTexts["planner.clock"].waitForExistence(timeout: 8))
      XCTAssertTrue(app.staticTexts["Tempo restante"].exists)
      snap("Planner deadline", in: app)
      try tap(app.buttons["planner.complete"])
      try tap(app.buttons["planner.undo"])
      try tap(app.buttons["planner.dismiss"])
      XCTAssertTrue(app.buttons["planner.undo"].waitForExistence(timeout: 12))
      try tap(app.buttons["OK"])
      let removed = try await post("plannerGet", ["id": id])
      XCTAssertEqual((removed["item"] as? [String: Any])?["status"] as? String, "dismissed")
      try tap(app.buttons["planner.create"])
      let title = app.textFields["planner.title"]
      try tap(title)
      title.typeText("Arrumar a cama")
      try tap(app.buttons["planner.mode.daily"])
      let rollover = app.buttons["planner.carry.day"]
      try reveal(rollover, in: app, afterTyping: true)
      try tap(rollover)
      snap("Planner recurrence", in: app)
      try tap(app.buttons["planner.save"])
      XCTAssertTrue(title.waitForNonExistence(timeout: 15))
      let page = try await post("plannerToday")
      let tasks = try XCTUnwrap(page["items"] as? [[String: Any]])
      let created = try XCTUnwrap(tasks.first { $0["title"] as? String == "Arrumar a cama" })
      XCTAssertEqual(created["carry"] as? String, "day")
      XCTAssertEqual((created["schedule"] as? [String: Any])?["mode"] as? String, "daily")
      try tap(tab("Ajustes", in: app))
      confirmLogout(app)
    }
  }
#endif
