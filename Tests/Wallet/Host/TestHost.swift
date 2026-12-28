#if targetEnvironment(simulator)
  import SwiftUI

  /// Test host for the wallet component only. Screen Time setup and device
  /// management belong to Phone and are not exercised by this simulator test.
  @main struct TestHost: App {
    @StateObject private var account = Account(prepareUnlock: { _ in }, confirmUnlock: {})
    @State private var reward = 20
    var body: some Scene {
      WindowGroup {
        Group {
          if ProcessInfo.processInfo.arguments.contains("-habitHistory") {
            HistoryFixture()
          } else if ProcessInfo.processInfo.arguments.contains("-compactRewards") {
            Form {
              Section(L("Change reward", "Alterar recompensa")) {
                RewardInput(reward: $reward)
              }
            }
            .frame(width: 320)
            .dynamicTypeSize(.accessibility1)
          } else if let state = account.state {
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
        .task {
          if Set(ProcessInfo.processInfo.arguments).isDisjoint(with: ["-compactRewards", "-habitHistory"]) {
            await account.refresh()
          }
        }
      }
    }
  }
#endif
