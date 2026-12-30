#if os(iOS)
import SwiftUI

/// The wallet owns the only copy of the ticket. Keep its layout stable through
/// the return trip, or until the server has spent it and the stub has torn off.
@MainActor @Observable
final class TicketLift {
  static let space = "wallet.stage"
  static let height: CGFloat = 146
  var viewport: CGSize = .zero
  private(set) var source: (id: String, wallet: Snapshot, time: Date, width: CGFloat)?
  private(set) var raised = false
  private(set) var ready = false
  var torn = false

  var scale: CGFloat {
    let width = max(1, source?.width ?? 1)
    let verticalRoom = max(1, viewport.height - 190)
    return min(1.2, verticalRoom / width, max(1, viewport.width - 110) / Self.height)
  }

  var upright: CGRect {
    let width = Self.height * scale
    let height = (source?.width ?? 0) * scale
    return CGRect(x: (viewport.width - width) / 2, y: (viewport.height - height) / 2,
                  width: width, height: height)
  }

  func open(_ ticket: Ticket, wallet: Snapshot, width: CGFloat, account: Account, reduced: Bool) {
    let now = account.now
    guard width > 0, source == nil, account.selected == nil,
          wallet.active(at: now) == nil,
          wallet.available(at: now).contains(where: { $0.id == ticket.id }) else { return }
    withAnimation(reduced ? nil : .spring(duration: 0.56, bounce: 0.11)) {
      source = (ticket.id, wallet, now, width)
      account.selected = ticket
      raised = true
    } completion: {
      if self.raised && account.selected?.id == ticket.id { self.ready = true }
    }
  }

  func close(_ account: Account, reduced: Bool) {
    guard raised, let id = account.selected?.id else { return }
    ready = false
    if torn || account.state?.available(at: account.now).contains(where: { $0.id == id }) == false {
      // A spent ticket must never fly back into the available list.
      withAnimation(reduced ? nil : .easeOut(duration: 0.2)) { reset(account) }
      return
    }
    withAnimation(reduced ? nil : .spring(duration: 0.44, bounce: 0.05)) {
      raised = false
    } completion: {
      if account.selected?.id == id { self.reset(account) }
    }
  }

  private func reset(_ account: Account) {
    account.selected = nil
    source = nil
    raised = false
    torn = false
  }
}

/// The fixed layout box stays in the grid. Only the face moves, so neither a
/// scrolled list nor a long title has to be reconstructed on the way back.
struct LiftedPass: View {
  let pass: Pass
  let destination: CGRect?

  var body: some View {
    GeometryReader { bounds in
      let row = bounds.frame(in: .named(TicketLift.space))
      pass
        .rotationEffect(.degrees(destination == nil ? 0 : -90))
        .scaleEffect((destination?.width ?? TicketLift.height) / TicketLift.height)
        .offset(x: (destination?.midX ?? row.midX) - row.midX,
                y: (destination?.midY ?? row.midY) - row.midY)
    }
    .frame(height: TicketLift.height)
  }
}

struct TearHeading: View {
  let ready: Bool
  @Environment(\.accessibilityReduceMotion) private var reduced
  private var title: String { L("Tear to start", "Rasgue para começar") }

  var body: some View {
    HStack(spacing: 7) {
      ForEach(Array(title.split(separator: " ").enumerated()), id: \.offset) { index, word in
        Text(String(word))
          .opacity(ready ? 1 : 0)
          .offset(y: ready || reduced ? 0 : 12)
          .blur(radius: ready || reduced ? 0 : 5)
          .animation(reduced ? nil : .spring(duration: 0.34, bounce: 0.1)
            .delay(ready ? Double(index) * 0.105 : 0), value: ready)
      }
    }
    .font(.system(size: 31, weight: .black, design: .rounded))
    .lineLimit(1).minimumScaleFactor(0.67)
    .frame(height: 42)
    .accessibilityElement(children: .ignore)
    .accessibilityIdentifier("wallet.tear.heading")
    .accessibilityLabel(title)
    .accessibilityAddTraits(.isHeader)
    .accessibilityHidden(!ready)
  }
}
#endif
