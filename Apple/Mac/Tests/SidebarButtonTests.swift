import SwiftUI

@main
struct SidebarButtonTests {
    @MainActor static func main() {
        // Use a transparent, inactive test window. SwiftUI only dispatches clicks
        // after ordering the window, even though all events are sent directly to it.
        _ = NSApplication.shared
        let rows = [
            ("Bilhetes", "ticket.fill"), ("Hábitos", "repeat"),
            ("Tarefas", "calendar.day.timeline.left"), ("Análises", "chart.bar.fill"),
            ("Ajustes", "gearshape.fill"),
        ]
        let rowHeight: CGFloat = 56
        let bounds = NSRect(x: 0, y: 0, width: 216, height: CGFloat(rows.count) * rowHeight)
        let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        var taps: [String] = []
        let host = NSHostingView(rootView: VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                let (title, symbol) = rows[index]
                SidebarButton(title: title, symbol: symbol, selected: index == 1) {
                    taps.append(title)
                }
            }
        }.frame(width: bounds.width))
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        precondition(host.fittingSize == bounds.size)

        // AppKit coordinates start at the bottom. Include both sides of the seam,
        // the icon, the label and the empty area at the trailing edge of each row.
        let heights = rows.indices.flatMap { index in
            [CGFloat(1), rowHeight / 2, rowHeight - 1].map { CGFloat(index) * rowHeight + $0 }
        }
        for y in heights {
            let expected = rows[rows.count - 1 - Int(y / rowHeight)].0
            for x: CGFloat in [1, 40, 70, 168, 215] {
                taps.removeAll()
                let point = NSPoint(x: x, y: y)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                    window.sendEvent(event)
                }
                precondition(taps == [expected], "Wrong sidebar hit at \(point): \(taps)")
            }
        }
        print("PASS full sidebar hit area for all five rows")
    }
}
