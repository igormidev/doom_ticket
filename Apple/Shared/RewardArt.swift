import SwiftUI

/// Enamel pins for the badge collection, cut gemstones for usable items.
/// A broad bevel, inset and small white glint are shared across both scales.
private struct Seal: Shape {
  var sides: Int = 8
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let radius = min(rect.width, rect.height) / 2
    for index in 0..<sides {
      let theta = Double.pi * (Double(index * 2 + 1) / Double(sides) - 0.5)
      let point = CGPoint(x: rect.midX + radius * cos(theta), y: rect.midY + radius * sin(theta))
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    path.closeSubpath()
    return path
  }
}

extension Prize {
  var metal: TicketMetal {
    switch self {
    case .shieldBronze, .extend1x48: return .bronze
    case .shieldSilver, .extend3x48: return .silver
    case .shieldGold, .forgeGold, .extend1x168, .extend3x168: return .gold
    case .shieldDiamond, .forgeLegend: return .diamond
    case .boost1, .boost2, .boost3, .boost5: return .copper
    case .ticket3, .ticket5, .ticket10, .ticket15, .ticket30:
      if case .ticket(let minutes) = effect { return .nearest(minutes * 60) }
      return .copper
    default: return .amethyst
    }
  }

  fileprivate var icon: String {
    switch effect {
    case .shield, .allShields: "shield.lefthalf.filled"
    case .boost: "flame.fill"
    case .current: "diamond.fill"
    case .next: "sunrise.fill"
    case .ticket: "ticket.fill"
    case .forge: "hammer.fill"
    case .convert: "arrow.right.arrow.left"
    case .extend: "clock.arrow.circlepath"
    }
  }

  fileprivate var stamp: String {
    switch effect {
    case .shield, .allShields, .forge, .convert: ""
    case .boost(let points): "+\(points)%"
    case .ticket(let n): "\(n) min"
    case .extend(let count, let hours):
      hours == 48 ? "+48h" : (count == 1 ? "+7d" : "3×7d")
    case .next(let factor): "×\(factor)"
    case .current(150): "+50%"
    case .current(let percent): "×\(percent / 100)"
    }
  }
}

struct PrizeIcon: View {
  let item: Prize
  let size: CGFloat
  var active = false
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    let edge = Seal(sides: 8)
    let line = StrokeStyle(lineWidth: size * 0.065, lineJoin: .round)
    let metal = item.metal
    ZStack {
      edge.fill(Color.ink).offset(y: size * 0.055)
      edge.fill(metal.foil)
      edge.stroke(active ? Color.gold : metal.color.mix(with: .white, by: 0.24), style: line)
        .shadow(color: .gold.opacity(active ? 1 : 0), radius: 6)
      edge.stroke(Color.ink.opacity(0.34), lineWidth: size * 0.023).padding(size * 0.082)
      VStack(spacing: size * 0.02) {
        Image(systemName: item.icon)
          .font(.system(size: size * (item.stamp.isEmpty ? 0.44 : 0.32), weight: .heavy))
        if !item.stamp.isEmpty {
          Text(item.stamp).font(.system(size: size * 0.19, weight: .black, design: .rounded))
        }
      }.foregroundStyle(Color.ink)
      Image(systemName: "sparkle").foregroundStyle(.white)
        .font(.system(size: size * 0.19, weight: .heavy))
        .offset(x: -size * 0.29, y: -size * 0.36)
      if active {
        Image(systemName: "sparkles")
          .font(.system(size: size * 0.30, weight: .bold)).foregroundStyle(Color.gold)
          .shadow(color: .gold, radius: 5)
          .offset(x: size * 0.42, y: -size * 0.21)
          .symbolEffect(.pulse, options: .repeating, isActive: !reduced)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

extension Objective {
  var symbol: String {
    switch id {
    case "free": "sun.max.fill"
    case "habitDone": "hand.thumbsup.fill"
    case "habitGoal": "target"
    case "habitLimit": "gauge.with.dots.needle.100percent"
    case "habitRepeat": "repeat"
    case "habitTime": "timer"
    case "login": "calendar"
    case "streak": "flame.fill"
    case "streak2": "2.circle.fill"
    case "streak3": "3.circle.fill"
    case "forge": "hammer.fill"
    case "gold": "hammer.circle.fill"
    case "legend": "crown.fill"
    case "merge": "square.stack.3d.up.fill"
    case "pair30": "diamond.fill"
    case "habits": "repeat.circle.fill"
    case "plans": "checklist"
    case "place": "mappin.and.ellipse"
    case "photo": "camera.fill"
    case "video": "video.fill"
    case "usage": "hourglass"
    case "insights": "chart.bar.fill"
    case "blocked": "lock.fill"
    case "opened": "shippingbox.fill"
    case "shields": "shield.fill"
    case "shields2": "shield.lefthalf.filled"
    case "shields3": "checkmark.shield.fill"
    case "boost": "bolt.fill"
    case "boost5": "bolt.circle.fill"
    case "next5": "sunrise.fill"
    case "extend": "clock.arrow.circlepath"
    case "planDays": "calendar.badge.checkmark"
    default: "checkmark.seal.fill"
    }
  }

  var enamel: Color {
    switch id {
    case "login", "shields", "shields2", "shields3", "plans", "extend", "planDays": .sea
    case "streak", "streak2", "streak3", "boost", "boost5": TicketMetal.copper.color
    case "forge", "gold", "legend", "opened", "merge", "pair30", "free": .gold
    case "habits", "usage", "photo", "video", "place": .iris
    default: .berry
    }
  }
}

struct EnamelBadge: View {
  let objective: Objective
  let stage: Milestone
  let size: CGFloat
  private var earned: Bool { objective.value >= stage.target }
  @State private var explaining = false

  var body: some View {
    let rim = Seal(sides: 12)
    let color = objective.enamel
    Button {
      explaining = true
    } label: {
      ZStack {
        rim.fill(color.mix(with: .black, by: 0.57)).offset(y: size * 0.045)
        rim.fill(
          LinearGradient(
            colors: [color.mix(with: .white, by: 0.5), color],
            startPoint: .topLeading, endPoint: .bottomTrailing))
        rim.stroke(.white.opacity(0.48), lineWidth: size * 0.02)
        Circle().fill(Color.ink.opacity(0.12)).padding(size * 0.096)
        Circle().stroke(Color.ink.opacity(0.35), lineWidth: size * 0.022).padding(size * 0.096)
        Image(systemName: objective.symbol).font(.system(size: size * 0.36, weight: .heavy))
          .foregroundStyle(Color.ink).offset(y: -size * 0.055)
        Text("\(stage.target)").font(.system(size: size * 0.212, weight: .black, design: .rounded))
          .monospacedDigit().foregroundStyle(color)
          .padding(.vertical, size * 0.012).padding(.horizontal, size * 0.095)
          .background(Color.ink, in: Capsule())
          .overlay { Capsule().stroke(color, lineWidth: size * 0.03) }
          .offset(y: size * 0.395)
      }.frame(width: size, height: size)
        .opacity(earned ? 1 : 0.35)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(objective.requirement(stage.target))
    .accessibilityValue(earned ? L("Earned", "Conquistado") : L("Locked", "Bloqueado"))
    .accessibilityIdentifier("badge.\(objective.id).\(stage.target)")
    .popover(isPresented: $explaining) {
      VStack(alignment: .leading, spacing: 7) {
        Label(
          earned ? L("Earned", "Conquistado") : L("How to earn it", "Como conquistar"),
          systemImage: earned ? "checkmark.seal.fill" : "lock"
        )
        .font(.headline).foregroundStyle(earned ? Color.sea : Color.gold)
        Text(objective.requirement(stage.target))
        Label(
          stage.count == 1
            ? L("1 chest", "1 baú") : L("\(stage.count) chests", "\(stage.count) baús"),
          systemImage: "gift.fill"
        ).font(.subheadline.weight(.medium))
      }
      .fixedSize(horizontal: false, vertical: true).padding(18).frame(width: 244)
      .presentationCompactAdaptation(.popover)
    }
  }
}

/// Deterministic motion for the layered illustration and its frame tests.
/// The lid uncovers the cavity before the pin rises through the front rim.
struct ChestMotion {
  let lid, lift, burst: Double
  init(_ phase: Double) {
    func fraction(start: Double, span: Double) -> Double { min(1, max(0, (phase - start) / span)) }
    let t = fraction(start: 0, span: 0.33)
    lid = t * t * (3 - 2 * t)
    let u = fraction(start: 0.17, span: 0.76)
    lift = 1 - pow(1 - u, 3) - 0.06 * sin(2 * .pi * u) * sin(.pi * u)
    burst = fraction(start: 0.21, span: 0.79)
  }
  var size: Double { 24 + 57 * lift }
  var centerY: Double { 166 - 143 * lift }
  var top: Double { centerY - size / 2 }
}

struct ChestIllustration: View {
  var phase: Double = 0
  var item: Prize?
  var miniature = false
  var lidPhase: Double?

  var body: some View {
    let motion = ChestMotion(phase)
    Canvas { context, size in
      let canvas =
        miniature
        ? CGRect(x: 43, y: 87, width: 154, height: 118)
        : CGRect(x: 0, y: -47, width: 240, height: 257)
      let scale = min(size.width / canvas.width, size.height / canvas.height)
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.scaleBy(x: scale, y: scale)
      context.translateBy(x: -canvas.midX, y: -canvas.midY)
      let dark = Color(red: 0.12, green: 0.07, blue: 0.22)
      let copper = Color(red: 0.70, green: 0.29, blue: 0.075)
      let brass = Color(red: 1, green: 0.67, blue: 0.14)
      let light = Color(red: 1, green: 0.91, blue: 0.52)
      let violet = Color(red: 0.42, green: 0.23, blue: 0.78)
      let plum = Color(red: 0.22, green: 0.10, blue: 0.46)
      func box(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat,
        _ colors: [Color], edge: CGFloat = 0
      ) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        let path = Path(roundedRect: rect, cornerRadius: radius)
        context.fill(
          path,
          with: .linearGradient(
            Gradient(colors: colors),
            startPoint: rect.origin, endPoint: CGPoint(x: x, y: y + h)))
        if edge > 0 { context.stroke(path, with: .color(dark), lineWidth: edge) }
      }
      let open = lidPhase.map { ChestMotion($0).lid } ?? motion.lid
      let trim: [Color] = [light, brass, copper]
      if !miniature {
        context.fill(
          Path(ellipseIn: CGRect(x: 31, y: 186, width: 178, height: 20)),
          with: .color(.black.opacity(0.28)))
      }
      // The hinge narrows in perspective, revealing the velvet lining.
      let x = 47 + open * 9
      let y = 91 - open * 25
      let width = 240 - 2 * x
      let height = 52 - 3 * open
      if open > 0 {
        for left in [76.0, 151.0] { box(left, 105, 13, 40, 4, trim, edge: 3) }
      }
      box(x, y, width, height, 17, trim, edge: 6)
      box(x + 6, y + 6, width - 12, height - 10, 12, [violet, plum], edge: 2)
      for offset in [x + 16, 240 - x - 31] {
        box(offset, y, 15, height, 4, trim, edge: 2)
      }
      box(x + 8, y + 4, width - 16, 3, 1.5, [light, brass])
      if open > 0 {
        box(51, 139 - open * 24, 138, 17 + open * 24, 8, trim, edge: 4)
        box(57, 143 - open * 24, 126, 12 + open * 24, 6, [dark, violet])
      }
      if motion.burst > 0 && motion.burst < 1 {
        let t = motion.burst
        for i in 0..<16 {
          let angle = Double(i) * .pi / 8
          let distance = (44 + 58 * t) * (i.isMultiple(of: 2) ? 1 : 0.83)
          let cx = 120 + cos(angle) * distance
          let cy = 91 + sin(angle) * distance * 0.77 - 10 * t
          let r = sin(t * .pi) * (i.isMultiple(of: 2) ? 6 : 3)
          var star = Path()
          for j in 0..<8 {
            let radius = j.isMultiple(of: 2) ? r : r / 3
            let a = Double(j) * .pi / 4
            let p = CGPoint(x: cx + radius * cos(a), y: cy + radius * sin(a))
            if j == 0 { star.move(to: p) } else { star.addLine(to: p) }
          }
          context.fill(star, with: .color(i.isMultiple(of: 2) ? light : .white))
        }
      }
      if let pin = context.resolveSymbol(id: 0), motion.lift > 0 {
        var inside = context
        inside.clip(to: Path(CGRect(x: 0, y: -47, width: 240, height: 192)))
        let glow = CGRect(x: 54, y: motion.centerY - 66, width: 132, height: 132)
        inside.fill(
          Path(ellipseIn: glow),
          with: .radialGradient(
            Gradient(colors: [.gold.opacity(min(0.7, motion.lift * 3)), .gold.opacity(0)]),
            center: CGPoint(x: 120, y: motion.centerY), startRadius: 4, endRadius: 66))
        inside.draw(
          pin,
          in: CGRect(
            x: 120 - motion.size / 2, y: motion.top,
            width: motion.size, height: motion.size))
      }
      // Front plane always occludes the lower half of the emerging prize.
      box(50, 140, 140, 57, 11, [violet, plum], edge: 6)
      box(51, 181, 138, 15, 6, trim, edge: 3)
      box(47, 136, 146, 13, 4, trim, edge: 3)
      for offset in [63.0, 162.0] {
        box(offset, 145, 15, 50, 4, trim, edge: 2)
        if !miniature {
          for top in [150.0, 183.0] {
            box(offset + 4, top, 7, 7, 3.5, [light, copper], edge: 1.2)
          }
        }
      }
      box(101, 128 + open * 9, 38, 39, 9, trim, edge: 4)
      box(114, 136 + open * 9, 12, 12, 6, [dark])
      box(117, 143 + open * 9, 6, 15, 2, [dark])
    } symbols: {
      if let item { PrizeIcon(item: item, size: 90).padding(6).tag(0) }
    }
    .accessibilityHidden(true)
  }
}
