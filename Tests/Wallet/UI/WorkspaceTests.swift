#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testWalletDuringDelayedHabitFailure() async throws {
      let (email, password) = try await register()
      let fresh = try await post("create", [
        "kind": "api", "title": "Pedalar", "rewardSeconds": 300, "dailyLimit": 2,
        "requestId": UUID().uuidString,
      ])
      let habit = try XCTUnwrap((fresh["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      _ = try await post("habitCheck", ["taskId": habit, "requestId": UUID().uuidString])
      let app = try signIn(email: email, password: password, arguments: ["-delayedHabitFailure"])
      defer { app.terminate() }
      let ticket = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Pedalar'")).firstMatch
      XCTAssertTrue(ticket.wait(for: \.isHittable, toEqual: true, timeout: 3))
      ticket.tap()
      _ = try readyToTear(in: app, timeout: 3)
      let back = app.buttons["wallet.tear.back"]
      XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 3))
      snap("Tear available before secondary response", in: app)
      back.tap()
      XCTAssertTrue(back.waitForNonExistence(timeout: 5))
      let settings = tab("Ajustes", in: app)
      XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 4))
      settings.tap()
      XCTAssertTrue(settings.wait(for: \.isSelected, toEqual: true, timeout: 5))
      XCTAssertTrue(app.buttons["settings.insights"].waitForExistence(timeout: 22))
      let total = app.staticTexts.matching(
        NSPredicate(format: "label CONTAINS 'Recebido' AND label CONTAINS '5 min'")).firstMatch
      XCTAssertTrue(total.waitForExistence(timeout: 4))
      XCTAssertFalse(app.staticTexts["Nenhuma análise pendente."].exists)
      XCTAssertTrue(app.staticTexts["Não foi possível carregar a fila."].exists)
      snap("Insights despite habit failure", in: app)
    }

    @MainActor func testPullOnShortPagesAndEmptyPlanner() async throws {
      let (email, password) = try await register()
      let fresh = try await post("create", [
        "kind": "api", "title": "Pedalar", "rewardSeconds": 180, "dailyLimit": 5,
        "requestId": UUID().uuidString,
      ])
      let habit = try XCTUnwrap((fresh["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func pull() {
        let x = 0.46
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.35))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.8))
        start.press(forDuration: 0.08, thenDragTo: end)
      }
      func earn() async throws {
        _ = try await post("habitCheck", ["taskId": habit, "requestId": UUID().uuidString])
      }
      let ticket = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Pedalar'")).firstMatch
      try await earn()
      XCTAssertFalse(ticket.exists)
      pull()
      XCTAssertTrue(ticket.waitForExistence(timeout: 8))
      snap("Wallet after pull", in: app)

      tab("Tarefas", in: app).tap()
      XCTAssertTrue(app.buttons["planner.today"].waitForExistence(timeout: 8))
      let plan = try await post("plannerCreate", [
        "title": "Ler a fatura", "description": "Verificar o valor.",
        "question": "Qual é o valor?", "rewardSeconds": 300, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((plan["item"] as? [String: Any])?["id"] as? String)
      let row = app.buttons["planner.item." + id]
      XCTAssertFalse(row.exists)
      pull()
      XCTAssertTrue(row.waitForExistence(timeout: 8))
      snap("Planner after pull", in: app)

      tab("Recompensas", in: app).tap()
      let segment = app.buttons["rewards.objectives"]
      XCTAssertTrue(segment.waitForExistence(timeout: 8))
      let original = try XCTUnwrap(Int(segment.value as? String ?? ""))
      _ = try await post("gameEvent", ["insights": true])
      pull()
      let increased = NSPredicate(format: "value == %@", String(original + 1))
      let change = XCTNSPredicateExpectation(predicate: increased, object: segment)
      await fulfillment(of: [change], timeout: 8)
      snap("Rewards after pull", in: app)

      tab("Ajustes", in: app).tap()
      XCTAssertTrue(app.buttons["settings.insights"].waitForExistence(timeout: 8))
      let earned = app.staticTexts.matching(
        NSPredicate(format: "label CONTAINS 'Recebido' AND label CONTAINS '6 min'")).firstMatch
      try await earn()
      XCTAssertFalse(earned.exists)
      pull()
      XCTAssertTrue(earned.waitForExistence(timeout: 8))
      snap("Insights summary after pull", in: app)
    }

    @MainActor func testForegroundRefreshWithoutGesture() async throws {
      let (email, password) = try await register()
      let created = try await post("plannerCreate", [
        "title": "Trocar o filtro", "description": "Usar o refil novo.",
        "question": "O refil está instalado?", "rewardSeconds": 300,
        "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["item"] as? [String: Any])?["id"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Hábitos", in: app).tap()
      XCTAssertTrue(app.staticTexts["workspace.title.goals"].waitForExistence(timeout: 6))
      XCUIDevice.shared.press(.home)
      let fresh = try await post("create", [
        "kind": "api", "title": "Alongar", "rewardSeconds": 180, "dailyLimit": 1,
        "requestId": UUID().uuidString,
      ])
      let habit = try XCTUnwrap((fresh["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      app.activate()
      XCTAssertTrue(app.buttons["habit.detail." + habit].waitForExistence(timeout: 8))
      snap("Remote habit on foreground", in: app)

      tab("Tarefas", in: app).tap()
      let row = app.buttons["planner.item." + id]
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 8))
      row.tap()
      XCTAssertTrue(app.buttons["planner.complete"].waitForExistence(timeout: 5))
      XCUIDevice.shared.press(.home)
      _ = try await post("plannerSet", [
        "id": id, "status": "dismissed", "requestId": UUID().uuidString,
      ])
      app.activate()
      XCTAssertTrue(app.buttons["planner.undo"].waitForExistence(timeout: 7))
      snap("Remote task change while detail open", in: app)
    }

    @MainActor func testTitlesScrollWithContentOnAllTabs() async throws {
      let (email, password) = try await register()
      // Give even the wallet and the calendar more than a screenful of rows.
      for index in 1...8 {
        let title = "Hábito \(index)"
        let created = try await post("create", [
          "kind": "api", "title": title, "rewardSeconds": 180, "dailyLimit": 2,
          "requestId": UUID().uuidString,
        ])
        let habits = try XCTUnwrap(created["tasks"] as? [[String: Any]])
        let id = try XCTUnwrap(habits.first { $0["title"] as? String == title }?["id"] as? String)
        _ = try await post("habitCheck", ["taskId": id, "requestId": UUID().uuidString])
      }
      for index in 1...15 {
        _ = try await post("plannerCreate", [
          "title": "Leitura \(index)", "description": "Ler o capítulo.",
          "question": "O capítulo está marcado?", "rewardSeconds": 180,
          "requestId": UUID().uuidString,
        ])
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let habit = app.buttons.matching(
        NSPredicate(format: "identifier BEGINSWITH 'habit.detail.'")
      ).firstMatch
      for (page, first) in [
        ("wallet", app.staticTexts["Tempo disponível"]), ("goals", habit),
        ("planner", app.buttons["planner.today"]), ("rewards", app.buttons["rewards.objectives"]),
        ("settings", app.buttons["settings.guide"]),
      ] {
        let button = tab(page, in: app)
        if !button.isSelected { button.tap() }
        let id = "workspace.title." + page
        let title = app.staticTexts[id]
        XCTAssertTrue(first.wait(for: \.isHittable, toEqual: true, timeout: 10), page)
        XCTAssertTrue(title.wait(for: \.isHittable, toEqual: true, timeout: 5), page)
        let viewports = app.scrollViews.containing(.staticText, identifier: id)
          .allElementsBoundByIndex
        XCTAssertFalse(viewports.isEmpty, page)
        for viewport in viewports {
          XCTAssertEqual(viewport.frame.minY, app.frame.minY, accuracy: 2, page)
          XCTAssertEqual(viewport.frame.maxY, app.frame.maxY, accuracy: 2, page)
        }
        let origin = title.frame.minY
        let rowY = first.frame.minY
        let navigationY = button.frame.minY
        XCTAssertGreaterThan(origin, app.frame.height < 750 ? 24 : 40, page)
        XCTAssertLessThan(origin, 100, page)
        snap(page + " at rest", in: app)

        // A short deliberate drag must move the heading under the system
        // status bar by exactly as much as the first row. No fling or bounce.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.60))
        let end = start.withOffset(CGVector(dx: 0, dy: -max(46, origin - 10)))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(title.exists, page)
        let moved = origin - title.frame.minY
        XCTAssertGreaterThan(moved, 32, page)
        XCTAssertEqual(moved, rowY - first.frame.minY, accuracy: 2, page)
        XCTAssertEqual(button.frame.minY, navigationY, accuracy: 2, page)
        snap(page + " under status bar", in: app)
      }
    }

    @MainActor func testWorkspaceNavigation() async throws {
      let (email, password) = try await register()
      let names = ["Caminhar", "Ler", "Alongar", "Desenhar", "Estudar"]
      for name in names {
        _ = try await post("create", [
          "kind": "api", "title": name, "rewardSeconds": 180, "dailyLimit": 2,
          "requestId": UUID().uuidString,
        ])
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func open(_ title: String) throws {
        let destination = tab(title, in: app)
        _ = try XCTUnwrap(destination.wait(for: \.isHittable, toEqual: true, timeout: 8) ? destination : nil)
        destination.tap()
        XCTAssertTrue(destination.wait(for: \.isSelected, toEqual: true, timeout: 6))
        XCTAssertFalse(app.buttons["Sincronizar agora"].exists)
      }
      let forge = app.buttons["wallet.forge"]
      let habit = app.buttons["habit.create"]
      let plan = app.buttons["planner.create"]
      XCTAssertTrue(forge.wait(for: \.isHittable, toEqual: true, timeout: 10))
      XCTAssertTrue(habit.isHittable)
      XCTAssertEqual(forge.frame.size, habit.frame.size)
      XCTAssertGreaterThanOrEqual(habit.frame.width, 68)
      for name in ["Bilhetes", "Hábitos", "Tarefas", "Recompensas", "Ajustes"] {
        let button = tab(name, in: app)
        XCTAssertLessThan(button.frame.maxY, app.frame.maxY - 8)
        XCTAssertGreaterThan(button.frame.minY, forge.frame.maxY)
      }
      XCTAssertGreaterThan(forge.frame.minX, habit.frame.maxX)
      snap("Wallet with two floating actions", in: app)

      try open("Hábitos")
      let title = app.staticTexts["workspace.title.goals"]
      XCTAssertTrue(title.waitForExistence(timeout: 6))
      XCTAssertTrue(forge.waitForNonExistence(timeout: 3))
      XCTAssertTrue(habit.isHittable)
      let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'habit.detail.'"))
      XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 12))
      snap("Habits at the top", in: app)
      let startY = title.frame.minY
      app.swipeUp()
      XCTAssertTrue(title.wait(for: \.isHittable, toEqual: false, timeout: 4))
      XCTAssertTrue(habit.isHittable)
      snap("Habits behind status bar and floating tabs", in: app)
      app.swipeDown()
      XCTAssertTrue(title.wait(for: \.isHittable, toEqual: true, timeout: 5))
      XCTAssertEqual(title.frame.minY, startY, accuracy: 2)
      snap("Title back at the start of the list", in: app)

      // Create a new record on the independent Mac session. Pull on the
      // still-open tab and check for a change only the server can supply.
      let fresh = try await post("create", [
        "kind": "api", "title": "Organizar", "rewardSeconds": 300, "dailyLimit": 1,
        "requestId": UUID().uuidString,
      ])
      let records = try XCTUnwrap(fresh["tasks"] as? [[String: Any]])
      let id = try XCTUnwrap(records.first { $0["title"] as? String == "Organizar" }?["id"] as? String)
      let bottom = app.buttons["habit.detail." + id]
      let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.24))
      let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.82))
      for _ in 0..<3 where !bottom.exists {
        top.press(forDuration: 0.06, thenDragTo: end)
      }
      // Let the refresh settle before starting a new scroll. The row is
      // present in the accessibility tree even when it is below the viewport.
      let fetched = bottom.waitForExistence(timeout: 8)
      XCTAssertTrue(fetched, "Pull did not fetch the new habit from the other device")
      if fetched {
        for _ in 0..<5 where !bottom.isHittable { app.swipeUp() }
        XCTAssertTrue(bottom.wait(for: \.isHittable, toEqual: true, timeout: 6))
        app.swipeUp()
        XCTAssertLessThanOrEqual(bottom.frame.maxY, habit.frame.minY + 2)
      }
      snap("Pulled new server habit above the FAB", in: app)

      try open("Tarefas")
      XCTAssertTrue(plan.wait(for: \.isHittable, toEqual: true, timeout: 4))
      XCTAssertTrue(habit.waitForNonExistence(timeout: 4))
      XCTAssertTrue(app.buttons["planner.today"].waitForExistence(timeout: 5))
      snap("Planner with floating action", in: app)
      try open("Recompensas")
      XCTAssertTrue(plan.waitForNonExistence(timeout: 3))
      XCTAssertFalse(forge.exists)
      snap("Rewards without floating actions", in: app)

      try open("Ajustes")
      XCTAssertFalse(habit.exists || plan.exists || forge.exists)
      func revealSetting(_ button: XCUIElement) throws {
        _ = try XCTUnwrap(button.waitForExistence(timeout: 12) ? button : nil)
        let tabTop = tab("Ajustes", in: app).frame.minY
        for _ in 0..<4 {
          if button.isHittable && button.frame.maxY <= tabTop { return }
          let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.74))
          let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48))
          start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 4))
        XCTAssertLessThanOrEqual(button.frame.maxY, tabTop)
      }
      let insights = app.buttons["settings.insights"]
      try revealSetting(insights)
      snap("Seven day summary in settings", in: app)
      insights.tap()
      let done = app.buttons["insights.done"]
      XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 6))
      XCTAssertTrue(app.staticTexts["Média diária recebida"].waitForExistence(timeout: 8))
      snap("Full insights", in: app)
      done.tap()
      XCTAssertTrue(done.waitForNonExistence(timeout: 5))
      let logout = app.buttons["account.logout"]
      try revealSetting(logout)
      let delete = app.buttons["account.delete"]
      XCTAssertTrue(delete.isHittable)
      XCTAssertLessThan(delete.frame.maxX, logout.frame.minX)
      XCTAssertEqual(delete.frame.midY, logout.frame.midY, accuracy: 3)
      XCTAssertTrue(app.buttons["settings.blocked.edit"].exists)
      for title in ["Agente pessoal · MCP", "API anterior"] {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(row.exists)
        XCTAssertEqual(row.value as? String, "Recolhido")
      }
      XCTAssertFalse(app.buttons["Trocar chave"].exists)
      snap("Blocked apps, collapsed integrations and account actions", in: app)
      delete.tap()
      let cancel = app.alerts.firstMatch.buttons["Cancelar"]
      XCTAssertTrue(cancel.waitForExistence(timeout: 4))
      cancel.tap()
      XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 4))
      for title in ["API anterior", "Agente pessoal · MCP"] {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        try revealSetting(row)
        row.tap()
        XCTAssertEqual(row.value as? String, "Expandido")
        if title == "API anterior" {
          XCTAssertTrue(app.staticTexts["POST"].exists)
          XCTAssertFalse(app.buttons["Trocar chave"].exists)
        } else {
          XCTAssertTrue(app.buttons["Trocar chave"].exists)
        }
        row.tap()
        XCTAssertEqual(row.value as? String, "Recolhido")
      }
      try revealSetting(logout)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }
  }
#endif
