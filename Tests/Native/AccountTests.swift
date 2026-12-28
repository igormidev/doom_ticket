import XCTest

// Explicitly run on an unused simulator. No credentials are supplied or retained.
final class AccountTests: XCTestCase {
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
        XCTAssertTrue(mute.isHittable)
        mute.tap()
        XCTAssertTrue(enable.waitForExistence(timeout: 3))
        if enable.exists { enable.tap() }
        XCTAssertTrue(mute.waitForExistence(timeout: 3))
        let replay = app.buttons["Repetir esta etapa"]
        XCTAssertTrue(replay.isHittable)
        replay.tap()
        let delete = app.buttons["account.delete"]
        XCTAssertTrue(delete.exists)
        if delete.exists {
          delete.tap()
          let addressShown = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", email)
          ).firstMatch
          XCTAssertTrue(addressShown.waitForExistence(timeout: 5))
          let cancel = app.buttons.matching(
            NSPredicate(format: "label IN %@", ["Cancelar", "Cancel"])
          ).firstMatch
          // Recent iOS versions render the confirmation as a popover.
          // A tap outside it only dismisses it, even over the switch button.
          let backdrop = app.otherElements["PopoverDismissRegion"]
          if backdrop.exists {
            backdrop.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
          } else if cancel.waitForExistence(timeout: 3) {
            cancel.tap()
          } else {
            XCTFail("No way to dismiss account deletion.")
          }
          XCTAssertTrue(addressShown.waitForNonExistence(timeout: 5))
          XCTAssertTrue(app.buttons["account.switch"].waitForExistence(timeout: 5))
        }
        app.buttons["account.switch"].tap()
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
