import SwiftUI

// Keep the real grid, image loader, history and controls. Use a synthetic
// account so this test cannot reach the keychain, the backend or any CLI.
extension Color {
  static let ink = Color(red: 0.08, green: 0.077, blue: 0.14)
  static let gold = Color(red: 1, green: 0.78, blue: 0.30)
  static let iris = Color(red: 0.66, green: 0.66, blue: 1)
  static let berry = Color(red: 1, green: 0.59, blue: 0.70)
  static let sea = Color(red: 0.38, green: 0.89, blue: 0.76)
}

@MainActor final class Account: ObservableObject {
  let reviewPhotos = ReviewPhotos()
  let reviewActivity = ReviewActivity()
  var planReviewIssue: String?
  var reviewing = false
  var runs = [[String]]()
  var requests = 0
  let now = Date()
  lazy var state: Snapshot? = Snapshot(
    userId: "test", apiId: "", timezone: "Etc/UTC", email: "", pendingCount: 4,
    now: now, desktopAt: now, tasks: [], tickets: [], reviews: [], events: [])
  func refresh(ifOlderThan seconds: Double = 0) async {}
  func drainQueue(retry: String? = nil, selected: [String]? = nil) async {
    runs.append(selected ?? [retry ?? "all"])
  }

  func request<T: Decodable>(_ action: String, _ fields: [String: Any]) async throws -> T {
    if action == "reviewPhoto" {
      requests += 1
      precondition(fields["thumbnail"] as? Bool == false)
      let image = NSImage(size: NSSize(width: 256, height: 256))
      image.lockFocus()
      let index = Int(fields["reviewId"] as! String)!
      [NSColor.systemTeal, .systemIndigo, .systemBrown, .systemGreen][index].setFill()
      NSRect(x: 0, y: 0, width: 256, height: 256).fill()
      NSColor.white.withAlphaComponent(0.35).setFill()
      NSBezierPath(ovalIn: NSRect(x: 64, y: 64, width: 128, height: 128)).fill()
      image.unlockFocus()
      let data = try JSONEncoder().encode(["image": image.tiffRepresentation!])
      return try JSONDecoder().decode(T.self, from: data)
    }
    precondition(action == "reviewPage")
    let queue = fields["section"] as? String == "queue"
    let statuses = queue ? Array(repeating: "pending", count: 4) : ["approved", "rejected", "error"]
    let titles = ["Alongamento", "Praticar francês", "Desenhar", "Ler um capítulo"]
    let reviews = statuses.enumerated().map { index, status in
      Review(
        id: String(index), taskId: String(index), kind: queue ? "photo" : "planner",
        platform: "ios", status: status, createdAt: now,
        message: queue ? nil : ["Série de exercícios concluída.", "Falta o registro da duração.", "CLI indisponível."][index],
        logPath: nil, model: nil, seconds: nil, title: titles[index])
    }
    return ReviewPage(reviews: reviews, total: reviews.count) as! T
  }
}

private final class TestApp: NSApplication {
  override var isActive: Bool { true }
}

private final class TestWindow: NSWindow {
  override var canBecomeKey: Bool { true }
  override var isKeyWindow: Bool { true }
  override var isMainWindow: Bool { true }
}

@main struct QueueTests {
  @MainActor static func main() {
    let app = TestApp.shared
    app.setActivationPolicy(.accessory)
    Task { @MainActor in
      do { try await check() } catch { fatalError("Queue test failed: \(error)") }
      NSApp.terminate(nil)
    }
    app.run()
  }

  @MainActor private static func check() async throws {
    let checkHover = ProcessInfo.processInfo.environment["DOOM_TICKET_TEST_HOVER"] == "1"
    let account = Account()
    let bounds = NSRect(x: 0, y: 0, width: 820, height: 720)
    let window = TestWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
    window.alphaValue = 0
    window.ignoresMouseEvents = true
    window.hasShadow = false
    window.acceptsMouseMovedEvents = true
    window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
    let host = NSHostingView(rootView:
      MacReviewQueue(state: account.state!)
        .environment(\.scenePhase, .active)
        .environmentObject(account).environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "pt_BR")).background(Color.ink))
    window.contentView = host
    if checkHover {
      window.level = .floating
      window.orderFrontRegardless()
    } else {
      window.orderBack(nil)
    }
    defer { window.orderOut(nil) }

    func snap(_ name: String) throws {
      guard let path = ProcessInfo.processInfo.environment["QUEUE_RENDER_DIR"] else { return }
      let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
      host.cacheDisplay(in: host.bounds, to: bitmap)
      try bitmap.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
    }

    func click(_ x: CGFloat, _ y: CGFloat) async throws {
      for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(with: type,
          location: NSPoint(x: x, y: host.bounds.height - y), modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        window.sendEvent(event)
      }
      try await Task.sleep(for: .milliseconds(350))
    }

    // Sample both vertical edges of the first two cards, clear of the title,
    // checkmark and photo. The stroke should follow the pointer, then vanish.
    func hover(_ x: CGFloat, borders: [Bool]) async throws {
      let point = NSPoint(x: x, y: 540)
      for _ in 0..<12 {
        // Move only the invisible test window, never the physical cursor.
        let cursor = NSEvent.mouseLocation
        window.setFrameOrigin(NSPoint(x: cursor.x - point.x, y: cursor.y - point.y))
        try await Task.sleep(for: .milliseconds(45))
        let inside = host.bounds.contains(point)
        let enterExit = NSEvent.enterExitEvent(with: inside ? .mouseEntered : .mouseExited,
          location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)!
        if inside { host.mouseEntered(with: enterExit) } else { host.mouseExited(with: enterExit) }
        let move = NSEvent.mouseEvent(with: .mouseMoved, location: point, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
        NSApp.sendEvent(move)
        host.mouseMoved(with: move)
        try await Task.sleep(for: .milliseconds(240))
        let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let observed = [26, 255, 269, 498].map { edge in
          (edge - 6...edge + 6).contains { column in
            let color = bitmap.colorAt(x: bitmap.pixelsWide * column / 820, y: bitmap.pixelsHigh / 4)!
            return color.redComponent > 0.78 && color.greenComponent > 0.55 && color.blueComponent < 0.5
          }
        }
        if observed == borders { return }
      }
      preconditionFailure("Wrong selection border at \(point)")
    }

    try await Task.sleep(for: .milliseconds(800))
    try snap("normal")
    try await click(456, 50)
    try snap("selecting")
    if checkHover {
      try await hover(100, borders: [true, true, false, false])
      try snap("hover")
      try await hover(370, borders: [false, false, true, true])
      try await hover(-100, borders: [false, false, false, false])
      print("PASS queue hover follows the pointer and clears on exit")
    }
    try await click(90, 50)
    precondition(account.runs.isEmpty, "Empty selection must not run all")
    // Tap just inside one image and the footer of the second card.
    try await click(30, 100)
    try await click(449, 340)
    try snap("selected")
    try await click(30, 100)
    try await click(30, 100)
    try await click(90, 50)
    precondition(account.runs == [["1", "0"]], "Unexpected selection: \(account.runs)")
    try await click(90, 50)
    precondition(account.runs.last == ["all"])
    precondition(account.requests == 4, "Switching modes must reuse photos")
    account.reviewActivity.finished(id: "0", title: "Alongamento", status: "approved")
    account.reviewActivity.reportFailure("Não foi possível conectar.")
    precondition(account.reviewActivity.notices.map(\.status) == ["approved", "error"])
    try await Task.sleep(for: .milliseconds(400))
    try snap("feedback")
    account.reviewActivity.reset()
    precondition(account.reviewActivity.notices.isEmpty)
    for width: CGFloat in [445, 1220] {
      window.setContentSize(NSSize(width: width, height: 720))
      try await Task.sleep(for: .milliseconds(400))
      try snap("width-\(Int(width))")
    }
    print("PASS Mac queue selection, full run, thumbnail reuse, success and error notices")
  }
}
