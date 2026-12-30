import SwiftUI

struct TrailStop {
  var fraction: Double
  var label: String
  var reached: Bool
  var chest: Chest?
  var milestone = false
  var awaitingConfirmation = false
  var hideLabel = false

  var status: String {
    if !reached && awaitingConfirmation {
      return L(" · No confirmed reward yet", " · Recompensa ainda não confirmada")
    }
    if !reached { return L(" · Locked", " · Bloqueado") }
    return milestone ? L(" · Reached", " · Alcançado") : L(" · Collected", " · Resgatado")
  }
}

/// Habit and objective tracks use the same visual states. Keep the exact tick
/// even when an adjacent target needs a little extra room for its touch area.
struct RewardTrail: View {
  let progress: Double
  let stops: [TrailStop]
  var ink = false
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    GeometryReader { bounds in
      let width = bounds.size.width
      let cell = min(44, width / (CGFloat(max(1, stops.count)) + (ink ? 0.5 : 0)))
      let run = max(0, width - cell * 0.5)
      let tint = ink ? Color.ink : Color.gold
      ZStack(alignment: .topLeading) {
        Capsule().fill(tint.opacity(ink ? 0.18 : 0.23))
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
          if !ink && abs(center - x) > 1 {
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
                .accessibilityLabel(stop.label + stop.status)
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
    let size = max(1, min(ink ? 28 : 31, width - 3))
    return VStack(spacing: 1) {
      ChestIllustration(miniature: true)
        .frame(width: size, height: size * 0.8)
        .saturation(pending ? 1 : 0)
        .opacity(pending || stop.reached ? 1 : 0.56)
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
          if stop.reached && !pending {
            Image(systemName: ink ? "checkmark" : "checkmark.circle.fill")
              .font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.ink, Color.sea)
              .shadow(color: ink ? .white : .clear, radius: 1)
              .offset(x: 2, y: 2)
          } else if pending {
            Image(systemName: "sparkle").font(.system(size: 13, weight: .black))
              .foregroundStyle(Color.white).shadow(color: .gold, radius: 2)
              .offset(x: 2, y: -size * 0.44)
          }
        }
        .frame(height: 33)
      if stop.hideLabel {
        Color.clear.frame(height: 13)
      } else if !stop.label.isEmpty {
        Text(stop.label).font(.system(size: 11, weight: .bold, design: .rounded))
          .monospacedDigit().lineLimit(1).minimumScaleFactor(0.67)
          .foregroundStyle(ink ? Color.ink : pending ? Color.gold : Color.white.opacity(0.8))
      }
    }
    .frame(width: width, height: 50)
    .contentShape(Rectangle())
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
  @EnvironmentObject private var account: Account
  let goal: Goal
  let chests: [Chest]

  @State private var showProgress = false
  @State private var showStreak = false
  private var daily: DailyTrail { DailyTrail(goal) }
  private var streak: HabitStreak { HabitStreak(goal) }
  private let days = RewardScale(stops: [3, 6, 10, 15, 20, 21])
  private var counterWidth: CGFloat {
    guard goal.timed else { return 62 }
    return max(daily.current, daily.end) >= 3600 ? 104 : 84
  }

  private func value(_ number: Int) -> String { goal.timed ? duration(number) : String(number) }

  private var milestones: [TrailStop] {
    daily.stops.map { stop in
      let pending = chests.first { $0.source == stop.kind }
      return TrailStop(
        fraction: Double(stop.amount) / Double(daily.end),
        label: stop.kind == "goal" ? L("Goal", "Meta") : L("Limit", "Limite"),
        reached: account.game?.collected(stop.kind, for: goal.id, on: goal.historyDay) == true,
        chest: pending, awaitingConfirmation: daily.current >= stop.amount,
        hideLabel: stop.kind == "limit")
    }
  }

  private var checkpoints: [TrailStop] {
    zip(days.stops, days.positions).map { amount, position in
      let pending = chests.first { $0.source == "streak" && $0.target == amount && $0.day == goal.historyDay }
        ?? chests.first { $0.source == "streak" && $0.target == amount }
      return TrailStop(
        fraction: position, label: amount == 21 ? "21+" : "\(amount)",
        reached: streak.percent >= amount && account.game != nil, chest: pending, milestone: true,
        awaitingConfirmation: streak.percent >= amount && account.game == nil)
    }
  }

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

  private var progressCounter: some View {
    Button { showProgress = true } label: {
      Group {
        if !goal.timed, let limit = goal.todayRecordLimit, limit > 0 {
          Text("\(daily.current) / \(limit)").minimumScaleFactor(0.65)
        } else if goal.timed && !daily.stops.isEmpty {
          // The popover always gives exact durations, even on narrow cards.
          ViewThatFits(in: .horizontal) {
            Text(value(daily.current) + " / " + value(daily.end)).fixedSize()
            Text(clockText(Double(daily.current)) + " / " + clockText(Double(daily.end)))
              .minimumScaleFactor(0.56)
          }
        } else {
          Text(value(daily.current))
        }
      }
      .font(.system(.body, design: .rounded, weight: .heavy))
      .monospacedDigit().lineLimit(1)
      .frame(width: counterWidth, height: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Today's progress", "Progresso diário"))
    .accessibilityValue(progressSummary)
    .accessibilityIdentifier("habit.progress." + goal.id)
    .popover(isPresented: $showProgress) {
      VStack(alignment: .leading, spacing: 10) {
        Text(progressSummary).accessibilityIdentifier("habit.progress.info")
        let schedule = HabitSchedule(goal)
        if schedule.weekdays.count != 7 || schedule.weekly > 0 || schedule.monthly > 0 || goal.carried == true {
          Text(goal.scheduleSummary(includeDaily: false)).font(.subheadline.bold()).foregroundStyle(.secondary)
        }
        if let pending = goal.pending { ChangeTimer(change: pending, unit: goal.unitSeconds) }
      }
      .font(.body).foregroundStyle(.primary)
      .fixedSize(horizontal: false, vertical: true)
      .padding(16).frame(width: 260)
      .presentationCompactAdaptation(.popover)
    }
  }

  private var streakCounter: some View {
    Button { showStreak = true } label: {
      HabitFlame(streak: streak, size: 43)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Streak", "Ofensiva"))
    .accessibilityValue(streak.detail)
    .accessibilityIdentifier("habit.flame." + goal.id)
    .popover(isPresented: $showStreak) {
      Text(streak.detail)
        .font(.body).foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).frame(width: 260)
        .accessibilityIdentifier("habit.streak.info")
        .presentationCompactAdaptation(.popover)
    }
  }

  var body: some View {
    VStack(spacing: 2) {
      HStack(spacing: 8) {
        progressCounter.padding(.bottom, 12)
        if daily.stops.isEmpty {
          Spacer(minLength: 0)
        } else {
          RewardTrail(progress: daily.progress, stops: milestones, ink: true)
        }
      }
      // Keep the original six equal intervals. The rail starts at the
      // flame's center, beneath its silhouette, just like the other stops.
      RewardTrail(progress: days.progress(streak.percent), stops: checkpoints, ink: true)
        .padding(.leading, 22)
        .overlay(alignment: .leading) { streakCounter.offset(y: -6) }
    }
  }
}
