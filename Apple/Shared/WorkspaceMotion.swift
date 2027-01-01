import SwiftUI

#if os(macOS)
  /// Measure deliberate travel in a single direction, ignoring rubber-banding,
  /// layout changes and the short reversals near the end of a flick.
  struct WorkspaceMotion {
    private var travel: CGFloat = 0

    mutating func reset() { travel = 0 }

    mutating func headerHidden(from old: CGFloat, to new: CGFloat, hidden: Bool) -> Bool {
      guard new > 0 else {
        reset()
        return false
      }
      let delta = new - old
      guard delta != 0 else { return hidden }
      if delta.sign != travel.sign { reset() }
      travel += delta
      if hidden && travel <= -14 {
        reset()
        return false
      }
      if !hidden && travel >= 28 && new >= 32 {
        reset()
        return true
      }
      return hidden
    }

    static func offset(_ y: CGFloat, content: CGFloat, viewport: CGFloat) -> CGFloat {
      max(0, min(y, content - viewport))
    }
  }

  extension EnvironmentValues {
    @Entry var workspaceHeaderHidden: Binding<Bool> = .constant(false)
  }
#else
  extension EnvironmentValues {
    @Entry var workspaceTopInset: CGFloat = 0
  }
#endif

extension View {
  /// Attach to a vertical scroller, inside any horizontally scrolling board.
  func workspaceScroll() -> some View { modifier(WorkspaceScroll()) }
}

private struct WorkspaceScroll: ViewModifier {
  #if os(iOS)
    @EnvironmentObject private var account: Account
    @Environment(\.workspaceTopInset) private var topInset
  #else
    @Environment(\.workspaceHeaderHidden) private var hidden
    @State private var motion = WorkspaceMotion()
    @State private var tracking = false
    @State private var decelerating = false

    struct Sample: Equatable {
      let y, height, extent: CGFloat
    }
  #endif

  func body(content: Content) -> some View {
    content
      #if os(macOS)
        .onScrollPhaseChange { _, next in
          decelerating = next == .decelerating
          tracking = next == .interacting || decelerating
          if !tracking { motion.reset() }
        }
        .onScrollGeometryChange(for: Sample.self) { geometry in
          let height = geometry.containerSize.height
          let total =
            geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
          let offset = WorkspaceMotion.offset(
            geometry.contentOffset.y + geometry.contentInsets.top, content: total, viewport: height)
          return Sample(y: offset, height: height, extent: total - height)
        } action: { old, new in
          // Resizing the viewport as the title slides off can clamp the offset near
          // the end. That correction isn't a reverse scroll.
          guard old.height == new.height, tracking || new.y == 0 else { return }
          if !hidden.wrappedValue && new.extent < 88 { return }
          if decelerating && new.y < old.y && new.y > 0 { return }
          let next = motion.headerHidden(from: old.y, to: new.y, hidden: hidden.wrappedValue)
          if next != hidden.wrappedValue { hidden.wrappedValue = next }
        }
      #else
        // Apply the initial space directly to the vertical list. Applying it to
        // the outer horizontal calendar instead clips the title under the clock.
        .contentMargins(.top, topInset, for: .scrollContent)
        .scrollBounceBehavior(.always, axes: .vertical)
        .refreshable {
          if account.page == .planner { account.plannerRefresh &+= 1 }
          // A pull may finish animating or the user may switch pages while
          // the response is in flight. Keep the account refresh alive.
          await Task { @MainActor in await account.refresh() }.value
        }
      #endif
  }
}
