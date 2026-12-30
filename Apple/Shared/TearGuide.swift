#if os(iOS)
  import SwiftUI

  /// Draw in the upright ticket's coordinates, above the existing perforation.
  struct TearGuide: View {
    let progress: CGFloat
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
      GeometryReader { bounds in
        let width = bounds.size.width
        let y = bounds.size.height * 0.24
        if active {
          if progress > 0 {
            let length = min(progress, 1) * width
            LinearGradient(colors: [.white.opacity(0.6), .white], startPoint: .leading, endPoint: .trailing)
              .frame(width: length, height: 3)
              .shadow(color: .white, radius: 4)
              .position(x: length / 2, y: y)
          } else {
            Image(systemName: "arrow.right")
              .font(.system(size: 23, weight: .bold, design: .rounded))
              .foregroundStyle(.white)
              .position(x: -25, y: y)
            if !reduced && phase == .active {
              TearGlint(width: width, y: y)
            }
          }
        }
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  private struct TearGlint: View {
    let width: CGFloat
    let y: CGFloat
    @State private var start = Date.now

    var body: some View {
      TimelineView(.animation) { frame in
        let elapsed = max(0, frame.date.timeIntervalSince(start))
        let t = min(1, elapsed.truncatingRemainder(dividingBy: 1.45) / 0.86)
        // Start at speed and accelerate through the far edge. Both ends
        // of the loop are transparent, including the pause between passes.
        let travel = t * (0.65 + 0.35 * t * t)
        let opacity = min(1, t / 0.13, (1 - t) / 0.17)
        streak
          .opacity(opacity)
          .position(x: -32 + travel * (width + 52), y: y)
      }
    }

    private var streak: some View {
      LinearGradient(stops: [
        .init(color: .clear, location: 0),
        .init(color: .white.opacity(0.36), location: 0.42),
        .init(color: .white, location: 0.74),
        .init(color: .clear, location: 1)
      ], startPoint: .leading, endPoint: .trailing)
      .frame(width: 78, height: 4)
      .blur(radius: 1.1)
      .background {
        Ellipse().fill(.white.opacity(0.9))
          .frame(width: 55, height: 14).blur(radius: 9).offset(x: 9)
      }
    }
  }
#endif
