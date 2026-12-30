import SwiftUI

struct RewardsView: View {
  var covered = false
  @EnvironmentObject private var account: Account
  @Environment(\.scenePhase) private var phase
  #if os(macOS)
    @State private var windowVisible = false
  #else
    private let windowVisible = true
  #endif
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Namespace private var slider
  @State private var selected = PrizeTab.objectives
  @State private var entered = false
  @State private var fresh = Set<String>()
  @State private var modifier: Prize?
  @State private var toast: AppNotice?

  private var storageKey: String { "rewards.last." + (account.state?.userId ?? "") }
  private var chestCount: Int { account.game?.chests.count ?? 0 }
  private var itemCount: Int { account.game?.unseen.values.reduce(0, +) ?? 0 }
  private var readableVersion: Int? {
    selected.readableVersion(
      account.game?.unseenVersion, onPage: entered && account.page == .rewards, active: phase == .active,
      visible: windowVisible, covered: covered || modifier != nil)
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 3) {
        ForEach(PrizeTab.allCases, id: \.self) { segment in
          tab(segment, count: segment == .objectives ? chestCount : itemCount)
        }
      }
      .animation(reduced ? nil : .spring(duration: 0.32, bounce: 0.16), value: selected)
      .padding(5)
      .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 18))
      .frame(maxWidth: 600)
      .padding(.horizontal, 18).padding(.bottom, 8)
      ScrollView {
        if let game = account.game {
          if selected == .objectives {
            ObjectiveList(game: game)
          } else {
            ModifierGrid(game: game, fresh: fresh, choose: choose)
              .padding(.horizontal, 18)
          }
        } else if account.gameLoading || account.refreshing {
          skeleton
        } else {
          ContentUnavailableView {
            Label(L("Rewards unavailable", "Recompensas indisponíveis"), systemImage: "wifi.slash")
          } actions: {
            Button(L("Retry", "Tentar de novo")) { Task { await account.refreshGame() } }
          }.padding(.top, 80)
        }
        Color.clear.frame(height: 58)
      }
      .workspaceScroll()
      .id(selected)
    }
    #if os(macOS)
      .background(InventoryVisibility(visible: $windowVisible))
    #endif
    .sheet(item: $modifier) { item in UseModifier(item: item) }
    .overlay(alignment: .bottom) {
      if let toast {
        Text(toast.detail).font(.headline).multilineTextAlignment(.center)
          .padding(16).frame(maxWidth: 420).background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 18)
          )
          .padding(.horizontal, 18).padding(.bottom, 12).transition(.opacity)
          .allowsHitTesting(false)
          .task(id: toast.id) {
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            if self.toast?.id == toast.id { self.toast = nil }
          }
      }
    }
    .onChange(of: account.page, initial: true) { _, page in
      if page == .rewards { enter() } else { leave() }
    }
    .onChange(of: account.game?.unseenVersion) { _, _ in
      guard account.page == .rewards else { return }
      if !entered { enter() }
    }
    .onChange(of: readableVersion, initial: true) { _, version in
      if let version, version == readableVersion { markSeen() }
    }
    .onDisappear { if account.page != .rewards { leave() } }
  }

  private func enter() {
    guard !entered, account.game != nil else { return }
    entered = true
    let last =
      PrizeTab(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .objectives
    select(.preferred(chests: chestCount, unseen: itemCount, last: last))
  }

  private func leave() {
    entered = false
    fresh = []
    toast = nil
  }

  private func select(_ tab: PrizeTab) {
    selected = tab
    UserDefaults.standard.set(tab.rawValue, forKey: storageKey)
    if tab != .modifiers { fresh = [] }
  }

  private func markSeen() {
    guard let game = account.game, !game.unseen.isEmpty else { return }
    fresh.formUnion(game.unseen.keys)
    account.seeItems()
  }

  private func tab(_ tab: PrizeTab, count: Int) -> some View {
    let current = selected == tab
    return Button {
      guard !current else { return }
      entered = true
      select(tab)
    } label: {
      HStack(spacing: 5) {
        Text(tab.title).lineLimit(1).allowsTightening(true).minimumScaleFactor(0.68)
          .font(.system(.headline, design: .rounded, weight: .heavy))
        if count > 0 { RewardsIndicator(loading: false, count: count).fixedSize() }
      }
      .foregroundStyle(current ? Color.ink : .white)
      .padding(.horizontal, 5).frame(maxWidth: .infinity, minHeight: 48)
      .background {
        if current {
          RoundedRectangle(cornerRadius: 14).fill(Color.gold.gradient)
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.32)) }
            .matchedGeometryEffect(id: "selection", in: slider)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(String(count))
    .accessibilityAddTraits(current ? .isSelected : [])
    .accessibilityIdentifier("rewards." + tab.rawValue)
  }

  private func choose(_ item: Prize) {
    guard let game = account.game else { return }
    let message: String
    if case .next(let factor) = item.effect, let active = game.nextBonus {
      message =
        factor == active
        ? L(
          "This bonus starts tomorrow, when the new day begins.",
          "Este bônus entra em ação amanhã, na virada do dia.")
        : L(
          "Another multiplier is already scheduled for tomorrow.",
          "Você já ativou outro multiplicador para amanhã.")
    } else if case .forge = item.effect, game.activeForge(at: account.now) != nil,
      let until = game.forgeUntil
    {
      let left = clockText(until.timeIntervalSince(account.now))
      message = L("Your forge upgrade ends in \(left).", "A melhoria da forja termina em \(left).")
    } else {
      toast = nil
      modifier = item
      return
    }
    toast = AppNotice(context: item.title, detail: message)
  }

  private var skeleton: some View {
    VStack(alignment: .leading, spacing: 14) {
      RoundedRectangle(cornerRadius: 7).frame(width: 136, height: 22)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 55), spacing: 12)], spacing: 12) {
        ForEach(0..<15, id: \.self) { _ in Circle().frame(width: 50, height: 50) }
      }.frame(maxWidth: 370, alignment: .leading)
      ForEach(0..<4, id: \.self) { _ in
        RoundedRectangle(cornerRadius: 18).frame(height: 126)
      }
    }
    .padding(.horizontal, 18).padding(.top, 12).foregroundStyle(.white.opacity(0.09))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(L("Loading rewards", "Carregando recompensas"))
  }
}

private struct ObjectiveList: View {
  let game: GameState
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    let board = PrizeBoard(game)
    LazyVStack(alignment: .leading, spacing: 12) {
      let earned = board.badges.filter { $0.objective.value >= $0.stage.target }.count
      heading(L("Badges", "Emblemas"), value: "\(earned) / \(board.badges.count)")
      BadgeShelf(badges: board.badges)
      if !game.chests.isEmpty {
        heading(L("Pending rewards", "Resgates Pendentes"), value: "\(game.chests.count)")
        grid {
          ForEach(board.ready) { card in ObjectiveCard(card: card) }
          ForEach(board.outstanding) { row in outstanding(row) }
        }
      }
      if !board.upcoming.isEmpty {
        heading(L("In progress", "Objetivos em andamento"))
        grid {
          ForEach(board.upcoming) { card in ObjectiveCard(card: card) }
        }
      }
    }
    .animation(reduced ? nil : .easeInOut(duration: 0.22), value: game.chests.count)
  }

  private func heading(_ title: String, value: String? = nil) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title).font(.system(.title2, design: .rounded, weight: .heavy))
      Spacer(minLength: 0)
      if let value {
        Text(value).monospacedDigit().font(.subheadline.bold()).foregroundStyle(Color.gold)
      }
    }.padding(.horizontal, 20).padding(.top, 9)
  }

  private func grid<Content: View>(@ViewBuilder rows: () -> Content) -> some View {
    #if os(macOS)
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 330), spacing: 14, alignment: .topLeading)],
        alignment: .leading, spacing: 14, content: rows
      ).padding(.horizontal, 18)
    #else
      LazyVStack(spacing: 12, content: rows).padding(.horizontal, 18)
    #endif
  }

  private func outstanding(_ row: PrizeBoard.Outstanding) -> some View {
    let first = row.first
    let habit = first.habitId.flatMap { account.state?.goal($0)?.title }
    let label: String
    switch first.source {
    case "goal": label = L("Daily target", "Meta diária")
    case "limit": label = L("Daily limit", "Limite diário")
    case "streak": label = L("Streak · \(first.target)%", "Ofensiva · \(first.target)%")
    default: label = Objective(id: first.source, value: 0, stages: [], daily: true).title
    }
    let caption = [habit == nil ? nil : label, first.day].compactMap { $0 }.joined(separator: " · ")
    return Button {
      account.presentChest(first)
    } label: {
      HStack(spacing: 12) {
        ChestIllustration(miniature: true).frame(width: 48, height: 42)
          .shadow(color: .gold.opacity(0.65), radius: 5)
        VStack(alignment: .leading, spacing: 4) {
          Text(habit ?? label).font(.headline)
          Text(caption).font(.caption).foregroundStyle(.secondary)
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        Text("×\(row.count)").font(.headline).foregroundStyle(Color.gold)
        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
      }
      .padding(16).background(Color.gold.opacity(0.09), in: RoundedRectangle(cornerRadius: 18))
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityIdentifier("claim." + first.id)
  }
}

private struct BadgeShelf: View {
  let badges: [PrizeBoard.Badge]
  private let height: CGFloat = 69
  var body: some View {
    GeometryReader { bounds in
      // Keep a fraction of the next column visible even in a wider Mac window.
      let available = max(1, bounds.size.width - 18)
      let columns = max(1, floor(available / 70 - 0.36))
      let cell = available / (columns + 0.36)
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHGrid(
          rows: Array(repeating: GridItem(.fixed(height), spacing: 0), count: 3),
          spacing: 0
        ) {
          ForEach(badges) { badge in
            EnamelBadge(objective: badge.objective, stage: badge.stage, size: min(56, cell - 6))
              .frame(width: cell, height: height)
          }
        }.padding(.horizontal, 18)
      }
    }
    .frame(height: height * 3)
    .accessibilityIdentifier("rewards.badges")
  }
}

private struct ObjectiveCard: View {
  let card: PrizeBoard.Card
  @EnvironmentObject private var account: Account
  private var objective: Objective { card.objective }
  private var ready: Bool { !card.pending.isEmpty }

  var body: some View {
    let scale = RewardScale(stops: objective.stages.map(\.target))
    let stops = zip(objective.stages, scale.positions).map { milestone, position in
      TrailStop(
        fraction: position, label: String(milestone.target),
        reached: objective.value >= milestone.target,
        chest: card.pending.first { $0.target == milestone.target })
    }
    let shape = RoundedRectangle(cornerRadius: 19)
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        Image(systemName: objective.symbol).foregroundStyle(objective.enamel)
        Text(objective.title).font(.system(.headline, design: .rounded, weight: .heavy))
        Spacer(minLength: 0)
        if ready {
          Label("×\(card.pending.count)", systemImage: "gift.fill").foregroundStyle(Color.gold)
            .font(.subheadline.bold()).fixedSize()
        } else {
          Text("\(min(card.target, objective.value)) / \(card.target)")
            .font(.subheadline.bold()).monospacedDigit().foregroundStyle(.secondary)
        }
      }.allowsHitTesting(false)
      Text(objective.requirement(card.target))
        .font(.subheadline).foregroundStyle(.white.opacity(0.82))
        .fixedSize(horizontal: false, vertical: true).allowsHitTesting(false)
      RewardTrail(progress: scale.progress(objective.value), stops: stops)
    }
    .padding(.horizontal, 16).padding(.vertical, 12)
    .background {
      if let chest = card.pending.first {
        Button {
          account.presentChest(chest)
        } label: {
          Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Collect reward for ", "Resgatar prêmio de ") + objective.title)
        .accessibilityIdentifier("objective." + objective.id)
      }
    }
    .background((ready ? Color.gold.opacity(0.09) : Color.white.opacity(0.06)), in: shape)
    .overlay {
      shape.strokeBorder(ready ? Color.gold.opacity(0.4) : .white.opacity(0.08)).allowsHitTesting(
        false)
    }
  }
}
