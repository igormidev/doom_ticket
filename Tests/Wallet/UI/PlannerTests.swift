#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor private func enterPlanner(
      _ id: String, text: String, in app: XCUIApplication
    ) throws {
      let field = app.descendants(matching: .any).matching(identifier: "planner." + id).firstMatch
      try reveal(field, in: app, afterTyping: true)
      field.tap()
      field.typeText(text)
    }

    @MainActor private func plannerButton(
      _ id: String, in app: XCUIApplication, towardTop: Bool = false
    ) throws {
      let button = app.buttons["planner." + id]
      try reveal(button, in: app, afterTyping: true, towardTop: towardTop)
      button.tap()
    }

    @MainActor private func openPlannerReward(
      _ name: String, description: String, question: String, in app: XCUIApplication
    ) throws {
      try plannerButton("create", in: app)
      try enterPlanner("title", text: name, in: app)
      let next = app.buttons["planner.next"]
      XCTAssertFalse(next.isEnabled)
      try enterPlanner("description", text: description, in: app)
      XCTAssertFalse(next.isEnabled)
      try enterPlanner("question", text: question, in: app)
      try plannerButton("next", in: app)
      XCTAssertTrue(app.navigationBars["Recompensa"].waitForExistence(timeout: 5))
      XCTAssertTrue(app.buttons["mode.fixed"].isSelected)
      XCTAssertTrue(app.buttons["reward.ticket.300"].isSelected)
      XCTAssertFalse(app.pickerWheels.firstMatch.exists)
    }

    @MainActor private func openPlannerSchedule(_ app: XCUIApplication) throws {
      try plannerButton("next", in: app)
      XCTAssertTrue(app.navigationBars["Agenda"].waitForExistence(timeout: 5))
      XCTAssertTrue(app.buttons["planner.mode.today"].isSelected)
      XCTAssertFalse(app.buttons["planner.month"].exists)
    }

    @MainActor func testPlannerScheduleChoices() async throws {
      let (email, password) = try await register()
      let page = try await post("plannerToday")
      let today = try XCTUnwrap(page["today"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let tabButton = tab("Tarefas", in: app)
      XCTAssertTrue(tabButton.wait(for: \.isHittable, toEqual: true, timeout: 10))
      tabButton.tap()
      let description = "Lavar a louça e secar a pia"
      let question = "A pia está limpa e seca?"
      try openPlannerReward(
        "Limpar a cozinha", description: description, question: question, in: app)
      for seconds in [180, 300, 600, 900, 1800] {
        XCTAssertTrue(app.buttons["reward.ticket.\(seconds)"].exists)
      }
      snap("Planner tickets", in: app)
      try openPlannerSchedule(app)
      try plannerButton("mode.dates", in: app)
      let date = app.buttons["planner.date." + today]
      try reveal(date, in: app)
      snap("Planner date selection", in: app)
      date.tap()
      date.tap()
      try plannerButton("mode.monthly", in: app, towardTop: true)
      try plannerButton("day.15", in: app)
      try plannerButton("day.31", in: app)
      snap("Planner month days", in: app)
      try plannerButton("mode.weekly", in: app, towardTop: true)
      try plannerButton("day.1", in: app)
      try plannerButton("day.4", in: app)
      try plannerButton("carry.replace", in: app)
      snap("Planner weekdays", in: app)
      try plannerButton("save", in: app)
      XCTAssertTrue(app.navigationBars["Agenda"].waitForNonExistence(timeout: 15))
      let result = try await post("plannerWindow")
      let rows = try XCTUnwrap(result["items"] as? [[String: Any]])
      let first = try XCTUnwrap(rows.first)
      XCTAssertEqual(first["title"] as? String, "Limpar a cozinha")
      XCTAssertEqual(first["description"] as? String, description)
      XCTAssertEqual(first["question"] as? String, question)
      XCTAssertEqual(first["rewardSeconds"] as? Int, 300)
      XCTAssertEqual(first["unitSeconds"] as? Int, 0)
      XCTAssertEqual(first["carry"] as? String, "replace")
      let schedule = try XCTUnwrap(first["schedule"] as? [String: Any])
      XCTAssertEqual(schedule["mode"] as? String, "weekly")
      XCTAssertEqual(schedule["weekdays"] as? [Int], [1, 4])
      tab("Ajustes", in: app).tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
    }

    // Use the disposable account's Mac session as a deterministic reviewer.
    // This fixture approves only the expected text after the first refusal.
    private func checkPlannerVerdict(_ text: String, approved: Bool) async throws -> String {
      let job = try await post("claim", ["planner": true, "plannerOnly": true])
      let lease = try XCTUnwrap(job["lease"] as? String)
      let id = try XCTUnwrap(job["reviewId"] as? String)
      let note = try XCTUnwrap(job["evidence"] as? String)
      guard note == text, approved == note.contains("12345") else {
        throw URLError(.cannotParseResponse)
      }
      let message = approved ? "Recibo identificado." : "Falta o número do recibo."
      _ = try await post(
        "result",
        [
          "reviewId": id, "lease": lease, "status": approved ? "approved" : "rejected",
          "message": message, "requestId": UUID().uuidString,
        ])
      return message
    }

    @MainActor func testZoomedLastLaneClearsFloatingButton() async throws {
      let (email, password) = try await register()
      var ids = [String]()
      for i in 1...18 {
        let plan = try await post("plannerCreate", [
          "title": "Prática \(i)", "description": "Ler o capítulo.",
          "question": "O capítulo está marcado?", "rewardSeconds": 180,
          "requestId": UUID().uuidString,
        ])
        ids.append(try XCTUnwrap((plan["item"] as? [String: Any])?["id"] as? String))
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Tarefas", in: app).tap()
      let top = app.buttons["planner.item." + ids[0]]
      let last = app.buttons["planner.item." + ids[17]]
      let create = app.buttons["planner.create"]
      XCTAssertTrue(top.wait(for: \.isHittable, toEqual: true, timeout: 10))
      let board = app.scrollViews.containing(.button, identifier: top.identifier).firstMatch
      board.swipeLeft(velocity: .slow)
      let height = top.frame.height
      board.pinch(withScale: 1.5, velocity: 1.4)
      XCTAssertGreaterThan(top.frame.height, height + 5)
      // The first lane disappears from the lazy stack as we scroll.
      for _ in 0..<5 where !last.exists || !last.isHittable { app.swipeUp() }
      app.swipeUp()
      XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 5))
      XCTAssertLessThanOrEqual(last.frame.maxY, create.frame.minY + 2)
      snap("Last planner lane after zoom", in: app)
      last.tap()
      XCTAssertTrue(app.buttons["planner.complete"].waitForExistence(timeout: 6))
    }

    @MainActor func testPlannerPinch() async throws {
      let (email, password) = try await register()
      let created = try await post(
        "plannerCreate",
        [
          "title": "Ler", "description": "Terminar o capítulo",
          "question": "Há um resumo?", "rewardSeconds": 300, "requestId": UUID().uuidString,
        ])
      let id = try XCTUnwrap((created["item"] as? [String: Any])?["id"] as? String)
      let today = try XCTUnwrap(created["today"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Tarefas", in: app).tap()
      let bar = app.buttons["planner.item." + id]
      let header = app.descendants(matching: .any).matching(identifier: "planner.header." + today)
        .firstMatch
      XCTAssertTrue(bar.wait(for: \.isHittable, toEqual: true, timeout: 15))
      XCTAssertTrue(header.waitForExistence(timeout: 5))
      let initial = bar.frame
      let headerHeight = header.frame.height
      XCTAssertGreaterThanOrEqual(initial.maxX, app.frame.maxX - 2)
      // Move into the open part of the bar so that both fingers land on
      // content, even for a task created just before midnight.
      let board = app.scrollViews.containing(.button, identifier: "planner.item." + id).firstMatch
      XCTAssertTrue(board.waitForExistence(timeout: 5))
      board.swipeLeft(velocity: .slow)
      XCTAssertTrue(bar.wait(for: \.isHittable, toEqual: true, timeout: 5))
      board.pinch(withScale: 1.5, velocity: 1.4)
      let larger = bar.frame.height
      XCTAssertGreaterThan(larger, initial.height + 5)
      XCTAssertEqual(header.frame.height, headerHeight, accuracy: 1)
      snap("Planner zoom in", in: app)
      // A zoom-out on the full scroll view starts at the system tab bar.
      bar.pinch(withScale: 0.55, velocity: -1.2)
      XCTAssertLessThan(bar.frame.height, larger - 5)
      XCTAssertEqual(header.frame.height, headerHeight, accuracy: 1)
      snap("Planner zoom out", in: app)
      try plannerButton("today", in: app)
      bar.tap()
      XCTAssertTrue(app.buttons["planner.complete"].waitForExistence(timeout: 8))
      dismissHabit(in: app)
      tab("Ajustes", in: app).tap()
      confirmLogout(app)
    }

    @MainActor func testPlannerTimelineAndActions() async throws {
      let (email, password) = try await register()
      let first = try await post(
        "plannerCreate",
        [
          "title": "Pagar a luz", "description": "Conferir o valor antes de pagar.",
          "question": "O recibo de teste tem o número 12345?", "rewardSeconds": 300,
          "dueDays": 10, "requestId": UUID().uuidString,
        ])
      let id = try XCTUnwrap((first["item"] as? [String: Any])?["id"] as? String)
      for (title, status) in [
        ("Limpar a cozinha", "open"), ("Retirar a encomenda", "failed"),
        ("Comprar aliança", "dismissed"),
      ] {
        let result = try await post(
          "plannerCreate",
          [
            "title": title, "requestId": UUID().uuidString,
            "description": "Teste de agenda", "question": "Há comprovante?", "rewardSeconds": 180,
            "schedule": ["mode": "daily"], "carry": "replace",
          ])
        if status != "open" {
          let item = try XCTUnwrap((result["item"] as? [String: Any])?["id"] as? String)
          _ = try await post(
            "plannerSet",
            [
              "id": item, "status": status, "requestId": UUID().uuidString,
            ])
        }
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Tarefas", in: app).tap()
      let item = app.buttons["planner.item." + id]
      XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 15))
      snap("Planner timeline", in: app)
      app.swipeLeft()
      try plannerButton("today", in: app)
      XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 10))
      item.tap()
      XCTAssertTrue(app.staticTexts["planner.clock"].waitForExistence(timeout: 8))
      XCTAssertTrue(app.staticTexts["Tempo restante"].exists)
      snap("Planner deadline", in: app)
      for proof in ["Paguei.", "Recibo de teste 12345"] {
        try plannerButton("complete", in: app)
        let send = app.buttons["planner.send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled)
        try enterPlanner("evidence", text: proof, in: app)
        snap("Planner evidence", in: app)
        try plannerButton("send", in: app)
        XCTAssertTrue(send.waitForNonExistence(timeout: 15))
        XCTAssertFalse(app.buttons["planner.undo"].exists)
        XCTAssertFalse(app.buttons["planner.complete"].exists)
        snap("Planner pending", in: app)
        let queued = try await post("plannerGet", ["id": id])
        XCTAssertEqual((queued["item"] as? [String: Any])?["status"] as? String, "reviewing")
        let state = try await post("state")
        XCTAssertEqual((state["tickets"] as? NSArray)?.count, 0)
        let reason = try await checkPlannerVerdict(proof, approved: proof.contains("12345"))
        XCTAssertTrue(
          app.staticTexts["planner.verdict"].wait(
            for: \.label, toEqual: reason, timeout: 20))
        snap("Planner verdict", in: app)
      }
      let approved = try await post("state")
      let tickets = try XCTUnwrap(approved["tickets"] as? [[String: Any]])
      XCTAssertEqual(tickets.count, 1)
      XCTAssertEqual(tickets.first?["seconds"] as? Int, 300)
      try plannerButton("undo", in: app)
      let confirm = app.buttons["Desfazer conclusão"]
      XCTAssertTrue(confirm.waitForExistence(timeout: 5))
      confirm.tap()
      XCTAssertTrue(app.buttons["planner.dismiss"].waitForExistence(timeout: 15))
      try plannerButton("dismiss", in: app)
      let prompt = app.alerts["Remover esta ocorrência?"]
      XCTAssertTrue(prompt.waitForExistence(timeout: 5))
      snap("Confirm occurrence removal", in: app)
      prompt.buttons["Cancelar"].tap()
      XCTAssertTrue(prompt.waitForNonExistence(timeout: 5))
      let kept = try await post("plannerGet", ["id": id])
      XCTAssertEqual((kept["item"] as? [String: Any])?["status"] as? String, "open")
      try plannerButton("dismiss", in: app)
      XCTAssertTrue(prompt.waitForExistence(timeout: 5))
      prompt.buttons.matching(identifier: "planner.dismiss.confirm").firstMatch.tap()
      XCTAssertTrue(app.buttons["planner.undo"].waitForExistence(timeout: 12))
      dismissHabit(in: app)
      let removed = try await post("plannerGet", ["id": id])
      XCTAssertEqual((removed["item"] as? [String: Any])?["status"] as? String, "dismissed")
      let state = try await post("state")
      XCTAssertEqual((state["tickets"] as? NSArray)?.count, 0)
      try openPlannerReward(
        "Arrumar a cama", description: "Dobrar a colcha",
        question: "A colcha está dobrada?", in: app)
      let chosen = app.buttons["reward.ticket.600"]
      chosen.tap()
      XCTAssertTrue(chosen.isSelected)
      try openPlannerSchedule(app)
      try plannerButton("mode.daily", in: app)
      try plannerButton("carry.day", in: app)
      snap("Planner recurrence", in: app)
      try plannerButton("save", in: app)
      XCTAssertTrue(app.navigationBars["Agenda"].waitForNonExistence(timeout: 15))
      let page = try await post("plannerToday")
      let tasks = try XCTUnwrap(page["items"] as? [[String: Any]])
      let created = try XCTUnwrap(tasks.first { $0["title"] as? String == "Arrumar a cama" })
      XCTAssertEqual(created["carry"] as? String, "day")
      XCTAssertEqual(created["rewardSeconds"] as? Int, 600)
      XCTAssertEqual((created["schedule"] as? [String: Any])?["mode"] as? String, "daily")
      tab("Ajustes", in: app).tap()
      confirmLogout(app)
    }

    @MainActor func testPlannerTimedProof() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Tarefas", in: app).tap()
      try openPlannerReward(
        "Editar vídeo", description: "Finalizar a introdução",
        question: "O editor mostra o tempo de trabalho?", in: app)
      let custom = app.buttons["reward.custom"]
      try reveal(custom, in: app)
      custom.tap()
      XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
      let timed = app.buttons["mode.timed"]
      try reveal(timed, in: app, towardTop: true)
      timed.tap()
      XCTAssertTrue(timed.isSelected)
      XCTAssertFalse(app.buttons["reward.ticket.300"].exists)
      snap("Planner timed rate", in: app)
      try openPlannerSchedule(app)
      try plannerButton("save", in: app)
      XCTAssertTrue(app.navigationBars["Agenda"].waitForNonExistence(timeout: 15))
      let page = try await post("plannerToday")
      let rows = try XCTUnwrap(page["items"] as? [[String: Any]])
      let task = try XCTUnwrap(rows.first)
      let schedule = try XCTUnwrap(task["schedule"] as? [String: Any])
      XCTAssertEqual(schedule["mode"] as? String, "dates")
      XCTAssertEqual(schedule["dates"] as? [String], [try XCTUnwrap(page["today"] as? String)])
      XCTAssertEqual(task["unitSeconds"] as? Int, 60)
      XCTAssertEqual(task["rewardSeconds"] as? Int, 20)
      let id = try XCTUnwrap(task["id"] as? String)
      let row = app.buttons["planner.item." + id]
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 15))
      row.tap()
      try plannerButton("complete", in: app)
      let send = app.buttons["planner.send"]
      XCTAssertTrue(send.waitForExistence(timeout: 5))
      XCTAssertFalse(send.isEnabled)
      try enterPlanner("minutes", text: "20", in: app)
      XCTAssertFalse(send.isEnabled)
      XCTAssertTrue(app.buttons["planner.attach"].exists)
      let evidence = "Registro de edição da introdução das 14h00 às 14h20."
      try enterPlanner("evidence", text: evidence, in: app)
      try reveal(send, in: app, afterTyping: true)
      XCTAssertTrue(send.isEnabled)
      snap("Planner timed proof", in: app)
      send.tap()
      XCTAssertTrue(send.waitForNonExistence(timeout: 15))
      let queued = try await post("plannerGet", ["id": id])
      let pending = try XCTUnwrap(queued["item"] as? [String: Any])
      XCTAssertEqual(pending["status"] as? String, "reviewing")
      XCTAssertEqual(pending["minutes"] as? Int, 20)
      XCTAssertEqual(pending["awardedSeconds"] as? Int, 0)
      let review = try await post("claim", ["planner": true, "plannerOnly": true])
      XCTAssertEqual(review["evidence"] as? String, evidence)
      XCTAssertEqual(review["seconds"] as? Int, 1200)
      XCTAssertNil(review["image"])
      dismissHabit(in: app)
      tab("Ajustes", in: app).tap()
      confirmLogout(app)
    }
  }
#endif
