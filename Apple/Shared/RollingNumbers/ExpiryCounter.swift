import SwiftUI

/// The caller supplies elapsed seconds and the already eased animation progress.
/// For a normal countdown, pass the current remaining time as both endpoints.
public struct ExpiryCounter: View {
  private let display: ExpiryFrame
  @Environment(\.accessibilityReduceMotion) private var reduced

  public init(from: Int, to: Int, progress: Double) {
    display = ExpiryFrame(from: from, to: to, progress: progress)
  }

  public var body: some View {
    // Reserve the hundreds column but center the visible clock in its frame.
    let first = display.cells[0]
    let inset = first.current == " " ? 1 - first.fraction : 0
    HStack(spacing: 0) {
      ForEach(display.cells.indices, id: \.self) { index in
        let cell = display.cells[index]
        if cell.current == ":" {
          Text(verbatim: ":")
        } else {
          // Each reel gets exactly one digit of the inherited font. The empty
          // hundreds place reserves its width before a two-to-three-digit roll.
          Text(verbatim: "0").hidden().overlay {
            if let next = cell.next, !reduced {
              GeometryReader { frame in
                VStack(spacing: 0) {
                  Text(verbatim: cell.current)
                  Text(verbatim: next)
                }
                .fixedSize()
                .offset(y: -frame.size.height * cell.fraction)
              }
              .clipped()
              .transaction { $0.animation = nil }
            } else {
              Text(verbatim: reduced ? cell.accessible : cell.current)
                .contentTransition(.numericText(countsDown: true))
                .animation(reduced ? nil : .easeOut(duration: 0.22), value: cell.current)
            }
          }
        }
      }
    }
    .fontDesign(.rounded).monospacedDigit().lineLimit(1)
    .visualEffect { content, proxy in
      content.offset(x: -proxy.size.width * inset / 16)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: display.label))
  }
}

/// Stateless so all rows use the same timeline even when scrolled off screen.
struct ExpiryFrame {
  struct Cell {
    let current: String
    let next: String?
    let fraction: Double
    let accessible: String
  }

  let label: String
  let cells: [Cell]

  init(from: Int, to: Int, progress: Double) {
    let start = Self.clock(from)
    let finish = Self.clock(to)
    let p = progress.isNaN ? 0 : min(1, max(0, progress))
    let width = max(9, start.count, finish.count)
    let before = Array(String(repeating: " ", count: width - start.count) + start)
    let after = Array(String(repeating: " ", count: width - finish.count) + finish)
    label = p == 1 ? finish : start
    cells = before.indices.map { i in
      let first = before[i]
      let last = after[i]
      let spoken = String(p == 1 ? last : first)
      guard start != finish, p > 0, p < 1, first != ":", first != " " || last != " " else {
        return Cell(current: spoken, next: nil, fraction: 0, accessible: spoken)
      }
      let a = first.wholeNumberValue ?? 0
      let b = last.wholeNumberValue ?? 0
      let place = width - i
      let radix = place == 5 || place == 2 ? 6 : 10
      let delta = (b - a + radix) % radix
      // Whole-hour extensions also spin the minutes and seconds. Give each
      // reel a slightly different phase while keeping both endpoints exact.
      let steps = delta < radix / 2 ? delta + radix : delta
      let stagger = 0.6 * (0.5 - Double(i) / Double(width - 1))
      let position = (p + stagger * p * (1 - p)) * Double(steps)
      let tick = min(steps - 1, Int(position))
      func digit(_ n: Int) -> String {
        if n == 0 { return String(first) }
        if n == steps { return String(last) }
        return String((a + n) % radix)
      }
      return Cell(current: digit(tick), next: digit(tick + 1),
                  fraction: position - Double(tick), accessible: spoken)
    }
  }

  private static func clock(_ value: Int) -> String {
    let seconds = max(0, value)
    func pair(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }
    return "\(pair(seconds / 3600)):\(pair(seconds / 60 % 60)):\(pair(seconds % 60))"
  }
}
