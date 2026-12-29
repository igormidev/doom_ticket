import SwiftUI

/// Size only when attaching a new window. Syncs, language changes and tab
/// switches must never undo a manual resize.
struct WorkspaceWindow: NSViewRepresentable {
  final class Attachment: NSView {
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let window else { return }
      DispatchQueue.main.async { [weak window] in
        guard let window, !window.styleMask.contains(.fullScreen),
          let screen = window.screen ?? NSScreen.main else { return }
        window.setFrame(screen.visibleFrame, display: true)
      }
    }
  }

  func makeNSView(context: Context) -> Attachment { Attachment() }
  func updateNSView(_ nsView: Attachment, context: Context) {}
}

/// Capture only the non-interactive part of the header. Handling the drag
/// on mouseDragged lets AppKit deliver the second mouseDown of a double click.
struct WindowHeader: ViewModifier {
  func body(content: Content) -> some View {
    content.overlay { DragRegion().accessibilityHidden(true) }
  }

  private struct DragRegion: NSViewRepresentable {
    final class Surface: NSView {
      private var previousFrame: NSRect?
      override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
      override var mouseDownCanMoveWindow: Bool { false }

      override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 2, let window, !window.styleMask.contains(.fullScreen),
          let frame = window.screen?.visibleFrame else { return }
        let maximized = abs(window.frame.width - frame.width) < 2
          && abs(window.frame.height - frame.height) < 2
        if maximized {
          let fallback = frame.insetBy(dx: frame.width * 0.1, dy: frame.height * 0.1)
          let restored = previousFrame.flatMap { frame.contains($0) ? $0 : nil } ?? fallback
          window.setFrame(restored, display: true, animate: true)
        } else {
          previousFrame = window.frame
          window.setFrame(frame, display: true, animate: true)
        }
      }

      override func mouseDragged(with event: NSEvent) {
        window?.performDrag(with: event)
      }
    }

    func makeNSView(context: Context) -> Surface { Surface() }
    func updateNSView(_ nsView: Surface, context: Context) {}
  }
}
