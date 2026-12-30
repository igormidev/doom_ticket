import SwiftUI

/// A scene can remain active while its window is minimized or covered.
/// Observe the window that actually hosts the inventory, even after a move.
struct InventoryVisibility: NSViewRepresentable {
  @Binding var visible: Bool

  final class Observer: NSView {
    var report: ((Bool) -> Void)?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      let center = NotificationCenter.default
      center.removeObserver(self)
      if let window {
        for name in [
          NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
          NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification,
          NSWindow.didDeminiaturizeNotification, NSWindow.willBeginSheetNotification,
          NSWindow.didEndSheetNotification,
        ] {
          center.addObserver(self, selector: #selector(refresh), name: name, object: window)
        }
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
          center.addObserver(self, selector: #selector(refresh), name: name, object: NSApp)
        }
      }
      refresh()
    }

    @objc private func refresh() {
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        guard let window else { report?(false); return }
        report?(NSApp.isActive && window.isKeyWindow && window.isVisible && !window.isMiniaturized
          && window.occlusionState.contains(.visible) && window.attachedSheet == nil)
      }
    }
  }

  func makeNSView(context: Context) -> Observer {
    let view = Observer()
    view.report = { visible = $0 }
    return view
  }
  func updateNSView(_ nsView: Observer, context: Context) {}
}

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
