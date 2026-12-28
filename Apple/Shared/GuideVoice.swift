import AVFoundation
import Combine

@MainActor
final class GuideVoice: ObservableObject {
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
    @Published private(set) var paused = false

    func play(_ name: String) {
        stop()
        elapsed = 0
        unavailable = false
        paused = false
        timer = Task { [weak self] in
            let recording = await Task.detached(priority: .userInitiated) { () -> PreparedAudio? in
                guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else { return nil }
                #if os(iOS)
                // Preparing the session can block. Ambient respects the user's
                // audio and silent-mode settings.
                try? AVAudioSession.sharedInstance().setCategory(.ambient)
                #endif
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
