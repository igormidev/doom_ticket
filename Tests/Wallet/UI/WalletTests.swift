import XCTest

final class WalletTests: XCTestCase {
  private var token: String?
  private func post(_ action: String, _ fields: [String: Any] = [:]) async throws -> [String: Any] {
    var request = URLRequest(url: URL(string: "https://doomticket.serverpod.space/v1/" + action)!)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    request.httpBody = try JSONSerialization.data(
      withJSONObject: fields.merging(["platform": "mac"]) { $1 })
    let (data, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw URLError(.badServerResponse)
    }
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
  }
  override func tearDown() async throws {
    if token != nil { _ = try await post("delete", ["confirm": true]) }
  }

  private func register() async throws -> (String, String) {
    let email = "wallet-" + UUID().uuidString.lowercased().prefix(12) + "@example.com"
    let password = "Test" + UUID().uuidString.prefix(12).lowercased()
    let reply = try await post(
      "register", ["email": email, "password": password, "timezone": "America/Sao_Paulo"])
    token = try XCTUnwrap(reply["token"] as? String)
    return (email, password)
  }

  @MainActor private func signIn(email: String, password: String) throws -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-language", "pt-BR"]
    app.launch()
    let address = app.textFields["account.email"]
    _ = try XCTUnwrap(address.waitForExistence(timeout: 20) ? address : nil, "Sign-in missing")
    address.tap()
    address.typeText(email)
    let secret = app.secureTextFields["account.password"]
    secret.tap()
    secret.typeText(password)
    app.buttons["account.submit"].tap()
    XCTAssertTrue(app.buttons["Tarefas"].waitForExistence(timeout: 25))
    if app.buttons["Not Now"].waitForExistence(timeout: 3) { app.buttons["Not Now"].tap() }
    return app
  }

  @MainActor func testPlaceGoalsFromMap() async throws {
    let (email, password) = try await register()
    let app = try signIn(email: email, password: password)
    defer { app.terminate() }
    app.buttons["Tarefas"].tap()

    for timed in [false, true] {
      let name = timed ? "Museum visit" : "Park entrance"
      let create = app.buttons["Criar tarefa"].firstMatch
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
      XCTAssertFalse(next.isEnabled)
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
      let title = app.textFields["Título"]
      title.tap()
      title.typeText(name)
      guard next.wait(for: \.isEnabled, toEqual: true, timeout: 4) else {
        return XCTFail("The task was not ready after choosing a map point")
      }
      next.tap()
      let mode = app.buttons[timed ? "Por tempo" : "Chegada"]
      guard mode.waitForExistence(timeout: 5) else { return XCTFail("Missing place reward mode") }
      mode.tap()
      app.buttons[timed ? "10m" : "5m"].tap()
      next.tap()
      let added = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
      guard added.waitForExistence(timeout: 12) else { return XCTFail("Place task missing") }
      added.tap()
      let action = app.buttons[timed ? "Iniciar visita" : "Verificar"]
      XCTAssertTrue(action.waitForExistence(timeout: 5))
      app.buttons["OK"].tap()
    }
    // Read back through the other platform's independent session.
    let state = try await post("state")
    let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
    XCTAssertEqual(tasks.count, 2)
    for task in tasks {
      let timed = task["title"] as? String == "Museum visit"
      XCTAssertEqual(task["kind"] as? String, "place")
      XCTAssertEqual(task["unitSeconds"] as? Int, timed ? 60 : 0)
      XCTAssertEqual(task["rewardSeconds"] as? Int, timed ? 600 : 300)
      XCTAssertEqual(task["dailyLimit"] as? Int, timed ? 1800 : 1)
      XCTAssertEqual(task["radius"] as? Double, 150)
      let latitude = try XCTUnwrap(task["latitude"] as? Double)
      let longitude = try XCTUnwrap(task["longitude"] as? Double)
      XCTAssertTrue((-90...90).contains(latitude) && (-180...180).contains(longitude))
      XCTAssertTrue(timed ? longitude > 0 : longitude < 0)
      XCTAssertEqual(task["done"] as? Int, 0)
    }
    XCTAssertEqual((state["tickets"] as? [Any])?.count, 0)
    app.buttons["Ajustes"].tap()
    app.buttons["account.logout"].tap()
    XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
  }

  @MainActor func testTearAfterCancel() async throws {
    let (email, password) = try await register()
    for (name, seconds) in [
      ("Editar o vídeo", 900), ("Responder aos e-mails", 600), ("Organizar a mesa", 300),
    ] {
      let state = try await post(
        "create", ["kind": "api", "rewardSeconds": seconds, "title": name, "dailyLimit": 1])
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let task = try XCTUnwrap(tasks.last?["id"] as? String)
      _ = try await post("complete", ["taskId": task])
    }

    let app = try signIn(email: email, password: password)
    func snap(_ name: String) {
      let image = XCTAttachment(screenshot: app.screenshot())
      image.name = name
      image.lifetime = .keepAlways
      add(image)
    }
    let address = app.textFields["account.email"]
    let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Organizar a mesa"))
      .firstMatch
    guard first.waitForExistence(timeout: 25) else {
      snap("Login result")
      return XCTFail("No synced tickets")
    }
    XCTAssertTrue(first.wait(for: \.isHittable, toEqual: true, timeout: 5))
    snap("Wallet")
    first.tap()
    let cancel = app.buttons["Cancelar"]
    guard cancel.waitForExistence(timeout: 5) else {
      snap("After tap")
      return XCTFail("No cancel button")
    }
    cancel.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 4))
    first.tap()
    let pass = app.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH %@", "Rasgar bilhete")
    ).firstMatch
    guard pass.waitForExistence(timeout: 4) else {
      snap("Tap")
      return XCTFail("Missing tear control")
    }
    snap("Tear")
    let start = pass.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.1))
    let end = pass.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.97))
    start.press(forDuration: 0.15, thenDragTo: end)
    guard app.staticTexts["Tempo restante"].waitForExistence(timeout: 12) else {
      snap("After drag")
      return XCTFail("Not redeemed")
    }
    XCTAssertTrue(app.staticTexts["Guardados para depois"].waitForExistence(timeout: 5))
    snap("Running")
    let state = try await post("state")
    let tickets = try XCTUnwrap(state["tickets"] as? [[String: Any]])
    XCTAssertEqual(tickets.count, 3)
    XCTAssertEqual(tickets.filter { $0["usedOn"] as? String == "ios" }.count, 1)
    for name in ["Tarefas", "Fila", "Análises"] {
      app.buttons[name].tap()
      XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 4))
      snap(name)
    }
    app.buttons["Tarefas"].tap()
    let task = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Organizar a mesa"))
      .firstMatch
    XCTAssertTrue(task.waitForExistence(timeout: 3))
    task.tap()
    let edit = app.buttons["Editar recompensa"]
    guard edit.waitForExistence(timeout: 5) else {
      snap("Task details")
      return XCTFail("Edit missing")
    }
    edit.tap()
    let choice = app.buttons["15m"]
    guard choice.waitForExistence(timeout: 3) else {
      snap("Edit")
      return XCTFail("Missing amount")
    }
    choice.tap()
    let schedule = app.buttons["Agendar alteração"]
    if !schedule.isHittable { app.swipeUp() }
    guard schedule.waitForExistence(timeout: 5) else {
      snap("Schedule")
      return XCTFail("Schedule missing")
    }
    schedule.tap()
    let cancelEdit = app.buttons["Cancelar alteração"]
    guard cancelEdit.waitForExistence(timeout: 10) else {
      snap("Pending")
      return XCTFail("No scheduled change")
    }
    snap("Pending")
    cancelEdit.tap()
    app.buttons["Manter original"].tap()
    XCTAssertTrue(edit.waitForExistence(timeout: 8))
    app.buttons["OK"].tap()
    app.buttons["Criar tarefa"].firstMatch.tap()
    let api = app.buttons["method.api"]
    XCTAssertTrue(api.waitForExistence(timeout: 5))
    snap("Task types")
    api.tap()
    let title = app.textFields["Título"]
    guard title.waitForExistence(timeout: 4) else {
      snap("Criteria")
      return XCTFail("Title missing")
    }
    title.tap()
    title.typeText("Daily review")
    XCTAssertTrue(app.buttons["task.next"].isEnabled)
    app.buttons["task.next"].tap()
    guard app.buttons["30m"].waitForExistence(timeout: 5) else {
      snap("Form")
      return XCTFail("Missing reward step")
    }
    app.buttons["30m"].tap()
    snap("Reward")
    app.buttons["task.next"].tap()
    let added = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Daily review"))
      .firstMatch
    XCTAssertTrue(added.waitForExistence(timeout: 12))
    app.buttons["Ajustes"].tap()
    app.buttons["account.logout"].tap()
    XCTAssertTrue(address.waitForExistence(timeout: 10))
    app.terminate()
  }
}
