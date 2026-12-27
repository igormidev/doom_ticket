#if targetEnvironment(simulator)
  import SwiftUI

  /// Test host for the wallet component only. Screen Time setup and device
  /// management belong to Phone and are not exercised by this simulator test.
  @main struct TestHost: App {
    @StateObject private var account = Account(prepareUnlock: { _ in }, confirmUnlock: {})
    var body: some Scene {
      WindowGroup {
        Group {
          if let state = account.state {
            Workspace(state: state)
          } else if account.token != nil {
            Text(account.problem ?? "Loading")
          } else {
            Login()
          }
        }
        .environmentObject(account)
        .preferredColorScheme(.dark).tint(Color.gold)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.ink.ignoresSafeArea())
        .task { await account.refresh() }
      }
    }
  }
#endif
