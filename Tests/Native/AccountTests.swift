import XCTest

// Explicitly run on an unused simulator. No credentials are supplied or retained.
final class AccountTests: XCTestCase {
  @MainActor func testPasswordVisibilityKeepsEditingAndMasksOnModeChange() throws {
    #if targetEnvironment(simulator)
      let app = XCUIApplication()
      app.launchArguments = ["-language", "pt-BR"]
      app.launch()
      defer { app.terminate() }
      let mode = app.buttons["account.mode"]
      guard mode.waitForExistence(timeout: 12) else {
        throw XCTSkip("Simulator has a signed-in account.")
      }
      let secure = app.secureTextFields["account.password"]
      let plain = app.textFields["account.password"]
      let toggle = app.buttons["account.password.toggle"]
      XCTAssertTrue(secure.waitForExistence(timeout: 5))
      let email = app.textFields["account.email"]
      // A single-line UIKit field must not expand into the form's spare height.
      XCTAssertLessThanOrEqual(secure.frame.height, email.frame.height + 8)
      XCTAssertGreaterThanOrEqual(toggle.frame.height, 44)
      secure.tap()
      guard ["", "Senha", "Password"].contains(secure.value as? String ?? "") else {
        throw XCTSkip("Use a simulator without a prefilled password.")
      }

      // This local fixture is too short to submit. Never reveal the generated
      // credentials used by the separate registration test, or attach images.
      let fixture = "demo"
      secure.typeText(fixture)
      XCTAssertFalse((secure.value as? String ?? "").contains(fixture))
      toggle.tap()
      guard plain.waitForExistence(timeout: 5) else { return XCTFail("Reveal failed.") }
      XCTAssertLessThanOrEqual(plain.frame.height, email.frame.height + 8)
      XCTAssertTrue((plain.value as? String) == fixture)
      // Type without tapping the input again to check that focus was retained.
      app.typeText("x")
      toggle.tap()
      guard secure.waitForExistence(timeout: 5) else { return XCTFail("Masking failed.") }
      XCTAssertFalse(plain.exists)
      XCTAssertFalse((secure.value as? String ?? "").contains(fixture))
      app.typeText("y")
      toggle.tap()
      guard plain.waitForExistence(timeout: 5) else { return XCTFail("Reveal failed.") }
      XCTAssertTrue((plain.value as? String) == fixture + "xy")

      mode.tap()
      guard secure.waitForExistence(timeout: 5) else { return XCTFail("Mode must reset masking.") }
      XCTAssertFalse((secure.value as? String ?? "").contains(fixture))
      toggle.tap()
      guard plain.waitForExistence(timeout: 5) else { return XCTFail("Registration reveal failed.") }
      XCTAssertTrue((plain.value as? String) == fixture + "xy")
      toggle.tap()
      XCTAssertTrue(secure.waitForExistence(timeout: 5))
      XCTAssertFalse(plain.exists)
      XCTAssertFalse(app.buttons["account.submit"].isEnabled)
    #else
      throw XCTSkip("Use an isolated simulator.")
    #endif
  }

  @MainActor func testRegisterAndReachPermissionGuide() async throws {
    #if targetEnvironment(simulator)
      let app = XCUIApplication()
      app.launchArguments = ["-language", "pt-BR"]
      app.launch()
      let mode = app.buttons["account.mode"]
      guard mode.waitForExistence(timeout: 12) else {
        throw XCTSkip("Simulator has a signed-in account.")
      }
      let email = "demo-" + UUID().uuidString.lowercased().prefix(12) + "@example.com"
      let password = "Test" + UUID().uuidString.prefix(12).lowercased()
      mode.tap()
      let address = app.textFields["account.email"]
      address.tap()
      address.typeText(email)
      let passwordField = app.secureTextFields["account.password"]
      passwordField.tap()
      // On a fresh simulator the system password generator can take focus.
      if app.buttons["GenerateStrongPasswordButton"].waitForExistence(timeout: 3) {
        app.buttons["xmark"].firstMatch.tap()
      }
      passwordField.typeText(password)
      let submit = app.buttons["account.submit"]
      guard submit.isEnabled else { return XCTFail("Account fields were not populated.") }
      submit.tap()
      let reached = app.buttons["Permitir Tempo de Uso"].waitForExistence(timeout: 40)
      if app.buttons["Not Now"].waitForExistence(timeout: 3) { app.buttons["Not Now"].tap() }
      let screenshot = XCTAttachment(screenshot: app.screenshot())
      screenshot.name = "Account and Screen Time"
      screenshot.lifetime = .keepAlways
      add(screenshot)
      if reached, app.buttons["account.switch"].waitForExistence(timeout: 5) {
        let mute = app.buttons["Silenciar voz"]
        let enable = app.buttons["Ativar voz"]
        // Voice preferences can survive account changes in this simulator.
        let original = mute.exists ? mute : enable
        let toggled = mute.exists ? enable : mute
        XCTAssertTrue(original.wait(for: \.isHittable, toEqual: true, timeout: 5))
        original.tap()
        XCTAssertTrue(toggled.wait(for: \.isHittable, toEqual: true, timeout: 5))
        if toggled.exists { toggled.tap() }
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        let replay = app.buttons["Repetir esta etapa"]
        XCTAssertTrue(replay.isHittable)
        replay.tap()
        let delete = app.buttons["account.delete"]
        XCTAssertTrue(delete.exists)
        if delete.exists {
          delete.tap()
          let prompt = app.alerts.firstMatch
          let addressShown = prompt.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", email)
          ).firstMatch
          XCTAssertTrue(addressShown.waitForExistence(timeout: 5))
          let cancel = prompt.buttons.matching(
            NSPredicate(format: "label IN %@", ["Cancelar", "Cancel"])
          ).firstMatch
          if cancel.waitForExistence(timeout: 3) {
            XCTAssertTrue(cancel.isHittable)
            cancel.tap()
          } else {
            XCTFail("The account deletion alert needs an explicit cancel button.")
          }
          XCTAssertTrue(addressShown.waitForNonExistence(timeout: 5))
          XCTAssertTrue(app.buttons["account.switch"].waitForExistence(timeout: 5))
        }
        app.buttons["account.switch"].tap()
        let cancelSignOut = app.alerts.firstMatch.buttons["Cancelar"]
        XCTAssertTrue(cancelSignOut.waitForExistence(timeout: 5))
        cancelSignOut.tap()
        XCTAssertTrue(app.buttons["account.switch"].waitForExistence(timeout: 5))
        app.buttons["account.switch"].tap()
        app.alerts.firstMatch.buttons["Sair"].tap()
        XCTAssertTrue(mode.waitForExistence(timeout: 15))
      } else {
        XCTFail("Switching accounts must be possible before granting Screen Time access.")
      }
      app.terminate()
      // Clean up only the account made for this invocation.
      let session = try await post("login", ["email": email, "password": password])
      let token = try XCTUnwrap(session["token"] as? String)
      _ = try await post("delete", ["confirm": true], token: token)
      XCTAssertTrue(reached)
    #else
      throw XCTSkip("Use an isolated simulator.")
    #endif
  }

  private func post(_ action: String, _ body: [String: Any], token: String? = nil) async throws
    -> [String: Any]
  {
    var request = URLRequest(url: URL(string: "https://doomticket.serverpod.space/v1/" + action)!)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    request.httpBody = try JSONSerialization.data(
      withJSONObject: body.merging(["platform": "ios"]) { $1 })
    let (data, response) = try await URLSession.shared.data(for: request)
    XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
  }
}
