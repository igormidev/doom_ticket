import SwiftUI

@main struct DoomTicketApp: App {
  @StateObject private var account = Account()
  @AppStorage("language") var language =
    Locale.preferredLanguages.first?.hasPrefix("pt") == true ? "pt-BR" : "en"
  var content: some View {
    Root().environmentObject(account)
      .id(language).environment(\.locale, Locale(identifier: language))
      .preferredColorScheme(.dark).tint(Color.gold)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color.ink.ignoresSafeArea())
  }
  var body: some Scene {
    #if os(macOS)
      Window("Doom Ticket", id: "home") {
        content.frame(minWidth: 660, minHeight: 470)
          .background(WorkspaceWindow())
          .onOpenURL { url in
            guard url.scheme == "doomtickettickets", url.host == "wallet" else { return }
            account.handleWalletLink(url)
            NSApp.activate(ignoringOtherApps: true)
          }
      }.windowStyle(.hiddenTitleBar).windowResizability(.contentMinSize)
        .commands {
          CommandGroup(replacing: .appSettings) {
            Button(L("Settings…", "Ajustes…")) { account.page = .settings }
              .keyboardShortcut(",", modifiers: .command)
          }
        }
    #else
      WindowGroup { content }
    #endif
  }
}
