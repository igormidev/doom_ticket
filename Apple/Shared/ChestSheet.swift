import SwiftUI

struct ChestSheet: View {
  let chest: Chest
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  @State private var sound = RewardSound()
  @State private var taps = 0
  @State private var contacting = false
  @State private var opening = false
  @State private var started: Date?
  @State private var hit: Date?
  @State private var prize: Prize?
  @State private var error: String?
  @State private var presented = false
  @State private var delayed = false

  private var waiting: Bool { opening && delayed && prize == nil }

  private var instruction: String {
    switch taps {
    case 0: L("Tap the chest three times", "Toque três vezes no baú")
    case 1: L("Two more taps", "Mais dois toques")
    case 2: L("One last tap", "Só mais um toque")
    default: L("Opening…", "Abrindo…")
    }
  }

  var body: some View {
    VStack(spacing: 8) {
      ScrollView {
        VStack(spacing: 16) {
          Text(
            prize != nil && !opening
              ? L("You found", "Você ganhou") : L("Treasure chest", "Baú de recompensa")
          )
          .font(.system(.title2, design: .rounded, weight: .heavy))
          .padding(.horizontal, 26).frame(minHeight: 44)
          Button(action: tap) {
            TimelineView(
              .animation(
                paused: reduced || phase != .active || (!contacting && (started == nil || !opening))
              )
            ) { frame in
              let elapsed = hit.map { frame.date.timeIntervalSince($0) } ?? 1
              let reveal = started.map { frame.date.timeIntervalSince($0) } ?? 0
              ChestScene(
                taps: taps, contact: elapsed, reveal: reveal, item: prize, reduced: reduced)
            }
            .aspectRatio(1, contentMode: .fit)
            #if os(macOS)
              .frame(maxWidth: 268)
            #else
              .frame(maxWidth: 322)
            #endif
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .allowsHitTesting(!opening && prize == nil)
          .accessibilityLabel(instruction)
          .accessibilityIdentifier("chest.open")
          .accessibilityHidden(prize != nil)
          .sensoryFeedback(.impact(weight: .light), trigger: taps) { a, b in b > a }
          if let prize, !opening {
            Text(prize.title).font(.system(.title, design: .rounded, weight: .black))
              .foregroundStyle(prize.metal.color)
            if case .ticket = prize.effect {
              Text(prize.detail)
            } else {
              Text(L("Added to Modifiers", "Adicionado a Modificadores")).foregroundStyle(
                .secondary)
              Text(prize.detail).font(.subheadline)
            }
          } else {
            HStack(spacing: 9) {
              ForEach(1...3, id: \.self) { n in
                Capsule().fill(n <= taps ? Color.gold : Color.white.opacity(0.18))
                  .frame(width: 29, height: 7)
              }
            }.accessibilityHidden(true)
            HStack(spacing: 9) {
              if waiting { ProgressView().controlSize(.small) }
              Text(instruction).font(.headline).contentTransition(.opacity)
            }
            if waiting {
              Text(L("You can close this window. We'll let you know when the reward arrives.",
                     "Pode fechar esta janela. Vamos avisar quando a recompensa chegar."))
                .font(.callout).foregroundStyle(.secondary)
                .accessibilityIdentifier("chest.waiting")
            }
            if let error {
              Text(error).foregroundStyle(Color.berry)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 22).padding(.bottom, 14)
        .frame(maxWidth: .infinity)
      }
      .scrollBounceBehavior(.basedOnSize)
      if prize != nil && !opening {
        Button(L("Done", "Concluir")) { dismiss() }
          .buttonStyle(Primary()).accessibilityIdentifier("chest.done")
          .padding(.horizontal, 20).padding(.bottom, 12)
      }
    }
    .overlay(alignment: .topTrailing) {
      if prize == nil {
        Button {
          presented = false
          dismiss()
        } label: {
          Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(L("Close", "Fechar"))
        .accessibilityIdentifier("chest.close").disabled(opening && !waiting)
      }
    }
    .padding(12).background(Color.ink.ignoresSafeArea())
    .interactiveDismissDisabled(opening && !waiting)
    .task(id: opening) {
      delayed = false
      guard opening else { return }
      do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
      delayed = true
    }
    .onAppear {
      presented = true
      sound.prepare(.tap1, .tap2, .tap3, .reveal)
    }
    .onChange(of: phase) { if phase != .active { sound.stop() } }
    .onDisappear { presented = false; sound.stop() }
    #if os(macOS)
      .frame(width: 440, height: 600)
    #else
      .presentationDetents([.large])
    #endif
  }

  private func tap() {
    guard taps < 3, prize == nil, !opening else { return }
    taps += 1
    error = nil
    contacting = true
    hit = .now
    sound.play(taps == 1 ? .tap1 : taps == 2 ? .tap2 : .tap3)
    let knock = taps
    Task {
      try? await Task.sleep(for: .milliseconds(175))
      if taps == knock { contacting = false }
    }
    guard taps == 3 else { return }

    // Start the third knock immediately. Don't show an invented award or
    // consume a second chest if the response takes longer than the motion.
    opening = true
    let session = account.token
    Task {
      let earliest = ContinuousClock.now + .milliseconds(190)
      defer {
        opening = false
        contacting = false
      }
      do {
        let id = try await account.openChest(chest)
        guard session == account.token else { return }
        guard let item = Prize(rawValue: id) else {
          account.notice = AppNotice(
            context: L("Reward collected", "Recompensa recebida"),
            detail: L("Update the app to view it.", "Atualize o app para ver o item."), reward: true)
          if presented { dismiss() }
          return
        }
        try await Task.sleep(until: earliest, clock: .continuous)
        guard session == account.token else { return }
        guard presented else {
          if account.showChest?.id != chest.id {
            account.notice = AppNotice(
              context: item.title, detail: item.detail, reward: true)
          }
          return
        }
        started = .now
        prize = item
        if !reduced { try await Task.sleep(for: .milliseconds(170)) }
        if presented && phase == .active { sound.play(.reveal) }
        try await Task.sleep(for: .milliseconds(reduced ? 425 : 860))
      } catch {
        guard session == account.token else { return }
        guard presented else {
          account.report(error, context: L("Check your rewards", "Confira suas recompensas"))
          await account.refreshGame(showLoading: false)
          return
        }
        if (error as? ServerError)?.error == "chest_unavailable" {
          account.report(
            error, context: L("This chest has already been opened.", "Este baú já foi aberto."))
          dismiss()
          await account.refresh()
        } else {
          taps = 2
          self.error = error.localizedDescription
        }
      }
    }
  }
}

struct ChestScene: View {
  let taps: Int
  let contact: Double
  let reveal: Double
  let item: Prize?
  let reduced: Bool

  var body: some View {
    let t = min(1, max(0, contact / 0.17))
    let swing = reduced ? 0 : sin(t * 4 * .pi) * (1 - t) * 8
    let rise = reduced ? 0 : sin(t * .pi)
    let strength = reduced ? 1 : 0.90 + Double(taps) * 0.048 + rise * 0.034
    let progress = reduced ? (item == nil ? 0.0 : 1.0) : min(1, max(0, reveal))
    ChestIllustration(phase: progress, item: item)
      .rotationEffect(.degrees(swing), anchor: .bottom)
      .scaleEffect(strength, anchor: .bottom)
      .offset(y: -rise * 5)
      .background {
        ChestGlow(strength: Double(taps) / 3, pulse: rise, reveal: progress)
      }
  }
}

private struct ChestGlow: View {
  let strength: Double
  let pulse: Double
  let reveal: Double
  var body: some View {
    Canvas { context, size in
      let radius = min(size.width, size.height) * 0.48
      let center = CGPoint(x: size.width * 0.5, y: size.height * (0.61 - reveal * 0.10))
      let glow = Color.iris.opacity(0.18 + strength * 0.17)
      let light = Gradient(colors: [glow, .clear])
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .radialGradient(
          light, center: center, startRadius: radius * 0.17, endRadius: radius))
      context.translateBy(x: center.x, y: center.y)
      for i in -5...5 {
        var ray = context
        ray.rotate(by: .degrees(Double(i) * 18.0 + strength * 4 + pulse * 4))
        let reach = radius * (i.isMultiple(of: 2) ? 1.02 : 0.83)
        var beam = Path()
        beam.move(to: .zero)
        beam.addLine(to: CGPoint(x: -radius * 0.085, y: -reach))
        beam.addLine(to: CGPoint(x: radius * 0.085, y: -reach))
        beam.closeSubpath()
        let edge = Color.iris.opacity(0.35 + strength * 0.15)
        ray.fill(
          beam,
          with: .linearGradient(
            Gradient(colors: [edge, .clear]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: -reach)))
        if i.isMultiple(of: 2) { continue }
        let r = radius * (0.025 + strength * 0.012 + pulse * 0.014)
        let y = -reach * (0.88 + 0.15 * strength - reveal * 0.21)
        let glint = Path(ellipseIn: CGRect(x: -r * 0.52, y: y - r, width: r * 1.04, height: r * 2))
        ray.fill(glint, with: .color(.gold.opacity(0.65 + 0.25 * pulse)))
      }
    }
  }
}
