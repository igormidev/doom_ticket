import SwiftUI

@main
struct SidebarButtonTests {
    @MainActor static func main() {
        // Use a transparent, inactive test window. SwiftUI only dispatches clicks
        // after ordering the window, even though all events are sent directly to it.
        _ = NSApplication.shared
        let bounds = NSRect(x: 0, y: 0, width: 216, height: 112)
        let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        var taps: [String] = []
        let host = NSHostingView(rootView: VStack(spacing: 0) {
            SidebarButton(title: "Hábitos", symbol: "repeat", selected: true) { taps.append("Hábitos") }
            SidebarButton(title: "Tarefas", symbol: "calendar", selected: false) { taps.append("Tarefas") }
        }.frame(width: bounds.width))
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        precondition(host.fittingSize == bounds.size)

        // AppKit coordinates start at the bottom. Include both sides of the seam,
        // the icon, the label and the empty area at the trailing edge of each row.
        for y: CGFloat in [1, 28, 55, 57, 84, 111] {
            for x: CGFloat in [1, 40, 70, 168, 215] {
                taps.removeAll()
                let point = NSPoint(x: x, y: y)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                    window.sendEvent(event)
                }
                precondition(taps == [y < 56 ? "Tarefas" : "Hábitos"], "Wrong sidebar hit at \(point): \(taps)")
            }
        }
        print("PASS full sidebar hit area for selected and unselected rows")
    }
}
