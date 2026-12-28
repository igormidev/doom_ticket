import AVFoundation
import SwiftUI

private struct GuideStep {
    let title: String
    let guidance: String
    let firstCue: Double
    let secondCue: Double

    static func step(_ index: Int) -> GuideStep {
        switch index {
        case 0:
            return GuideStep(
                title: L("Allow Screen Time", "Permita o Tempo de Uso"),
                guidance: L("Tap Allow Screen Time below. When your iPhone asks, tap Continue and confirm your identity.",
                            "Toque em Permitir Tempo de Uso. Quando o iPhone pedir autorização, toque em Continuar e confirme sua identidade."),
                firstCue: portuguese ? 3.34 : 2.19, secondCue: portuguese ? 6.52 : 4.81)
        case 1:
            return GuideStep(
                title: L("Choose what to pause", "Escolha o que pausar"),
                guidance: L("Tap Choose apps. Expand a category, select individual apps and confirm with the checkmark.",
                            "Toque em Escolher apps. Abra uma categoria, marque os apps que deseja pausar e confirme no ✓."),
                firstCue: portuguese ? 1.69 : 1.49, secondCue: portuguese ? 5.43 : 4.95)
        default:
            return GuideStep(
                title: L("Tear to unlock", "Rasgue para liberar"),
                guidance: L("Tap a ticket and swipe down the dotted line. Time keeps running, even if you switch apps.",
                            "Toque em um bilhete e deslize para baixo na linha pontilhada. O tempo continua correndo, mesmo se trocar de app."),
                firstCue: portuguese ? 1.35 : 1.04, secondCue: portuguese ? 4.29 : 3.05)
        }
    }
}

@MainActor
private final class GuideVoice: ObservableObject {
    // Ownership moves to the main actor once the worker finishes preparing
    // the player. No audio object is accessed by two tasks at once.
    private struct PreparedAudio: @unchecked Sendable {
        let player: AVAudioPlayer?
    }

    @Published private(set) var elapsed: Double = 0
    @Published private(set) var duration: Double = 1
    @Published private(set) var unavailable = false
    @Published var muted: Bool = false {
        didSet { player?.volume = muted ? 0 : 1 }
    }

    private var player: AVAudioPlayer?
    private var timer: Task<Void, Never>?
    private var paused = false

    func play(_ step: Int) {
        stop()
        elapsed = 0
        unavailable = false
        paused = false
        let name = "Guide-\(L("en", "pt"))-\(step)"
        timer = Task { [weak self] in
            let recording = await Task.detached(priority: .userInitiated) { () -> PreparedAudio? in
                guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else { return nil }
                // Preparing the session can block. Ambient respects the user's
                // audio and silent-mode settings.
                try? AVAudioSession.sharedInstance().setCategory(.ambient)
                let audio = try? AVAudioPlayer(contentsOf: url)
                audio?.prepareToPlay()
                return PreparedAudio(player: audio)
            }.value
            guard !Task.isCancelled else { return }
            self?.begin(recording?.player)
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(42))
                guard let self, !Task.isCancelled else { return }
                if self.paused { continue }
                // The recorded audio is the animation clock, including after
                // replay or return from Settings. Fall back only without audio.
                if self.unavailable {
                    self.elapsed += 0.042
                } else if let player = self.player, player.isPlaying {
                    self.elapsed = player.currentTime
                } else {
                    self.elapsed = self.duration
                }
                if self.elapsed >= self.duration { return }
            }
        }
    }

    private func begin(_ recording: AVAudioPlayer?) {
        player = recording
        player?.volume = muted ? 0 : 1
        duration = player?.duration ?? 9
        unavailable = player == nil || (!paused && player?.play() != true)
    }

    func pause(_ value: Bool) {
        guard elapsed < duration, paused != value else { return }
        paused = value
        if value { player?.pause() } else { player?.play() }
    }

    func stop() {
        timer?.cancel()
        player?.stop()
        player = nil
    }
}

struct PhoneGuide: View {
    @AppStorage("guideComplete") private var complete = false
    @ObservedObject private var controls = PhoneControls.shared
    @StateObject private var voice = GuideVoice()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var step = 0
    @State private var asking = false
    @State private var hasSelection = false

    private var page: GuideStep { .step(step) }
    private var heading: Color { [Color.gold, .iris, .sea][step] }
    private var accessProblem: String? { step == 0 ? controls.problem : nil }

    var body: some View {
        GeometryReader { bounds in
            ScrollView {
                VStack(alignment: .leading, spacing: accessProblem == nil ? 18 : 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Wordmark().fixedSize()
                            Spacer()
                            audioControls
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Wordmark()
                            audioControls
                        }
                    }
                    HStack(spacing: 7) {
                        ForEach(0..<3, id: \.self) { i in
                            Capsule().fill(i <= step ? heading : .white.opacity(0.12)).frame(height: 4)
                        }
                        Text("\(step + 1) / 3").font(.caption.weight(.bold)).monospacedDigit()
                            .foregroundStyle(.secondary).padding(.leading, 5)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(L("Step \(step + 1) of 3", "Passo \(step + 1) de 3"))
                    Spacer(minLength: 0)
                    Text(page.title)
                        .font(.system(.largeTitle, design: .rounded, weight: .black))
                        .fixedSize(horizontal: false, vertical: true)
                    if step < 2 {
                        GuideScreen(step: step, time: voice.elapsed, reduceMotion: reduceMotion)
                            .id(step)
                            // Cropping the full-height screenshots leaves their
                            // original hit area over the narration controls.
                            .allowsHitTesting(false)
                    } else {
                        GuideTicket(time: voice.elapsed, reduceMotion: reduceMotion)
                            .allowsHitTesting(false)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        ProgressView(value: min(voice.elapsed, voice.duration), total: voice.duration)
                            .tint(heading).accessibilityHidden(true)
                        if let accessProblem {
                            Text(accessProblem).font(.callout).foregroundStyle(Color.berry)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("guide.permission.issue")
                        } else {
                            Text(page.guidance).font(.body).lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if voice.unavailable {
                            Text(L("Narration unavailable.", "Narração indisponível."))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    actions
                }
                .padding(.vertical, 18).padding(.horizontal, 22)
                .frame(maxWidth: 465, minHeight: bounds.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            if controls.approved { step = 1 }
            voice.play(step)
        }
        .onChange(of: controls.approved) { _, allowed in
            if allowed && step == 0 { move(to: 1) }
            if !allowed && step != 0 { move(to: 0) }
        }
        .onChange(of: phase) { _, value in voice.pause(value != .active) }
        .onDisappear { voice.stop() }
    }

    private var audioControls: some View {
        HStack(spacing: 6) {
            Button { voice.play(step) } label: { tool("arrow.counterclockwise") }
                .accessibilityLabel(L("Replay this step", "Repetir esta etapa"))
            Button { voice.muted.toggle() } label: {
                tool(voice.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
            }
            .accessibilityLabel(voice.muted ? L("Enable voice", "Ativar voz") : L("Mute voice", "Silenciar voz"))
        }
        .buttonStyle(.plain)
    }

    private func tool(_ name: String) -> some View {
        Image(systemName: name).font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .background(Color.white.opacity(0.08), in: Circle())
    }

    private func secondaryAction(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var actions: some View {
        if step == 0 {
            Button {
                asking = true
                voice.stop()
                Task {
                    await controls.authorize()
                    asking = false
                    if controls.approved && step == 0 { move(to: 1) }
                }
            } label: {
                if asking { ProgressView() }
                else { Text(L("Allow Screen Time", "Permitir Tempo de Uso")) }
            }
            .buttonStyle(Primary()).disabled(asking)
            .shadow(color: glow, radius: 14)
            if accessProblem != nil {
                secondaryAction(L("Open Settings", "Abrir Ajustes")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .foregroundStyle(Color.gold)
            }
        } else if step == 1 {
            PhoneBlockPicker(label: L("Choose apps", "Escolher apps"),
                             onOpen: { voice.stop() }, onApplied: { move(to: 2) })
                .buttonStyle(Primary(color: .iris))
                .shadow(color: glow, radius: 14)
                .onAppear { hasSelection = PhoneBlockPicker.hasSavedSelection }
            secondaryAction(hasSelection
                ? L("Keep current selection", "Continuar com a seleção atual")
                : L("Choose later in Settings", "Escolher depois nos Ajustes")
            ) { move(to: 2) }
            .foregroundStyle(.secondary)
        } else {
            Button(L("Open my wallet", "Abrir minha carteira")) { complete = controls.approved }
                .buttonStyle(Primary(color: .sea))
            secondaryAction(L("Back to app selection", "Voltar à seleção de apps")) { move(to: 1) }
                .foregroundStyle(.secondary)
        }
    }

    private var glow: Color {
        guard voice.elapsed < page.firstCue, !reduceMotion else { return .clear }
        return heading.opacity(0.24 + sin(voice.elapsed * 5) * 0.10)
    }

    private func move(to index: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { step = index }
        voice.play(index)
    }
}

private struct GuideScreen: View {
    let step: Int
    let time: TimeInterval
    let reduceMotion: Bool
    @State private var picture: UIImage?
    @State private var confirmation: UIImage?

    var body: some View {
        let page = GuideStep.step(step)
        // Coordinates are fractions of the unmodified iPhone 17e screenshots.
        let top = step == 0 ? 0.33 : 0.056
        let height = step == 0 ? 0.369 : 0.326
        let second = step == 1 && time >= page.secondCue
        let x = step == 0 ? 0.31 : 0.902
        let y = step == 0 ? 0.60 : (second ? 0.101 : 0.282)
        let source = "doom-\(L("en", "pt"))-\(step == 0 ? "permission" : "picker")"
        GeometryReader { space in
            let width = space.size.width
            let fullHeight = width * 2532 / 1170
            let pulse = reduceMotion ? 0 : sin(time * 5)
            ZStack(alignment: .topLeading) {
                if step == 0, time >= page.secondCue, let confirmation {
                    // The second system sheet can offer a passcode or biometrics.
                    // Show its lower section at full width, with no tiny text.
                    let target = fullHeight * (0.876 - 0.695)
                    VStack(spacing: 0) {
                        // Keep the crop and the cue aligned even at accessibility sizes.
                        ViewThatFits(in: .vertical) {
                            Text(L("Confirm using your passcode or Face ID.",
                                   "Confirme com o código ou Face ID."))
                                .fixedSize(horizontal: false, vertical: true)
                            Text(L("Confirm your identity", "Confirme sua identidade"))
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "lock.shield.fill").font(.system(size: 22))
                        }
                        .font(.subheadline.bold()).multilineTextAlignment(.center)
                        .padding(.horizontal, 10).frame(maxWidth: .infinity)
                        .frame(height: fullHeight * (height - 0.305))
                        .background(Color.white.opacity(0.075))
                        ZStack(alignment: .topLeading) {
                            Image(uiImage: confirmation).resizable().frame(width: width, height: fullHeight)
                                .offset(y: -fullHeight * 0.695)
                            Capsule().stroke(Color.gold, lineWidth: 3.5)
                                .frame(width: width * 0.82, height: width * 0.145)
                                .position(x: width * 0.5, y: target)
                            Image(systemName: "arrow.down.circle.fill")
                                .symbolRenderingMode(.palette).foregroundStyle(Color.ink, Color.gold)
                                .font(.system(size: width * 0.10, weight: .black))
                                .position(x: width * 0.5, y: target - width * 0.15 - pulse * 3)
                        }
                        .frame(width: width, height: fullHeight * 0.305, alignment: .topLeading).clipped()
                    }
                } else if let picture {
                    Image(uiImage: picture).resizable().frame(width: width, height: fullHeight)
                        .offset(y: -fullHeight * top)
                }
                if time >= page.firstCue && !(step == 0 && time >= page.secondCue && confirmation != nil) {
                    let target = CGPoint(x: width * x, y: fullHeight * (y - top))
                    let ringWidth = width * (step == 0 ? 0.37 : 0.122)
                    let ringHeight = width * (step == 0 ? 0.131 : 0.122)
                    Capsule().stroke(Color.gold, lineWidth: 3.5)
                        .frame(width: ringWidth, height: ringHeight)
                        .shadow(color: .black.opacity(0.4), radius: 3)
                        .position(target)
                    Image(systemName: step == 0 ? "arrow.up.circle.fill" : "arrow.right.circle.fill")
                        .symbolRenderingMode(.palette).foregroundStyle(Color.ink, Color.gold)
                        .font(.system(size: width * 0.10, weight: .black))
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                        .position(x: target.x - (step == 0 ? 0 : width * 0.13 + pulse * 3),
                                  y: target.y + (step == 0 ? width * 0.125 + pulse * 3 : 0))
                }
            }
        }
        .aspectRatio(1170 / (2532 * height), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 21))
        .overlay { RoundedRectangle(cornerRadius: 21).stroke(.white.opacity(0.13)) }
        .task(id: source) {
            if let url = Bundle.main.url(forResource: source, withExtension: "png") {
                picture = UIImage(contentsOfFile: url.path)
            }
            if step == 0, let url = Bundle.main.url(forResource: "doom-\(L("en", "pt"))-approval", withExtension: "png") {
                confirmation = UIImage(contentsOfFile: url.path)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct GuideTicket: View {
    let time: TimeInterval
    let reduceMotion: Bool

    var body: some View {
        let page = GuideStep.step(2)
        let progress = min(1, max(0, (time - page.firstCue) / (page.secondCue - page.firstCue)))
        let torn = progress >= 1
        VStack(spacing: 22) {
            GeometryReader { space in
                Pass(seconds: 300, title: L("Read a chapter", "Ler um capítulo"), torn: torn && !reduceMotion)
                .overlay {
                    if !torn {
                        GeometryReader { bounds in
                            let position = reduceMotion ? 0.45 : progress
                            let center = bounds.size.width * 0.76
                            Capsule().fill(.white).frame(width: 5, height: position * 146)
                                .position(x: center, y: position * 73)
                            Image(systemName: "arrow.down.circle.fill")
                                .symbolRenderingMode(.palette).foregroundStyle(Color.ink, .white)
                                .font(.title).position(x: center, y: position * 146)
                        }
                    }
                }
                .scaleEffect(progress == 0 && !reduceMotion ? 0.92 : 1)
                .offset(x: torn && !reduceMotion ? 30 + space.size.width * 0.12 : 0)
                .animation(reduceMotion ? nil : .spring(duration: 0.38), value: progress == 0)
                .animation(reduceMotion ? nil : .easeIn(duration: 0.42), value: torn)
            }
            .frame(height: 146)
            HStack {
                Image(systemName: torn ? "lock.open.fill" : "hand.draw.fill")
                Text(torn ? clockText(300 - (time - page.secondCue)) : L("Example ticket", "Bilhete de exemplo"))
                    .monospacedDigit()
            }
            .font(.headline).foregroundStyle(Color.sea)
        }
        .frame(minHeight: 246)
        .accessibilityHidden(true)
    }
}
