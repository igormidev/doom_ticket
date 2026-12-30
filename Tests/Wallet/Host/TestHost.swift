#if targetEnvironment(simulator)
  import SwiftUI

  enum WalletFixtureNetwork {
    @MainActor private static var lostReplies: [String: Int] = [:]
    @MainActor private static var hasGame = false

    @MainActor static func afterResponse(_ action: String, body: [String: Any]) throws {
      if action == "game" { hasGame = true }
      if action == "use", ProcessInfo.processInfo.arguments.contains("-loseUseReplies"),
         lostReplies[action, default: 0] < 2 {
        lostReplies[action, default: 0] += 1
        throw URLError(.networkConnectionLost)
      }
      if action == "modifier", let item = body["item"] as? String,
         ["shieldBronze", "current200"].contains(item),
         ProcessInfo.processInfo.arguments.contains("-loseModifierReplies"), lostReplies[item, default: 0] < 2 {
        lostReplies[item, default: 0] += 1
        throw URLError(.networkConnectionLost)
      }
    }

    @MainActor static func beforeRequest(_ action: String) async throws {
      if action == "prepareChest", ProcessInfo.processInfo.arguments.contains("-slowPreview") {
        try await Task.sleep(for: .seconds(7))
      }
      if action == "openChest", ProcessInfo.processInfo.arguments.contains("-slowChest") {
        try await Task.sleep(for: .seconds(12))
      }
      if action == "game", hasGame, ProcessInfo.processInfo.arguments.contains("-slowGameRefresh") {
        try await Task.sleep(for: .seconds(5))
      }
      guard ProcessInfo.processInfo.arguments.contains("-delayedHabitFailure") else { return }
      if action == "habitState" { try await Task.sleep(for: .seconds(15)) }
      if action == "habitState" || action == "state" { throw URLError(.timedOut) }
    }
  }

  struct BonusFixture: View {
    @EnvironmentObject private var account: Account
    let ticket = Ticket(id: "sample", taskId: "amethyst", platform: "amethyst", seconds: 59,
                        earnedAt: Date(), usedAt: nil, expiresAt: nil, usedOn: nil,
                        target: nil, targets: nil, isAmethyst: true, centiseconds: 5999)
    @State private var user = UUID().uuidString
    var body: some View {
      Workspace(state: Snapshot(
        userId: user, apiId: "", timezone: "UTC", email: "", now: Date(), desktopAt: nil,
        tasks: [], tickets: [ticket], reviews: [], events: [],
        bonus: DailyBonus(day: "2026-12-29", previousCentiseconds: 5459,
                          earnedCentiseconds: 540, balanceCentiseconds: 5999)))
        .onChange(of: account.page) { _, new in
          if new == .goals { account.report(URLError(.cancelled), context: "Cancelado") }
          if new == .rewards { account.report(Problem("Teste de conexão"), context: "Falha ao sincronizar") }
        }
    }
  }

  /// Test host for the wallet component only. Screen Time setup and device
  /// management belong to Phone and are not exercised by this simulator test.
  @main struct TestHost: App {
    @StateObject private var account = Account(prepareUnlock: { _ in }, confirmUnlock: {})
    @State private var reward = 20
    var body: some Scene {
      WindowGroup {
        Group {
          if ProcessInfo.processInfo.arguments.contains("-amethyst") {
            BonusFixture()
          } else if ProcessInfo.processInfo.arguments.contains("-habitHistory") {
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
            Workspace(state: state).modifier(RefreshOnActivation())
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
          if Set(ProcessInfo.processInfo.arguments).isDisjoint(with: ["-compactRewards", "-habitHistory", "-amethyst"]) {
            await account.refresh()
          }
        }
      }
    }
  }
#endif
