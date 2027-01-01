#if targetEnvironment(simulator)
  import XCTest

  extension WalletTests {
    // A ticket earned by the habit can have the same accessible title.
    @MainActor func habitDetail(_ title: String, in app: XCUIApplication) -> XCUIElement {
      app.buttons.matching(
        NSPredicate(format: "identifier BEGINSWITH 'habit.detail.' AND label CONTAINS %@", title)
      ).firstMatch
    }

    @MainActor private func checkHabitPopover(
      _ button: String, info: String, contains expected: [String], status: String? = nil,
      snapName: String, in app: XCUIApplication
    ) {
      let control = app.buttons[button]
      XCTAssertTrue(control.wait(for: \.isHittable, toEqual: true, timeout: 5))
      control.tap()
      let message = app.staticTexts[info]
      XCTAssertTrue(message.waitForExistence(timeout: 4))
      for text in expected { XCTAssertTrue(message.label.contains(text), message.label) }
      if let status {
        let indicator = app.descendants(matching: .any).matching(identifier: "habit.day.status").firstMatch
        XCTAssertTrue(indicator.wait(for: \.label, toEqual: status, timeout: 3))
      }
      if info == "habit.streak.info" {
        let cap = app.staticTexts["habit.streak.cap"]
        XCTAssertTrue(cap.label.contains("aumentadores de porcentagem"))
        XCTAssertTrue(cap.label.contains("21%"))
        XCTAssertLessThan(cap.frame.maxY, message.frame.minY)
      }
      snap(snapName, in: app)
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.89)).tap()
      XCTAssertTrue(message.waitForNonExistence(timeout: 4))
    }

    @MainActor func testHabitHistoryGrowsFromCreation() throws {
      let app = XCUIApplication()
      app.launchArguments = ["-language", "pt-BR", "-habitHistory"]
      app.launch()
      defer { app.terminate() }
      let days = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "habit.day."))
      let fresh = app.buttons["habit.detail.Novo"]
      XCTAssertTrue(fresh.waitForExistence(timeout: 7))
      snap("Recent habit circles", in: app)
      fresh.tap()
      let today = app.buttons["habit.day.2026-11-30"]
      XCTAssertTrue(today.waitForExistence(timeout: 6))
      XCTAssertEqual(days.count, 1)
      XCTAssertEqual(today.value as? String, "Sem registro")
      snap("First day", in: app)
      dismissHabit(in: app)

      app.buttons["habit.detail.Leitura"].tap()
      let first = app.buttons["habit.day.2026-11-01"]
      XCTAssertTrue(first.waitForExistence(timeout: 6))
      try reveal(today, in: app)
      XCTAssertEqual(days.count, 30)
      XCTAssertEqual(today.value as? String, "1 conclusão")
      let day = app.buttons["habit.day.2026-11-23"]
      day.tap()
      XCTAssertTrue(day.isSelected)
      XCTAssertTrue(app.staticTexts["5 conclusões"].exists)
      snap("Thirty days", in: app)
      dismissHabit(in: app)
    }

    @MainActor func testTicketChoicesAndConcurrentLimits() async throws {
      let (email, password) = try await register()
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let name = "Praticar violão"
      tab("Hábitos", in: app).tap()
      app.buttons["habit.create"].firstMatch.tap()
      func tap(_ id: String, up: Bool = false, afterTyping: Bool = false) throws {
        let button = app.buttons[id]
        try reveal(button, in: app, afterTyping: afterTyping, towardTop: up)
        button.tap()
      }
      let dialog = app.alerts.firstMatch
      func setQuota(_ period: String, to number: Int) throws {
        try tap("habit.\(period).toggle")
        let count = app.buttons["habit.\(period).value"]
        try tap("habit.\(period).value")
        XCTAssertTrue(dialog.waitForExistence(timeout: 4))
        let input = dialog.textFields.firstMatch
        input.tap()
        input.typeText(String(number))
        XCTAssertEqual(input.value as? String, String(number))
        let save = dialog.buttons["Salvar"]
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        snap("Confirm \(period) quota", in: app)
        save.tap()
        XCTAssertTrue(dialog.waitForNonExistence(timeout: 3))
        XCTAssertTrue(count.wait(for: \.label, toEqual: "\(number) vezes", timeout: 4))
      }
      try tap("method.api")
      try tap("habit.icon")
      let search = app.textFields["habit.icon.search"]
      XCTAssertTrue(search.waitForExistence(timeout: 4))
      search.tap()
      search.typeText("violao")
      let guitar = app.buttons["habit.icon.guitars.fill"]
      XCTAssertTrue(guitar.waitForExistence(timeout: 4))
      XCTAssertFalse(app.buttons["habit.icon.trash.fill"].exists)
      snap("Habit icon search", in: app)
      guitar.tap()
      XCTAssertTrue(search.waitForNonExistence(timeout: 4))
      let field = app.textFields["task.title"]
      XCTAssertTrue(field.waitForExistence(timeout: 4))
      field.tap()
      field.typeText(name)
      try tap("task.next", afterTyping: true)
      try tap("mode.fixed")
      XCTAssertFalse(app.pickerWheels.firstMatch.exists)
      let metals = [180, 300, 600, 900, 1800]
      func checkTickets() {
        XCTAssertTrue(app.navigationBars["Recompensa"].waitForExistence(timeout: 5))
        for value in metals {
          XCTAssertTrue(app.buttons["reward.ticket.\(value)"].waitForExistence(timeout: 3))
        }
        XCTAssertFalse(app.sliders["daily.limit"].exists)
      }
      checkTickets()
      snap("Five ticket metals", in: app)
      try tap("reward.ticket.600")
      try checkFrequency(in: app)
      try tap("task.back")
      checkTickets()
      XCTAssertEqual(metals.filter { app.buttons["reward.ticket.\($0)"].isSelected }, [600])
      try tap("reward.ticket.180")
      try checkFrequency(in: app)
      let daily = app.buttons["habit.daily.toggle"]
      XCTAssertFalse(daily.exists)
      let slider = app.sliders["daily.limit"]
      slider.adjust(toNormalizedSliderPosition: 1)
      let amount = app.buttons["daily.value"]
      XCTAssertTrue(amount.wait(for: \.label, toEqual: "10 bilhetes", timeout: 4))
      amount.tap()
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
      try setQuota("daily", to: 4)
      snap("Daily quota without tickets", in: app)
      try tap("daily.value", up: true)
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("2")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(amount.wait(for: \.label, toEqual: "2 bilhetes", timeout: 4))
      XCTAssertTrue(daily.waitForNonExistence(timeout: 4))
      try reveal(app.buttons["habit.weekday.1"], in: app)
      snap("Daily ticks and weekday alignment", in: app)
      let target = app.buttons["habit.target.toggle"]
      try reveal(target, in: app)
      target.tap()
      XCTAssertTrue(app.buttons["habit.target.value"].waitForExistence(timeout: 4))
      try setQuota("weekly", to: 3)
      try setQuota("monthly", to: 5)
      try reveal(app.buttons["task.next"], in: app)
      XCTAssertEqual(app.buttons["task.next"].label, "Criar hábito")
      snap("Concurrent completion limits", in: app)
      try tap("task.next")
      let row = habitDetail(name, in: app)
      guard row.waitForExistence(timeout: 12) else { return XCTFail("Missing saved habit") }

      func saved() async throws -> [String: Any] {
        let state = try await post("state")
        return try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      }
      let created = try await saved()
      XCTAssertEqual(created["icon"] as? String, "guitars.fill")
      for (key, n) in ["rewardSeconds": 180, "dailyTarget": 1, "dailyLimit": 2, "dailyQuota": 0, "weeklyQuota": 3, "monthlyQuota": 5] {
        XCTAssertEqual(created[key] as? Int, n, key)
      }
      row.tap()
      try tap("task.edit")
      try tap("habit.icon")
      try tap("habit.icon.default")
      try tap("habit.target.value")
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("2")
      dialog.buttons["Salvar"].tap()
      try reveal(app.buttons["habit.weekly.toggle"], in: app)
      XCTAssertFalse(daily.exists)
      try tap("habit.weekly.toggle")
      try tap("task.save")
      XCTAssertTrue(app.buttons["task.save"].waitForNonExistence(timeout: 12))
      try tap("Editar recompensa")
      try tap("reward.ticket.300")
      try tap("reward.save")
      XCTAssertTrue(app.buttons["Cancelar alteração"].waitForExistence(timeout: 10))
      let edited = try await saved()
      XCTAssertNil(edited["icon"] as? String)
      XCTAssertEqual(edited["dailyLimit"] as? Int, 2)
      XCTAssertEqual(edited["dailyTarget"] as? Int, 2)
      XCTAssertEqual(edited["dailyQuota"] as? Int, 0)
      XCTAssertEqual(edited["weeklyQuota"] as? Int, 0)
      XCTAssertEqual(edited["monthlyQuota"] as? Int, 5)
      XCTAssertEqual(edited["rewardSeconds"] as? Int, 180)
      XCTAssertEqual((edited["pending"] as? [String: Any])?["rewardSeconds"] as? Int, 300)
      dismissHabit(in: app)
      tab("Ajustes", in: app).tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

    @MainActor func testEditHabitDailyAndWeeklyLimits() async throws {
      let (email, password) = try await register()
      let created = try await post("create", [
        "kind": "photo", "title": "Ler", "question": "O livro está aberto?",
        "rewardSeconds": 180, "dailyLimit": 1, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      func tap(_ name: String, towardTop: Bool = false) throws {
        let button = app.buttons[name]
        try reveal(button, in: app, towardTop: towardTop)
        button.tap()
      }
      func number(_ field: String, _ value: Int) throws {
        try tap(field, towardTop: field == "daily.value")
        let dialog = app.alerts.firstMatch
        XCTAssertTrue(dialog.waitForExistence(timeout: 4))
        dialog.textFields.firstMatch.typeText(String(value))
        dialog.buttons["Salvar"].tap()
        XCTAssertTrue(dialog.waitForNonExistence(timeout: 4))
      }
      func save() async throws -> [String: Any] {
        try tap("task.save")
        XCTAssertTrue(app.buttons["task.save"].waitForNonExistence(timeout: 12))
        let state = try await post("state")
        return try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      }
      tab("Hábitos", in: app).tap()
      try tap("habit.detail." + id)
      try tap("task.edit")
      try number("daily.value", 3)
      try tap("habit.target.toggle")
      try number("habit.target.value", 2)
      snap("Photo target and daily limit", in: app)
      try tap("habit.weekly.toggle")
      try number("habit.weekly.value", 5)
      snap("Weekly limit in habit editor", in: app)
      let edited = try await save()
      XCTAssertEqual(edited["dailyLimit"] as? Int, 3)
      XCTAssertEqual(edited["dailyTarget"] as? Int, 2)
      XCTAssertEqual(edited["weeklyQuota"] as? Int, 5)
      XCTAssertEqual(edited["rewardSeconds"] as? Int, 180)
      try tap("task.edit")
      XCTAssertTrue(app.buttons["daily.value"].wait(for: \.label, toEqual: "3 bilhetes", timeout: 6))
      try number("daily.value", 0)
      try tap("habit.target.toggle")
      let submit = app.buttons["task.save"]
      try reveal(submit, in: app)
      XCTAssertFalse(submit.isEnabled, "A weekly quota alone does not supply a daily milestone")
      try tap("habit.target.toggle", towardTop: true)
      try tap("habit.weekly.toggle")
      let targetOnly = try await save()
      XCTAssertEqual(targetOnly["dailyLimit"] as? Int, 0)
      XCTAssertEqual(targetOnly["dailyQuota"] as? Int, 0)
      XCTAssertEqual(targetOnly["weeklyQuota"] as? Int, 0)
      XCTAssertEqual(targetOnly["dailyTarget"] as? Int, 2)
      dismissHabit(in: app)
      let chest = "habit.chest." + id
      XCTAssertTrue(app.buttons[chest + ".goal.2"].waitForExistence(timeout: 5))
      XCTAssertFalse(app.buttons.matching(
        NSPredicate(format: "identifier BEGINSWITH %@", chest + ".limit.")).firstMatch.exists)
      snap("Daily target without a limit", in: app)
    }

    @MainActor func testExistingDailyQuotaRemainsEditable() async throws {
      let (email, password) = try await register()
      let title = "Treinar acordes"
      let created = try await post("create", [
        "kind": "api", "title": title, "rewardSeconds": 180, "dailyLimit": 1,
        "dailyQuota": 3, "weeklyQuota": 5, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Hábitos", in: app).tap()
      let row = app.buttons["habit.detail." + id]
      guard row.waitForExistence(timeout: 8) else { return XCTFail("Missing API habit") }
      row.tap()
      func tap(_ id: String) throws {
        let button = app.buttons[id]
        try reveal(button, in: app)
        button.tap()
      }
      try tap("task.edit")
      let count = app.buttons["habit.daily.value"]
      try reveal(count, in: app)
      XCTAssertEqual(count.label, "3 vezes")
      try tap("habit.daily.value")
      let dialog = app.alerts.firstMatch
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("7")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(count.wait(for: \.label, toEqual: "7 vezes", timeout: 4))
      try tap("habit.daily.toggle")
      try tap("habit.monthly.toggle")
      try tap("habit.monthly.value")
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("5")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(app.buttons["habit.monthly.value"].wait(for: \.label, toEqual: "5 vezes", timeout: 4))
      try tap("task.save")
      XCTAssertTrue(app.buttons["task.save"].waitForNonExistence(timeout: 12))
      let state = try await post("state")
      let saved = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(saved["dailyLimit"] as? Int, 1)
      XCTAssertEqual(saved["dailyQuota"] as? Int, 0)
      XCTAssertEqual(saved["weeklyQuota"] as? Int, 5)
      XCTAssertEqual(saved["monthlyQuota"] as? Int, 5)
      try tap("task.edit")
      try reveal(app.buttons["habit.weekly.toggle"], in: app)
      XCTAssertFalse(app.buttons["habit.daily.toggle"].exists)
    }

    @MainActor func testExtraRegistrationAfterTarget() async throws {
      let (email, password) = try await register()
      let title = "Pausa para leitura"
      let created = try await post("create", [
        "kind": "api", "title": title, "description": "Ler um capítulo antes do café.",
        "rewardSeconds": 300, "dailyLimit": 3, "dailyTarget": 2, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Hábitos", in: app).tap()
      let row = app.buttons["habit.detail." + id]
      let met = app.buttons["habit.completed"]
      let log = app.buttons["habit.check"]
      func checkMilestones(_ expected: [String]) async throws {
        let game = try await post("game")
        let grants = try XCTUnwrap(game["chests"] as? [[String: Any]])
        let sources = grants.filter { $0["habitId"] as? String == id }.compactMap { $0["source"] as? String }
        XCTAssertEqual(sources.sorted(), expected)
      }
      for n in 1...2 {
        XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 10))
        XCTAssertFalse(met.exists)
        if n == 1 {
          checkHabitPopover(
            "habit.flame." + id, info: "habit.streak.info",
            contains: ["Bônus atual de 0%."], status: "Sem registro hoje",
            snapName: "Flame before the first check-in", in: app)
        } else {
          snap("Ticket with one check-in", in: app)
          for (suffix, hint) in [("goal.2", "2 registros"), ("limit.3", "3 registros"), ("streak.6", "6% de ofensiva")] {
            checkHabitPopover(
              "habit.chest." + id + "." + suffix, info: "habit.chest.info",
              contains: [hint, suffix == "streak.6" ? "Seu bônus atual" : "Hoje você fez 1."],
              snapName: "Milestone " + suffix, in: app)
            XCTAssertFalse(app.buttons["chest.open"].exists)
            XCTAssertFalse(app.navigationBars[title].exists)
          }
          checkHabitPopover(
            "habit.progress." + id, info: "habit.progress.info",
            contains: ["Você fez 1 dos 3 registros permitidos hoje. Sua meta diária é 2."],
            status: "Em andamento", snapName: "Daily limit and goal", in: app)
          try await checkMilestones([])
        }
        row.tap()
        try reveal(log, in: app)
        log.tap()
        XCTAssertTrue(log.waitForNonExistence(timeout: 12))
      }
      XCTAssertTrue(met.wait(for: \.isHittable, toEqual: true, timeout: 8))
      XCTAssertTrue(met.label.contains("Metas batidas"))
      XCTAssertFalse(row.exists)
      met.tap()
      XCTAssertTrue(row.waitForExistence(timeout: 6))
      try await checkMilestones(["goal"])
      checkHabitPopover(
        "habit.flame." + id, info: "habit.streak.info",
        contains: ["Amanhã o bônus sobe para 1%."], status: "Meta atingida",
        snapName: "Target met with room for another registration", in: app)
      row.tap()
      try reveal(log, in: app)
      XCTAssertTrue(log.isEnabled)
      log.tap()
      XCTAssertTrue(log.waitForNonExistence(timeout: 12))
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 10))
      checkHabitPopover(
        "habit.flame." + id, info: "habit.streak.info",
        contains: ["Amanhã o bônus sobe para 1%."], status: "Limite atingido",
        snapName: "Final daily milestone reached", in: app)
      row.tap()
      XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
      XCTAssertFalse(log.exists)
      let state = try await post("state")
      let saved = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(saved["dailyTargetProgress"] as? Int, 3)
      XCTAssertEqual(saved["canRecord"] as? Bool, false)
      XCTAssertEqual((state["tickets"] as? [[String: Any]])?.count, 3)
      try await checkMilestones(["goal", "limit"])
    }

    @MainActor func testTimedTargetKeepsVerifiedMinutes() async throws {
      let (email, password) = try await register()
      let title = "Praticar violão"
      let created = try await post("create", [
        "kind": "api", "title": title, "unitSeconds": 60, "rewardSeconds": 30,
        "dailyLimit": 5400, "dailyTarget": 2700, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      _ = try await post("habitCheck", [
        "taskId": id, "seconds": 2700, "requestId": UUID().uuidString,
      ])
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Hábitos", in: app).tap()
      let met = app.buttons["habit.completed"]
      XCTAssertTrue(met.wait(for: \.isHittable, toEqual: true, timeout: 10))
      met.tap()
      let row = app.buttons["habit.detail." + id]
      XCTAssertTrue(row.waitForExistence(timeout: 6))
      snap("Activity target reached with reward remaining", in: app)
      checkHabitPopover(
        "habit.chest." + id + ".limit.10800", info: "habit.chest.info",
        contains: ["180 min de atividade", "Hoje você registrou 45 min."],
        snapName: "Timed chest requirement", in: app)
      checkHabitPopover(
        "habit.progress." + id, info: "habit.progress.info",
        contains: ["Você registrou 45 min hoje.", "180 min de atividade.", "Sua meta diária é 45 min."],
        snapName: "Timed progress and reward cap", in: app)
      row.tap()
      try reveal(app.buttons["habit.check"], in: app)
      XCTAssertTrue(app.buttons["habit.check"].isEnabled)
      let edit = app.buttons["task.edit"]
      try reveal(edit, in: app)
      edit.tap()
      let budget = app.buttons["daily.value"]
      XCTAssertTrue(budget.wait(for: \.label, toEqual: "90 min", timeout: 5))
      budget.tap()
      let dialog = app.alerts.firstMatch
      XCTAssertTrue(dialog.waitForExistence(timeout: 4))
      dialog.textFields.firstMatch.typeText("60")
      dialog.buttons["Salvar"].tap()
      XCTAssertTrue(dialog.waitForNonExistence(timeout: 4))
      XCTAssertTrue(budget.wait(for: \.label, toEqual: "60 min", timeout: 5))
      let hint = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '120 min de atividade'")).firstMatch
      XCTAssertTrue(hint.waitForExistence(timeout: 5))
      snap("Timed daily budget and activity goal", in: app)
      let save = app.buttons["task.save"]
      try reveal(save, in: app)
      save.tap()
      XCTAssertTrue(save.waitForNonExistence(timeout: 12))
      let update = try await post("state")
      let updated = try XCTUnwrap((update["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(updated["dailyLimit"] as? Int, 3600)
      XCTAssertEqual(updated["dailyTarget"] as? Int, 2700)
      XCTAssertEqual(updated["rewardSeconds"] as? Int, 30)
      XCTAssertEqual(updated["unitSeconds"] as? Int, 60)
      for key in ["task.edit", "habit.target.toggle", "task.save"] {
        let button = app.buttons[key]
        try reveal(button, in: app)
        button.tap()
      }
      XCTAssertTrue(app.buttons["task.save"].waitForNonExistence(timeout: 12))
      let state = try await post("state")
      let saved = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      XCTAssertNil(saved["dailyTarget"] as? Int)
      XCTAssertEqual(saved["dailyTargetProgress"] as? Int, 2700)
      XCTAssertEqual(saved["done"] as? Int, 1350)
      XCTAssertEqual(saved["dailyLimit"] as? Int, 3600)
    }

    @MainActor func testUsageAfterQuotaKeepsStreakAtRest() async throws {
      let (email, password) = try await register()
      // Use the account's civil day, regardless of the simulator's time zone.
      let page = try await post("plannerToday")
      let today = try XCTUnwrap(page["today"] as? String)
      let format = Date.ISO8601FormatStyle().year().month().day()
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = .gmt
      let date = try format.parse(today)
      let yesterday = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: date))
      let monday = calendar.component(.weekday, from: date) == 2
      try XCTSkipIf(monday && calendar.component(.day, from: date) == 1,
                    "Yesterday belongs to both a different week and a different month")
      let quota = monday ? "monthlyQuota" : "weeklyQuota"
      let created = try await post("create", [
        "kind": "usage", "title": "Tempo de leitura", "apps": ["mac": ["org.example.reader"]],
        "unitSeconds": 60, "rewardSeconds": 30, "dailyLimit": 600, "dailyTarget": 60,
        quota: 1, "requestId": UUID().uuidString,
      ])
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      _ = try await post("usage", ["taskId": id, "day": format.format(yesterday), "seconds": 60])
      let reported = try await post("usage", ["taskId": id, "day": today, "seconds": 120])
      let habit = try XCTUnwrap((reported["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(habit["quotaRest"] as? Bool, true)
      XCTAssertEqual(habit["availableToday"] as? Bool, false)
      XCTAssertEqual(habit["progressSeconds"] as? Int, 120)
      XCTAssertEqual(habit["dailyTargetProgress"] as? Int, 0)
      XCTAssertEqual(habit["dailyTargetReached"] as? Bool, false)

      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      tab("Hábitos", in: app).tap()
      let other = app.buttons["habit.other"]
      XCTAssertTrue(other.wait(for: \.isHittable, toEqual: true, timeout: 10))
      let row = app.buttons["habit.detail." + id]
      XCTAssertFalse(row.exists)
      XCTAssertFalse(app.buttons["habit.completed"].exists)
      other.tap()
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 6))
      let explanation = "Você já tinha atingido o limite. A ofensiva e os escudos continuam iguais."
      checkHabitPopover(
        "habit.flame." + id, info: "habit.streak.info",
        contains: ["Dia ", "da ofensiva. Bônus atual de ", "%.", explanation],
        status: "Dia de descanso", snapName: "Streak on a day off", in: app)
      row.tap()
      let bonus = app.descendants(matching: .any).matching(identifier: "habit.bonus").firstMatch
      XCTAssertTrue(bonus.waitForExistence(timeout: 6))
      XCTAssertTrue(bonus.label.contains(explanation))
      snap("Streak protected after a previous day's quota", in: app)
    }

    @MainActor func testManualHabitReachesWeeklyQuota() async throws {
      let (email, password) = try await register()
      let title = "Treino de força"
      // The daily limit remains open, so only the weekly quota can hide this row.
      let created = try await post("create", [
        "kind": "api", "title": title, "rewardSeconds": 45, "dailyLimit": 3,
        "period": "week", "quota": 2, "requestId": UUID().uuidString,
      ])
      let tasks = try XCTUnwrap(created["tasks"] as? [[String: Any]])
      let id = try XCTUnwrap(tasks.first?["id"] as? String)
      let day = try XCTUnwrap(tasks.first?["historyDay"] as? String)
      XCTAssertEqual(tasks.first?["hasHistory"] as? Bool, false)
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
      let row = app.buttons["habit.detail." + id]
      guard row.waitForExistence(timeout: 8) else { return XCTFail("Missing active habit") }
      snap("Weekly habit due today", in: app)
      row.tap()
      let check = app.buttons["habit.check"]
      let circle = app.buttons["habit.day." + day]
      try reveal(check, in: app)
      XCTAssertTrue(check.isEnabled)
      XCTAssertEqual(circle.value as? String, "Sem registro")
      check.tap()

      let completed = app.descendants(matching: .any).matching(
        NSPredicate(format: "identifier == %@ OR label CONTAINS %@", "habit.completed", "Metas batidas")
      ).firstMatch
      XCTAssertTrue(check.waitForNonExistence(timeout: 10))
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 6))
      XCTAssertFalse(completed.exists)
      snap("Partial progress on the habit card", in: app)
      row.tap()
      XCTAssertTrue(circle.waitForExistence(timeout: 6))
      XCTAssertEqual(circle.value as? String, "1 conclusão")
      check.tap()
      guard completed.wait(for: \.isHittable, toEqual: true, timeout: 15) else {
        snap("Weekly quota after manual check-in", in: app)
        return XCTFail("Missing Targets met after the manual check-in")
      }
      XCTAssertTrue(row.waitForNonExistence(timeout: 5))
      XCTAssertTrue(app.descendants(matching: .any).matching(
        NSPredicate(format: "label CONTAINS %@", "Metas de hoje concluídas")
      ).firstMatch.exists)
      snap("Weekly quota reached", in: app)
      completed.tap()
      XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 6))
      snap("Habit remains manageable under Targets met", in: app)
      row.tap()
      XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
      XCTAssertFalse(check.exists)
      XCTAssertEqual(circle.value as? String, "2 conclusões")
      try reveal(app.buttons["task.edit"], in: app)
      dismissHabit(in: app)

      // The independent Mac session should still see the habit and both tickets.
      let state = try await post("state")
      let saved = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(saved["id"] as? String, id)
      XCTAssertEqual(saved["period"] as? String, "week")
      XCTAssertEqual(saved["periodDone"] as? Int, 2)
      XCTAssertEqual(saved["done"] as? Int, 2)
      XCTAssertEqual(saved["dailyLimit"] as? Int, 3)
      XCTAssertEqual(saved["availableToday"] as? Bool, false)
      let tickets = try XCTUnwrap(state["tickets"] as? [[String: Any]])
      XCTAssertEqual(tickets.count, 2)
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
