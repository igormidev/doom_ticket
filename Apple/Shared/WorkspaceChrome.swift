import SwiftUI

struct RewardsIndicator: View {
  let loading: Bool
  let count: Int
  private let diameter: CGFloat = 18

  var body: some View {
    Group {
      if loading {
        ProgressView().progressViewStyle(.circular).controlSize(.small)
          .tint(.white).frame(width: diameter, height: diameter)
      } else if count > 0 {
        Text(String(count))
          .font(.system(size: 11, weight: .heavy, design: .rounded)).monospacedDigit()
          .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
          .contentTransition(.numericText())
          .padding(.horizontal, 3)
          .frame(minWidth: diameter, minHeight: diameter)
          .background(Color(red: 0.9, green: 0.14, blue: 0.29), in: Capsule())
      }
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }
}

struct FloatingActions: View {
  @EnvironmentObject private var account: Account
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Binding var adding: Bool
  @Binding var creatingTask: Bool
  @Binding var forging: Bool
  static let diameter: CGFloat = 68
  static let bottomGap: CGFloat = 14
  static let clearance = diameter + bottomGap + 16

  private var transition: AnyTransition {
    reduced ? .opacity : .scale(scale: 0.55, anchor: .bottomTrailing).combined(with: .opacity)
  }

  var body: some View {
    let page = account.page
    HStack(spacing: 14) {
      if [.wallet, .goals, .planner].contains(page) {
        let planner = page == .planner
        Button {
          if planner { creatingTask = true } else { adding = true }
        } label: {
          Image(systemName: "plus").accessibilityHidden(true)
        }
        .buttonStyle(FloatingStyle(color: .gold))
        .accessibilityLabel(planner ? L("Create a task", "Criar tarefa") : L("Create a habit", "Criar hábito"))
        .accessibilityIdentifier(planner ? "planner.create" : "habit.create")
        .transition(transition)
      }
      if page == .wallet {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
          let active = account.game?.activeForge(at: account.now)
          let accent: Color = active == "legend" ? .berry : active == "gold" ? .gold : .iris
          Button { forging = true } label: {
            Image(systemName: "hammer.fill").accessibilityHidden(true)
          }
          .buttonStyle(FloatingStyle(color: accent))
          .accessibilityLabel(L("Forge tickets", "Forjar bilhetes"))
          .accessibilityValue(active == "legend" ? L("Legendary", "Lendária")
            : active == "gold" ? L("Golden", "Dourada") : "")
          .accessibilityIdentifier("wallet.forge")
        }
        .transition(transition)
      }
    }
    .padding(.trailing, 20).padding(.bottom, Self.bottomGap)
    .animation(reduced ? nil : .spring(duration: 0.32, bounce: 0.19), value: page)
  }
}

private struct FloatingStyle: ButtonStyle {
  let color: Color
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.accessibilityReduceTransparency) private var opaque

  func makeBody(configuration: Configuration) -> some View {
    let icon = configuration.label
      .font(.system(size: 28, weight: .bold, design: .rounded))
      .foregroundStyle(Color.ink)
      .frame(width: FloatingActions.diameter, height: FloatingActions.diameter)
      .contentShape(Circle())
    if #available(iOS 26, macOS 26, *), !opaque {
      icon.glassEffect(.regular.tint(color.opacity(0.76)).interactive(!reduced), in: Circle())
    } else {
      icon.background(color, in: Circle())
        .scaleEffect(configuration.isPressed && !reduced ? 0.93 : 1)
        .opacity(configuration.isPressed ? 0.82 : 1)
    }
  }
}

#if os(iOS)
  struct PhoneTabSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var opaque

    func body(content: Content) -> some View {
      if opaque {
        content.background(Color(white: 0.15), in: Capsule())
      } else if #available(iOS 26, *) {
        content.glassEffect(.regular, in: Capsule())
      } else {
        content.background(.regularMaterial, in: Capsule())
      }
    }
  }
#endif
