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

  @MainActor func testTearAfterCancel() async throws {
    let email = "wallet-" + UUID().uuidString.lowercased().prefix(12) + "@example.com"
    let password = "Test" + UUID().uuidString.prefix(12).lowercased()
    let reply = try await post(
      "register", ["email": email, "password": password, "timezone": "America/Sao_Paulo"])
    token = try XCTUnwrap(reply["token"] as? String)
    for (name, seconds) in [
      ("Editar o vídeo", 900), ("Responder aos e-mails", 600), ("Organizar a mesa", 300),
    ] {
      let state = try await post(
        "create", ["kind": "api", "rewardSeconds": seconds, "title": name, "dailyLimit": 1])
      let tasks = try XCTUnwrap(state["tasks"] as? [[String: Any]])
      let task = try XCTUnwrap(tasks.last?["id"] as? String)
      _ = try await post("complete", ["taskId": task])
    }

    let app = XCUIApplication()
    app.launchArguments = ["-language", "pt-BR"]
    app.launch()
    func snap(_ name: String) {
      let image = XCTAttachment(screenshot: app.screenshot())
      image.name = name
      image.lifetime = .keepAlways
      add(image)
    }
    let address = app.textFields["account.email"]
    guard address.waitForExistence(timeout: 20) else {
      snap("Sign-in")
      return XCTFail("Sign-in missing")
    }
    address.tap()
    address.typeText(email)
    let secret = app.secureTextFields["account.password"]
    secret.tap()
    secret.typeText(password)
    app.buttons["account.submit"].tap()
    let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Organizar a mesa"))
      .firstMatch
    guard first.waitForExistence(timeout: 25) else {
      snap("Login result")
      return XCTFail("No synced tickets")
    }
    if app.buttons["Not Now"].waitForExistence(timeout: 3) { app.buttons["Not Now"].tap() }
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
