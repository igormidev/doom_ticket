import SwiftUI

struct SidebarButton: View {
  let title: String
  let symbol: String
  let selected: Bool
  var accent: Color = .accentColor
  var top = false
  var compact = false
  let action: () -> Void
  @State private var hovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: top ? 6 : 10) {
        Image(systemName: symbol).frame(width: 20).accessibilityHidden(true)
        if !compact { Text(title).lineLimit(1).minimumScaleFactor(0.85) }
      }
      .font(.headline)
      .padding(.horizontal, top ? 5 : 30)
      .frame(maxWidth: .infinity, minHeight: top ? 46 : 56, alignment: top ? .center : .leading)
      // Include the full row, even the gutters around the visible highlight.
      .contentShape(Rectangle())
    }
    .buttonStyle(SidebarStyle(selected: selected, hovered: hovered, accent: accent, top: top))
    .accessibilityLabel(title)
    .onHover { hovered = $0 }
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

private struct SidebarStyle: ButtonStyle {
  let selected: Bool
  let hovered: Bool
  let accent: Color
  let top: Bool

  func makeBody(configuration: Configuration) -> some View {
    let active = hovered || configuration.isPressed
    let opacity = configuration.isPressed ? 0.16 : (hovered ? 0.09 : 0)
    configuration.label
      .foregroundStyle(selected ? accent : (active ? Color.primary : Color.secondary))
      .background {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(selected ? accent.opacity(0.12) : Color.clear)
          .padding(.horizontal, top ? 2 : 12)
          .padding(.vertical, 3)
          .background((selected ? accent : Color.primary).opacity(opacity))
      }
  }
}
