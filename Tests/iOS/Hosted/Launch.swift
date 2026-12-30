import SwiftUI

// Only the temporary project uses this entry point. Never launch the production
// root view, restore a session, request permission, monitor apps or apply shields.
@main struct HostedDeviceChecks: App {
  var body: some Scene {
    WindowGroup {
      Text("Doom Ticket · XCTest").foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }
  }
}

enum HostedKeychain {
  static let service = "org.example.doomticket.hosted-test." + UUID().uuidString
  static let account = "temporary-xctest"
}

// The staged Account.swift keeps its network, persistence and session code.
// Only its interactions with device restrictions are replaced here.
struct HostedControls {
  static let shared = HostedControls()
  func prepareUnlock(seconds: Int) throws { throw Problem("No unlock in XCTest") }
  func confirmUnlock() throws { throw Problem("No unlock in XCTest") }
  func reset(delete: Bool) {}
  func refresh(deadline: Date?, timezone: String, account: String, tasks: [Goal]?, ticketSeconds: Int?, isAmethyst: Bool) {}
  func usage() -> [(taskId: String, day: String, seconds: Int)] { [] }
}
