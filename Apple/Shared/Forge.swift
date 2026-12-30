import SwiftUI

struct ForgeQuote: Identifiable {
  let id = UUID()
  let inputs: [Ticket]
  let mode: String?

  var gross: Int { inputs.reduce(0) { $0 + $1.seconds } }
  func adjustment(_ seconds: Int) -> Int {
    let cost: Int
    switch TicketMetal.nearest(seconds) {
    case .copper: cost = min(15, max(0, seconds - 1))
    case .bronze: cost = 30
    case .silver: cost = 60
    case .gold: cost = 90
    case .diamond: cost = 180
    case .amethyst: cost = 0
    }
    return mode == "legend" ? cost : mode == "gold" ? 0 : -cost
  }
  var seconds: Int { inputs.reduce(0) { $0 + $1.seconds + adjustment($1.seconds) } }
  func lifetime(at date: Date) -> TimeInterval {
    let weighted = inputs.reduce(0.0) { result, ticket in
      let deadline = ticket.validUntil ?? ticket.earnedAt.addingTimeInterval(48 * 3600)
      return result + max(0, deadline.timeIntervalSince(date)) * Double(ticket.seconds)
    }
    return weighted * 1.2 / Double(max(1, gross))
  }
  var title: String {
    switch mode {
    case "legend": L("Legendary forge", "Forja lendária")
    case "gold": L("Golden forge", "Forja dourada")
    default: L("Ticket forge", "Forja de bilhetes")
    }
  }
}

struct ForgeView: View {
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var selected: Set<String> = []
  @State private var confirmation: ForgeQuote?
  @State private var submitted: ForgeQuote?
  @State private var sound = RewardSound()
  @State private var playing = false
  @State private var start: Date?
  @State private var failure: String?
  @State private var working = false

  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      let now = account.now
      let available = account.state?.available(at: now).filter { $0.isAmethyst != true } ?? []
      let mode = account.game?.activeForge(at: now)
      let quote = ForgeQuote(
        inputs: available.filter { selected.contains($0.id) }, mode: mode)
      VStack(spacing: 12) {
        HStack {
          Text(quote.title).font(.system(.title2, design: .rounded, weight: .black))
          Spacer()
          Button {
            dismiss()
          } label: {
            Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
              .frame(width: 44, height: 44).contentShape(Rectangle())
          }.buttonStyle(.plain).disabled(working).accessibilityLabel(L("Close", "Fechar"))
        }
        if let result = submitted {
          Spacer()
          artwork(result)
          if !playing {
            Text(L("Ready to tear", "Pronto para rasgar"))
              .font(.title3.bold()).foregroundStyle(.secondary)
            Text(duration(result.seconds)).font(.system(size: 41, weight: .black, design: .rounded))
              .foregroundStyle(TicketMetal.nearest(result.seconds).color)
          }
          Spacer()
          Button(L("Done", "Concluir")) { dismiss() }.buttonStyle(Primary())
            .disabled(playing).opacity(playing ? 0 : 1).accessibilityIdentifier("forge.done")
        } else {
          ScrollView {
            VStack(spacing: 14) {
              artwork(quote)
              Text(
                L(
                  "Combine ticket time to create a ticket for a longer session.",
                  "Combine o tempo de tickets para criar um ticket com uma sessão de tempo maior.")
              )
              .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
              .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
              if mode != nil, let until = account.game?.forgeUntil {
                Label(expiryLabel(until.timeIntervalSince(now)), systemImage: "sparkles")
                  .foregroundStyle(Color.gold)
              }
              if available.count < 2 {
                Text(
                  L(
                    "You need two regular tickets. Bonus time stays separate.",
                    "Junte pelo menos dois bilhetes comuns. A Ametista fica de fora.")
                )
                .multilineTextAlignment(.center).panel()
              }
              LazyVStack(spacing: 9) {
                ForEach(available) { ticket in
                  selection(ticket)
                }
              }
            }.padding(.horizontal, 2).padding(.bottom, 8)
          }
          if let failure { Text(failure).foregroundStyle(Color.berry).font(.callout) }
          if quote.inputs.count >= 2 {
            Button {
              failure = nil
              confirmation = quote
            } label: {
              HStack {
                Text(
                  L("Merge \(quote.inputs.count) tickets", "Juntar \(quote.inputs.count) bilhetes"))
                Image(systemName: "arrow.right")
                Text(duration(quote.seconds)).monospacedDigit().contentTransition(.numericText())
              }.lineLimit(1).minimumScaleFactor(0.65)
            }
            .accessibilityIdentifier("forge.review")
            .buttonStyle(Primary(color: TicketMetal.nearest(quote.seconds).color))
            .transition(.move(edge: .bottom).combined(with: .opacity))
          }
        }
      }
      .animation(reduced ? nil : .snappy, value: quote.inputs.count)
      .padding(.horizontal, 20).padding(.vertical, 16)
    }
    .background(Color.ink.ignoresSafeArea())
    .sheet(item: $confirmation) { quote in
      TimelineView(.periodic(from: .now, by: 1)) { _ in
        let now = account.now
        let ids = Set(quote.inputs.map(\.id))
        let current = account.state?.available(at: now).filter { ids.contains($0.id) } ?? []
        let refreshed = ForgeQuote(inputs: current, mode: quote.mode)
        let valid = quote.mode == account.game?.activeForge(at: now)
          && current.count == ids.count && refreshed.seconds == quote.seconds
        ForgeConfirmation(quote: quote, remaining: valid ? refreshed.lifetime(at: now) : nil,
                          working: $working, confirm: { forge(quote) })
      }
      #if os(iOS)
        .presentationDetents([.height(540), .large])
      #endif
    }
    .interactiveDismissDisabled(working)
    .onAppear { sound.prepare(.forge) }
    .onDisappear { sound.stop() }
    .onChange(of: phase) { if phase != .active { sound.stop() } }
    .task(id: submitted?.id) {
      guard !reduced else {
        playing = false
        return
      }
      playing = true
      start = .now
      do {
        try await Task.sleep(for: .milliseconds(640))
        if phase == .active && confirmation == nil { sound.play(.forge) }
        try await Task.sleep(for: .milliseconds(840))
        withAnimation(.snappy) { playing = false }
      } catch { sound.stop() }
    }
    #if os(macOS)
      .frame(width: 495, height: 610)
    #else
      .presentationDetents([.large])
      .presentationDragIndicator(.visible)
    #endif
  }

  private func artwork(_ quote: ForgeQuote) -> some View {
    TimelineView(.animation(paused: !playing || reduced || phase != .active)) { frame in
      let elapsed = start.map { frame.date.timeIntervalSince($0) } ?? 2
      ForgeScene(
        seconds: quote.inputs.isEmpty ? 600 : quote.seconds,
        elapsed: playing && !reduced ? elapsed : 2)
    }.frame(height: 148).accessibilityHidden(true)
  }

  private func selection(_ ticket: Ticket) -> some View {
    let on = selected.contains(ticket.id)
    let metal = TicketMetal.nearest(ticket.seconds)
    let title = account.state?.goal(ticket.taskId)?.title ?? ticket.originTitle
    return Button {
      if on { selected.remove(ticket.id) } else { selected.insert(ticket.id) }
    } label: {
      HStack(spacing: 10) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
          .font(.title2).foregroundStyle(on ? metal.color : Color.secondary)
        HStack(spacing: 9) {
          Text(duration(ticket.seconds)).font(.system(.headline, design: .rounded, weight: .black))
            .monospacedDigit().layoutPriority(1)
          Rectangle().frame(width: 1, height: 18).opacity(0.5)
          Text(title).font(.subheadline.weight(.semibold)).frame(
            maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1).minimumScaleFactor(0.78).foregroundStyle(Color.ink)
        .padding(.horizontal, 15).frame(height: 49)
        .background(alignment: .bottom) {
          ZStack {
            metal.foil
            Path { path in
              path.move(to: CGPoint(x: 0, y: 40))
              path.addLine(to: CGPoint(x: 700, y: 40))
            }.stroke(Color.ink.opacity(0.45), style: StrokeStyle(lineWidth: 1.3, dash: [4, 4]))
          }.clipShape(TicketOutline())
        }
        .opacity(on ? 1 : 0.8)
      }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    .accessibilityIdentifier("forge.ticket")
    .sensoryFeedback(.selection, trigger: on)
  }

  private func forge(_ quote: ForgeQuote) {
    guard !working else { return }
    working = true
    let session = account.token
    Task {
      defer {
        working = false
        confirmation = nil
      }
      do {
        guard session == account.token else { return }
        try await account.update(
          "forge",
          [
            "ticketIds": quote.inputs.map(\.id), "expectedSeconds": quote.seconds,
            "requestId": quote.id.uuidString,
          ])
        playing = !reduced
        start = .now
        submitted = quote
      } catch {
        guard session == account.token else { return }
        failure = error.localizedDescription
        Task { await account.refresh() }
      }
    }
  }
}

private struct ForgeConfirmation: View {
  let quote: ForgeQuote
  let remaining: TimeInterval?
  @Binding var working: Bool
  let confirm: () -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(spacing: 16) {
      Text(L("Review the merge", "Confira a fusão"))
        .font(.system(.title2, design: .rounded, weight: .black))
      ScrollView {
        VStack(spacing: 13) {
          ForEach(quote.inputs) { ticket in
            let cost = quote.adjustment(ticket.seconds)
            HStack {
              TicketMark(metal: .nearest(ticket.seconds)).frame(width: 23, height: 23)
                .foregroundStyle(TicketMetal.nearest(ticket.seconds).color)
              Text(duration(ticket.seconds))
              Spacer()
              Text((cost > 0 ? "+ " : cost < 0 ? "− " : "") + duration(abs(cost)))
                .foregroundStyle(cost < 0 ? Color.berry : Color.sea)
              Text("= " + duration(ticket.seconds + cost)).frame(
                minWidth: 106, alignment: .trailing)
            }.font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.68)
          }
          Divider()
          HStack {
            Text(L("New ticket", "Novo bilhete"))
            Spacer()
            Text(duration(quote.seconds)).foregroundStyle(TicketMetal.nearest(quote.seconds).color)
          }.font(.system(.title3, design: .rounded, weight: .black))
          if let remaining {
            Label(expiryLabel(remaining), systemImage: "hourglass")
          } else if !working {
            Text(L("Tickets or forge changed. Review your selection.",
                   "Os bilhetes ou a forja mudaram. Confira a seleção."))
              .foregroundStyle(Color.berry)
          }
          Text(explanation).font(.callout).foregroundStyle(Color(white: 0.79))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }.panel()
      }
      .scrollBounceBehavior(.basedOnSize)
      Button(action: confirm) {
        if working { ProgressView().tint(.ink) } else { Text(L("Forge ticket", "Forjar bilhete")) }
      }.buttonStyle(Primary()).disabled(remaining == nil).accessibilityIdentifier("forge.confirm")
      Button(L("Cancel", "Cancelar")) { dismiss() }
        .buttonStyle(.plain).frame(minHeight: 36).keyboardShortcut(.cancelAction)
    }.padding(22).disabled(working).interactiveDismissDisabled(working)
      .background(Color.ink.ignoresSafeArea())
      #if os(macOS)
        .frame(width: 445, height: 530)
      #endif
  }

  private var explanation: String {
    switch quote.mode {
    case "legend":
      L(
        "The legendary forge adds time to every ticket.",
        "A forja lendária acrescenta tempo a cada bilhete.")
    case "gold":
      L("The golden forge preserves every second.", "A forja dourada preserva cada segundo.")
    default:
      L(
        "The forge takes a little time from each ticket. The new ticket replaces only those selected.",
        "A forja desconta um pouco do tempo de cada bilhete. O novo bilhete substitui só os selecionados."
      )
    }
  }
}

// All parts use the same clock. The head touches the ticket at 640 ms,
// the instant the color wash and the burst of sparks begin.
struct ForgeScene: View {
  let seconds: Int
  let elapsed: Double
  var body: some View {
    Canvas { context, size in
      let scale = min(size.width / 310, size.height / 148)
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.scaleBy(x: scale, y: scale)
      func segment(_ start: Double, _ end: Double) -> Double {
        let v = min(1, max(0, (elapsed - start) / (end - start)))
        return v * v * (3 - 2 * v)
      }
      let merged = segment(0.04, 0.62)
      let fall = pow(min(1, max(0, (elapsed - 0.32) / 0.32)), 2.6)
      let rise = segment(0.67, 1.05)
      let reveal = segment(0.68, 1.42)
      let metal = TicketMetal.nearest(seconds)
      let diffuse = Gradient(colors: [metal.color.opacity(0.32), .clear])
      context.fill(
        Path(ellipseIn: CGRect(x: -150, y: -74, width: 300, height: 148)),
        with: .radialGradient(diffuse, center: .zero, startRadius: 1, endRadius: 95))
      var anvil = Path()
      anvil.move(to: CGPoint(x: -85, y: 34))
      for (x, y) in [
        (-61, 34), (-60, 30), (74, 30), (70, 43), (37, 46), (22, 55), (49, 62), (49, 67), (-43, 67),
        (-43, 62), (-20, 54), (-37, 44), (-66, 42),
      ] {
        anvil.addLine(to: CGPoint(x: x, y: y))
      }
      anvil.closeSubpath()
      let steel = Gradient(colors: [Color.iris, Color.iris.mix(with: .ink, by: 0.62)])
      context.fill(
        anvil,
        with: .linearGradient(
          steel, startPoint: CGPoint(x: 0, y: 27), endPoint: CGPoint(x: 0, y: 64)))
      context.stroke(anvil, with: .color(.white.opacity(0.34)), lineWidth: 1.3)
      let contact = segment(0.64, 0.67) - segment(0.67, 0.83)
      for side in [-1.0, 1.0] {
        var c = context
        let offset = side * (1 - merged)
        c.translateBy(x: 95 * offset, y: 14 - 8 * abs(offset) - 7 * reveal + contact * 3)
        c.rotate(by: .degrees(offset * 15))
        c.scaleBy(x: 1 + reveal * 0.28, y: 1 - contact * 0.25 + reveal * 0.28)
        let rect = CGRect(x: -35, y: -16, width: 70, height: 32)
        let shape = TicketOutline().path(in: rect.offsetBy(dx: 35, dy: 16))
        c.translateBy(x: -35, y: -16)
        let base: Color = side < 0 ? .orange : .brown
        let tint = base.mix(with: metal.color, by: reveal)
        c.fill(
          shape,
          with: .linearGradient(
            Gradient(colors: [tint, tint.mix(with: .white, by: 0.54), tint]),
            startPoint: .zero, endPoint: CGPoint(x: 60, y: 32)))
        c.stroke(shape, with: .color(.white.opacity(0.7)), lineWidth: 1)
        c.stroke(
          Path(CGRect(x: 50, y: 1, width: 0.1, height: 30)), with: .color(.ink.opacity(0.55)),
          style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        c.draw(Text("✦").font(.headline).foregroundColor(.ink), at: CGPoint(x: 25, y: 16))
      }
      var hammer = context
      hammer.translateBy(x: 7 + 30 * rise, y: -46 + 26 * (fall - rise) + 7 * contact)
      hammer.rotate(by: .degrees(-11 + 11 * fall - 12 * rise))
      let wood = Gradient(colors: [.orange, .brown, .brown.mix(with: .black, by: 0.5)])
      hammer.fill(
        Path(roundedRect: CGRect(x: 0, y: -4, width: 96, height: 9), cornerRadius: 4),
        with: .linearGradient(wood, startPoint: CGPoint(x: 0, y: -4), endPoint: CGPoint(x: 0, y: 5))
      )
      hammer.fill(
        Path(roundedRect: CGRect(x: 54, y: -5, width: 44, height: 11), cornerRadius: 4),
        with: .linearGradient(
          Gradient(colors: [.gold, .orange, .brown]),
          startPoint: CGPoint(x: 0, y: -5), endPoint: CGPoint(x: 0, y: 6)))
      for x in stride(from: 58, to: 95, by: 6) {
        hammer.fill(
          Path(CGRect(x: x, y: -5, width: 1, height: 11)), with: .color(.ink.opacity(0.42)))
      }
      let head = Path(roundedRect: CGRect(x: -15, y: -18, width: 30, height: 36), cornerRadius: 4)
      hammer.fill(
        head,
        with: .linearGradient(
          Gradient(colors: [.white, .gray, .white]),
          startPoint: CGPoint(x: -15, y: -12), endPoint: CGPoint(x: 15, y: 15)))
      hammer.fill(
        Path(roundedRect: CGRect(x: -17, y: 11, width: 34, height: 7), cornerRadius: 1.5),
        with: .color(.gold))
      hammer.fill(
        Path(roundedRect: CGRect(x: -16, y: -18, width: 32, height: 6), cornerRadius: 1.5),
        with: .color(.iris))
      hammer.fill(
        Path(ellipseIn: CGRect(x: -4, y: -5, width: 8, height: 8)), with: .color(.ink.opacity(0.52))
      )
      hammer.fill(Path(ellipseIn: CGRect(x: -3, y: -4, width: 6, height: 6)), with: .color(.gold))
      let burst = segment(0.64, 1.32)
      if burst > 0 && burst < 1 {
        for i in 0..<16 {
          let theta = Double(i) * 2.4
          let speed = Double(54 + i % 5 * 15)
          let x = cos(theta) * speed * burst
          let y = sin(theta) * speed * 0.55 * burst + 41 * burst * burst - 35 * burst
          let dot = Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3))
          context.fill(dot, with: .color(Color.gold.opacity(1 - burst)))
        }
      }
    }
  }
}
