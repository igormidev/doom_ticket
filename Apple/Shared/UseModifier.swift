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
        PrizeIcon(item: item, size: platform == "mac" ? 78 : 66, active: isActive)
          .padding(.top, 8).frame(maxWidth: .infinity)
          .overlay(alignment: .bottomTrailing) {
            if count > 0 {
              Text("×\(count)").font(.caption.bold()).monospacedDigit()
                .foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.ink, in: Capsule())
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
      .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 17))
      .saturation(unavailable(item) ? 0 : 1)
      .opacity(unavailable(item) ? 0.55 : 1)
      .overlay(alignment: .topLeading) {
        if isNew {
          Text(L("NEW", "NOVO")).font(.caption2.bold()).foregroundStyle(Color.ink)
            .padding(.horizontal, 7).padding(.vertical, 3).background(Color.sea, in: Capsule())
            .offset(x: 3, y: -3)
        }
      }
      .contentShape(Rectangle()).modifier(RowHighlight(radius: 17))
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("modifier." + item.id)
  }
}

struct UseModifier: View {
  let item: Prize
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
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

  var body: some View {
    // Only wake this sheet when a source ticket expires. Server timestamps
    // are expressed relative to the device's synchronized account clock.
    let now = account.now
    let local = Date.now
    let deadlines = onTickets ? tickets.compactMap(\.validUntil).sorted().map {
      local.addingTimeInterval($0.timeIntervalSince(now))
    } : []
    TimelineView(.explicit([local] + deadlines)) { _ in
      content.onChange(of: onTickets ? tickets.map(\.id) : []) { validateTargets() }
    }
  }

  private var content: some View {
    VStack(spacing: 14) {
      HStack {
        Button(choosing ? L("Back", "Voltar") : L("Cancel", "Cancelar")) {
          if choosing { switchStep() } else { dismiss() }
        }
        .disabled(busy || transfer != nil)
        .opacity(transfer == nil ? 1 : 0)
        Spacer()
        if choosing && transfer == nil {
          Text("\(selected.count) / \(item.targetLimit)").font(.headline).monospacedDigit()
        }
      }.buttonStyle(.plain).padding(.vertical, 8)
      ScrollView {
        VStack(spacing: 16) {
          PrizeIcon(item: item, size: choosing ? 58 : 110)
          Text(item.title).font(.system(.title2, design: .rounded, weight: .heavy))
            .multilineTextAlignment(.center)
          if let transfer {
            TimelineView(.animation(paused: reduced || !busy || phase != .active)) { frame in
              let t = reduced || !busy ? 1 : frame.date.timeIntervalSince(transfer.start) / 0.96
              ConversionScene(before: transfer.before, seconds: transfer.seconds, phase: t)
            }
            if !busy { Text(L("Transfer complete", "Transferência concluída")).font(.headline) }
          } else {
            Text(item.detail).multilineTextAlignment(.center).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
            if let missing {
              Label(missing, systemImage: "info.circle.fill").foregroundStyle(Color.gold)
            } else if choosing {
              if onTickets { ticketPicker } else { habitPicker }
            } else {
              preview
            }
          }
        }.padding(.vertical, 12).frame(maxWidth: .infinity)
      }
      .id(choosing)
      .scrollBounceBehavior(.basedOnSize)
      .disabled(busy)
      if let message {
        Text(message).font(.subheadline).foregroundStyle(Color.berry)
          .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("modifier.error")
      }
      if transfer != nil {
        if busy {
          Color.clear.frame(height: 56).accessibilityHidden(true)
        } else {
          Button(L("Done", "Concluir")) { dismiss() }
            .buttonStyle(Primary()).accessibilityIdentifier("modifier.done")
        }
      } else {
        Button {
          if item.targetLimit > 0 && !choosing { switchStep() } else { activate() }
        } label: {
          if busy { ProgressView().controlSize(.small).tint(Color.ink) } else { Text(actionLabel) }
        }
        .buttonStyle(Primary())
        .disabled(busy || missing != nil || !validSelection)
        .accessibilityIdentifier(
          choosing || item.targetLimit == 0 ? "modifier.activate" : "modifier.choose")
      }
    }
    .padding(22).background(Color.ink.ignoresSafeArea())
    .interactiveDismissDisabled(busy)
    .onChange(of: account.state?.now) { validateTargets() }
    .onChange(of: phase) { if phase != .active { sound.stop() } }
    .onAppear { if item == .convert { sound.prepare(.transfer) } }
    .onDisappear { sound.stop() }
    #if os(macOS)
      .frame(width: 475, height: 594)
    #else
      .presentationDetents([.large])
    #endif
  }

  @ViewBuilder private var preview: some View {
    switch item.effect {
    case .current:
      change(before: current, after: item.projectedBalance(current, seconds: 0))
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
    VStack(spacing: 10) {
      if item == .convert {
        change(before: current, after: item.projectedBalance(current, seconds: source?.seconds ?? 0))
      }
      ForEach(tickets) { ticket in
        pickerRow(ticket.id, disabled: false) {
          VStack(alignment: .leading, spacing: 4) {
            Text(duration(ticket.seconds)).font(.headline).foregroundStyle(
              TicketMetal.nearest(ticket.seconds).color)
            Text(account.state?.goal(ticket.taskId)?.title ?? ticket.originTitle)
            if let deadline = ticket.validUntil {
              Text(expiration(deadline)).font(.caption).foregroundStyle(.secondary)
            }
          }
        }
      }
    }
  }

  private func expiration(_ date: Date) -> String {
    let format = Date.FormatStyle(date: .abbreviated, time: .shortened)
      .locale(Locale(identifier: L("en_US", "pt_BR")))
    let original = date.formatted(format)
    if case .extend(_, let hours) = item.effect {
      let after = date.addingTimeInterval(TimeInterval(hours * 3600))
      return original + " → " + after.formatted(format)
    }
    return L("Valid until ", "Válido até ") + original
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
    pickerRow(habit.id, disabled: disabled) {
      Text(habit.title)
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
    _ id: String, disabled: Bool,
    @ViewBuilder label: () -> Label
  ) -> some View {
    let marked = selected.contains(id)
    let full = !marked && item.targetLimit > 1 && selected.count == item.targetLimit
    return Button {
      if marked {
        selected.remove(id)
      } else if item.targetLimit == 1 {
        selected = [id]
      } else if !full {
        selected.insert(id)
      }
      message = nil
    } label: {
      HStack(spacing: 12) {
        Image(systemName: disabled ? "lock.fill" : marked ? "checkmark.circle.fill" : "circle")
          .font(.title3.weight(.semibold)).foregroundStyle(marked ? Color.gold : .secondary)
        label()
      }
      .multilineTextAlignment(.leading).frame(
        maxWidth: .infinity, minHeight: 36, alignment: .leading
      )
      .padding(12).background(
        .white.opacity(marked ? 0.12 : 0.05), in: RoundedRectangle(cornerRadius: 14)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(disabled || full)
    .accessibilityIdentifier("target." + id)
    .accessibilityAddTraits(marked ? .isSelected : [])
  }

  private func validateTargets() {
    guard choosing, !busy, !selected.isEmpty, !targetsAvailable else { return }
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
    let before = current
    let ids = selected.sorted()
    let seconds = source?.seconds ?? 0
    let expected: Int?
    switch item.effect {
    case .current, .convert: expected = before
    default: expected = nil
    }
    // This sheet owns one modifier. Retrying the same confirmation after
    // lost responses must not spend a second copy from the inventory.
    let requestID: String
    if let attempt, attempt.ids == ids, attempt.balance == expected {
      requestID = attempt.requestID
    } else {
      requestID = UUID().uuidString
      attempt = (ids, expected, requestID)
    }
    busy = true
    message = nil
    Task {
      defer { busy = false }
      do {
        try await account.useItem(
          item.id, requestID: requestID, ticketIds: onTickets ? ids : [],
          habitIds: onTickets ? [] : ids, expectedCentiseconds: expected)
        attempt = nil
        if item == .convert {
          transfer = Transfer(start: .now, before: before, seconds: seconds)
          if !reduced {
            if phase == .active { sound.play(.transfer) }
            try? await Task.sleep(for: .milliseconds(980))
          }
        } else {
          dismiss()
        }
      } catch {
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
    .foregroundStyle(Color.ink).background(metal.foil, in: TicketOutline())
  }
}
