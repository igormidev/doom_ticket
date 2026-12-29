import AppKit

/// Live contract check. The only account touched is the one registered in
/// this process. No camera, CLI or AI subscriptions are used.
@main enum CloudQueue {
  struct Page: Decodable {
    let reviews: [Review]
    let total: Int
  }
  struct Photo: Decodable { let image: Data }

  static func check(_ valid: Bool, _ message: String) throws {
    guard valid else { throw Problem(message) }
  }

  @MainActor static func main() async throws {
    let image = NSImage(size: NSSize(width: 128, height: 128))
    image.lockFocus()
    NSColor.systemIndigo.setFill()
    NSRect(x: 0, y: 0, width: 128, height: 128).fill()
    image.unlockFocus()
    let jpeg = NSBitmapImageRep(data: image.tiffRepresentation!)!.representation(using: .jpeg, properties: [:])!
    let account: TokenReply = try await API.post("register", [
      "email": "queue-\(UUID().uuidString.lowercased())@example.com",
      "password": UUID().uuidString, "timezone": "Etc/UTC",
    ])
    var failure: Error?
    do { try await exercise(account.token, jpeg) } catch { failure = error }
    let _: Empty = try await API.post("delete", ["confirm": true], token: account.token)
    do {
      let _: Snapshot = try await API.post("state", token: account.token)
      throw Problem("Unexpected active session")
    } catch let error as ServerError where error.error == "unauthorized" {
      print("PASS temporary cloud account deleted and session revoked")
    }
    if let failure { throw failure }
  }

  static func exercise(_ token: String, _ jpeg: Data) async throws {
    let created: Snapshot = try await API.post("create", [
      "kind": "photo", "title": "Synthetic image", "question": "Is the square purple?",
      "dailyLimit": 5, "rewardSeconds": 300, "requestId": UUID().uuidString,
    ], token: token)
    guard let goal = created.tasks.first else { throw Problem("Missing habit") }
    for _ in 0..<3 {
      let _: Snapshot = try await API.post("photo", [
        "taskId": goal.id, "image": jpeg.base64EncodedString(), "requestId": UUID().uuidString,
      ], token: token)
    }

    func page(_ section: String, index: Int = 0, size: Int = 12) async throws -> Page {
      try await API.post("reviewPage", ["section": section, "page": index, "pageSize": size], token: token)
    }
    func select(_ id: String) async throws -> Lease {
      try await API.post("claim", ["planner": true, "selected": true, "reviewId": id], token: token)
    }
    func finish(_ job: Lease, _ status: String) async throws -> Snapshot {
      guard let id = job.reviewId, let lease = job.lease else { throw Problem("Missing lease") }
      return try await API.post("result", [
        "requestId": UUID().uuidString, "reviewId": id, "lease": lease, "status": status,
        "message": "Synthetic \(status)", "reviewPreview": true,
      ], token: token)
    }
    let pending = try await page("queue")
    let ids = pending.reviews.map(\.id)
    try check(ids.count == 3 && pending.total == 3, "Expected three pending photos")
    for index in [2, 0] {
      let job = try await select(ids[index])
      try check(job.reviewId == ids[index] && job.taskId == goal.id, "Selection mismatch")
      try check(job.image == jpeg.base64EncodedString(), "Wrong attachment")
      let result = try await finish(job, index == 2 ? "approved" : "rejected")
      try check(result.tickets.count == 1 && result.available.first?.seconds == 300, "Wrong reward")
      let stale = try await select(ids[index])
      try check(stale.reviewId == nil, "Stale selection claimed another item")
      do {
        let _: Photo = try await API.post("reviewPhoto", ["thumbnail": false, "reviewId": ids[index]], token: token)
        throw Problem("Finalized photo still available")
      } catch let error as ServerError where error.error == "missing_photo" {}
    }
    let remaining = try await page("queue")
    try check(remaining.reviews.map(\.id) == [ids[1]], "Unselected item changed")
    let latest = try await page("history", size: 1)
    let prior = try await page("history", index: 1, size: 1)
    try check(latest.total == 2 && latest.reviews.first?.id == ids[0] && prior.reviews.first?.id == ids[2],
              "Expected reverse decision order across two pages")
    print("PASS selected order, per-page history, one credit and deleted final photos")
    let job: Lease = try await API.post("claim", ["planner": true], token: token)
    try check(job.reviewId == ids[1], "FIFO did not resume with the unselected job")
    _ = try await finish(job, "error")
    let first = try await page("history", size: 1).reviews.first
    try check(first?.status == "error" && first?.message == "Synthetic error" &&
              first?.completedAt != nil && first?.hasPhoto == true, "Missing error or retry evidence")
    let retry: Lease = try await API.post("claim", ["reviewId": ids[1]], token: token)
    try check(retry.image == jpeg.base64EncodedString(), "Retry lost the photo")
    _ = try await finish(retry, "approved")
    let history = try await page("history")
    try check(history.total == 3 && history.reviews.allSatisfy { !$0.hasPhoto }, "Bad history after retry")
    print("PASS run all, retained evidence during error and successful retry")
  }
}
