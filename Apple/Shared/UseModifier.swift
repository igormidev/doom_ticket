import SwiftUI

struct ModifierGrid: View {
  let game: GameState
  let fresh: Set<String>
  let choose: (Prize) -> Void
  @EnvironmentObject private var account: Account

  private var columns: [GridItem] {
    #if os(iOS)
      Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3)
    #else
      [GridItem(.adaptive(minimum: 140, maximum: 190), spacing: 14, alignment: .top)]
    #endif
  }

  private func active(_ item: Prize) -> Bool {
    switch item.effect {
    case .next(let value): game.nextBonus == value
    case .forge(let mode): game.activeForge(at: account.now) == mode
    default: false
    }
  }

  private func unavailable(_ item: Prize) -> Bool {
    guard !active(item) else { return false }
    switch item.effect {
    case .next: return game.nextBonus != nil
    case .forge: return game.activeForge(at: account.now) != nil
    default: return false
    }
  }

  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { _ in
      let items = Prize.allCases.filter { (game.inventory[$0.id] ?? 0) > 0 || active($0) }
      if items.isEmpty {
        ContentUnavailableView {
          Label(L("No modifiers yet", "Nenhum modificador ainda"), systemImage: "sparkles")
        } description: {
          Text(
            L(
              "Open chests in Objectives to discover items.",
              "Abra baús em Objetivos para descobrir itens."))
        }.padding(.top, 64)
      } else {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
          ForEach(items) { item in
            tile(item)
          }
        }.padding(.top, 12)
      }
    }
  }

  private func tile(_ item: Prize) -> some View {
    let isActive = active(item)
    let isNew = fresh.contains(item.id)
    let count = game.inventory[item.id] ?? 0
    return Button {
      choose(item)
    } label: {
      VStack(spacing: 8) {
        PrizeIcon(item: item, size: platform == "mac" ? 95 : 84, active: isActive)
          .padding(.top, 8).frame(maxWidth: .infinity)
          .overlay(alignment: .bottomTrailing) {
            if count > 0 {
              Text("×\(count)")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
                .foregroundStyle(.white)
                .background {
                  // Outline just the glyphs, leaving the icon visible.
                  Canvas { context, _ in
                    let text = context.resolve(
                      Text("×\(count)").font(.system(size: 26, weight: .black, design: .rounded))
                        .monospacedDigit().foregroundColor(.ink))
                    for i in 0..<12 {
                      let a = Double(i) * .pi / 6
                      context.draw(text, at: CGPoint(x: 2.3 * cos(a), y: 2.3 * sin(a)), anchor: .topLeading)
                    }
                  }
                }
            }
          }
        Text(item.title).font(.system(.subheadline, design: .rounded, weight: .bold))
          .multilineTextAlignment(.center).lineLimit(3, reservesSpace: true).minimumScaleFactor(0.8)
          .fixedSize(horizontal: false, vertical: true)
        if isActive {
          Label(L("Active", "Ativo"), systemImage: "sparkles").foregroundStyle(Color.gold)
            .font(.caption.bold())
        }
      }
      .padding(.horizontal, 6).padding(.vertical, 10)
      .saturation(unavailable(item) ? 0 : 1)
      .opacity(unavailable(item) ? 0.55 : 1)
      .overlay(alignment: .topLeading) {
        if isNew {
          Text(L("NEW", "NOVO")).font(.caption2.bold()).foregroundStyle(Color.ink)
            .padding(.horizontal, 7).padding(.vertical, 3).background(Color.sea, in: Capsule())
            .offset(x: 3, y: -3)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("modifier." + item.id)
  }
}

struct UseModifier: View {
  let item: Prize
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  @State private var choosing = false
  @State private var selected = Set<String>()
  @State private var busy = false
  @State private var message: String?
  @State private var transfer: Transfer?
  @State private var sound = RewardSound()
  @State private var attempt: (ids: [String], balance: Int?, requestID: String)?

  private struct Transfer {
    let start: Date
    let before: Int
    let seconds: Int
  }

  private var habits: [Goal] { account.state?.tasks ?? [] }
  private var minimum: Int { habits.map { $0.streakPercent ?? 0 }.min() ?? 0 }
  private var tickets: [Ticket] {
    (account.state?.available(at: account.now) ?? []).filter { $0.isAmethyst != true }
  }
  private var current: Int {
    account.state?.available.first { $0.isAmethyst == true }?.centiseconds
      ?? account.state?.bonus?.balanceCentiseconds ?? 0
  }
  private var source: Ticket? { tickets.first { selected.contains($0.id) } }
  private var onTickets: Bool {
    switch item.effect {
    case .convert, .extend: true
    default: false
    }
  }

  private var missing: String? {
    switch item.effect {
    case .boost, .shield, .allShields:
      if !account.habitsLoaded {
        return account.refreshing ? L("Loading habits…", "Carregando hábitos…")
          : L("Refresh your habits to continue.", "Atualize os hábitos para continuar.")
      }
      if habits.isEmpty { return L("Create a habit first.", "Crie um hábito primeiro.") }
      if habits.count < item.targetLimit {
        return L("You need three habits to use this shield.", "Você precisa de três hábitos para usar este escudo.")
      }
    case .convert, .extend:
      if tickets.isEmpty {
        return L("Earn a regular ticket first.", "Ganhe um bilhete comum primeiro.")
      }
      if tickets.count < item.targetLimit {
        return L("You need three valid tickets.", "Você precisa de três bilhetes válidos.")
      }
    case .current:
      if current <= 0 {
        return L("Earn some bonus time first.", "Junte um pouco de tempo bônus primeiro.")
      }
    default: break
    }
    return nil
  }

  private var validSelection: Bool {
    !choosing || (selected.count == item.targetLimit && targetsAvailable)
  }

  private var targetsAvailable: Bool {
    if onTickets { return selected.isSubset(of: tickets.map(\.id)) }
    let lowest = minimum
    return selected.isSubset(
      of: habits.filter {
        item.permits(streak: $0.streakPercent ?? 0, lowest: lowest)
      }.map(\.id))
  }

  private var actionLabel: String {
    if !choosing && item.targetLimit > 0 {
      return onTickets
        ? L("Choose tickets", "Escolher bilhetes") : L("Choose habits", "Escolher hábitos")
    }
    return L("Confirm activation", "Confirmar ativação")
  }

  @Namespace private var motion
  @State private var extending: [Ticket] = []
  @State private var roll: Roll?

  private struct Roll {
    let start: Date
    let serverTime: Date
    let confirmed: [String: Date]
  }

  private var automatic: Bool {
    if case .extend = item.effect { return true }
    return false
  }

  private func dismiss() {
    guard account.activeModifier == item else { return }
    withAnimation(.easeOut(duration: 0.20)) { account.activeModifier = nil }
  }

  var body: some View {
    VStack(spacing: 12) {
      GeometryReader { bounds in
        ScrollView {
          VStack(spacing: 16) {
            if !extending.isEmpty {
              extendedTickets
            } else if let transfer {
              TimelineView(.animation(paused: reduced || !busy || phase != .active)) { frame in
                let t = reduced || !busy ? 1 : frame.date.timeIntervalSince(transfer.start) / 0.96
                ConversionScene(before: transfer.before, seconds: transfer.seconds, phase: t)
              }
              if !busy { Text(L("Transfer complete", "Transferência concluída")).font(.headline) }
            } else if choosing {
              selection
            } else {
              PrizeIcon(item: item, size: 128)
              Text(item.title).font(.system(.title, design: .rounded, weight: .heavy))
                .fixedSize(horizontal: false, vertical: true)
              Text(item.detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 390)
              if let missing {
                Text(missing).foregroundStyle(Color.gold).fixedSize(horizontal: false, vertical: true)
              } else {
                preview
              }
              action.frame(maxWidth: 360).padding(.top, 4)
            }
          }
          .multilineTextAlignment(.center)
          .padding(.vertical, 16)
          .frame(maxWidth: .infinity, minHeight: bounds.size.height,
                 alignment: choosing && extending.isEmpty && transfer == nil ? .top : .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .id(choosing && transfer == nil && extending.isEmpty)
      }
      if let message {
        Text(message).font(.subheadline).foregroundStyle(Color.berry)
          .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("modifier.error")
      }
      if transfer != nil || !extending.isEmpty {
        let done = Button(L("Done", "Concluir")) { dismiss() }.buttonStyle(Primary())
        if busy {
          done.hidden()
        } else {
          done.accessibilityIdentifier("modifier.done")
        }
      } else {
        if choosing && (!automatic || (message != nil && validSelection)) { action }
        Button(L("Back", "Voltar")) {
          if choosing { switchStep() } else { dismiss() }
        }
        .buttonStyle(.plain).font(.headline)
        .frame(minHeight: 44)
        .accessibilityIdentifier("modifier.back").disabled(busy)
      }
    }
    .padding(.horizontal, 22).padding(.vertical, 12)
    .frame(maxWidth: 550)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.ink.ignoresSafeArea())
    .onChange(of: account.state?.now) { validateTargets() }
    .onChange(of: phase) { if phase != .active { sound.stop() } }
    .onAppear { if item == .convert { sound.prepare(.transfer) } }
    .onDisappear { sound.stop() }
  }

  private var action: some View {
    Button {
      if item.targetLimit > 0 && !choosing { switchStep() } else { activate() }
    } label: {
      Text(attempt != nil && message != nil && attempt?.ids == selected.sorted()
        ? L("Try again", "Tentar de novo") : actionLabel)
    }
    .buttonStyle(Primary())
    .disabled(busy || missing != nil || !validSelection)
    .accessibilityIdentifier(choosing || item.targetLimit == 0 ? "modifier.activate" : "modifier.choose")
  }

  @ViewBuilder private var selection: some View {
    HStack(spacing: 12) {
      PrizeIcon(item: item, size: 50)
      Text(item.title).font(.system(.title3, design: .rounded, weight: .heavy))
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      Text("\(selected.count) / \(item.targetLimit)").font(.headline).monospacedDigit()
        .fixedSize()
    }
    if let missing {
      Text(missing).foregroundStyle(Color.gold)
    } else if onTickets {
      if automatic {
        Text(item.targetLimit == 1
          ? L("Tap a ticket to extend it.", "Toque em um bilhete para prorrogar a validade.")
          : L("Choose three tickets to apply the extra time.", "Escolha três bilhetes para aplicar o tempo extra."))
          .font(.subheadline).foregroundStyle(.secondary)
      }
      ticketPicker
    } else {
      habitPicker
    }
  }

  @ViewBuilder private var preview: some View {
    switch item.effect {
    case .current:
      let original = attempt?.balance ?? current
      change(before: original, after: item.projectedBalance(original, seconds: 0))
    case .allShields(let amount):
      VStack(spacing: 8) {
        ForEach(habits) { habit in
          let count = habit.shields ?? 0
          HStack {
            Text(habit.title)
            Spacer()
            Label("\(count) → \(count + amount)", systemImage: "shield.fill").fixedSize()
          }
        }
      }.panel()
    default: EmptyView()
    }
  }

  private func change(before: Int, after: Int) -> some View {
    VStack(spacing: 8) {
      Text(L("Amethyst balance", "Saldo da Ametista")).font(.subheadline.weight(.medium))
      HStack(spacing: 10) {
        Text(walletDuration(before))
        Image(systemName: "arrow.right").foregroundStyle(.secondary)
        Text(walletDuration(after)).foregroundStyle(TicketMetal.amethyst.color)
      }.monospacedDigit().font(.title3.bold()).multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity).panel()
  }

  private var ticketPicker: some View {
    VStack(spacing: 12) {
      if item == .convert {
        change(before: current, after: item.projectedBalance(current, seconds: source?.seconds ?? 0))
      }
      TimelineView(.periodic(from: .now, by: 1)) { _ in
        let now = account.now
        let available = tickets
        VStack(spacing: 12) {
          ForEach(available) { ticket in
            pickerRow(ticket.id, disabled: false, tint: TicketMetal.nearest(ticket.seconds).color) {
              VStack(alignment: .leading, spacing: 4) {
                Text(duration(ticket.seconds)).font(.system(.title3, design: .rounded, weight: .bold))
                Text(account.state?.goal(ticket.taskId)?.title ?? ticket.originTitle)
                  .font(.subheadline).lineLimit(2)
              }
              Spacer(minLength: 0)
              if let deadline = ticket.validUntil {
                let remaining = secondsLeft(until: deadline, at: now)
                ExpiryCounter(from: remaining, to: remaining, progress: 1)
                  .font(.system(size: 19, weight: .bold, design: .rounded))
                  .minimumScaleFactor(0.7).lineLimit(1)
                  .matchedGeometryEffect(id: "clock." + ticket.id, in: motion)
                  .accessibilityIdentifier("modifier.expiry." + ticket.id)
              }
            }
          }
        }
        .onChange(of: available.map(\.id)) { validateTargets() }
      }
    }
  }

  private func secondsLeft(until date: Date, at now: Date) -> Int {
    max(0, Int(ceil(date.timeIntervalSince(now))))
  }

  private var extendedTickets: some View {
    VStack(spacing: 16) {
      ForEach(extending) { ticket in
        if let old = ticket.validUntil {
          Group {
            if let roll, let end = roll.confirmed[ticket.id], busy && !reduced {
              TimelineView(.animation(paused: phase != .active)) { frame in
                let t = min(1, max(0, frame.date.timeIntervalSince(roll.start) / 1.55))
                ExpiryCounter(
                  from: secondsLeft(until: old, at: roll.serverTime),
                  to: secondsLeft(until: end, at: roll.serverTime.addingTimeInterval(1.55)),
                  progress: t * t * (3 - 2 * t))
              }
            } else {
              TimelineView(.periodic(from: .now, by: 1)) { _ in
                let end = roll?.confirmed[ticket.id] ?? old
                let left = secondsLeft(until: end, at: account.now)
                ExpiryCounter(from: left, to: left, progress: 1)
              }
            }
          }
          .font(.system(size: 34, weight: .black, design: .rounded))
          .lineLimit(1).minimumScaleFactor(0.60)
          .foregroundStyle(Color.ink)
          .matchedGeometryEffect(id: "clock." + ticket.id, in: motion)
          .accessibilityIdentifier("modifier.expiry." + ticket.id)
          .frame(maxWidth: .infinity, minHeight: 100)
          .background { surface(ticket.id, tint: TicketMetal.nearest(ticket.seconds).color) }
        }
      }
    }
  }

  private func surface(_ id: String, tint: Color) -> some View {
    Color.clear.ticketSurface(tint, radius: 16)
      .matchedGeometryEffect(id: "surface." + id, in: motion)
      .allowsHitTesting(false)
  }

  private var habitPicker: some View {
    let lowest = minimum
    let allowed = habits.filter { item.permits(streak: $0.streakPercent ?? 0, lowest: lowest) }
    let blocked = habits.filter { !item.permits(streak: $0.streakPercent ?? 0, lowest: lowest) }
    return VStack(alignment: .leading, spacing: 10) {
      if case .boost = item.effect {
        Text(L("Eligible · up to \(lowest + 5)%", "Disponíveis · até \(lowest + 5)%"))
          .font(.headline)
      }
      ForEach(allowed) { habit in habitRow(habit, disabled: false) }
      if !blocked.isEmpty {
        Text(L("Too far ahead", "Ofensivas acima da faixa")).font(.headline).padding(.top, 14)
        Text(
          L(
            "Raise your lowest streak (\(lowest)%) to unlock these habits.",
            "Aumente sua menor ofensiva (\(lowest)%) para liberar estes hábitos.")
        )
        .font(.subheadline).foregroundStyle(.secondary)
        ForEach(blocked) { habit in habitRow(habit, disabled: true) }
      }
    }
  }

  private func habitRow(_ habit: Goal, disabled: Bool) -> some View {
    pickerRow(habit.id, disabled: disabled, tint: TicketMetal.nearest(habit.rewardSeconds).color) {
      Text(habit.title).font(.system(.body, design: .rounded, weight: .bold))
      Spacer(minLength: 0)
      if case .boost(let amount) = item.effect {
        let rate = habit.streakPercent ?? 0
        Text(disabled ? "\(rate)%" : "\(rate)% → \(rate + amount)%").fixedSize().fontWeight(.bold)
      } else {
        let count = habit.shields ?? 0
        Label("\(count) → \(count + 1)", systemImage: "shield.fill").fixedSize()
      }
    }
  }

  private func pickerRow<Label: View>(
    _ id: String, disabled: Bool, tint: Color = .gold,
    @ViewBuilder label: () -> Label
  ) -> some View {
    let marked = selected.contains(id)
    let full = !marked && item.targetLimit > 1 && selected.count == item.targetLimit
    return Button {
      guard !busy else { return }
      if marked {
        selected.remove(id)
      } else if item.targetLimit == 1 {
        selected = [id]
      } else if !full {
        selected.insert(id)
      }
      message = nil
      if automatic && selected.count == item.targetLimit { activate() }
    } label: {
      HStack(spacing: 8) { label() }
        .multilineTextAlignment(.leading).foregroundStyle(Color.ink)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .padding(.horizontal, 20).padding(.vertical, 13)
        .background { surface(id, tint: tint) }
        .compositingGroup()
        .opacity(disabled ? 0.29 : marked ? 1 : 0.66)
        .animation(reduced ? nil : .easeOut(duration: 0.17), value: marked)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(disabled || full || busy)
    .accessibilityIdentifier("target." + id)
    .accessibilityAddTraits(marked ? .isSelected : [])
  }

  private func validateTargets() {
    guard choosing, !busy, extending.isEmpty, transfer == nil, !selected.isEmpty, !targetsAvailable else { return }
    selected = []
    message = L("Your selection changed. Choose again.", "A seleção mudou. Escolha novamente.")
  }

  private func switchStep() {
    message = nil
    withAnimation(reduced ? nil : .easeInOut(duration: 0.22)) { choosing.toggle() }
  }

  private func activate() {
    guard !busy else { return }
    guard validSelection else {
      message = L("Your selection changed. Choose again.", "A seleção mudou. Escolha novamente.")
      selected = []
      return
    }
    let ids = selected.sorted()
    // A foreground refresh can already include the previous operation.
    // Keep its exact payload and receipt until we get a definitive answer.
    let retry = attempt.flatMap { $0.ids == ids ? $0 : nil }
    let before = retry?.balance ?? current
    let seconds = source?.seconds ?? 0
    let expected: Int?
    switch item.effect {
    case .current, .convert: expected = before
    default: expected = nil
    }
    // This screen owns one modifier. Retrying the same confirmation after
    // lost responses must not spend a second copy from the inventory.
    let requestID = retry?.requestID ?? UUID().uuidString
    attempt = (ids, expected, requestID)
    let chosen = tickets.filter { selected.contains($0.id) }
    let start = ContinuousClock.now
    let session = account.token
    busy = true
    message = nil
    if automatic {
      withAnimation(reduced ? nil : .easeInOut(duration: 0.42)) { extending = chosen }
    }
    Task {
      defer { busy = false }
      guard account.token == session else { return }
      do {
        try await account.useItem(
          item.id, requestID: requestID, ticketIds: onTickets ? ids : [],
          habitIds: onTickets ? [] : ids, expectedCentiseconds: expected)
        guard account.token == session else { return }
        attempt = nil
        if automatic {
          // Move the counters first. Only roll to confirmed server deadlines.
          if !reduced { try? await Task.sleep(until: start + .milliseconds(460), clock: .continuous) }
          let confirmed = (account.state?.tickets ?? []).reduce(into: [String: Date]()) { result, ticket in
            if ids.contains(ticket.id) { result[ticket.id] = ticket.validUntil }
          }
          roll = Roll(start: .now, serverTime: account.now, confirmed: confirmed)
          if !reduced { try? await Task.sleep(for: .milliseconds(1560)) }
        } else if item == .convert {
          transfer = Transfer(start: .now, before: before, seconds: seconds)
          if !reduced {
            if phase == .active { sound.play(.transfer) }
            try? await Task.sleep(for: .milliseconds(980))
          }
        } else {
          dismiss()
        }
      } catch {
        guard session == account.token else { return }
        extending = []
        message = error.localizedDescription
        if error is ServerError {
          attempt = nil
          selected = []
          await account.refresh()
        }
      }
    }
  }
}

struct ConversionScene: View {
  let before: Int
  let seconds: Int
  let phase: Double

  var body: some View {
    let t = max(0, min(phase, 1))
    let ease = t * t * (3 - 2 * t)
    let delta = Int(Double(seconds * 100) * ease)
    VStack(spacing: 16) {
      HStack(spacing: 12) {
        token(.nearest(seconds), amount: seconds * 100 - delta)
          .scaleEffect(1 - ease * 0.22).opacity(1 - ease * 0.33)
        Image(systemName: "arrow.right").font(.title3.weight(.bold)).accessibilityHidden(true)
        token(.amethyst, amount: before + delta)
          .scaleEffect(1 + sin(.pi * ease) * 0.09)
      }
      .overlay {
        Canvas { context, bounds in
          guard t > 0 && t < 1 else { return }
          for i in 0..<28 {
            let u = max(0, min(1, (t - Double(i) / 70) / 0.61))
            let x = bounds.width * (0.24 + 0.52 * u)
            let y = bounds.height * 0.32 + sin(.pi * u) * 34 * cos(Double(i) * 3.77)
            let r = sin(.pi * u) * (i.isMultiple(of: 2) ? 4 : 2)
            let dot = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
            context.fill(
              Path(ellipseIn: dot), with: .color(i.isMultiple(of: 2) ? .white : Color.iris))
          }
        }.allowsHitTesting(false)
      }
    }.padding(.vertical, 18)
  }

  private func token(_ metal: TicketMetal, amount: Int) -> some View {
    VStack(spacing: 9) {
      TicketMark(metal: metal).frame(width: 52, height: 52)
      // Stable line height throughout the transfer, including minute rollovers.
      Text(clockText(Double(amount / 100)) + L(".", ",") + String(format: "%02d", amount % 100))
        .font(.system(.headline, design: .rounded, weight: .bold))
        .monospacedDigit().minimumScaleFactor(0.55).lineLimit(1)
        .accessibilityLabel(walletDuration(amount))
    }
    .padding(12).frame(maxWidth: .infinity, minHeight: 126)
    .foregroundStyle(Color.ink).ticketSurface(metal.foil)
  }
}
