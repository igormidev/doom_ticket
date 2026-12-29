import AppKit
import SwiftUI

/// The session agent owns this item, so closing the desktop app leaves the clock visible.
@MainActor
final class MenuCountdown {
    private var item: NSStatusItem?
    private var expiry: Int64 = 0
    private var countdown: FocusCountdown?
    private var displayed = 0

    func update(_ expires: Int64) {
        guard expires > 0 || expiry != 0 else { return }
        let now = Date()
        let end = Date(timeIntervalSince1970: Double(expires) / 1_000)
        if expiry != expires {
            expiry = expires
            countdown = FocusCountdown(until: end, maximum: 31_536_000, now: now)
        }
        // Follow the Guard's earlier deadline on sleep or a change of system time.
        let seconds = Int(ceil(min(end.timeIntervalSince(now), countdown?.remaining() ?? 0)))
        guard seconds > 0 else {
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            countdown = nil
            displayed = 0
            return
        }
        guard seconds != displayed else { return }
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item?.button?.setAccessibilityLabel("Doom Ticket")
        }
        guard let button = item?.button else { return }
        displayed = seconds
        button.image = badge(seconds)
        button.setAccessibilityValue(duration(seconds))
    }

    private func badge(_ seconds: Int) -> NSImage {
        let fill = NSColor(TicketMetal.timerColor(seconds))
        let text = NSAttributedString(string: desktopTime(seconds), attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold),
            .foregroundColor: NSColor(srgbRed: 0.06, green: 0.05, blue: 0.11, alpha: 1),
        ])
        let size = text.size()
        let frame = NSSize(width: max(44, ceil(size.width) + 14), height: 18)
        // The colored background keeps digits readable even on a translucent menu bar.
        let image = NSImage(size: frame, flipped: false) { bounds in
            fill.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9).fill()
            text.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2))
            return true
        }
        image.isTemplate = false
        return image
    }
}
