import SwiftUI

struct TrailStop {
  var fraction: Double
  var label: String
  var reached: Bool
  var chest: Chest?
  var milestone = false
  var awaitingConfirmation = false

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
      let cell = min(44, width / CGFloat(max(1, stops.count)))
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
    let size = max(1, min(31, width - 3))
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
            Image(systemName: "checkmark.circle.fill")
              .font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.ink, Color.sea)
              .offset(x: 2, y: 2)
          } else if pending {
            Image(systemName: "sparkle").font(.system(size: 13, weight: .black))
              .foregroundStyle(Color.white).shadow(color: .gold, radius: 2)
              .offset(x: 2, y: -size * 0.44)
          }
        }
        .frame(height: 33)
      if !stop.label.isEmpty {
        Text(stop.label).font(.system(size: 11, weight: .bold, design: .rounded))
          .monospacedDigit().lineLimit(1).minimumScaleFactor(0.67)
          .foregroundStyle(ink ? Color.ink : pending ? Color.gold : Color.white.opacity(0.8))
      }
    }
    .frame(width: width, height: 50)
    .contentShape(Rectangle())
  }
}

struct HabitTracks: View {
  @EnvironmentObject private var account: Account
  let goal: Goal
  let chests: [Chest]

  private var daily: DailyTrail { DailyTrail(goal) }
  private var streak: HabitStreak { HabitStreak(goal) }
  private let days = RewardScale(stops: [3, 6, 10, 15, 20, 21])

  private func value(_ number: Int) -> String { goal.timed ? duration(number) : String(number) }

  private var milestones: [TrailStop] {
    daily.stops.map { stop in
      let pending = chests.first { $0.source == stop.kind }
      return TrailStop(
        fraction: Double(stop.amount) / Double(daily.end),
        label: stop.kind == "goal" ? L("Goal", "Meta") : L("Limit", "Limite"),
        reached: account.game?.collected(stop.kind, for: goal.id, on: goal.historyDay) == true,
        chest: pending, awaitingConfirmation: daily.current >= stop.amount)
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

  var body: some View {
    VStack(spacing: 4) {
      if !daily.stops.isEmpty {
        HStack(spacing: 8) {
          Text(L("Today · ", "Hoje · ") + value(daily.current) + " / " + value(daily.end))
            .fontWeight(.heavy)
          Spacer(minLength: 0)
          if let first = daily.stops.first, daily.stops.count > 1 {
            let label = first.kind == "goal" ? L("Goal ", "Meta ") : L("Limit ", "Limite ")
            Label(label + value(first.amount), systemImage: "target")
          }
        }
        .font(.system(.caption, design: .rounded, weight: .semibold))
        .monospacedDigit().allowsHitTesting(false)
        RewardTrail(progress: daily.progress, stops: milestones, ink: true)
      }
      HStack(spacing: 6) {
        HabitFlame(streak: streak, size: 25)
          .accessibilityIdentifier("habit.flame.\(goal.id)")
        Text(L("Streak", "Ofensiva"))
        Text("\(streak.percent)%").fontWeight(.black).monospacedDigit()
        Spacer(minLength: 0)
        Text(streak.state == .rest
          ? L("Limit already reached", "Limite já atingido")
          : L("Daily from 21", "Diário a partir de 21"))
          .font(.caption2.weight(.semibold))
          .multilineTextAlignment(.trailing)
      }
      .font(.system(.caption, design: .rounded, weight: .bold))
      .allowsHitTesting(false)
      RewardTrail(progress: days.progress(streak.percent), stops: checkpoints, ink: true)
    }
  }
}
