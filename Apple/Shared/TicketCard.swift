import SwiftUI

extension Color {
  static let ink = Color(red: 0.08, green: 0.077, blue: 0.14)
  static let gold = Color(red: 1, green: 0.78, blue: 0.30)
  static let iris = Color(red: 0.66, green: 0.66, blue: 1)
  static let berry = Color(red: 1, green: 0.59, blue: 0.70)
  static let sea = Color(red: 0.38, green: 0.89, blue: 0.76)
}

// These perforations belong only to the background. Text, controls and the
// rectangular hit area of a tappable card keep the whole proposed size.
struct TicketCardShape: Shape {
  let radius: CGFloat
  var stripHeight: CGFloat? = nil

  private func notch(in rect: CGRect) -> (y: CGFloat, size: CGFloat) {
    let strip = min(stripHeight ?? rect.height / 2, rect.height / 2)
    return (rect.maxY - strip, max(0, min(8, strip / 4, rect.width / 12)))
  }

  func path(in rect: CGRect) -> Path {
    let cut = notch(in: rect)
    var holes = Path()
    for x in [rect.minX, rect.maxX] {
      holes.addEllipse(in: CGRect(x: x - cut.size, y: cut.y - cut.size,
                                  width: 2 * cut.size, height: 2 * cut.size))
    }
    return Path(roundedRect: rect, cornerRadius: min(radius, rect.height * 0.32))
      .subtracting(holes)
  }

  func perforation(in rect: CGRect) -> Path {
    let cut = notch(in: rect)
    let margin = min(rect.width / 2, cut.size + 5)
    var line = Path()
    line.move(to: CGPoint(x: rect.minX + margin, y: cut.y))
    line.addLine(to: CGPoint(x: rect.maxX - margin, y: cut.y))
    return line
  }
}

extension View {
  func ticketSurface(
    _ fill: some ShapeStyle = Color.white.opacity(0.06), radius: CGFloat = 18,
    border: Color? = nil, stripHeight: CGFloat? = nil
  ) -> some View {
    background {
      GeometryReader { bounds in
        let rect = CGRect(origin: .zero, size: bounds.size)
        let shape = TicketCardShape(radius: radius, stripHeight: stripHeight)
        let outline = shape.path(in: rect)
        outline.fill(fill)
        shape.perforation(in: rect)
          .stroke(.white.opacity(0.085), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 5]))
        if let border { outline.stroke(border, lineWidth: 1) }
      }
      .allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}
