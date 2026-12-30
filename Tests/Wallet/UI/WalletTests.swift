import CoreLocation
import XCTest

final class WalletTests: XCTestCase {
  private var token: String?
  func post(_ action: String, _ fields: [String: Any] = [:]) async throws -> [String: Any] {
    try await request(action, fields, platform: "mac", token: token)
  }

  func request(
    _ action: String, _ fields: [String: Any], platform: String, token: String?
  ) async throws -> [String: Any] {
    let port = ProcessInfo.processInfo.environment["DOOM_TEST_PORT"].flatMap { UInt16($0) }
    let base = port.map { "http://127.0.0.1:\($0)/v1/" } ?? "https://doomticket.serverpod.space/v1/"
    var request = URLRequest(url: URL(string: base + action)!)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    request.httpBody = try JSONSerialization.data(
      withJSONObject: fields.merging(["platform": platform]) { $1 })
    let (data, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw URLError(.badServerResponse)
    }
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
  }
  override func tearDown() async throws {
    if token != nil { _ = try await post("delete", ["confirm": true]) }
  }

  @MainActor func confirmLogout(_ app: XCUIApplication) {
    let logout = app.buttons["account.logout"]
    for _ in 0..<4 where !logout.isHittable { app.swipeUp() }
    logout.tap()
    let confirm = app.alerts.firstMatch.buttons["Sair"]
    XCTAssertTrue(confirm.waitForExistence(timeout: 5))
    confirm.tap()
  }

  func register() async throws -> (String, String) {
    let email = "wallet-" + UUID().uuidString.lowercased().prefix(12) + "@example.com"
    let password = "Test" + UUID().uuidString.prefix(12).lowercased()
    let reply = try await post(
      "register", ["email": email, "password": password, "timezone": "America/Sao_Paulo"])
    token = try XCTUnwrap(reply["token"] as? String)
    return (email, password)
  }

  func inventoryFixture(_ prefix: String = "DOOM_FIXTURE") async throws -> (String, String) {
    let env = ProcessInfo.processInfo.environment
    guard UInt16(env["DOOM_TEST_PORT"] ?? "") != nil,
          let email = env[prefix + "_EMAIL"], let password = env[prefix + "_PASSWORD"],
          email.hasPrefix("rewards-"), email.hasSuffix("@example.com")
    else { throw XCTSkip("Requires the local apple_ui_test.dart fixture") }
    let reply = try await post("login", ["email": email, "password": password])
    token = try XCTUnwrap(reply["token"] as? String)
    return (email, password)
  }

  @MainActor func tab(_ title: String, in app: XCUIApplication) -> XCUIElement {
    let pages = ["Bilhetes": "wallet", "Hábitos": "goals", "Tarefas": "planner",
                 "Recompensas": "rewards", "Ajustes": "settings"]
    return app.buttons["navigation." + (pages[title] ?? title)]
  }

  @MainActor func signIn(email: String, password: String, arguments: [String] = []) throws -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["DOOM_TEST_PORT"] = ProcessInfo.processInfo.environment["DOOM_TEST_PORT"]
    app.launchArguments = ["-language", "pt-BR"] + arguments
    app.launch()
    let address = app.textFields["account.email"]
    _ = try XCTUnwrap(address.waitForExistence(timeout: 20) ? address : nil, "Sign-in missing")
    address.tap()
    address.typeText(email)
    let secret = app.secureTextFields["account.password"]
    secret.tap()
    secret.typeText(password)
    app.buttons["account.submit"].tap()
    XCTAssertTrue(tab("Hábitos", in: app).waitForExistence(timeout: 25))
    // The system sheet may begin animating over the tabs before it accepts a tap.
    let later = app.buttons.matching(
      NSPredicate(format: "label IN %@", ["Not Now", "Agora Não", "Agora não"])).firstMatch
    for _ in 0..<2 {
      guard later.wait(for: \.isHittable, toEqual: true, timeout: 4) else { break }
      later.tap()
      if later.waitForNonExistence(timeout: 3) { break }
    }
    return app
  }

  @MainActor func dismissHabit(in app: XCUIApplication) {
    XCTAssertFalse(app.buttons["OK"].exists)
    let header = app.navigationBars.firstMatch
    XCTAssertTrue(header.waitForExistence(timeout: 4))
    let start = header.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
    let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.91))
    start.press(forDuration: 0.08, thenDragTo: end)
    XCTAssertTrue(header.waitForNonExistence(timeout: 5))
  }

  @MainActor func snap(
    _ name: String, in app: XCUIApplication, includeKeyboard: Bool = false
  ) {
    let image = XCTAttachment(
      screenshot: includeKeyboard ? XCUIScreen.main.screenshot() : app.screenshot())
    image.name = name
    image.lifetime = .keepAlways
    add(image)
  }

  @MainActor func reveal(
    _ control: XCUIElement, in app: XCUIApplication, afterTyping: Bool = false,
    towardTop: Bool = false
  ) throws {
    // Stay outside the map, wheels and slider, and above a software keyboard.
    for _ in 0..<(afterTyping ? 5 : 2) {
      let keyboard = app.keyboards.firstMatch
      let bottom =
        afterTyping && keyboard.exists
        ? min(app.frame.maxY, keyboard.frame.minY) : app.frame.maxY
      let exists = control.exists || control.waitForExistence(timeout: 2)
      if exists && control.isHittable && control.frame.maxY <= bottom - 24 { return }
      let start = app.coordinate(
        withNormalizedOffset: CGVector(dx: 0.04, dy: bottom / app.frame.height - 0.12))
      let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.24))
      if towardTop {
        end.press(forDuration: 0.05, thenDragTo: start)
      } else {
        start.press(forDuration: 0.05, thenDragTo: end)
      }
    }
    _ = try XCTUnwrap(
      control.wait(for: \.isHittable, toEqual: true, timeout: 6) ? control : nil,
      "Control did not become visible: \(control)")
  }

  @MainActor private func pickerWheel(_ id: String, in app: XCUIApplication) -> XCUIElement {
    // iOS can keep the manual log sheet in the accessibility tree behind
    // the reward editor. Interact with the frontmost matching picker.
    let pickers = app.pickers.matching(identifier: id)
    return pickers.element(boundBy: max(0, pickers.count - 1)).pickerWheels.firstMatch
  }

  @MainActor private func checkTime(
    _ key: String, seconds: Int, in app: XCUIApplication
  ) throws {
    for (part, value) in [("minutes", "\(seconds / 60) min"), ("seconds", "\(seconds % 60) s")] {
      let wheel = pickerWheel(key + "." + part, in: app)
      let exists = wheel.exists || wheel.waitForExistence(timeout: 5)
      if !exists { snap("Missing " + key, in: app) }
      _ = try XCTUnwrap(exists ? wheel : nil, "Missing \(key) \(part) wheel")
      XCTAssertEqual(wheel.value as? String, value)
    }
  }

  @MainActor private func setWheel(_ id: String, to value: String, in app: XCUIApplication) throws {
    let wheel = pickerWheel(id, in: app)
    if !wheel.wait(for: \.isHittable, toEqual: true, timeout: 3) {
      try reveal(wheel, in: app)
    }
    // A long simulated flick can stop a few rows short with Dynamic Type.
    // Read the actual selection before a single corrective adjustment.
    for _ in 0..<2 {
      wheel.adjust(toPickerWheelValue: value)
      let settled = XCTNSPredicateExpectation(
        predicate: NSPredicate(format: "value == %@", value), object: wheel)
      if XCTWaiter.wait(for: [settled], timeout: 4) == .completed { break }
    }
    XCTAssertEqual(wheel.value as? String, value, "Wheel \(id) did not stop on \(value)")
  }

  @MainActor private func chooseMode(
    timed: Bool, extraSeconds: Int = 0, in app: XCUIApplication
  ) throws {
    XCTAssertTrue(app.navigationBars["Recompensa"].waitForExistence(timeout: 5))
    let mode = app.buttons[timed ? "mode.timed" : "mode.fixed"]
    try reveal(mode, in: app)
    XCTAssertFalse(app.buttons["mode.fixed"].isSelected)
    XCTAssertFalse(app.buttons["mode.timed"].isSelected)
    XCTAssertFalse(app.buttons["task.next"].exists)
    XCTAssertFalse(app.buttons["reward.next"].exists)
    snap("Choose earning mode", in: app)
    mode.tap()
    if timed {
      try checkTime("interval", seconds: 60, in: app)
      if extraSeconds > 0 {
        try setWheel("interval.seconds", to: "\(extraSeconds) s", in: app)
      }
      snap("Interval", in: app)
      let next = app.buttons["interval.next"]
      try reveal(next, in: app)
      next.tap()
    }
    if !timed {
      XCTAssertFalse(app.pickerWheels.firstMatch.exists)
      let custom = app.buttons["reward.custom"]
      try reveal(custom, in: app)
      snap("Fixed tickets", in: app)
      custom.tap()
    }
    try checkTime("reward", seconds: 20, in: app)
    snap(timed ? "Timed reward" : "Fixed reward", in: app)
  }

  @MainActor func checkFrequency(in app: XCUIApplication) throws {
    XCTAssertTrue(app.navigationBars["Frequência"].waitForExistence(timeout: 5))
    let progress = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == %@", "Passo 4 de 4")).firstMatch
    XCTAssertTrue(progress.waitForExistence(timeout: 4))
    try reveal(app.sliders["daily.limit"], in: app)
  }

  @MainActor private func finishCreation(timed: Bool, in app: XCUIApplication) throws {
    let advance = app.buttons["reward.next"]
    try reveal(advance, in: app)
    XCTAssertEqual(advance.label, "Continuar")
    XCTAssertFalse(app.sliders["daily.limit"].exists)
    advance.tap()
    try checkFrequency(in: app)
    try reveal(app.buttons["habit.weekday.1"], in: app)
    let daily = app.buttons["habit.daily.toggle"]
    // These flows use manual or location sessions. Timed app usage counts days separately.
    if timed { try reveal(daily, in: app) }
    try reveal(app.buttons["habit.weekly.toggle"], in: app)
    if !timed { XCTAssertFalse(daily.exists) }
    try reveal(app.buttons["habit.monthly.toggle"], in: app)
    let save = app.buttons["task.next"]
    try reveal(save, in: app)
    XCTAssertEqual(save.label, "Criar hábito")
    XCTAssertTrue(save.isEnabled)
    snap("Frequency and limits", in: app)
    save.tap()
  }

  #if targetEnvironment(simulator)
    private let park = CLLocation(latitude: 37.3349, longitude: -122.0090)

    @MainActor private func openVisit(_ app: XCUIApplication, timed: Bool) throws {
      tab("Hábitos", in: app).tap()
      app.buttons["habit.create"].firstMatch.tap()
      let place = app.buttons["method.place"]
      guard place.waitForExistence(timeout: 5) else { return XCTFail("No location method") }
      place.tap()
      let locate = app.buttons["Usar minha localização"]
      try reveal(locate, in: app)
      locate.tap()
      let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
      let once = springboard.alerts.buttons.matching(
        NSPredicate(format: "label IN %@", ["Allow Once", "Permitir Uma Vez", "Permitir uma vez"])
      ).firstMatch
      if once.waitForExistence(timeout: 5) { once.tap() }
      let name = timed ? "Park visit" : "Park check-in"
      let title = app.textFields["task.title"]
      try reveal(title, in: app, towardTop: true)
      title.tap()
      title.typeText(name)
      let next = app.buttons["task.next"]
      try reveal(next, in: app, afterTyping: true)
      guard next.wait(for: \.isEnabled, toEqual: true, timeout: 10) else {
        return XCTFail("No simulated location fix from the picker")
      }
      next.tap()
      try chooseMode(timed: timed, in: app)
      if timed {
        try setWheel("reward.minutes", to: "5 min", in: app)
        try setWheel("reward.seconds", to: "0 s", in: app)
      }
      try finishCreation(timed: timed, in: app)
      let added = habitDetail(name, in: app)
      guard added.waitForExistence(timeout: 12) else { return XCTFail("Missing place task") }
      added.tap()
    }

    @MainActor private func signOut(_ app: XCUIApplication) {
      dismissHabit(in: app)
      tab("Ajustes", in: app).tap()
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

    @MainActor private func openTaskList(_ app: XCUIApplication) throws {
      // The system password prompt can still intercept a tap while dismissing.
      // A wallet ticket and its task can also share the same title.
      let tasks = tab("Hábitos", in: app)
      _ = try XCTUnwrap(
        tasks.wait(for: \.isHittable, toEqual: true, timeout: 8) ? tasks : nil,
        "The task tab is still covered")
      tasks.tap()
      _ = try XCTUnwrap(
        tasks.wait(for: \.isSelected, toEqual: true, timeout: 6) ? tasks : nil,
        "The task tab did not open")
    }

    @MainActor private func openTaskEditor(_ app: XCUIApplication) throws {
      let edit = app.buttons["task.edit"]
      try reveal(edit, in: app)
      edit.tap()
      XCTAssertTrue(app.navigationBars["Editar hábito"].waitForExistence(timeout: 6))
      XCTAssertTrue(app.textFields["task.title"].waitForExistence(timeout: 5))
      let save = app.buttons["task.save"]
      if save.exists { XCTAssertFalse(save.isEnabled) }
    }

    @MainActor private func replaceText(
      _ id: String, from original: String, with replacement: String, in app: XCUIApplication
    ) throws {
      // A vertical SwiftUI TextField can be exposed as a text view.
      let field = app.descendants(matching: .any).matching(identifier: id).firstMatch
      try reveal(field, in: app, towardTop: id == "task.title")
      XCTAssertEqual(field.value as? String, original)
      field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.35)).tap()
      let clear = String(repeating: XCUIKeyboardKey.delete.rawValue, count: original.count)
      field.typeText(clear + replacement)
      XCTAssertEqual(field.value as? String, replacement)
    }

    @MainActor private func saveTaskEdits(_ app: XCUIApplication) throws {
      let save = app.buttons["task.save"]
      try reveal(save, in: app, afterTyping: true)
      XCTAssertTrue(save.isEnabled)
      save.tap()
      guard save.waitForNonExistence(timeout: 15),
        app.buttons["task.edit"].waitForExistence(timeout: 6)
      else {
        snap("Save task edits", in: app)
        return XCTFail("Task editor did not dismiss after saving")
      }
    }

    @MainActor func testEditVisitedPlacePreservesHistoryAndPendingReward() async throws {
      let (email, password) = try await register()
      // Seed a check-in at a public landmark in a separate iOS session. The UI
      // only moves the map pin and never needs permission to locate the device.
      let login = try await request(
        "login", ["email": email, "password": password], platform: "ios", token: nil)
      let phone = try XCTUnwrap(login["token"] as? String)
      let point = ["latitude": park.coordinate.latitude, "longitude": park.coordinate.longitude]
      let fields: [String: Any] = [
        "kind": "place", "title": "Parque", "description": "Entrada", "rewardSeconds": 20,
        "dailyLimit": 3, "radius": 150, "requestId": UUID().uuidString,
      ]
      let created = try await request(
        "create", fields.merging(point) { $1 }, platform: "ios", token: phone)
      let id = try XCTUnwrap((created["tasks"] as? [[String: Any]])?.first?["id"] as? String)
      let check: [String: Any] = ["taskId": id, "action": "check", "requestId": UUID().uuidString]
      _ = try await request("place", check.merging(point) { $1 }, platform: "ios", token: phone)
      _ = try await request("logout", [:], platform: "ios", token: phone)
      _ = try await post("reward", ["taskId": id, "rewardSeconds": 40])
      let before = try await post("state")
      let original = try XCTUnwrap((before["tasks"] as? [[String: Any]])?.first)
      XCTAssertEqual(original["done"] as? Int, 1)
      let pending = try XCTUnwrap(original["pending"] as? NSDictionary)
      XCTAssertEqual(pending["rewardSeconds"] as? Int, 40)
      XCTAssertNotNil(pending["at"] as? String)
      let tickets = try XCTUnwrap(before["tickets"] as? NSArray)
      let events = try XCTUnwrap(before["events"] as? NSArray)
      XCTAssertEqual(tickets.count, 1)
      XCTAssertEqual(events.count, 1)

      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      try openTaskList(app)
      let row = app.buttons["habit.detail." + id]
      try reveal(row, in: app)
      row.tap()
      try openTaskEditor(app)
      try replaceText("task.title", from: "Parque", with: "Rascunho", in: app)
      app.navigationBars.buttons["Fechar"].tap()
      guard app.textFields["task.title"].waitForNonExistence(timeout: 5) else {
        return XCTFail("The canceled draft remained open")
      }
      let canceled = try await post("state")
      XCTAssertEqual(canceled["tasks"] as? NSArray, before["tasks"] as? NSArray)

      try openTaskEditor(app)
      XCTAssertTrue(app.textFields["place.search"].exists)
      XCTAssertFalse(app.descendants(matching: .any)["task.question"].exists)
      // MapKit replaces the SwiftUI identifier with its own map metadata.
      let map = app.maps.firstMatch
      try reveal(map, in: app)
      snap("Edit visit", in: app)
      map.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.33)).tap()
      let radius = app.sliders["place.radius"]
      try reveal(radius, in: app)
      XCTAssertTrue(app.staticTexts["150 m"].exists)
      radius.adjust(toNormalizedSliderPosition: 1)
      try replaceText("task.title", from: "Parque", with: "Caminhada", in: app)
      try replaceText("task.description", from: "Entrada", with: "Porta sul", in: app)
      try saveTaskEdits(app)
      XCTAssertTrue(app.navigationBars["Caminhada"].waitForExistence(timeout: 5))
      XCTAssertTrue(app.staticTexts["Porta sul"].exists)
      XCTAssertTrue(app.buttons["Cancelar alteração"].exists)

      let after = try await post("state")
      let tasks = try XCTUnwrap(after["tasks"] as? [[String: Any]])
      XCTAssertEqual(tasks.count, 1)
      let updated = try XCTUnwrap(tasks.first)
      XCTAssertEqual(updated["id"] as? String, id)
      XCTAssertEqual(updated["title"] as? String, "Caminhada")
      XCTAssertEqual(updated["description"] as? String, "Porta sul")
      XCTAssertEqual(updated["radius"] as? Double, 1000)
      let moved = CLLocation(
        latitude: try XCTUnwrap(updated["latitude"] as? Double),
        longitude: try XCTUnwrap(updated["longitude"] as? Double))
      XCTAssertGreaterThan(moved.distance(from: park), 10)
      XCTAssertLessThan(moved.distance(from: park), 1500)
      XCTAssertEqual(updated["done"] as? Int, 1)
      XCTAssertEqual(updated["dailyLimit"] as? Int, 3)
      XCTAssertEqual(updated["rewardSeconds"] as? Int, 20)
      XCTAssertEqual(updated["pending"] as? NSDictionary, pending)
      XCTAssertEqual(after["tickets"] as? NSArray, tickets)
      XCTAssertEqual(after["events"] as? NSArray, events)
      signOut(app)
    }

    @MainActor func testEditPhotoAndVideoQuestions() async throws {
      let (email, password) = try await register()
      let fixtures = [("photo", "Desk photo"), ("video", "Desk video")]
      var ids = [String: String]()
      for (kind, title) in fixtures {
        let created = try await post(
          "create",
          [
            "title": title, "kind": kind, "question": "Desk clear?",
            "rewardSeconds": 20, "dailyLimit": 1, "requestId": UUID().uuidString,
          ])
        let tasks = try XCTUnwrap(created["tasks"] as? [[String: Any]])
        ids[kind] = try XCTUnwrap(tasks.first { $0["kind"] as? String == kind }?["id"] as? String)
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      try openTaskList(app)
      for (kind, title) in fixtures {
        let id = try XCTUnwrap(ids[kind])
        let row = app.buttons["habit.detail." + id]
        try reveal(row, in: app)
        row.tap()
        if kind == "photo" {
          let action = app.buttons["habit.capture"]
          XCTAssertTrue(action.waitForExistence(timeout: 5))
          XCTAssertEqual(action.label, "Tirar Foto")
          XCTAssertGreaterThanOrEqual(action.frame.height, 54)
          XCTAssertGreaterThan(action.frame.width, 0.8 * app.frame.width)
          snap("Habit photo action", in: app)
        }
        try openTaskEditor(app)
        XCTAssertEqual(app.textFields["task.title"].value as? String, title)
        XCTAssertFalse(app.sliders["place.radius"].exists)
        snap("Edit \(kind) question", in: app)
        // A question-only edit should preserve changes made on another device.
        if kind == "photo" {
          _ = try await post(
            "editTask", ["taskId": try XCTUnwrap(ids[kind]), "description": "Desk by the window"])
        }
        try replaceText("task.question", from: "Desk clear?", with: "Is the book open?", in: app)
        try saveTaskEdits(app)
        XCTAssertTrue(app.staticTexts["Is the book open?"].waitForExistence(timeout: 5))
        dismissHabit(in: app)
      }
      let state = try await post("state")
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      XCTAssertEqual(tasks.count, 2)
      for (kind, title) in fixtures {
        let id = try XCTUnwrap(ids[kind])
        let task = try XCTUnwrap(tasks.first { $0["id"] as? String == id })
        XCTAssertEqual(task["title"] as? String, title)
        XCTAssertEqual(task["description"] as? String, kind == "photo" ? "Desk by the window" : "")
        XCTAssertEqual(task["question"] as? String, "Is the book open?")
      }
      XCTAssertEqual((state["reviews"] as? [Any])?.count, 0)
      XCTAssertEqual((state["tickets"] as? [Any])?.count, 0)
      tab("Ajustes", in: app).tap()
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

    @MainActor func testSimulatedCheckIn() async throws {
      let (email, password) = try await register()
      let previous = XCUIDevice.shared.location
      XCUIDevice.shared.location = XCUILocation(location: park)
      defer { XCUIDevice.shared.location = previous }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      try openVisit(app, timed: false)
      let verify = app.buttons["Verificar"]
      XCTAssertTrue(verify.waitForExistence(timeout: 5))
      verify.tap()
      XCTAssertTrue(app.staticTexts["Visita confirmada."].waitForExistence(timeout: 12))
      let state = try await post("state")
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let goal = try XCTUnwrap(tasks.first)
      XCTAssertEqual(tasks.count, 1)
      XCTAssertEqual(goal["done"] as? Int, 1)
      XCTAssertEqual(
        try XCTUnwrap(goal["latitude"] as? Double), park.coordinate.latitude, accuracy: 0.0001)
      XCTAssertEqual(
        try XCTUnwrap(goal["longitude"] as? Double), park.coordinate.longitude, accuracy: 0.0001)
      let tickets = try XCTUnwrap(state["tickets"] as? [[String: Any]])
      XCTAssertEqual(tickets.count, 1)
      XCTAssertEqual(tickets.first?["seconds"] as? Int, 20)
      XCTAssertEqual(tickets.first?["platform"] as? String, "ios")
      XCTAssertEqual(tickets.first?["taskId"] as? String, goal["id"] as? String)
      XCTAssertFalse(verify.isEnabled)
      signOut(app)
    }

    @MainActor func testTimedVisitAndAutomaticExit() async throws {
      let (email, password) = try await register()
      let previous = XCUIDevice.shared.location
      XCUIDevice.shared.location = XCUILocation(location: park)
      defer { XCUIDevice.shared.location = previous }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      try openVisit(app, timed: true)

      let start = app.buttons["Iniciar visita"]
      let stop = app.buttons["Encerrar visita"]
      let ended = app.staticTexts["Visita encerrada. Só o tempo verificado conta."]
      guard start.waitForExistence(timeout: 8) else { return XCTFail("Missing timed visit") }
      start.tap()
      guard stop.waitForExistence(timeout: 10) else {
        return XCTFail("First visit failed to start")
      }
      let today = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "habit.day.")).firstMatch
      XCTAssertTrue(today.waitForExistence(timeout: 5))
      XCTAssertEqual(today.value as? String, "Iniciado")
      snap("Visit in progress", in: app)
      try await Task.sleep(for: .seconds(3))
      stop.tap()
      guard ended.waitForExistence(timeout: 10) else { return XCTFail("Manual stop failed") }
      let first = try await post("state")
      let initial = try XCTUnwrap(first["tickets"] as? [[String: Any]])
      XCTAssertEqual(initial.count, 1)
      let earned = try XCTUnwrap(initial.first?["seconds"] as? Int)
      XCTAssertGreaterThanOrEqual(earned, 15)

      start.tap()
      guard stop.waitForExistence(timeout: 10) else {
        return XCTFail("Second visit failed to start")
      }
      // The app sends the next fix no sooner than 35 s after the previous one.
      try await Task.sleep(for: .seconds(36))
      XCUIDevice.shared.location = XCUILocation(
        location: CLLocation(latitude: 37.3351, longitude: -122.0090))
      var elapsed = 0
      for _ in 0..<8 {
        let state = try await post("state")
        let goal = try XCTUnwrap((state["tasks"] as? [[String: Any]])?.first)
        XCTAssertTrue(goal["startedAt"] is String)
        elapsed = try XCTUnwrap(goal["progressSeconds"] as? Int)
        if elapsed >= 33 { break }
        try await Task.sleep(for: .seconds(1))
      }
      XCTAssertGreaterThanOrEqual(elapsed, 33)

      // Move well outside the 150 m radius. No second Stop tap.
      XCUIDevice.shared.location = XCUILocation(
        location: CLLocation(latitude: 37.345, longitude: -122.0090))
      guard ended.waitForExistence(timeout: 12) else {
        return XCTFail("Exit did not end the active visit")
      }
      XCTAssertTrue(start.exists)
      XCTAssertFalse(stop.exists)
      let final = try await post("state")
      let goal = try XCTUnwrap((final["tasks"] as? [[String: Any]])?.first)
      XCTAssertTrue(goal["startedAt"] is NSNull)
      XCTAssertEqual(goal["progressSeconds"] as? Int, 0)
      let tickets = try XCTUnwrap(final["tickets"] as? [[String: Any]])
      XCTAssertEqual(tickets.count, 2)
      XCTAssertTrue(
        tickets.allSatisfy {
          ($0["platform"] as? String) == "ios"
            && ($0["taskId"] as? String) == (goal["id"] as? String)
        })
      let total = tickets.compactMap { $0["seconds"] as? Int }.reduce(0, +)
      XCTAssertEqual(total, earned + elapsed * 5)
      XCTAssertEqual(goal["done"] as? Int, total)
      let history = try XCTUnwrap(goal["history"] as? [[String: Any]])
      XCTAssertEqual(history.count, 1)
      XCTAssertEqual(history.first?["progressSeconds"] as? Int, total / 5)
      XCTAssertEqual(history.first?["completions"] as? Int, 2)
      signOut(app)
    }
  #endif

  @MainActor func testPlaceGoalsFromMap() async throws {
    let (email, password) = try await register()
    let app = try signIn(email: email, password: password)
    defer { app.terminate() }
    tab("Hábitos", in: app).tap()

    for timed in [false, true] {
      let name = timed ? "Museum visit" : "Park entrance"
      let create = app.buttons["habit.create"].firstMatch
      guard create.waitForExistence(timeout: 5) else {
        return XCTFail("Missing create task button")
      }
      create.tap()
      let place = app.buttons["method.place"]
      guard place.waitForExistence(timeout: 5) else { return XCTFail("Missing location method") }
      place.tap()

      // The picker starts on a world map. Choose arbitrary points without
      // requesting a location fix, using address search or starting a visit.
      let caption = app.staticTexts["Toque no mapa para mover o pino."]
      guard caption.waitForExistence(timeout: 6) else {
        return XCTFail("Apple Maps did not appear")
      }
      let next = app.buttons["task.next"]
      XCTAssertFalse(next.exists && next.isEnabled)
      let map = app.maps.firstMatch
      let x = timed ? 0.66 : 0.32
      if map.exists {
        map.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.42)).tap()
      } else {
        // Some MapKit versions expose the annotation and caption without a map element.
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0))
          .withOffset(CGVector(dx: 0, dy: caption.frame.minY - 125)).tap()
      }
      let attachment = XCTAttachment(screenshot: app.screenshot())
      attachment.name = timed ? "Timed visit map" : "Check-in map"
      attachment.lifetime = .keepAlways
      add(attachment)
      let title = app.textFields["task.title"]
      try reveal(title, in: app, towardTop: true)
      title.tap()
      title.typeText(name)
      let keyboard = app.keyboards.firstMatch
      if keyboard.exists, keyboard.frame.intersection(app.frame).height > 140 {
        // With the title in focus, the map takes the remaining space.
        // A fixed toolbar would put Continue above the keyboard again.
        XCTAssertFalse(next.isHittable && next.frame.maxY <= keyboard.frame.minY)
        XCTAssertTrue(app.navigationBars.buttons["task.back"].isHittable)
      }
      snap("Title and keyboard", in: app, includeKeyboard: true)
      try reveal(next, in: app, afterTyping: true)
      guard next.wait(for: \.isEnabled, toEqual: true, timeout: 4) else {
        return XCTFail("The task was not ready after choosing a map point")
      }
      next.tap()
      try chooseMode(timed: timed, in: app)
      try setWheel("reward.seconds", to: timed ? "35 s" : "15 s", in: app)
      try finishCreation(timed: timed, in: app)
      let added = habitDetail(name, in: app)
      guard added.waitForExistence(timeout: 12) else { return XCTFail("Place task missing") }
      added.tap()
      let action = app.buttons[timed ? "Iniciar visita" : "Verificar"]
      XCTAssertTrue(action.waitForExistence(timeout: 5))
      dismissHabit(in: app)
    }
    // Read back through the other platform's independent session.
    let state = try await post("state")
    let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
    XCTAssertEqual(tasks.count, 2)
    for task in tasks {
      let timed = task["title"] as? String == "Museum visit"
      XCTAssertEqual(task["kind"] as? String, "place")
      XCTAssertEqual(task["unitSeconds"] as? Int, timed ? 60 : 0)
      XCTAssertEqual(task["rewardSeconds"] as? Int, timed ? 35 : 15)
      XCTAssertEqual(task["dailyLimit"] as? Int, timed ? 1800 : 1)
      XCTAssertEqual(task["dailyQuota"] as? Int, 0)
      XCTAssertEqual(task["radius"] as? Double, 150)
      let latitude = try XCTUnwrap(task["latitude"] as? Double)
      let longitude = try XCTUnwrap(task["longitude"] as? Double)
      XCTAssertTrue((-90...90).contains(latitude) && (-180...180).contains(longitude))
      XCTAssertTrue(timed ? longitude > 0 : longitude < 0)
      XCTAssertEqual(task["done"] as? Int, 0)
    }
    XCTAssertEqual((state["tickets"] as? [Any])?.count, 0)
    tab("Ajustes", in: app).tap()
    confirmLogout(app)
    XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
  }

  @MainActor func testCompactRewardsWithLargeText() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-language", "en", "-compactRewards"]
    app.launch()
    defer { app.terminate() }
    try checkTime("reward", seconds: 20, in: app)
    let minutes = pickerWheel("reward.minutes", in: app)
    let seconds = pickerWheel("reward.seconds", in: app)
    for wheel in [minutes, seconds] {
      XCTAssertTrue(wheel.isHittable)
      XCTAssertTrue(app.frame.contains(wheel.frame))
      XCTAssertGreaterThanOrEqual(wheel.frame.height, 44)
      XCTAssertGreaterThanOrEqual(wheel.frame.width, 44)
    }
    XCTAssertFalse(minutes.frame.intersects(seconds.frame))
    try setWheel("reward.minutes", to: "1 min", in: app)
    try setWheel("reward.seconds", to: "5 s", in: app)
    try checkTime("reward", seconds: 65, in: app)
    snap("Compact reward picker", in: app)
  }

  @MainActor func readyToTear(in app: XCUIApplication, timeout: TimeInterval = 5) throws -> XCUIElement {
    let pass = app.descendants(matching: .any)["wallet.tear"]
    guard pass.wait(for: \.isHittable, toEqual: true, timeout: timeout) else {
      snap("Missing vertical ticket", in: app)
      throw URLError(.cannotParseResponse)
    }
    XCTAssertTrue(pass.label.hasPrefix("Rasgar bilhete"))
    XCTAssertGreaterThan(pass.frame.height, pass.frame.width)
    return pass
  }

  @MainActor func dragAcrossTicket(_ pass: XCUIElement, y: CGFloat = 0.24, end: CGFloat = 0.96) {
    // The barcode moves from the right edge to the top after a quarter turn.
    let start = pass.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: y))
    let finish = pass.coordinate(withNormalizedOffset: CGVector(dx: end, dy: y))
    start.press(forDuration: 0.15, thenDragTo: finish)
  }

  @MainActor func testTearInEnglish() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-language", "en", "-amethyst"]
    app.launch()
    defer { app.terminate() }
    let proceed = app.buttons["Continue"]
    XCTAssertTrue(proceed.waitForExistence(timeout: 8))
    proceed.tap()
    let row = app.buttons.matching(NSPredicate(format: "label CONTAINS '59.99s'")).firstMatch
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 5))
    row.tap()
    let heading = app.descendants(matching: .any)["wallet.tear.heading"]
    XCTAssertTrue(heading.waitForExistence(timeout: 5))
    XCTAssertEqual(heading.label, "Tear to start")
    let ticket = app.descendants(matching: .any)["wallet.tear"]
    XCTAssertTrue(ticket.label.hasPrefix("Tear ticket"))
    let back = app.buttons["wallet.tear.back"]
    XCTAssertEqual(back.label, "Back")
    snap("Tear to start in English", in: app)
    back.tap()
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 5))
  }

  @MainActor func testBonusMinimumAndSyncNotice() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-language", "pt-BR", "-amethyst"]
    app.launch()
    defer { app.terminate() }
    let proceed = app.buttons["Continuar"]
    XCTAssertTrue(proceed.waitForExistence(timeout: 8))
    XCTAssertTrue(app.staticTexts["+5,40s pelos seus hábitos"].exists ||
                  app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5,40s'")).firstMatch.exists)
    snap("Bonus dialog", in: app)
    proceed.tap()
    let bonus = app.buttons.matching(NSPredicate(format: "label CONTAINS '59,99s'")).firstMatch
    XCTAssertTrue(bonus.waitForExistence(timeout: 5))
    bonus.tap()
    let pass = try readyToTear(in: app)
    dragAcrossTicket(pass)
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '0,01s'"))
      .firstMatch.waitForExistence(timeout: 4))
    snap("Minimum bonus", in: app)
    app.buttons["wallet.tear.back"].tap()
    XCTAssertTrue(bonus.wait(for: \.isHittable, toEqual: true, timeout: 6))
    let habits = tab("Hábitos", in: app)
    habits.tap()
    XCTAssertTrue(habits.wait(for: \.isSelected, toEqual: true, timeout: 5))
    XCTAssertFalse(app.buttons["sync.notice"].exists)
    let rewards = tab("Recompensas", in: app)
    rewards.tap()
    XCTAssertTrue(rewards.wait(for: \.isSelected, toEqual: true, timeout: 5))
    snap("Notice", in: app)
    let notice = app.buttons["sync.notice"]
    guard notice.waitForExistence(timeout: 4) else { return XCTFail("No sync notice") }
    notice.tap()
    XCTAssertTrue(app.alerts.firstMatch.staticTexts["Teste de conexão"].waitForExistence(timeout: 3))
    app.alerts.firstMatch.buttons["Fechar"].tap()
    XCTAssertFalse(notice.exists)
    XCTAssertFalse(proceed.exists)
  }

  @MainActor func testTearFromScrolledWallet() async throws {
    let (email, password) = try await register()
    for title in ["Pausa para leitura", "Violão", "Caminhar", "Escrever", "Estudar", "Pintar"] {
      let state = try await post("create", [
        "kind": "api", "title": title, "rewardSeconds": 180, "dailyLimit": 1,
      ])
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let id = try XCTUnwrap(tasks.first { $0["title"] as? String == title }?["id"] as? String)
      _ = try await post("habitCheck", ["taskId": id, "requestId": UUID().uuidString])
    }
    let app = try signIn(email: email, password: password)
    defer { app.terminate() }
    app.swipeUp()
    let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Pausa para leitura'")).firstMatch
    try reveal(row, in: app)
    let before = row.frame
    XCTAssertGreaterThan(before.midY, app.frame.midY)
    snap("Scrolled wallet before the lift", in: app)
    row.tap()
    let card = try readyToTear(in: app)
    XCTAssertEqual(card.frame.midY, app.frame.midY, accuracy: 28)
    XCTAssertGreaterThan(card.frame.height, before.width)
    snap("Upright ticket from the last row", in: app)
    app.buttons["wallet.tear.back"].tap()
    XCTAssertTrue(row.wait(for: \.isHittable, toEqual: true, timeout: 5))
    XCTAssertEqual(row.frame.midY, before.midY, accuracy: 2)
    XCTAssertEqual(row.frame.width, before.width, accuracy: 2)
    let unchanged = try await post("wallet")
    let tickets = try XCTUnwrap(unchanged["tickets"] as? [[String: Any]])
    XCTAssertEqual(tickets.count, 6)
    XCTAssertFalse(tickets.contains { $0["usedOn"] is String })
  }

  @MainActor func testTearAfterCancel() async throws {
    let (email, password) = try await register()
    for (name, seconds) in [
      ("Editar o vídeo", 900), ("Responder aos e-mails", 600), ("Organizar a mesa", 300),
    ] {
      let state = try await post(
        "create", ["kind": "api", "rewardSeconds": seconds, "title": name, "dailyLimit": 1])
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let task = try XCTUnwrap(tasks.first { $0["title"] as? String == name }?["id"] as? String)
      _ = try await post("complete", ["taskId": task])
    }

    // Both network replies are lost after the server receives the valid tear.
    let app = try signIn(email: email, password: password, arguments: ["-loseUseReplies"])
    defer { app.terminate() }
    let address = app.textFields["account.email"]
    let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Organizar a mesa"))
      .firstMatch
    guard first.waitForExistence(timeout: 25) else {
      snap("Login result", in: app)
      return XCTFail("No synced tickets")
    }
    XCTAssertTrue(first.wait(for: \.isHittable, toEqual: true, timeout: 5))
    let origin = first.frame
    snap("Wallet", in: app)
    first.tap()
    snap("Ticket leaving the wallet", in: app, includeKeyboard: true)
    let focused = try readyToTear(in: app)
    let back = app.buttons["wallet.tear.back"]
    XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 5))
    XCTAssertEqual(back.label, "Voltar")
    XCTAssertGreaterThan(back.frame.midY, app.frame.height * 0.85)
    XCTAssertFalse(app.buttons["Cancelar"].exists)
    XCTAssertFalse(tab("Bilhetes", in: app).exists)
    let heading = app.descendants(matching: .any)["wallet.tear.heading"]
    XCTAssertTrue(heading.waitForExistence(timeout: 4))
    XCTAssertEqual(heading.label, "Rasgue para começar")
    XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Deslize para baixo'")).firstMatch.exists)
    XCTAssertEqual(focused.frame.midX, app.frame.midX, accuracy: 3)
    XCTAssertEqual(focused.frame.midY, app.frame.midY, accuracy: 36)
    XCTAssertGreaterThan(focused.frame.height, origin.width)
    XCTAssertLessThan(heading.frame.maxY, focused.frame.minY)
    snap("Centered vertical ticket before tearing", in: app)
    back.tap()
    XCTAssertTrue(first.wait(for: \.isHittable, toEqual: true, timeout: 5))
    XCTAssertEqual(first.frame.midX, origin.midX, accuracy: 2)
    XCTAssertEqual(first.frame.midY, origin.midY, accuracy: 2)
    snap("Ticket returned to its original row", in: app)
    first.tap()
    let pass = try readyToTear(in: app)
    dragAcrossTicket(pass, y: 0.68)
    XCTAssertTrue(back.isHittable)
    dragAcrossTicket(pass, end: 0.48)
    XCTAssertTrue(back.isHittable)
    let pending = try await post("wallet")
    let unused = try XCTUnwrap(pending["tickets"] as? [[String: Any]])
    XCTAssertEqual(unused.count, 3)
    XCTAssertFalse(unused.contains { $0["usedOn"] is String })
    let selectedID = try XCTUnwrap(unused.first { $0["seconds"] as? Int == 300 }?["id"] as? String)
    snap("Short swipe leaves the ticket intact", in: app)
    dragAcrossTicket(pass)
    // The wallet can update underneath the redemption animation before its
    // overlay stops intercepting taps. Wait for that overlay to leave first.
    guard pass.waitForNonExistence(timeout: 12),
      app.staticTexts["Liberado"].waitForNonExistence(timeout: 5),
      app.staticTexts["Tempo restante"].waitForExistence(timeout: 5)
    else {
      snap("After drag", in: app)
      return XCTFail("The ticket did not return to the active wallet")
    }
    XCTAssertTrue(app.staticTexts["Guardados para depois"].waitForExistence(timeout: 5))
    snap("Running", in: app)
    let state = try await post("state")
    let tickets = try XCTUnwrap(state["tickets"] as? [[String: Any]])
    XCTAssertEqual(tickets.count, 3)
    let used = tickets.filter { $0["usedOn"] as? String == "ios" }
    XCTAssertEqual(used.count, 1)
    XCTAssertEqual(used.first?["id"] as? String, selectedID)
    for name in ["Hábitos", "Tarefas", "Recompensas", "Hábitos"] {
      let destination = tab(name, in: app)
      guard destination.wait(for: \.isHittable, toEqual: true, timeout: 6) else {
        snap("Unavailable tab", in: app)
        return XCTFail("Tab did not become interactive: \(name)")
      }
      destination.tap()
      guard destination.wait(for: \.isSelected, toEqual: true, timeout: 6),
        app.staticTexts[name].waitForExistence(timeout: 5)
      else {
        snap("Tab transition", in: app)
        return XCTFail("Tab did not finish opening: \(name)")
      }
      snap(name, in: app)
    }
    tab("Ajustes", in: app).tap()
    confirmLogout(app)
    XCTAssertTrue(address.waitForExistence(timeout: 10))
  }

  @MainActor func testCreateEditAndDeleteTask() async throws {
    let (email, password) = try await register()
    let app = try signIn(email: email, password: password)
    defer { app.terminate() }
    tab("Hábitos", in: app).tap()
    app.buttons["habit.create"].firstMatch.tap()
    let api = app.buttons["method.api"]
    try reveal(api, in: app)
    XCTAssertTrue(app.buttons["Fechar"].exists)
    snap("Task types", in: app)
    api.tap()
    let title = app.textFields["task.title"]
    guard title.waitForExistence(timeout: 4) else {
      snap("Criteria", in: app)
      return XCTFail("Title missing")
    }
    title.tap()
    title.typeText("Daily review")
    app.buttons["task.back"].tap()
    try reveal(api, in: app)
    api.tap()
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    XCTAssertEqual(title.value as? String, "Daily review")
    let advance = app.buttons["task.next"]
    try reveal(advance, in: app)
    XCTAssertTrue(advance.wait(for: \.isEnabled, toEqual: true, timeout: 4))
    advance.tap()
    try chooseMode(timed: true, extraSeconds: 30, in: app)
    snap("Reward", in: app)
    try finishCreation(timed: true, in: app)
    let row = habitDetail("Daily review", in: app)
    guard row.waitForExistence(timeout: 15) else { return XCTFail("Task was not created") }

    // Verify each mutation from an independent session on the same temporary account.
    func readTask() async throws -> [String: Any] {
      let state = try await post("state")
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      XCTAssertEqual(tasks.count, 1)
      return try XCTUnwrap(tasks.first)
    }
    let original = try await readTask()
    let id = try XCTUnwrap(original["id"] as? String)
    XCTAssertEqual(original["unitSeconds"] as? Int, 90)
    XCTAssertEqual(original["rewardSeconds"] as? Int, 20)
    XCTAssertEqual(original["dailyLimit"] as? Int, 1800)
    XCTAssertEqual(original["dailyQuota"] as? Int, 0)
    let grant = try await post(
      "duration", ["taskId": id, "seconds": 90, "requestId": UUID().uuidString])
    XCTAssertEqual(grant["awardedSeconds"] as? Int, 20)

    // 15 s per minute earns more than 20 s per 90 s, despite the smaller reward.
    row.tap()
    let edit = app.buttons["Editar recompensa"]
    try reveal(edit, in: app)
    edit.tap()
    try checkTime("interval", seconds: 90, in: app)
    try checkTime("reward", seconds: 20, in: app)
    snap("Edit timed interval and reward", in: app)
    try setWheel("interval.seconds", to: "0 s", in: app)
    try setWheel("reward.seconds", to: "15 s", in: app)
    let limit = app.sliders["daily.limit"]
    try reveal(limit, in: app)
    limit.adjust(toNormalizedSliderPosition: 0)
    let save = app.buttons["reward.save"]
    try reveal(save, in: app)
    XCTAssertEqual(save.label, "Agendar alteração")
    snap("Edit reward", in: app)
    save.tap()
    let cancelEdit = app.buttons["Cancelar alteração"]
    guard cancelEdit.waitForExistence(timeout: 20) else {
      snap("Missing change", in: app)
      return XCTFail("No scheduled change")
    }
    let scheduled = try await readTask()
    let pending = try XCTUnwrap(scheduled["pending"] as? [String: Any])
    XCTAssertEqual(scheduled["dailyLimit"] as? Int, 60)
    XCTAssertEqual(scheduled["rewardSeconds"] as? Int, 20)
    XCTAssertEqual(scheduled["unitSeconds"] as? Int, 90)
    XCTAssertEqual(pending["rewardSeconds"] as? Int, 15)
    XCTAssertEqual(pending["unitSeconds"] as? Int, 60)
    try reveal(cancelEdit, in: app)
    snap("Pending", in: app)
    cancelEdit.tap()
    app.buttons["Manter original"].tap()
    guard cancelEdit.waitForNonExistence(timeout: 12) else {
      return XCTFail("Cancel did not finish")
    }
    let canceled = try await readTask()
    XCTAssertNil(canceled["pending"])
    XCTAssertEqual(canceled["dailyLimit"] as? Int, 60)
    XCTAssertEqual(canceled["rewardSeconds"] as? Int, 20)
    XCTAssertEqual(canceled["unitSeconds"] as? Int, 90)

    // A lower rate takes effect immediately.
    try reveal(edit, in: app)
    edit.tap()
    try checkTime("interval", seconds: 90, in: app)
    try setWheel("reward.seconds", to: "10 s", in: app)
    try reveal(save, in: app)
    XCTAssertEqual(save.label, "Salvar alterações")
    save.tap()
    guard save.waitForNonExistence(timeout: 15), edit.waitForExistence(timeout: 5) else {
      return XCTFail("Save did not finish")
    }
    let reduced = try await readTask()
    XCTAssertNil(reduced["pending"])
    XCTAssertEqual(reduced["rewardSeconds"] as? Int, 10)
    XCTAssertEqual(reduced["unitSeconds"] as? Int, 90)
    XCTAssertEqual(reduced["dailyLimit"] as? Int, 60)

    let remove = app.buttons["task.delete"]
    try reveal(remove, in: app)
    remove.tap()
    let confirm = app.alerts.buttons["Excluir"]
    guard confirm.waitForExistence(timeout: 5) else {
      return XCTFail("Missing delete confirmation")
    }
    snap("Delete confirmation", in: app)
    app.alerts.buttons["Manter hábito"].tap()
    guard confirm.waitForNonExistence(timeout: 5) else { return XCTFail("Alert stayed open") }
    try reveal(remove, in: app)
    remove.tap()
    guard confirm.waitForExistence(timeout: 5) else { return XCTFail("Alert did not reopen") }
    confirm.tap()
    XCTAssertTrue(remove.waitForNonExistence(timeout: 15))
    XCTAssertTrue(app.buttons["habit.create"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertFalse(row.exists)
    let final = try await post("state")
    XCTAssertEqual((final["tasks"] as? [Any])?.count, 0)
    let tickets = try XCTUnwrap(final["tickets"] as? [[String: Any]])
    XCTAssertEqual(tickets.count, 1)
    XCTAssertEqual(tickets.first?["taskId"] as? String, id)
    XCTAssertEqual(tickets.first?["seconds"] as? Int, 20)
    tab("Ajustes", in: app).tap()
    confirmLogout(app)
    XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
  }
}
