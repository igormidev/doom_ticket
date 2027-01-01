import SwiftUI

struct TrailStop {
  var fraction: Double
  var label: String
  var reached: Bool
  var chest: Chest?
}

struct RewardTrail: View {
  let progress: Double
  let stops: [TrailStop]
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    GeometryReader { bounds in
      let width = bounds.size.width
      let cell = min(44, width / CGFloat(max(1, stops.count)))
      let run = max(0, width - cell * 0.5)
      let tint = Color.gold
      ZStack(alignment: .topLeading) {
        Capsule().fill(tint.opacity(0.23))
          .frame(width: run, height: 8)
          .overlay(alignment: .leading) {
            Capsule().fill(tint).frame(width: run * min(1, max(0, progress)))
              .animation(reduced ? nil : .easeOut(duration: 0.38), value: progress)
          }
          .offset(y: 15)
          .allowsHitTesting(false)
        ForEach(stops.indices, id: \.self) { index in
          let stop = stops[index]
          let x = run * stop.fraction
          let center = min(
            max(x, cell * (CGFloat(index) + 0.5)),
            width - cell * (CGFloat(stops.count - index) - 0.5))
          if abs(center - x) > 1 {
            Path { path in
              path.move(to: CGPoint(x: x, y: 10))
              path.addLine(to: CGPoint(x: x, y: 26))
              path.addLine(to: CGPoint(x: center, y: 33))
            }
            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .allowsHitTesting(false)
          }
          Group {
            if let chest = stop.chest {
              Button {
                account.presentChest(chest)
              } label: {
                icon(stop, width: cell)
              }
              .buttonStyle(.plain)
              .accessibilityLabel(L("Open chest · ", "Abrir baú · ") + stop.label)
              .accessibilityIdentifier("claim." + chest.id)
            } else {
              icon(stop, width: cell).allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(stop.label + (stop.reached
                  ? L(" · Collected", " · Resgatado") : L(" · Locked", " · Bloqueado")))
            }
          }
          .position(x: center, y: 25)
        }
      }.frame(width: width, height: 50, alignment: .topLeading)
    }
    .frame(height: 50)
  }

  private func icon(_ stop: TrailStop, width: CGFloat) -> some View {
    let pending = stop.chest != nil
    return VStack(spacing: 1) {
      TrailChest(size: max(1, min(31, width - 3)), pending: pending, reached: stop.reached)
        .frame(height: 33)
      Text(stop.label).font(.system(size: 11, weight: .bold, design: .rounded))
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.67)
        .foregroundStyle(pending ? Color.gold : Color.white.opacity(0.8))
    }
    .frame(width: width, height: 50)
    .contentShape(Rectangle())
  }
}

private struct TrailChest: View {
  let size: CGFloat
  let pending, reached: Bool
  var onTicket = false

  var body: some View {
    ChestIllustration(miniature: true)
      .frame(width: size, height: size * 0.8)
      .saturation(pending ? 1 : 0)
      .opacity(pending || reached ? 1 : 0.56)
      .background {
        if pending {
          RoundedRectangle(cornerRadius: 6)
            .fill(Color.gold)
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(.white, lineWidth: 1.5) }
            .padding(-1)
            .shadow(color: .gold, radius: 5)
        }
      }
      .overlay(alignment: .bottomTrailing) {
        if reached && !pending {
          Image(systemName: onTicket ? "checkmark" : "checkmark.circle.fill")
            .font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.ink, Color.sea)
            .shadow(color: onTicket ? .white : .clear, radius: 1)
            .offset(x: onTicket ? -1 : 2, y: 2)
        } else if pending {
          Image(systemName: "sparkle").font(.system(size: 13, weight: .black))
            .foregroundStyle(Color.white).shadow(color: .gold, radius: 2)
            .offset(x: 2, y: -size * 0.44)
        }
      }
  }
}

extension Goal {
  // The card counts today's possible check-ins. Period totals already include
  // today's work. Keep the original target and chest thresholds on the rail.
  var todayRecordLimit: Int? {
    if timed && (quotaUnit == "day" || kind == "usage") { return nil }
    let today = dailyDone ?? (timed ? 0 : dailyTargetProgress ?? done)
    // For fixed habits the server also discounts pending reviews. Timed
    // habits report remaining reward seconds, never a number of sessions.
    if !timed, let remaining { return today + max(0, remaining) }
    if quotaRest == true || (availableToday == false && today == 0) { return 0 }
    let schedule = HabitSchedule(self)
    let legacy = periodDone ?? 0
    let week = weeklyDone ?? (period == "month" ? 0 : legacy)
    let month = monthlyDone ?? (period == "month" ? legacy : 0)
    let daily = timed ? schedule.daily : TargetDraft.capacity(limit: dailyLimit, dailyQuota: schedule.daily)
    var limits = [Int]()
    if daily > 0 { limits.append(daily) }
    if schedule.weekly > 0 { limits.append(today + max(0, schedule.weekly - week)) }
    if schedule.monthly > 0 { limits.append(today + max(0, schedule.monthly - month)) }
    return limits.min().map { max(today, $0) }
  }
}

struct HabitTracks: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @EnvironmentObject private var account: Account
  let goal: Goal
  let chests: [Chest]

  @State private var showProgress = false
  @State private var progressAnchor = UnitPoint(x: 0.04, y: 0.35)
  @State private var showStreak = false
  private var daily: DailyTrail { DailyTrail(goal) }
  private var streak: HabitStreak { HabitStreak(goal) }
  private let levels = [3, 6, 10, 15, 20, 21]

  private func value(_ number: Int) -> String { goal.timed ? duration(number) : String(number) }

  private var progressSummary: String {
    let current = value(daily.current)
    let limit = goal.todayRecordLimit
    var parts = [String]()
    if goal.timed {
      parts.append(L("You logged \(current) today.", "Você registrou \(current) hoje."))
      if daily.cap > 0 {
        let maximum = value(daily.cap)
        parts.append(L("The daily reward limit corresponds to \(maximum) of activity.",
                       "O limite diário de recompensa equivale a \(maximum) de atividade."))
      }
      if limit == 0 {
        parts.append(L("No sessions are available today.", "Nenhuma sessão disponível hoje."))
      } else if limit == 1 {
        parts.append((goal.dailyDone ?? 0) == 0
          ? L("You can log one session today.", "Você pode registrar uma sessão hoje.")
          : L("You logged today's only session.", "Você registrou a única sessão de hoje."))
      } else if let limit {
        let sessions = goal.dailyDone ?? 0
        parts.append(L("You logged \(sessions) of \(limit) sessions today.",
                       "Você registrou \(sessions) de \(limit) sessões hoje."))
      } else if HabitSchedule(goal).hasLimits && (goal.quotaUnit == "day" || goal.kind == "usage") {
        parts.append(L("Each day of activity counts once.", "Cada dia de atividade conta uma única vez."))
      }
    } else if daily.cap == 0 && !HabitSchedule(goal).hasLimits {
      parts.append(daily.current == 1
        ? L("You logged this habit once today.", "Você fez um registro hoje.")
        : L("You logged \(current) check-ins today.", "Você fez \(current) registros hoje."))
    } else if limit == 0 {
      parts.append(L("No check-ins are available today.", "Nenhum registro disponível hoje."))
    } else if limit == 1 {
      parts.append(daily.current == 0
        ? L("You can log this habit once today. You haven't logged it yet.",
            "Você pode fazer um registro hoje e ainda não fez nenhum.")
        : L("You've used today's only check-in.", "Você já fez o único registro permitido hoje."))
    } else if let maximum = limit {
      parts.append(L("You completed \(current) out of a maximum of \(maximum) today.",
                     "Você fez \(current) dos \(maximum) registros permitidos hoje."))
    }
    if let target = goal.dailyTarget, target > 0 {
      parts.append(L("Your daily goal is \(value(target)).", "Sua meta diária é \(value(target))."))
    }
    if goal.startedAt != nil {
      parts.append(L("Visit in progress.", "Visita em andamento."))
    }
    return parts.joined(separator: " ")
  }

  private func progressSummaryButton(width: CGFloat) -> some View {
    Button { showProgress = true } label: {
      Color.clear.contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Today's progress", "Progresso diário"))
    .accessibilityValue(progressSummary)
    .accessibilityIdentifier("habit.progress." + goal.id)
    .accessibilityActivationPoint(UnitPoint(x: 0.04, y: 0.35))
    .simultaneousGesture(SpatialTapGesture().onEnded { tap in
      progressAnchor = UnitPoint(x: min(1, max(0, tap.location.x / max(width, 1))), y: 0.35)
    })
    .popover(isPresented: $showProgress, attachmentAnchor: .point(progressAnchor)) {
      VStack(alignment: .leading, spacing: 10) {
        HabitDayIndicator(daily: daily)
        Text(progressSummary).accessibilityIdentifier("habit.progress.info")
        let schedule = HabitSchedule(goal)
        if schedule.weekdays.count != 7 || schedule.weekly > 0 || schedule.monthly > 0 || goal.carried == true {
          Text(goal.scheduleSummary(includeDaily: false)).font(.subheadline.bold()).foregroundStyle(.secondary)
        }
        if let pending = goal.pending { ChangeTimer(change: pending, unit: goal.unitSeconds) }
      }
      .habitTipStyle()
    }
  }

  private func streakCounter(_ layout: HabitRailLayout) -> some View {
    Button { showStreak = true } label: {
      HabitFlame(streak: streak, size: layout.flameSize)
        .offset(y: -5)
        .frame(width: layout.cell, height: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Streak", "Ofensiva"))
    .accessibilityValue(streak.detail)
    .accessibilityIdentifier("habit.flame." + goal.id)
    .popover(isPresented: $showStreak) {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          Label(L("Base maximum of 21%", "Máximo natural de 21%"), systemImage: "flame.fill")
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(Color.gold)
          Text(L("Only percentage boosters can take your bonus above 21%.",
                 "Só os aumentadores de porcentagem podem elevar seu bônus acima de 21%."))
            .accessibilityIdentifier("habit.streak.cap")
        }
        Divider()
        HabitDayIndicator(daily: daily)
        // The header and indicator already cover the cap and idle state.
        Text(streak.state == .maximum || streak.state == .idle ? streak.dayAndBonus : streak.detail)
          .accessibilityIdentifier("habit.streak.info")
      }
      .habitTipStyle()
    }
  }

  var body: some View {
    VStack(spacing: 0) {
      if !daily.stops.isEmpty {
        rail(targets: daily.stops.map(\.amount), current: daily.current, isStreak: false)
      }
      rail(targets: levels, current: streak.percent, isStreak: true)
    }
  }

  private func rail(targets: [Int], current: Int, isStreak: Bool) -> some View {
    GeometryReader { bounds in
      let layout = HabitRailLayout(width: bounds.size.width, targets: targets, streak: isStreak)
      ZStack(alignment: .topLeading) {
        Capsule().fill(Color.ink.opacity(0.19))
          .frame(width: max(0, layout.end - layout.start), height: 6)
          .overlay(alignment: .leading) {
            // Keep a flat leading edge so even the first step between two
            // close milestones is visible on narrow tickets.
            Rectangle().fill(Color.ink)
              .frame(width: max(0, layout.position(current) - layout.start))
              .animation(reduced ? nil : .easeOut(duration: 0.35), value: current)
          }
          .clipShape(Capsule())
          .offset(x: layout.start, y: 12)
          .allowsHitTesting(false)
        if isStreak {
          streakCounter(layout).position(x: layout.start, y: 22)
        } else {
          progressSummaryButton(width: layout.end)
            .frame(width: layout.end, height: 44)
          ForEach(layout.intermediateValues(timed: goal.timed), id: \.self) { amount in
            tick(label(amount), emphasized: false)
              .position(x: layout.position(amount), y: 36)
              .accessibilityHidden(true)
              .allowsHitTesting(false)
          }
        }
        ForEach(targets.indices, id: \.self) { index in
          let amount = targets[index]
          let source = isStreak ? "streak" : daily.stops[index].kind
          let chest = chests.first { $0.source == source && (!isStreak || $0.target == amount) }
          let reached = isStreak
            ? current >= amount && account.game != nil
            : account.game?.collected(source, for: goal.id, on: goal.historyDay) == true
          let text = isStreak ? (amount == 21 ? "21+" : String(amount)) : label(amount)
          HabitChestButton(
            id: "\(goal.id).\(source).\(amount)", chest: chest,
            title: chestLabel(source, text: text),
            detail: chestDetail(source, amount: amount, current: current),
            reached: reached, isStreak: isStreak,
            progress: min(1, max(0, Double(current) / Double(max(1, amount))))
          ) {
            VStack(spacing: 0) {
              TrailChest(size: layout.chestSize, pending: chest != nil, reached: reached, onTicket: true)
                .frame(height: 30)
              tick(text, emphasized: true).frame(height: 12)
            }
            .padding(.bottom, 2)
            .frame(width: layout.cell, height: 44)
          }
          .position(x: layout.centers[index], y: 22)
        }
      }
    }
    .frame(height: 44)
  }

  private func label(_ amount: Int) -> String {
    guard goal.timed else { return String(amount) }
    if amount.isMultiple(of: 3600) { return "\(amount / 3600)h" }
    if amount > 3600 && amount.isMultiple(of: 60) {
      return String(format: "%dh%02d", amount / 3600, amount / 60 % 60)
    }
    if amount.isMultiple(of: 60) { return "\(amount / 60)min" }
    if amount < 60 { return "\(amount)s" }
    return clockText(Double(amount))
  }

  private func tick(_ text: String, emphasized: Bool) -> some View {
    Text(text)
      .font(.system(size: 11, weight: emphasized ? .heavy : .semibold, design: .rounded))
      .monospacedDigit().lineLimit(1).minimumScaleFactor(0.68)
      .foregroundStyle(Color.ink.opacity(emphasized ? 1 : 0.74))
  }

  private func chestLabel(_ source: String, text: String) -> String {
    switch source {
    case "streak": return L("Streak chest, \(text)", "Baú de ofensiva, \(text)")
    case "goal": return L("Daily goal chest, \(text)", "Baú da meta diária, \(text)")
    default: return L("Daily limit chest, \(text)", "Baú do limite diário, \(text)")
    }
  }

  private func chestDetail(_ source: String, amount: Int, current: Int) -> String {
    if source == "streak" && amount == 21 {
      return L("At 21% or higher you earn a chest each day you visit. Your current bonus is \(current)%.",
               "A partir de 21%, você ganha um baú a cada dia que abre o app. Seu bônus atual é de \(current)%.")
    } else if source == "streak" {
      return L("A \(amount)% streak earns this chest. Your current bonus is \(current)%.",
               "Você ganha este baú ao atingir \(amount)% de ofensiva. Seu bônus atual é de \(current)%.")
    } else if goal.timed {
      return L("You earn this chest after \(value(amount)) of activity. You logged \(value(current)) today.",
               "Você ganha este baú após \(value(amount)) de atividade. Hoje você registrou \(value(current)).")
    } else {
      let target = amount == 1 ? L("one check-in", "1 registro") : L("\(amount) check-ins", "\(amount) registros")
      return L("You earn this chest after \(target). You logged \(current) today.",
               "Você ganha este baú ao completar \(target). Hoje você fez \(current).")
    }
  }
}

private struct HabitChestButton<Content: View>: View {
  @EnvironmentObject private var account: Account
  let id: String
  let chest: Chest?
  let title, detail: String
  let reached, isStreak: Bool
  let progress: Double
  @ViewBuilder var content: () -> Content
  @State private var visible = false

  private var heading: String {
    guard reached else { return L("How to unlock", "Como liberar") }
    return isStreak
      ? L("Milestone reached", "Marco alcançado")
      : L("Chest collected", "Baú resgatado")
  }

  var body: some View {
    Button {
      if let chest {
        account.presentChest(chest)
      } else {
        visible = true
      }
    } label: {
      content().contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("habit.chest." + id)
    .accessibilityLabel(title)
    .accessibilityValue(chest == nil ? heading : L("Ready to open", "Pronto para abrir"))
    .popover(isPresented: $visible) {
      VStack(alignment: .leading, spacing: 10) {
        let tint = reached ? Color.sea : Color.gold
        Label(heading, systemImage: reached ? "checkmark.seal.fill" : "lock.fill")
          .font(.system(.headline, design: .rounded, weight: .bold))
          .foregroundStyle(tint)
          .accessibilityIdentifier("habit.chest.status")
        HabitTipMeter(progress: progress, tint: tint).accessibilityHidden(true)
        Text(detail).accessibilityIdentifier("habit.chest.info")
      }
      .habitTipStyle()
    }
  }
}

private struct HabitTipMeter: View {
  let progress: Double
  let tint: Color

  var body: some View {
    GeometryReader { bounds in
      Capsule().fill(.primary.opacity(0.16))
        .overlay(alignment: .leading) {
          Capsule().fill(tint).frame(width: bounds.size.width * progress)
        }
    }
    .frame(height: 5)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(L("Today's progress", "Progresso diário"))
    .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
  }
}

private struct HabitDayIndicator: View {
  let daily: DailyTrail

  private var style: (title: String, symbol: String, tint: Color) {
    switch daily.status {
    case .rest:
      return (L("Rest day", "Dia de descanso"), "pause.fill", .secondary)
    case .empty:
      return (L("No activity yet", "Sem registro hoje"), "clock", Color(red: 1, green: 0.48, blue: 0.46))
    case .started:
      return (L("In progress", "Em andamento"), "chart.bar.fill", .cyan)
    case .goal, .complete:
      return (L("Goal reached", "Meta atingida"), "target", daily.status == .goal ? .gold : .green)
    case .limit:
      return (L("Limit reached", "Limite atingido"), "checkmark.seal.fill", .green)
    }
  }

  var body: some View {
    let state = style
    VStack(alignment: .leading, spacing: 7) {
      Label(state.title, systemImage: state.symbol)
        .font(.system(.headline, design: .rounded, weight: .bold))
        .foregroundStyle(state.tint)
        .accessibilityLabel(state.title)
        .accessibilityIdentifier("habit.day.status")
      if daily.status != .rest && !daily.stops.isEmpty {
        HabitTipMeter(progress: daily.progress, tint: state.tint)
      }
    }
  }
}

private extension View {
  func habitTipStyle() -> some View {
    // The native popover supplies both the gray material and its arrow.
    // A presentation background would paint a second panel inside it.
    font(.subheadline)
      .foregroundStyle(Color.primary)
      .fixedSize(horizontal: false, vertical: true)
      .padding(16).frame(width: 270, alignment: .leading)
      .presentationCompactAdaptation(.popover)
  }
}
