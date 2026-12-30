#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testThreeTargetsRequired() async throws {
      let (email, password) = try await inventoryFixture("DOOM_TRIPLE")
      var habits = [String]()
      for title in ["Caminhar", "Ler", "Estudar"] {
        let state = try await post("create", [
          "kind": "api", "rewardSeconds": 180, "title": title, "dailyLimit": 1,
        ])
        let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
        let id = try XCTUnwrap(tasks.first { $0["title"] as? String == title }?["id"] as? String)
        habits.append(id)
        _ = try await post("habitCheck", ["taskId": id, "requestId": UUID().uuidString])
      }
      let wallet = try await post("wallet")
      let tickets = try XCTUnwrap(wallet["tickets"] as? [[String: Any]])
      let ids = tickets.compactMap { $0["id"] as? String }
      XCTAssertEqual(ids.count, 3)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func press(_ id: String) throws {
        let button = app.buttons[id].firstMatch
        guard button.wait(for: \.isHittable, toEqual: true, timeout: 8) else {
          snap("Missing " + id, in: app)
          throw URLError(.cannotParseResponse)
        }
        button.tap()
      }
      try press("navigation.rewards")
      try press("rewards.modifiers")
      for (item, targets) in [("shieldSilver", habits), ("extend3x48", ids)] {
        try press("modifier." + item)
        try press("modifier.choose")
        let confirm = app.buttons["modifier.activate"]
        for (index, id) in targets.enumerated() {
          try press("target." + id)
          XCTAssertEqual(confirm.isEnabled, index == 2)
        }
        snap("Three targets " + item, in: app)
        try press("modifier.activate")
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 10))
      }
      let result = try await post("state")
      let records = try XCTUnwrap(result["tasks"] as? [[String: Any]])
      XCTAssertEqual(records.compactMap { $0["shields"] as? Int }, [1, 1, 1])
      let updated = try XCTUnwrap(result["tickets"] as? [[String: Any]])
      XCTAssertEqual(updated.count, 3)
      for ticket in updated {
        let before = try XCTUnwrap(tickets.first { $0["id"] as? String == ticket["id"] as? String })
        XCTAssertNotEqual(before["validUntil"] as? String, ticket["validUntil"] as? String)
      }
    }

    @MainActor func testSlowChestCanFinishAfterDismissal() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password, arguments: ["-slowChest"])
      defer { app.terminate() }
      tab("Recompensas", in: app).tap()
      let daily = app.buttons["objective.free"]
      XCTAssertTrue(daily.waitForExistence(timeout: 8))
      daily.tap()
      let chest = app.buttons["chest.open"]
      XCTAssertTrue(chest.waitForExistence(timeout: 5))
      for _ in 0..<3 { chest.tap() }
      XCTAssertTrue(app.staticTexts["chest.waiting"].waitForExistence(timeout: 3))
      snap("Opening on slow connection", in: app)
      app.buttons["chest.close"].tap()
      XCTAssertTrue(chest.waitForNonExistence(timeout: 3))
      daily.tap()
      XCTAssertFalse(chest.exists)
      let notice = app.buttons["sync.notice"]
      XCTAssertTrue(notice.waitForExistence(timeout: 9))
      if notice.label == "Abrindo seu baú…" {
        let arrived = NSPredicate(format: "label != %@", "Abrindo seu baú…")
        await fulfillment(of: [XCTNSPredicateExpectation(predicate: arrived, object: notice)], timeout: 9)
      }
      snap("Reward after closing the window", in: app)
      let game = try await post("game")
      let objectives = try XCTUnwrap(game["objectives"] as? [[String: Any]])
      XCTAssertEqual(objectives.first { $0["id"] as? String == "opened" }?["value"] as? Int, 1)
      XCTAssertFalse(daily.exists)
    }

    @MainActor func testModifierInventoryAcrossDevices() async throws {
      let (email, password) = try await inventoryFixture()
      let created = try await post("create", [
        "kind": "api", "title": "Treinar guitarra", "rewardSeconds": 180, "dailyLimit": 2,
        "requestId": UUID().uuidString,
      ])
      let habit = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let earned = try await post("habitCheck", ["taskId": habit, "requestId": UUID().uuidString])
      let ticket = try XCTUnwrap((earned["tickets"] as? [[String: Any]])?.first?["id"] as? String)
      let app = try signIn(email: email, password: password, arguments: ["-loseShieldReplies"])
      defer { app.terminate() }
      func press(_ id: String) throws {
        let button = app.buttons[id].firstMatch
        guard button.wait(for: \.isHittable, toEqual: true, timeout: 10) else {
          snap("Missing " + id, in: app)
          XCTFail("Missing control " + id)
          throw URLError(.cannotParseResponse)
        }
        button.tap()
      }
      try press("navigation.rewards")
      let objectives = app.buttons["rewards.objectives"]
      let modifiers = app.buttons["rewards.modifiers"]
      XCTAssertTrue(app.buttons["objective.free"].waitForExistence(timeout: 8))
      XCTAssertTrue(objectives.isSelected)
      XCTAssertEqual(modifiers.value as? String, "3")
      try press("rewards.modifiers")
      let boost = app.buttons["modifier.boost5"]
      XCTAssertTrue(boost.waitForExistence(timeout: 5))
      XCTAssertEqual(modifiers.value as? String, "0")
      XCTAssertTrue(boost.label.contains("NOVO"))
      snap("Three new items on first visit", in: app)
      try press("rewards.objectives")
      try press("rewards.modifiers")
      XCTAssertFalse(boost.label.contains("NOVO"))
      let read = try await post("game")
      XCTAssertEqual((read["unseen"] as? [String: Int])?.count, 0)

      try press("modifier.boost5")
      try press("modifier.choose")
      try press("target." + habit)
      try press("modifier.activate")
      XCTAssertTrue(boost.waitForNonExistence(timeout: 8))
      let boosted = try await post("state")
      XCTAssertEqual((boosted["tasks"] as? [[String: Any]])?.first?["streakPercent"] as? Int, 5)

      // The first two responses are lost after the server has committed.
      // A retry from this sheet must find the original receipt.
      try press("modifier.shieldBronze")
      try press("modifier.choose")
      try press("target." + habit)
      try press("modifier.activate")
      XCTAssertTrue(app.staticTexts["modifier.error"].waitForExistence(timeout: 8))
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      let protected = try await post("state")
      XCTAssertEqual((protected["tasks"] as? [[String: Any]])?.first?["shields"] as? Int, 1)

      try press("modifier.convert")
      try press("modifier.choose")
      try press("target." + ticket)
      snap("Before transfer", in: app)
      try press("modifier.activate")
      XCTAssertTrue(app.staticTexts["Transferência concluída"].waitForExistence(timeout: 8))
      snap("After transfer", in: app)
      try press("modifier.done")
      try press("modifier.current200")
      XCTAssertTrue(app.staticTexts["Saldo da Ametista"].waitForExistence(timeout: 5))
      snap("Double current Amethyst balance", in: app)
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      let wallet = try await post("wallet")
      let result = try XCTUnwrap(wallet["tickets"] as? [[String: Any]])
      XCTAssertEqual(result.count, 1)
      XCTAssertEqual(result.first?["centiseconds"] as? Int, 36000)

      try press("modifier.next2")
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      try press("modifier.next3")
      XCTAssertTrue(app.staticTexts["Você já ativou outro multiplicador para amanhã."].waitForExistence(timeout: 5))
      snap("Tomorrow bonus conflict", in: app)
      let final = try await post("game")
      XCTAssertEqual(final["nextBonus"] as? Int, 2)
      XCTAssertEqual(final["inventory"] as? [String: Int], ["next3": 1, "shieldBronze": 1])
      try press("navigation.wallet")
      try press("navigation.rewards")
      XCTAssertTrue(objectives.wait(for: \.isSelected, toEqual: true, timeout: 5))

      try press("navigation.wallet")
      let bonus = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tempo bônus,'")).firstMatch
      XCTAssertTrue(bonus.wait(for: \.isHittable, toEqual: true, timeout: 6))
      bonus.tap()
      let tear = app.descendants(matching: .any).matching(
        NSPredicate(format: "label BEGINSWITH 'Rasgar bilhete'")).firstMatch
      XCTAssertTrue(tear.waitForExistence(timeout: 5))
      tear.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.1))
        .press(forDuration: 0.15, thenDragTo: tear.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.97)))
      XCTAssertTrue(tear.waitForNonExistence(timeout: 15))
      try press("bonus.pause")
      let pause = app.alerts.firstMatch.buttons["Pausar"]
      XCTAssertTrue(pause.waitForExistence(timeout: 4))
      snap("Confirm returning the unused balance", in: app)
      pause.tap()
      XCTAssertTrue(app.buttons["bonus.pause"].waitForNonExistence(timeout: 8))
      XCTAssertTrue(bonus.waitForExistence(timeout: 8))
      let after = try await post("wallet")
      let returned = try XCTUnwrap((after["tickets"] as? [[String: Any]])?.first { $0["paused"] as? Bool == true })
      let balance = try XCTUnwrap(returned["centiseconds"] as? Int)
      XCTAssertGreaterThan(balance, 0)
      XCTAssertLessThan(balance, 36000)
      snap("Paused balance on the wallet", in: app)
    }

    @MainActor func testForgeAndClaim() async throws {
      let (email, password) = try await register()
      let state = try await post(
        "create",
        [
          "kind": "api", "rewardSeconds": 180, "title": "Estudar francês", "dailyLimit": 4,
          "dailyTarget": 2,
        ])
      let records = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let task = try XCTUnwrap(records.last?["id"] as? String)
      for _ in 0..<3 {
        _ = try await post("habitCheck", ["taskId": task, "requestId": UUID().uuidString])
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }

      func press(_ id: String) throws {
        let button = app.buttons[id].firstMatch
        guard button.wait(for: \.isHittable, toEqual: true, timeout: 10) else {
          snap("Missing " + id, in: app)
          XCTFail("Missing control " + id)
          throw URLError(.cannotParseResponse)
        }
        button.tap()
      }
      snap("Wallet before merge", in: app)
      try press("wallet.forge")
      let tickets = app.buttons.matching(identifier: "forge.ticket")
      XCTAssertTrue(tickets.element(boundBy: 2).waitForExistence(timeout: 10))
      tickets.element(boundBy: 0).tap()
      XCTAssertFalse(app.buttons["forge.review"].exists)
      tickets.element(boundBy: 1).tap()
      tickets.element(boundBy: 2).tap()
      try await Task.sleep(for: .milliseconds(450))
      snap("Forge selection", in: app)
      try press("forge.review")
      XCTAssertTrue(app.staticTexts["8 min 15s"].waitForExistence(timeout: 6))
      snap("Forge arithmetic", in: app)
      try press("forge.confirm")
      try press("forge.done")
      let issued = try await post("wallet")
      let ticketsAfter = try XCTUnwrap(issued["tickets"] as? [[String: Any]])
      XCTAssertEqual(ticketsAfter.count, 1)
      XCTAssertEqual(ticketsAfter.first?["seconds"] as? Int, 495)
      try press("navigation.goals")
      try press("habit.completed")
      XCTAssertTrue(app.buttons["habit.detail." + task].waitForExistence(timeout: 4))
      try await Task.sleep(for: .milliseconds(500))
      snap("Goal and daily limit", in: app)
      let rewards = try await post("game")
      let grants = try XCTUnwrap(rewards["chests"] as? [[String: Any]])
      let stop = try XCTUnwrap(grants.first { $0["habitId"] as? String == task
        && $0["source"] as? String == "goal" }?["id"] as? String)
      try press("claim." + stop)
      for _ in 0..<3 { try press("chest.open") }
      try press("chest.done")
      XCTAssertTrue(app.buttons["claim." + stop].waitForNonExistence(timeout: 5))
      XCTAssertTrue(app.buttons["habit.detail." + task].wait(for: \.isHittable, toEqual: true, timeout: 5))
      let claimed = try await post("game")
      XCTAssertEqual((claimed["claimedHabits"] as? [String: [String]])?[task], ["goal"])
      snap("Confirmed goal chest", in: app)
      try press("navigation.rewards")
      let daily = app.buttons["objective.free"]
      XCTAssertTrue(daily.waitForExistence(timeout: 10))
      snap("Badges and rewards", in: app)
      try press("objective.free")
      snap("Before opening", in: app)
      for i in 1...3 {
        try press("chest.open")
        if i < 3 {
          try await Task.sleep(for: .milliseconds(240))
          snap("Tap \(i)", in: app)
        }
      }
      XCTAssertTrue(app.buttons["chest.done"].waitForExistence(timeout: 10))
      snap("Chest opened", in: app)
      try press("chest.done")
      let game = try await post("game")
      let pending = try XCTUnwrap(game["chests"] as? [[String: Any]])
      XCTAssertFalse(pending.contains { $0["source"] as? String == "free" })
      XCTAssertTrue(pending.contains { $0["source"] as? String == "opened" })
      try press("rewards.modifiers")
      try await Task.sleep(for: .milliseconds(500))
      snap("Inventory", in: app)
      try press("navigation.settings")
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 8))
    }
  }
#endif
