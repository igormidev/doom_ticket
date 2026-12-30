import SwiftUI

/// Lives above the whole workspace, including its tabs and floating actions.
struct ChestOpeningView: View {
  @ObservedObject var opening: ChestOpening
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  @State private var entered = Date.now
  @State private var hit: Date?
  @State private var reveal: Date?
  @State private var visible = false
  @State private var complete = false
  @State private var resting = false

  private var taps: Int { opening.attempt.taps }
  private var needsRetry: Bool { opening.failure != nil && opening.prize == nil }

  var body: some View {
    GeometryReader { bounds in
      let wide = bounds.size.width > bounds.size.height * 1.18
      ZStack {
        Color.ink
        TimelineView(.animation(paused: reduced || phase != .active || resting)) { frame in
          let age = frame.date.timeIntervalSince(entered)
          let elapsed = hit.map { frame.date.timeIntervalSince($0) } ?? 1
          let progress = reveal.map { frame.date.timeIntervalSince($0) } ?? 0
          ChestScene(
            taps: taps, contact: elapsed, reveal: progress,
            item: reveal == nil ? nil : opening.prize, reduced: reduced,
            age: age, wide: wide
          )
        }
        .accessibilityHidden(true)
        if taps < 4 && !needsRetry {
          Button(action: knock) {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(L("Open chest", "Abrir baú"))
          .accessibilityIdentifier("chest.open")
        }
        if complete || needsRetry {
          let width = bounds.size.width * (wide ? 0.5 : 1)
          let height = bounds.size.height * (wide ? 1 : 0.42)
          details
            .frame(maxWidth: 480)
            .padding(.horizontal, 24)
            .padding(.top, wide ? 22 : 2)
            .padding(.bottom, wide ? 24 : max(24, bounds.size.height * 0.056))
            .frame(width: width, height: height)
            .position(x: bounds.size.width - width / 2, y: bounds.size.height - height / 2)
            .transition(reduced ? .opacity : .opacity.combined(with: .offset(y: 14)))
        }
      }
    }
    .sensoryFeedback(.impact(weight: .medium), trigger: taps)
    .opacity(visible ? 1 : 0)
    .onAppear {
      entered = .now
      withAnimation(.easeIn(duration: 0.21)) { visible = true }
      account.chestSound.play(.arrival)
      account.chestSound.prepare(.tap1, .tap2, .tap3, .reveal)
      startReveal()
    }
    .onChange(of: opening.prize) { _, _ in startReveal() }
    .onChange(of: phase) { if phase != .active { account.chestSound.stop() } }
    .onDisappear { account.chestSound.stop() }
    .task(id: taps) {
      guard taps == 0 else { return }
      do { try await Task.sleep(for: .milliseconds(760)) } catch { return }
      resting = true
    }
    .task(id: reveal) {
      guard reveal != nil else { return }
      do {
        if !reduced { try await Task.sleep(for: .milliseconds(170)) }
        if phase == .active { account.chestSound.play(.reveal) }
        try await Task.sleep(for: .milliseconds(reduced ? 180 : 500))
        withAnimation(.easeOut(duration: 0.22)) { complete = true }
        try await Task.sleep(for: .milliseconds(420))
        resting = true
      } catch {}
    }
    #if os(iOS)
      .statusBarHidden()
    #endif
  }

  private var details: some View {
    VStack(spacing: 12) {
      ScrollView {
        VStack(spacing: 10) {
          if complete, let prize = opening.prize {
            Text(L("You found", "Você ganhou"))
              .font(.system(.headline, design: .rounded)).foregroundStyle(.secondary)
            Text(prize.title)
              .font(.system(.title, design: .rounded, weight: .black))
              .foregroundStyle(prize.metal.color)
              .accessibilityIdentifier("chest.prize." + prize.rawValue)
            Text(prize.detail).font(.callout)
          }
          if let failure = opening.failure {
            Text(failure).foregroundStyle(Color.berry)
          }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
      }
      .scrollBounceBehavior(.basedOnSize)
      if opening.failure != nil {
        Button(L("Try again", "Tentar de novo")) { account.requestPrize(opening) }
          .buttonStyle(Primary()).accessibilityIdentifier("chest.retry")
        Button(needsRetry ? L("Resume later", "Continuar depois") : L("Sync later", "Sincronizar depois")) {
          account.finishChest(opening)
        }
          .buttonStyle(.plain).frame(minHeight: 44)
      } else {
        Button(L("Done", "Concluir")) { account.finishChest(opening) }
          .buttonStyle(Primary()).accessibilityIdentifier("chest.done")
      }
    }
  }

  private func knock() {
    guard taps < 4, !needsRetry else { return }
    resting = false
    hit = .now
    account.knock(opening)
    switch taps {
    case 1: account.chestSound.play(.tap1)
    case 2: account.chestSound.play(.tap2)
    case 3: account.chestSound.play(.tap3)
    default: startReveal()
    }
  }

  private func startReveal() {
    guard taps == 4, opening.prize != nil, reveal == nil else { return }
    resting = false
    reveal = .now
  }
}

struct ChestScene: View {
  let taps: Int
  let contact: Double
  let reveal: Double
  let item: Prize?
  let reduced: Bool
  var age = 1.0
  var wide = false

  var body: some View {
    GeometryReader { bounds in
      let w = bounds.size.width
      let h = bounds.size.height
      let progress = item == nil ? 0 : reduced ? 1 : min(1, max(0, reveal))
      let uncover = 1 - pow(1 - min(1, progress / 0.55), 3)
      let ready = min(w * 0.96, h * 0.78, 525)
      let open = min(w * (wide ? 0.48 : 0.96), h * (wide ? 0.84 : 0.5), 490)
      let side = ready + (open - ready) * uncover
      let x = w * (wide ? 0.5 - 0.25 * uncover : 0.5)
      let y = h * (wide ? 0.5 : 0.5 - 0.18 * uncover) - 0.245 * side * (1 - uncover)
      let hit = reduced ? 1 : min(1, max(0, contact / 0.24))
      let pulse = sin(hit * .pi)
      let jump = reduced ? 1 : min(1, max(0, (age - 0.08) / 0.31))
      let bounce = reduced ? 1 : min(1, max(0, (age - 0.39) / 0.29))
      let rebound = sin(.pi * bounce)
      let squash = reduced ? 0 : cos(bounce * .pi * 3) * (1 - bounce) * pow(jump, 8)
      let lift = h * 0.78 * pow(1 - jump, 2) - side * (0.08 * rebound + 0.036 * pulse)
      let tilt = -11 * (1 - jump) + 3 * rebound + 8 * sin(hit * 4 * .pi) * (1 - hit)
      let zoom = (0.62 + 0.38 * jump) * (1 + (Double(min(3, taps)) * 0.026 + 0.046 * pulse) * (1 - uncover))
      ZStack {
        if taps > 0 {
          ChestRays(
            level: min(taps, 3), time: reduced ? 0 : age, contact: reduced || taps == 4 ? 1 : contact,
            reveal: progress, pulse: pulse)
            .frame(width: side * 1.65, height: side * 1.65)
            .position(x: x, y: y + lift + side * (0.23 - 0.36 * uncover))
        }
        // The hinge follows the finger, independent of network latency.
        // Only the item and its light burst wait for the actual prize.
        ChestIllustration(
          phase: progress, item: item,
          lidPhase: taps == 4 ? (reduced ? 1 : max(0, contact)) : nil)
          .frame(width: side, height: side)
          .rotationEffect(.degrees(tilt), anchor: UnitPoint(x: 0.5, y: 0.75))
          .scaleEffect(x: zoom * (1 + 0.11 * squash), y: zoom * (1 - 0.15 * squash), anchor: .bottom)
          .position(x: x, y: y + lift)
      }
    }
    .clipped()
  }
}

private struct ChestRays: View {
  let level: Int
  let time, contact, reveal, pulse: Double

  var body: some View {
    Canvas { context, size in
      let unit = min(size.width, size.height) * 0.5
      let intensity = Double(level) / 3
      let glow = level == 1 ? min(1, max(0, contact / 0.09)) : 1
      let center = CGPoint(x: size.width / 2, y: size.height / 2)
      let gold = Color(red: 1, green: 0.72, blue: 0.28)
      let lilac = Color(red: 0.68, green: 0.5, blue: 1)
      context.opacity = glow * (1 - 0.54 * reveal)
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .radialGradient(
          Gradient(colors: [gold.opacity(0.86), Color.iris.opacity(0.32 + intensity * 0.22), .clear]),
          center: center, startRadius: 0, endRadius: unit * (0.59 + intensity * 0.19 + pulse * 0.12)))
      context.translateBy(x: center.x, y: center.y)
      for layer in 0..<level {
        let growth = layer == level - 1 && reveal == 0
          ? min(1, max(0, (contact - 0.035) / 0.17)) : 1
        let reach = unit * (0.78 + 0.08 * intensity + 0.1 * pulse) * (1 - pow(1 - growth, 3))
        if reach <= 0 { continue }
        for n in 0..<6 {
          var ray = context
          let angle = Double(n * 60 + layer * 20) + 11 + time * 5
          ray.rotate(by: .degrees(angle))
          let length = reach * (n.isMultiple(of: 2) ? 1 : 0.83)
          let halfWidth = length * (layer == 0 ? 0.138 : 0.084)
          var path = Path()
          path.move(to: .zero)
          path.addLine(to: CGPoint(x: -halfWidth, y: -length))
          path.addLine(to: CGPoint(x: halfWidth, y: -length))
          path.closeSubpath()
          let light = (n + layer).isMultiple(of: 2) ? gold : lilac
          ray.fill(path, with: .linearGradient(
            Gradient(colors: [light.opacity(0.88), light.opacity(0.34), .clear]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: -length)))
          if n.isMultiple(of: 2) {
            let phase = sin(time * 4 + Double(n + layer * 2))
            let radius = length * (0.018 + 0.009 * phase)
            ray.translateBy(x: -halfWidth, y: -length * (0.7 + phase * 0.04))
            var star = Path()
            for i in 0..<8 {
              let a = Double(i) * .pi / 4
              let r = i.isMultiple(of: 2) ? radius : radius * 0.29
              let point = CGPoint(x: r * cos(a), y: 1.4 * r * sin(a))
              if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
            }
            star.closeSubpath()
            ray.fill(star, with: .color(.white.opacity(0.8)))
          }
        }
      }
    }
  }
}
