#if targetEnvironment(simulator)
  import UIKit
  import XCTest

  extension WalletTests {
    @MainActor private func enlargePhoto(in app: XCUIApplication) throws {
      // A sheet can leave the Settings buttons in the accessibility tree.
      let photos = app.buttons.matching(identifier: "reviews.thumbnail")
      let photo = photos.element(boundBy: max(0, photos.count - 1))
      guard photo.wait(for: \.isHittable, toEqual: true, timeout: 8),
        photo.wait(for: \.isEnabled, toEqual: true, timeout: 12),
        photo.label == "Ampliar foto"
      else {
        snap("Missing thumbnail", in: app)
        throw URLError(.cannotDecodeContentData)
      }
      let width = photo.frame.width
      photo.tap()
      let viewer = app.descendants(matching: .any)["reviews.photo.full"]
      guard viewer.waitForExistence(timeout: 12) else {
        snap("Missing enlarged image", in: app)
        throw URLError(.cannotLoadFromNetwork)
      }
      XCTAssertGreaterThan(viewer.frame.width, width)
    }

    @MainActor func testPhotoDismissesAfterDecision() async throws {
      let (email, password) = try await register()
      let drawing = UIGraphicsImageRenderer(size: CGSize(width: 240, height: 400))
      let image = drawing.jpegData(withCompressionQuality: 0.8) { context in
        UIColor.systemTeal.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 400))
        UIColor.systemYellow.setFill()
        context.cgContext.fillEllipse(in: CGRect(x: 60, y: 140, width: 120, height: 120))
      }
      let created = try await post("create", [
        "title": "Pintura", "kind": "photo", "question": "Há um quadrado?",
        "dailyLimit": 1, "rewardSeconds": 20, "requestId": UUID().uuidString,
      ])
      let tasks = try XCTUnwrap(created["tasks"] as? [[String: Any]])
      let id = try XCTUnwrap(tasks.first?["id"] as? String)
      _ = try await post("photo", [
        "taskId": id, "image": image.base64EncodedString(), "requestId": UUID().uuidString,
      ])
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let settings = tab("Ajustes", in: app)
      XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 8))
      settings.tap()
      try enlargePhoto(in: app)
      snap("Full pending image", in: app)
      app.buttons["reviews.photo.close"].tap()
      let all = app.buttons["reviews.open"]
      XCTAssertTrue(all.wait(for: \.isHittable, toEqual: true, timeout: 5))
      all.tap()
      XCTAssertTrue(app.staticTexts["Pintura"].waitForExistence(timeout: 10))
      try enlargePhoto(in: app)
      let job = try await post("claim", [:])
      let reason = "A figura é um círculo."
      _ = try await post("result", [
        "reviewId": try XCTUnwrap(job["reviewId"] as? String),
        "lease": try XCTUnwrap(job["lease"] as? String),
        "status": "rejected", "message": reason,
      ])
      XCTAssertTrue(app.staticTexts[reason].waitForExistence(timeout: 22))
      // Settings and the paginated sheet refresh separately. Allow the
      // accessibility tree to settle after dismissal of the enlarged image.
      XCTAssertTrue(app.buttons["reviews.photo.close"].waitForNonExistence(timeout: 5))
      XCTAssertTrue(app.buttons["reviews.thumbnail"].waitForNonExistence(timeout: 5))
      snap("Decision without photo", in: app)
      app.buttons["Fechar"].firstMatch.tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

    @MainActor func testPlannerEvidenceQueue() async throws {
      let (email, password) = try await register()
      let proof = UIGraphicsImageRenderer(size: CGSize(width: 240, height: 180))
        .jpegData(withCompressionQuality: 0.8) { context in
          UIColor.systemTeal.setFill()
          context.fill(CGRect(x: 0, y: 0, width: 240, height: 180))
        }
      let timed = "Revisar francês"
      let fixed = "Resolver exercício"
      for title in [timed, fixed] {
        let activity = title == timed
        let created = try await post("plannerCreate", [
          "title": title, "description": activity ? "Praticar vocabulário" : "Somar 3 e 4",
          "question": activity ? "O print mostra a duração?" : "A soma está correta?",
          "rewardSeconds": activity ? 20 : 300, "unitSeconds": activity ? 60 : 0,
          "requestId": UUID().uuidString,
        ])
        let id = try XCTUnwrap((created["item"] as? [String: Any])?["id"] as? String)
        var fields: [String: Any] = [
          "id": id, "status": "completed", "requestId": UUID().uuidString,
        ]
        if activity {
          fields["image"] = proof.base64EncodedString()
          fields["minutes"] = 12
        } else {
          fields["evidence"] = "3 + 4 = 7"
        }
        _ = try await post("plannerSet", fields)
      }
      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let settings = tab("Ajustes", in: app)
      XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 8))
      settings.tap()
      let count = app.staticTexts["reviews.count"]
      XCTAssertTrue(count.waitForExistence(timeout: 10))
      XCTAssertEqual(count.label, "2")
      XCTAssertEqual(app.buttons.matching(identifier: "reviews.thumbnail").count, 1)
      let all = app.buttons["reviews.open"]
      try reveal(all, in: app)
      all.tap()
      XCTAssertTrue(app.staticTexts[timed].waitForExistence(timeout: 8))
      XCTAssertTrue(app.staticTexts[fixed].exists)
      snap("Pending tasks with image and text", in: app)
      try enlargePhoto(in: app)
      let job = try await post("claim", ["planner": true, "plannerOnly": true])
      XCTAssertEqual(job["title"] as? String, timed)
      XCTAssertEqual(job["seconds"] as? Int, 720)
      let reason = "A imagem não mostra o tempo de estudo."
      _ = try await post("result", [
        "reviewId": try XCTUnwrap(job["reviewId"] as? String),
        "lease": try XCTUnwrap(job["lease"] as? String),
        "status": "rejected", "message": reason,
      ])
      XCTAssertTrue(app.staticTexts[reason].waitForExistence(timeout: 22))
      XCTAssertTrue(app.staticTexts["Motivo da recusa"].exists)
      XCTAssertTrue(app.buttons["reviews.photo.close"].waitForNonExistence(timeout: 5))
      XCTAssertTrue(app.buttons["reviews.thumbnail"].waitForNonExistence(timeout: 5))
      snap("Task rejection with an explanation", in: app)
      app.buttons["Fechar"].firstMatch.tap()
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
    }

    @MainActor func testSettingsReviewPreviewAndPagination() async throws {
      let (email, password) = try await register()

      // Synthetic evidence on an isolated account. The API session creates
      // submissions but never claims a review or invokes a provider.
      let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
      let jpeg = renderer.jpegData(withCompressionQuality: 0.7) { context in
        UIColor.blue.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
      }.base64EncodedString()
      let first = "Leitura"
      let last = "Pintura"
      for (title, count) in [(first, 5), ("Treino", 15), (last, 1)] {
        let created = try await post("create", [
          "title": title, "kind": "photo", "question": "O quadrado é azul?",
          "dailyLimit": count, "rewardSeconds": 20, "requestId": UUID().uuidString,
        ])
        let tasks = try XCTUnwrap(created["tasks"] as? [[String: Any]])
        let id = try XCTUnwrap(tasks.first { $0["title"] as? String == title }?["id"] as? String)
        for _ in 0..<count {
          _ = try await post("photo", [
            "taskId": id, "image": jpeg, "requestId": UUID().uuidString,
          ])
        }
      }

      let app = try signIn(email: email, password: password)
      defer { app.terminate() }
      let settings = tab("Ajustes", in: app)
      _ = try XCTUnwrap(settings.wait(for: \.isHittable, toEqual: true, timeout: 8) ? settings : nil)
      settings.tap()
      let count = app.staticTexts["reviews.count"]
      XCTAssertTrue(count.waitForExistence(timeout: 12))
      XCTAssertEqual(count.label, "21")
      let preview = app.descendants(matching: .any).matching(identifier: "reviews.pending")
      XCTAssertEqual(preview.count, 5)
      for row in preview.allElementsBoundByIndex {
        XCTAssertTrue(row.label.contains(first), "The oldest submissions should appear first")
      }
      XCTAssertEqual(app.buttons.matching(identifier: "reviews.thumbnail").count, 5)
      let open = app.buttons["reviews.open"]
      try reveal(open, in: app)
      snap("Five pending reviews in Settings", in: app)
      open.tap()

      let next = app.buttons["reviews.next"]
      let previous = app.buttons["reviews.previous"]
      let firstPage = app.staticTexts["1 / 2"]
      let lastPage = app.staticTexts["2 / 2"]
      XCTAssertTrue(firstPage.waitForExistence(timeout: 15))
      XCTAssertTrue(app.staticTexts[first].firstMatch.waitForExistence(timeout: 5))
      XCTAssertTrue(next.isEnabled)
      XCTAssertFalse(previous.isEnabled)
      snap("First review page", in: app)
      next.tap()
      XCTAssertTrue(lastPage.waitForExistence(timeout: 15))
      XCTAssertTrue(app.staticTexts[last].waitForExistence(timeout: 5))
      XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "Na fila")).count, 1)
      XCTAssertFalse(next.isEnabled)
      XCTAssertTrue(previous.isEnabled)
      snap("Last review page with item 21", in: app)
      try enlargePhoto(in: app)
      app.buttons["reviews.photo.close"].tap()
      XCTAssertTrue(previous.wait(for: \.isHittable, toEqual: true, timeout: 6))
      previous.tap()
      XCTAssertTrue(firstPage.waitForExistence(timeout: 15))
      XCTAssertTrue(app.staticTexts[first].firstMatch.waitForExistence(timeout: 5))
      XCTAssertFalse(previous.isEnabled)
      app.buttons["Fechar"].firstMatch.tap()
      XCTAssertTrue(count.waitForExistence(timeout: 8))
      XCTAssertEqual(count.label, "21")

      let state = try await post("state", ["reviewPreview": true])
      XCTAssertEqual(state["pendingCount"] as? Int, 21)
      let rows = try XCTUnwrap(state["reviews"] as? [[String: Any]])
      XCTAssertEqual(rows.count, 5)
      XCTAssertTrue(rows.allSatisfy { $0["status"] as? String == "pending" })
      XCTAssertEqual((state["tickets"] as? [Any])?.count, 0)
      try reveal(app.buttons["account.logout"], in: app)
      confirmLogout(app)
      XCTAssertTrue(app.textFields["account.email"].waitForExistence(timeout: 10))
      // WalletTests.tearDown deletes the synthetic account and its 21 photos.
    }
  }
#endif
