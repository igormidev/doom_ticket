#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    @MainActor func testThreeTargetsRequired() async throws {
      let (email, password) = try await inventoryFixture("DOOM_TRIPLE")
      var habits = [String]()
      // Keep an unselected ticket and habit to catch accidental bulk changes.
      for title in ["Caminhar", "Ler", "Estudar", "Meditar"] {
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
      guard ids.count == 4 else { return XCTFail("Expected four regular tickets") }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func press(_ id: String) throws {
        let button = app.buttons[id].firstMatch
        if id.hasPrefix("target.") && !button.wait(for: \.isHittable, toEqual: true, timeout: 2) {
          try reveal(button, in: app)
        }
        guard button.wait(for: \.isHittable, toEqual: true, timeout: 8) else {
          snap("Missing " + id, in: app)
          throw URLError(.cannotParseResponse)
        }
        button.tap()
      }
      try press("navigation.rewards")
      try press("rewards.modifiers")
      let activate = app.buttons["modifier.activate"]
      let back = app.buttons["modifier.back"]
      try press("modifier.shieldSilver")
      try press("modifier.choose")
      for (index, id) in habits.prefix(3).enumerated() {
        try press("target." + id)
        XCTAssertTrue(activate.wait(for: \.isEnabled, toEqual: index == 2, timeout: 3))
      }
      snap("Three habits ready for manual shield activation", in: app)
      try press("modifier.activate")
      XCTAssertTrue(activate.waitForNonExistence(timeout: 10))

      try press("modifier.extend3x48")
      XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 5))
      XCTAssertEqual(back.label, "Voltar")
      XCTAssertGreaterThan(back.frame.midY, app.frame.midY)
      XCTAssertFalse(app.sheets.firstMatch.exists)
      snap("Full screen 48 hour extension", in: app)
      try press("modifier.choose")
      let chosen = [ids[0], ids[2], ids[3]]
      let done = app.buttons["modifier.done"]
      for id in chosen.prefix(2) {
        try press("target." + id)
        XCTAssertTrue(app.buttons["target." + id].wait(for: \.isSelected, toEqual: true, timeout: 3))
      }
      XCTAssertFalse(activate.exists)
      XCTAssertFalse(done.exists)
      XCTAssertFalse(app.switches.firstMatch.exists)
      XCTAssertFalse(app.images.matching(NSPredicate(
        format: "identifier IN %@", ["circle", "checkmark.circle.fill", "square", "checkmark.square.fill"]
      )).firstMatch.exists)
      snap("Two tickets selected without checkboxes", in: app)
      let unchanged = try await post("wallet")
      let pending = try XCTUnwrap(unchanged["tickets"] as? [[String: Any]])
      XCTAssertEqual(pending.compactMap { $0["validUntil"] as? String },
                     tickets.compactMap { $0["validUntil"] as? String })

      // The third ticket starts the extension without another confirmation.
      try press("target." + chosen[2])
      try await Task.sleep(for: .milliseconds(350))
      snap("Expiry counters rolling on the three selected tickets", in: app, includeKeyboard: true)
      XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 12))
      let timers = app.descendants(matching: .any).matching(
        NSPredicate(format: "identifier BEGINSWITH 'modifier.expiry.'"))
      XCTAssertEqual(timers.count, chosen.count)
      XCTAssertEqual(Set(timers.allElementsBoundByIndex.map(\.identifier)),
                     Set(chosen.map { "modifier.expiry." + $0 }))
      XCTAssertFalse(app.buttons["target." + ids[1]].exists)
      XCTAssertFalse(activate.exists)
      snap("Three extended tickets after the counters settle", in: app)
      try press("modifier.done")
      XCTAssertTrue(done.waitForNonExistence(timeout: 5))

      let result = try await post("state")
      let records = try XCTUnwrap(result["tasks"] as? [[String: Any]])
      for id in habits {
        let record = try XCTUnwrap(records.first { $0["id"] as? String == id })
        XCTAssertEqual(record["shields"] as? Int ?? 0, id == habits.last ? 0 : 1)
      }
      let updated = try XCTUnwrap(result["tickets"] as? [[String: Any]])
      XCTAssertEqual(updated.count, tickets.count)
      let clock = ISO8601DateFormatter()
      clock.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      func expiry(_ id: String, in list: [[String: Any]]) throws -> Date {
        let deadline = try XCTUnwrap(list.first { $0["id"] as? String == id }?["validUntil"] as? String)
        return try XCTUnwrap(clock.date(from: deadline))
      }
      for id in ids {
        let before = try expiry(id, in: tickets)
        let after = try expiry(id, in: updated)
        XCTAssertEqual(after.timeIntervalSince(before), chosen.contains(id) ? 48 * 3600 : 0,
                       accuracy: 0.001, "Unexpected extension on ticket " + id)
      }
    }

    @MainActor private func startDailyChest(in app: XCUIApplication) -> XCUIElement {
      tab("Recompensas", in: app).tap()
      let daily = app.buttons["objective.free"]
      XCTAssertTrue(daily.wait(for: \.isHittable, toEqual: true, timeout: 8))
      daily.tap()
      let chest = app.buttons["chest.open"]
      XCTAssertTrue(chest.wait(for: \.isHittable, toEqual: true, timeout: 5))
      return chest
    }

    private func openedCount(_ game: [String: Any]) throws -> Int {
      let objectives = try XCTUnwrap(game["objectives"] as? [[String: Any]])
      return try XCTUnwrap(objectives.first { $0["id"] as? String == "opened" }?["value"] as? Int)
    }

    private func waitForDailyCredit() async throws {
      let deadline = ContinuousClock.now + .seconds(16)
      while true {
        let game = try await post("game")
        let count = try openedCount(game)
        if count > 0 || ContinuousClock.now >= deadline {
          XCTAssertEqual(count, 1)
          let remaining = try XCTUnwrap(game["chests"] as? [[String: Any]])
          XCTAssertFalse(remaining.contains { $0["source"] as? String == "free" })
          return
        }
        try await Task.sleep(for: .milliseconds(750))
      }
    }

    @MainActor func testChestRevealsBeforeSlowCredit() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password, arguments: ["-slowChest"])
      defer { app.terminate() }
      let chest = startDailyChest(in: app)
      let done = app.buttons["chest.done"]
      XCTAssertEqual(chest.frame.width, app.frame.width, accuracy: 2)
      XCTAssertEqual(chest.frame.height, app.frame.height, accuracy: 2)
      XCTAssertFalse(app.buttons["chest.close"].exists)
      XCTAssertFalse(app.activityIndicators.firstMatch.exists)
      let corners = [
        CGVector(dx: 0.1, dy: 0.12), CGVector(dx: 0.9, dy: 0.12),
        CGVector(dx: 0.1, dy: 0.88), CGVector(dx: 0.9, dy: 0.88),
      ]
      for corner in corners {
        XCTAssertFalse(done.exists)
        app.coordinate(withNormalizedOffset: corner).tap()
      }
      XCTAssertFalse(app.staticTexts["chest.waiting"].exists)
      XCTAssertFalse(app.activityIndicators.firstMatch.exists)
      XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 4))
      let beforeCredit = try await post("game")
      XCTAssertEqual(try openedCount(beforeCredit), 0)
      snap("Revealed before credit", in: app)
      done.tap()
      XCTAssertTrue(done.waitForNonExistence(timeout: 3))
      try await waitForDailyCredit()
      XCTAssertTrue(app.buttons["objective.free"].waitForNonExistence(timeout: 5))
      snap("Reward credited after dismissal", in: app)
    }

    @MainActor func testFastKnocksBeforeDelayedPreview() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password, arguments: ["-slowPreview"])
      defer { app.terminate() }
      let chest = startDailyChest(in: app)
      chest.tap(withNumberOfTaps: 6, numberOfTouches: 1)
      let done = app.buttons["chest.done"]
      XCTAssertFalse(done.exists)
      XCTAssertFalse(app.activityIndicators.firstMatch.exists)
      XCTAssertFalse(app.buttons["chest.close"].exists)
      snap("Lid open before delayed result", in: app)
      XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 12))
      done.tap()
      XCTAssertTrue(done.waitForNonExistence(timeout: 3))
      try await waitForDailyCredit()
    }

    @MainActor func testChestResumes() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let before = try await post("game")
      let grants = try XCTUnwrap(before["chests"] as? [[String: Any]])
      let id = try XCTUnwrap(grants.first { $0["source"] as? String == "free" }?["id"] as? String)
      let prepared = try await post("prepareChest", ["id": id, "requestId": UUID().uuidString])
      let item = try XCTUnwrap(prepared["item"] as? String)
      let chest = startDailyChest(in: app)
      chest.tap()
      // The original credit has committed. A new opening request would now fail.
      try await waitForDailyCredit()
      snap("Interrupted after one tap", in: app)
      app.terminate()
      app.launch()
      XCTAssertTrue(chest.wait(for: \.isHittable, toEqual: true, timeout: 12))
      snap("Restored after one tap", in: app)
      let done = app.buttons["chest.done"]
      for _ in 0..<3 {
        XCTAssertFalse(done.exists)
        chest.tap()
      }
      XCTAssertTrue(done.waitForExistence(timeout: 5))
      XCTAssertTrue(app.staticTexts["chest.prize." + item].exists)
      snap("Restored reward", in: app)
      done.tap()
      XCTAssertTrue(done.waitForNonExistence(timeout: 3))
      let after = try await post("game")
      XCTAssertEqual(try openedCount(after), 1)
      if item.hasPrefix("ticket") {
        let minutes = try XCTUnwrap(Int(item.dropFirst("ticket".count)))
        let wallet = try await post("wallet")
        let tickets = try XCTUnwrap(wallet["tickets"] as? [[String: Any]])
        XCTAssertEqual(tickets.compactMap { $0["seconds"] as? Int }, [minutes * 60])
      } else {
        XCTAssertEqual(after["inventory"] as? [String: Int], [item: 1])
      }
    }

    @MainActor func testRewardsKeepBadge() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password, arguments: ["-slowGameRefresh"])
      defer { app.terminate() }
      let rewards = tab("Recompensas", in: app)
      let initial = try await post("game")
      let count = try XCTUnwrap(initial["chests"] as? [[String: Any]]).count
      XCTAssertGreaterThan(count, 0)
      func badge(_ number: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(
          format: "identifier == %@ AND value == %@", "navigation.rewards", "\(number) notificações"
        )).firstMatch
      }
      XCTAssertTrue(badge(count).waitForExistence(timeout: 8))
      rewards.tap()
      let daily = app.buttons["objective.free"]
      XCTAssertTrue(daily.waitForExistence(timeout: 5))
      XCTAssertTrue(badge(count).exists)
      snap("Cached reward count", in: app)
      tab("Bilhetes", in: app).tap()
      XCTAssertTrue(badge(count).exists)
      // Earn a new badge on a second device while the phone still has the old count.
      let changed = try await post("gameEvent", ["insights": true])
      let next = try XCTUnwrap(changed["chests"] as? [[String: Any]]).count
      XCTAssertGreaterThan(next, count)
      rewards.tap()
      XCTAssertTrue(rewards.wait(for: \.isSelected, toEqual: true, timeout: 4))
      XCTAssertTrue(badge(count).exists)
      snap("Old count while refreshing", in: app)
      XCTAssertTrue(badge(next).waitForExistence(timeout: 14))
      snap("New count after refreshing", in: app)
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
      let app = try signIn(email: email, password: password, arguments: ["-loseModifierReplies"])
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
      let back = app.buttons["modifier.back"]
      func openModifier(_ name: String) throws {
        try press("modifier." + name)
        XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 5))
        XCTAssertEqual(back.label, "Voltar")
        XCTAssertGreaterThan(back.frame.midY, app.frame.midY)
        XCTAssertFalse(app.sheets.firstMatch.exists)
        XCTAssertFalse(app.buttons["Cancelar"].exists)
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
      snap("Modifier icons without card backgrounds and three new items", in: app)
      try press("rewards.objectives")
      try press("rewards.modifiers")
      XCTAssertFalse(boost.label.contains("NOVO"))
      let read = try await post("game")
      XCTAssertEqual((read["unseen"] as? [String: Int])?.count, 0)

      try openModifier("boost5")
      snap("Full screen streak boost details", in: app)
      try press("modifier.back")
      XCTAssertTrue(boost.wait(for: \.isHittable, toEqual: true, timeout: 5))
      try openModifier("boost5")
      try press("modifier.choose")
      try press("target." + habit)
      try press("modifier.activate")
      XCTAssertTrue(back.waitForNonExistence(timeout: 8))
      XCTAssertTrue(boost.waitForNonExistence(timeout: 8))
      let boosted = try await post("state")
      XCTAssertEqual((boosted["tasks"] as? [[String: Any]])?.first?["streakPercent"] as? Int, 5)

      // The first two responses are lost after the server has committed.
      // A retry from this screen must find the original receipt.
      try openModifier("shieldBronze")
      try press("modifier.choose")
      try press("target." + habit)
      try press("modifier.activate")
      XCTAssertTrue(app.staticTexts["modifier.error"].waitForExistence(timeout: 8))
      // Both responses were lost. The server has consumed the only shield.
      let synced = try await post("game")
      XCTAssertNil((synced["inventory"] as? [String: Int])?["shieldBronze"])
      snap("Shield confirmation after lost responses", in: app)
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      let protected = try await post("state")
      XCTAssertEqual((protected["tasks"] as? [[String: Any]])?.first?["shields"] as? Int, 1)

      try openModifier("convert")
      try press("modifier.choose")
      try press("target." + ticket)
      snap("Before transfer", in: app)
      try press("modifier.activate")
      XCTAssertTrue(app.staticTexts["Transferência concluída"].waitForExistence(timeout: 8))
      snap("After transfer", in: app)
      try press("modifier.done")
      try openModifier("current200")
      XCTAssertTrue(app.staticTexts["Saldo da Ametista"].waitForExistence(timeout: 5))
      snap("Double current Amethyst balance", in: app)
      try press("modifier.activate")
      XCTAssertTrue(app.staticTexts["modifier.error"].waitForExistence(timeout: 8))
      XCUIDevice.shared.press(.home)
      app.activate()
      let retry = app.buttons["modifier.activate"]
      XCTAssertTrue(retry.wait(for: \.isHittable, toEqual: true, timeout: 8))
      XCTAssertEqual(retry.label, "Tentar de novo")
      try await Task.sleep(for: .seconds(1))
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      let wallet = try await post("wallet")
      let result = try XCTUnwrap(wallet["tickets"] as? [[String: Any]])
      XCTAssertEqual(result.count, 1)
      XCTAssertEqual(result.first?["centiseconds"] as? Int, 36000)

      try openModifier("next2")
      try press("modifier.activate")
      XCTAssertTrue(app.buttons["modifier.activate"].waitForNonExistence(timeout: 8))
      try press("modifier.next3")
      XCTAssertTrue(app.staticTexts["Você já ativou outro multiplicador para amanhã."].waitForExistence(timeout: 5))
      snap("Tomorrow bonus conflict", in: app)
      let final = try await post("game")
      XCTAssertEqual(final["nextBonus"] as? Int, 2)
      XCTAssertEqual(final["inventory"] as? [String: Int], ["current200": 1, "next3": 1])
      try press("navigation.wallet")
      try press("navigation.rewards")
      XCTAssertTrue(objectives.wait(for: \.isSelected, toEqual: true, timeout: 5))

      try press("navigation.wallet")
      let bonus = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tempo bônus,'")).firstMatch
      XCTAssertTrue(bonus.wait(for: \.isHittable, toEqual: true, timeout: 6))
      bonus.tap()
      let tear = try readyToTear(in: app)
      dragAcrossTicket(tear)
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
      let milestone = "habit.chest." + task + ".goal.2"
      let tip = app.staticTexts["habit.chest.info"]
      func hasStatus(_ value: String) -> Bool {
        let match = NSPredicate(format: "identifier == %@ AND value == %@", milestone, value)
        return app.buttons.matching(match).firstMatch.waitForExistence(timeout: 8)
      }
      XCTAssertTrue(hasStatus("Pronto para abrir"))
      try press(milestone)
      XCTAssertTrue(app.buttons["chest.open"].wait(for: \.isHittable, toEqual: true, timeout: 5))
      XCTAssertFalse(tip.exists)
      XCTAssertFalse(app.navigationBars["Estudar francês"].exists)
      snap("Pending chest opens directly from a habit", in: app)
      for _ in 0..<4 { try press("chest.open") }
      try press("chest.done")
      XCTAssertTrue(hasStatus("Baú resgatado"))
      let claimed = try await post("game")
      XCTAssertEqual((claimed["claimedHabits"] as? [String: [String]])?[task], ["goal"])
      let outstanding = try XCTUnwrap(claimed["chests"] as? [[String: Any]])
      XCTAssertFalse(outstanding.contains { $0["id"] as? String == stop })
      try press(milestone)
      XCTAssertTrue(tip.waitForExistence(timeout: 4))
      XCTAssertTrue(tip.label.contains("Hoje você fez 3."))
      XCTAssertFalse(app.buttons["chest.open"].exists)
      snap("Collected chest shows a single tip", in: app)
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.89)).tap()
      XCTAssertTrue(tip.waitForNonExistence(timeout: 4))
      try press("navigation.rewards")
      XCTAssertFalse(app.buttons["claim." + stop].exists)
      let daily = app.buttons["objective.free"]
      for _ in 0..<5 {
        if daily.exists && daily.isHittable && daily.frame.midY > 200 { break }
        app.swipeDown()
      }
      XCTAssertTrue(daily.waitForExistence(timeout: 10))
      snap("Badges and rewards", in: app)
      try press("objective.free")
      XCTAssertTrue(app.buttons["chest.open"].wait(for: \.isHittable, toEqual: true, timeout: 5))
      try await Task.sleep(for: .milliseconds(850))
      snap("Chest 0", in: app)
      for i in 1...4 {
        try press("chest.open")
        if i < 4 {
          try await Task.sleep(for: .milliseconds(300))
          XCTAssertFalse(app.buttons["chest.done"].exists)
          snap("Chest \(i)", in: app)
        }
      }
      XCTAssertTrue(app.buttons["chest.done"].waitForExistence(timeout: 10))
      snap("Chest 4", in: app)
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
