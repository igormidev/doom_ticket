import AppKit
import SwiftUI

struct MacPermissionsView: View {
    @EnvironmentObject private var account: Account
    @ObservedObject private var focus = MacFocus.shared
    @StateObject private var voice = GuideVoice()
    @AppStorage("guideVoiceMuted") private var muted = false
    @Environment(\.scenePhase) private var phase
    @State private var showingRepair = false
    @State private var showingAccount = false
    @State private var showingHelp = false
    @State private var pausedByUser = false
    @State private var showGuide = false

    var body: some View {
        if showGuide && !focus.authorized {
            guide
        } else {
            ProgressView().task {
                // A settings change can arrive while the app is activating.
                // Confirm a denial before presenting anything or starting audio.
                guard !focus.checkPermission() else { return }
                do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
                focus.ifAccessMissing { showGuide = true }
            }
        }
    }

    private var guide: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                Spacer()
                Button(L("Help & privacy", "Ajuda e privacidade")) {
                    focus.ifAccessMissing { showingHelp = true }
                }.popover(isPresented: $showingHelp, arrowEdge: .bottom) { help }
                Button { showingAccount = true } label: {
                    Image(systemName: "person.crop.circle").font(.system(size: 21))
                        .frame(width: 30, height: 30).contentShape(Rectangle())
                }
                .accessibilityLabel(L("Account", "Conta"))
                .help(L("Switch accounts or manage your account", "Trocar ou gerenciar sua conta"))
                .popover(isPresented: $showingAccount, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        if let key = account.state?.agentKey {
                            LinkLocalAgent(key: key).buttonStyle(.bordered)
                            Divider()
                        }
                        AccountActions(compact: true)
                    }.padding(16).fixedSize()
                }
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .padding(.horizontal, 26).padding(.top, 12)
            Spacer(minLength: 20)
            AccessPreview(elapsed: voice.elapsed)
                .accessibilityHidden(true)
                .contentShape(Rectangle())
                .onTapGesture(perform: openSettings)
                .padding(.bottom, 42)
            VStack(spacing: 10) {
                Text(L("Turn on Doom Ticket", "Ative o Doom Ticket"))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                Text(L("Accessibility lets the app detect blocked sites in the active window.",
                       "Com a Acessibilidade, o app reconhece sites bloqueados na janela ativa."))
                    .font(.system(size: 16)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).lineSpacing(3)
                    .frame(maxWidth: 390).fixedSize(horizontal: false, vertical: true)
            }
            Button(action: openSettings) {
                HStack(spacing: 10) {
                    Text(L("Open Settings", "Abrir Ajustes"))
                    Image(systemName: "arrow.up.right").font(.body.weight(.bold))
                }
                .font(.system(size: 16, weight: .semibold))
                .padding(.horizontal, 26).frame(height: 44)
                .foregroundStyle(Color.ink).background(Color.gold, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain).keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("accessibility.open")
            .padding(.top, 26)
            Button(L("Already turned it on?", "A chave já está ligada?")) {
                focus.ifAccessMissing { showingRepair = true }
            }
            .buttonStyle(.borderless).padding(.top, 14)
            .popover(isPresented: $showingRepair, arrowEdge: .trailing) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("macOS hasn't confirmed access", "O macOS não confirmou o acesso")).font(.headline)
                    Text(L("If the switch is on, the entry may belong to a previous build. In Accessibility, select Doom Ticket and click −.",
                           "Se a chave está ligada, a entrada pode ser de uma versão anterior. Em Acessibilidade, selecione Doom Ticket e clique em −."))
                    addApp
                    Button(L("Open Accessibility", "Abrir Acessibilidade"), action: openSettings)
                }
                .fixedSize(horizontal: false, vertical: true).frame(width: 300, alignment: .leading).padding(20)
            }
            playback.padding(.top, 18)
            Spacer(minLength: 28)
            Color.clear.frame(height: 42).accessibilityHidden(true)
        }
        .onAppear {
            voice.muted = muted
            replay()
            if phase != .active { voice.pause(true) }
        }
        .onChange(of: phase) { _, value in
            if value == .active && focus.checkPermission() { voice.stop(); return }
            voice.pause(pausedByUser || value != .active)
        }
        .onDisappear { voice.stop() }
    }

    private func openSettings() {
        showingRepair = false
        focus.ifAccessMissing {
            guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"),
                  NSWorkspace.shared.open(url) else {
                showingHelp = true
                return
            }
        }
    }

    private func replay() {
        focus.ifAccessMissing {
            pausedByUser = false
            voice.play("Accessibility-" + L("en", "pt"))
        }
    }

    @ViewBuilder private var playback: some View {
        if voice.unavailable {
            Button(L("Retry narration", "Tentar ouvir de novo"), action: replay)
                .buttonStyle(.borderless)
        } else {
            let finished = voice.elapsed >= voice.duration
            let playLabel = finished ? L("Replay guide", "Repetir guia")
                : voice.paused ? L("Resume narration", "Continuar narração") : L("Pause narration", "Pausar narração")
            let soundLabel = muted ? L("Enable voice", "Ativar voz") : L("Mute voice", "Silenciar voz")
            HStack(spacing: 8) {
                Button {
                    if finished { replay() }
                    else {
                        guard !focus.checkPermission() else { return }
                        pausedByUser.toggle()
                        voice.pause(pausedByUser)
                    }
                } label: {
                    Image(systemName: finished ? "arrow.counterclockwise" : voice.paused ? "play.fill" : "pause.fill")
                        .frame(width: 28, height: 32).contentShape(Rectangle())
                }.accessibilityLabel(playLabel).help(playLabel)
                ProgressView(value: min(voice.elapsed, voice.duration), total: voice.duration)
                    .progressViewStyle(.linear).tint(Color.gold)
                    .frame(width: 92).accessibilityLabel(L("Narration", "Narração"))
                Text(clockText(voice.duration - voice.elapsed))
                    .font(.callout.monospacedDigit()).accessibilityHidden(true)
                Button {
                    muted.toggle()
                    voice.muted = muted
                } label: {
                    Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .frame(width: 28, height: 32).contentShape(Rectangle())
                }.accessibilityLabel(soundLabel).help(soundLabel)
            }.buttonStyle(.plain).font(.body.weight(.semibold)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var addApp: some View {
        Text(L("Click +, select this copy and turn it on. The app checks access automatically.",
               "Clique em +, adicione esta cópia e ative a chave. O app verifica o acesso sozinho."))
        Text(Bundle.main.bundleURL.path)
            .font(.callout.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
        Button(L("Show in Finder", "Mostrar no Finder")) {
            focus.ifAccessMissing {
                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            }
        }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Can’t find Doom Ticket?", "O Doom Ticket não aparece?")).font(.headline)
            Text(L("Open System Settings → Privacy & Security → Accessibility.",
                   "Abra Ajustes do Sistema → Privacidade e Segurança → Acessibilidade."))
            addApp
            Divider()
            Text(L("What gets synced?", "O que é sincronizado?")).font(.headline)
            Text(L("Only selected domains, app IDs and usage totals. Page content and full URLs stay on your Mac.",
                   "Só os domínios e IDs dos apps escolhidos e o tempo de uso. O conteúdo e as URLs completas ficam no Mac."))
        }.fixedSize(horizontal: false, vertical: true).frame(width: 314, alignment: .leading).padding(20)
    }
}

// The illustration can open Settings, but only macOS can change the actual switch.
private struct AccessPreview: View {
    let elapsed: TimeInterval
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var enabled: Bool { reduceMotion || elapsed >= (portuguese ? 4.3 : 3.25) }
    private var pointing: Bool { reduceMotion || elapsed >= (portuguese ? 3.45 : 2.65) }

    var body: some View {
        VStack(spacing: 0) {
            Text(L("Accessibility example", "Exemplo de Acessibilidade"))
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle().fill(.white.opacity(0.18)).frame(width: 10, height: 10)
                        }
                    }
                }.padding(.horizontal, 19).frame(height: 46)
            Divider()
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 50, height: 50)
                Text("Doom Ticket").font(.system(size: 19, weight: .medium))
                Spacer()
                Capsule().fill(enabled ? Color.blue : Color.white.opacity(0.21))
                    .frame(width: 54, height: 30)
                    .overlay(alignment: enabled ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 26, height: 26).padding(2)
                            .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
                    }
                    .animation(reduceMotion ? nil : .spring(duration: 0.32), value: enabled)
                    .overlay {
                        Image(nsImage: NSCursor.arrow.image).resizable().scaledToFit()
                            .frame(width: 34, height: 38)
                            .shadow(color: .black.opacity(0.38), radius: 5, y: 4)
                            .offset(x: pointing ? 18 : 60, y: pointing ? 24 : 54)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.52), value: pointing)
                    }
            }.padding(.leading, 18).padding(.trailing, 26).frame(height: 90)
        }
        .frame(width: 348)
        .background(LinearGradient(colors: [.white.opacity(0.13), .white.opacity(0.065)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 21))
        .overlay { RoundedRectangle(cornerRadius: 21).strokeBorder(.white.opacity(0.15)) }
        .background(Color.iris.opacity(0.12).blur(radius: 64))
    }
}
