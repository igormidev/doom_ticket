import SwiftUI

/// The metal is visual. A custom or historical ticket always keeps its exact duration.
enum TicketMetal: Int, CaseIterable, Identifiable, Sendable {
  case copper = 180, bronze = 300, silver = 600, gold = 900, diamond = 1800

  // Bonus time has no fixed denomination and cannot be selected as a reward.
  case amethyst = -1
  static let presets: [Self] = [.copper, .bronze, .silver, .gold, .diamond]

  var seconds: Int { rawValue }
  var id: Int { seconds }

  static func nearest(_ seconds: Int) -> Self {
    // Split at exact midpoints. An equal distance goes to the higher denomination.
    switch seconds {
    case ..<240: return .copper
    case ..<450: return .bronze
    case ..<750: return .silver
    case ..<1350: return .gold
    default: return .diamond
    }
  }

  #if !TICKET_WIDGET
    var name: String {
      switch self {
      case .copper: return L("Copper", "Cobre")
      case .bronze: return L("Bronze", "Bronze")
      case .silver: return L("Silver", "Prata")
      case .gold: return L("Gold", "Ouro")
      case .diamond: return L("Diamond", "Diamante")
      case .amethyst: return L("Bonus time", "Tempo bônus")
      }
    }
  #endif

  var color: Color {
    switch self {
    case .copper: return Color(red: 1, green: 0.60, blue: 0.45)
    case .bronze: return Color(red: 0.86, green: 0.65, blue: 0.42)
    case .silver: return Color(red: 0.78, green: 0.82, blue: 0.91)
    case .gold: return Color(red: 1, green: 0.79, blue: 0.30)
    case .diamond: return Color(red: 0.44, green: 0.88, blue: 1)
    case .amethyst: return Color(red: 0.72, green: 0.52, blue: 1)
    }
  }

  var foil: LinearGradient {
    let shine = color.mix(with: .white, by: 0.48)
    let satin = color.mix(with: .black, by: 0.11)
    return LinearGradient(
      stops: [
        .init(color: color, location: 0), .init(color: shine, location: 0.26),
        .init(color: color, location: 0.52), .init(color: satin, location: 0.78),
        .init(color: color, location: 1)
      ], startPoint: .topLeading, endPoint: .bottomTrailing)
  }
}

/// Hand-drawn hallmarks on a 64 × 64 grid. The same strokes work at both
/// small badge size and as an oversized, lightly printed watermark.
struct TicketMark: View {
  let metal: TicketMetal

  var body: some View {
    GeometryReader { proxy in
      let width = min(proxy.size.width, proxy.size.height)
      engraving
        .applying(.init(scaleX: width / 64, y: width / 64))
        .stroke(style: StrokeStyle(lineWidth: width * 0.058, lineCap: .round, lineJoin: .round))
        .frame(width: width, height: width)
        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }

  private var engraving: Path {
    var path = Path()
    func line(_ points: (CGFloat, CGFloat)...) {
      path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
      path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    switch metal {
    case .copper:
      // A naturally cubic copper crystal with a stepped top.
      line((32, 4), (56, 17), (56, 45), (32, 59), (8, 45), (8, 17), (32, 4))
      line((8, 17), (32, 31), (56, 17))
      line((32, 31), (32, 59))
      line((19, 17), (32, 11), (45, 17), (32, 24), (19, 17))
      line((16, 29), (16, 40), (24, 45))
      line((41, 39), (48, 35))
    case .bronze:
      // Medal with a folded ribbon.
      line((21, 37), (12, 58), (24, 54), (29, 60), (34, 42))
      line((43, 37), (52, 58), (40, 54), (35, 60), (32, 50))
      circle(32, 23, 19)
      line((32, 12), (35, 19), (43, 20), (37, 26), (39, 33), (32, 29), (25, 33),
           (27, 26), (21, 20), (29, 19), (32, 12))
    case .silver:
      // Waxing moon with two reflected glints.
      path.move(to: CGPoint(x: 36, y: 7))
      path.addCurve(to: CGPoint(x: 57, y: 40), control1: CGPoint(x: 19, y: 26),
                    control2: CGPoint(x: 35, y: 48))
      path.addCurve(to: CGPoint(x: 36, y: 7), control1: CGPoint(x: 45, y: 73),
                    control2: CGPoint(x: -12, y: 45))
      line((48, 6), (51, 15), (59, 18), (51, 21), (48, 30), (45, 21), (37, 18),
           (45, 15), (48, 6))
      line((18, 5), (18, 13))
      line((14, 9), (22, 9))
    case .gold:
      // Solar seal with alternating long and short rays.
      circle(32, 32, 14)
      for i in 0..<16 {
        let angle = Double(i) * .pi / 8
        let radius = i.isMultiple(of: 2) ? 29.0 : 24.0
        line((32 + 20 * cos(angle), 32 + 20 * sin(angle)),
             (32 + radius * cos(angle), 32 + radius * sin(angle)))
      }
    case .amethyst:
      // A long hexagonal quartz point with two offset facets.
      line((32, 3), (51, 20), (51, 44), (32, 61), (13, 44), (13, 20), (32, 3))
      line((13, 20), (25, 24), (39, 24), (51, 20))
      line((13, 44), (25, 40), (39, 40), (51, 44))
      line((32, 3), (25, 24), (25, 40), (32, 61), (39, 40), (39, 24), (32, 3))
    case .diamond:
      // Brilliant cut with a segmented crown and tapered pavilion.
      line((5, 24), (17, 9), (47, 9), (59, 24), (32, 57), (5, 24), (59, 24))
      line((17, 9), (21, 24), (32, 57), (43, 24), (47, 9))
      line((21, 24), (32, 9), (43, 24))
    }
    return path
  }
}

#if !TICKET_WIDGET
  /// Both the full ticket and compact picker are punched at their perforation.
  struct TicketOutline: Shape {
    var stubWidth: CGFloat?

    func path(in rect: CGRect) -> Path {
      let radius = min(20, rect.height * 0.2)
      let x = rect.maxX - (stubWidth ?? rect.width * 0.24)
      let notch = min(10, rect.height / 12)
      var holes = Path()
      for y in [rect.minY, rect.maxY] {
        holes.addEllipse(in: CGRect(x: x - notch, y: y - notch, width: notch * 2, height: notch * 2))
      }
      return Path(roundedRect: rect, cornerRadius: radius).subtracting(holes)
    }
  }

  struct TicketOption: View {
    let metal: TicketMetal
    let selected: Bool

    var body: some View {
      HStack(spacing: 9) {
        TicketMark(metal: metal).frame(width: 34, height: 34)
        VStack(alignment: .leading, spacing: 1) {
          Text(metal.name).font(.system(.headline, design: .rounded, weight: .bold))
          Text("\(metal.seconds / 60) min").font(.subheadline.monospacedDigit().weight(.medium))
        }.lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 0)
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .font(.title2.weight(.semibold)).opacity(selected ? 1 : 0.45)
          .frame(width: 42).accessibilityHidden(true)
          .overlay(alignment: .leading) {
            Path { path in
              path.move(to: .zero)
              path.addLine(to: CGPoint(x: 0, y: 28))
            }.stroke(style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
              .frame(width: 1, height: 28).opacity(0.4)
          }
      }
      .foregroundStyle(Color(red: 0.082, green: 0.082, blue: 0.149))
      .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 8)
      .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
      .background(alignment: .trailing) {
        TicketMark(metal: metal).frame(width: 78, height: 78).rotationEffect(.degrees(-12))
          .padding(.trailing, 54).foregroundStyle(.black.opacity(0.12))
      }
      .background(metal.foil)
      .clipShape(TicketOutline(stubWidth: 48))
      .overlay {
        TicketOutline(stubWidth: 48)
          .stroke(Color.white.opacity(selected ? 0.96 : 0.34), lineWidth: selected ? 2.5 : 1)
      }
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(selected ? .isSelected : [])
    }
  }
#endif

#if os(macOS)
  // Keep the menu bar and the app on the same clock format and color boundaries.
  func desktopTime(_ seconds: Int) -> String {
    guard seconds >= 60 else { return String(max(0, seconds)) }
    if seconds < 3600 { return String(format: "%d:%02d", seconds / 60, seconds % 60) }
    return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
  }

  extension TicketMetal {
    static func timerColor(_ seconds: Int) -> Color {
      let current = nearest(seconds)
      return current == .copper ? Color(red: 1, green: 0.32, blue: 0.31) : current.color
    }
  }
#endif
