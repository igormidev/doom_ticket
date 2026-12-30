import AVFoundation

/// Tiny non-musical contact sounds. Playback follows the animation that owns
/// this instance. Never switch the app's audio category while it is recording.
final class RewardSound: @unchecked Sendable {
  enum Cue: CaseIterable, Sendable {
    case arrival, tap1, tap2, tap3, reveal, transfer, forge

    var length: Double {
      switch self {
      case .arrival: 0.65
      case .tap1, .tap2, .tap3: 0.11
      case .reveal: 0.42
      case .transfer: 0.72
      case .forge: 0.24
      }
    }

    // A wooden knock, a short sparkle, air moving into a crystal, or an anvil
    // impact. The envelope ends in silence even when another cue interrupts it.
    func wave() -> Data {
      let rate = 24000
      let frames = Int(length * Double(rate))
      var data = Data("RIFF".utf8)
      func append<T: FixedWidthInteger>(_ value: T) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
      }
      append(UInt32(36 + frames * 2))
      data.append(Data("WAVEfmt ".utf8))
      append(UInt32(16))
      append(UInt16(1))
      append(UInt16(1))
      append(UInt32(rate))
      append(UInt32(rate * 2))
      append(UInt16(2))
      append(UInt16(16))
      data.append(Data("data".utf8))
      append(UInt32(frames * 2))
      var seed: UInt32 = 5239
      for i in 0..<frames {
        let t = Double(i) / Double(rate)
        let phase = 2 * Double.pi * t
        let u = t / length
        seed = seed &* 1_664_525 &+ 1_013_904_223
        let noise = Double(seed) / Double(UInt32.max) * 2 - 1
        let sample: Double
        switch self {
        case .arrival:
          // Air rush, padded landing and a small brass latch rebounding.
          let flight = min(1, t / 0.39)
          let wind = (0.14 * noise + 0.31 * sin(phase * (275 + flight * 195))) * pow(sin(.pi * flight), 2)
          let d = max(0, t - 0.39)
          let thump = sin(2 * .pi * d * (158 - d * 224)) * exp(-26 * d)
          let click = max(0, d - 0.046)
          let latch = (sin(7062 * click) + 0.4 * sin(12377 * click)) * exp(-43 * click)
          sample = wind + thump + 0.32 * latch
        case .tap1, .tap2, .tap3:
          let center = self == .tap1 ? 360.0 : self == .tap2 ? 425.0 : 530.0
          let thud = sin(phase * center * (1 - u * 0.16)) * exp(-46 * t)
          sample = thud + 0.34 * (sin(phase * 1427) + noise) * exp(-135 * t)
        case .reveal:
          let glint = sin(phase * 1328) + 0.48 * sin(phase * 2141) + 0.3 * sin(phase * 3561)
          sample = (0.54 * glint + noise * 0.15) * exp(-10 * t)
        case .transfer:
          let wind = sin(phase * (336 + u * u * 326)) * 0.3 + 0.11 * noise
          sample = wind * sin(.pi * u)
        case .forge:
          let metal = sin(phase * 731) * 0.68 + sin(phase * 1931) * 0.28
          sample = metal * exp(-18 * t) + (noise * 0.5 + sin(phase * 144)) * exp(-70 * t)
        }
        let fade = min(1, Double(i) / 24, Double(frames - i - 1) / 40)
        append(Int16(clamping: Int(sample * fade * 13500)))
      }
      return data
    }
  }

  // All player state and session activation are confined to this queue.
  private let playback = DispatchQueue(label: "DoomTicket.RewardSound", qos: .userInitiated)
  private var players = [Cue: AVAudioPlayer]()

  func prepare(_ cues: Cue...) {
    playback.async { self.load(cues) }
  }

  private func load(_ cues: [Cue]) {
    #if os(iOS)
      // Preparing the first player activates its session. Mix short effects
      // with existing audio and leave any active recording category alone.
      let session = AVAudioSession.sharedInstance()
      if session.category == .soloAmbient {
        do { try session.setCategory(.ambient) }
        catch { return }
      }
    #endif
    for cue in cues where players[cue] == nil {
      players[cue] = try? AVAudioPlayer(data: cue.wave())
      players[cue]?.prepareToPlay()
    }
  }

  func play(_ cue: Cue) {
    let contact = ContinuousClock.now
    playback.async {
      self.load([cue])
      self.silence()
      // A slow route change must not play a knock after the swing ends.
      guard ContinuousClock.now - contact < .milliseconds(cue == .arrival ? 210 : 55) else { return }
      self.players[cue]?.currentTime = 0
      self.players[cue]?.play()
    }
  }

  func stop() {
    playback.async { self.silence() }
  }

  private func silence() {
    for player in players.values where player.isPlaying { player.stop() }
  }
}
