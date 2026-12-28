import SwiftUI

struct SidebarButton: View {
  let title: String
  let symbol: String
  let selected: Bool
  var accent: Color = .accentColor
  let action: () -> Void
  @State private var hovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Image(systemName: symbol).frame(width: 20).accessibilityHidden(true)
        Text(title)
      }
      .font(.headline)
      .padding(.horizontal, 30)
      .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
      // Include the full row, even the gutters around the visible highlight.
      .contentShape(Rectangle())
    }
    .buttonStyle(SidebarStyle(selected: selected, hovered: hovered, accent: accent))
    .onHover { hovered = $0 }
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

private struct SidebarStyle: ButtonStyle {
  let selected: Bool
  let hovered: Bool
  let accent: Color

  func makeBody(configuration: Configuration) -> some View {
    let active = hovered || configuration.isPressed
    let opacity = configuration.isPressed ? 0.16 : (hovered ? 0.09 : 0)
    configuration.label
      .foregroundStyle(selected ? accent : (active ? Color.primary : Color.secondary))
      .background {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(selected ? accent.opacity(0.12 + opacity) : Color.primary.opacity(opacity))
          .padding(.horizontal, 12)
          .padding(.vertical, 3)
      }
  }
}
