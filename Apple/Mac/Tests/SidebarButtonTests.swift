import SwiftUI

// SwiftUI dispatches hover only while the test app is active. Keep the host
// invisible and simulate focus and pointer motion entirely inside this process.
private final class TestApp: NSApplication {
    override var isActive: Bool { true }
}

private final class TestWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

private final class InventoryWindow: NSWindow {
    var focused = false
    var covered = false
    var minimized = false
    override var isKeyWindow: Bool { focused }
    override var isVisible: Bool { true }
    override var isMiniaturized: Bool { minimized }
    override var occlusionState: NSWindow.OcclusionState { covered ? [] : [.visible] }
}

// AppKit samples the actual cursor even for events sent straight to an invisible
// window. Run the visual check with DOOM_TICKET_TEST_HOVER=1 on an idle desktop.
// The click checks run on every invocation, regardless of physical pointer state.
private let checkHover = ProcessInfo.processInfo.environment["DOOM_TICKET_TEST_HOVER"] == "1"

private let tabs = [
    ("Bilhetes", "ticket.fill"), ("Hábitos", "repeat"),
    ("Tarefas", "calendar.day.timeline.left"), ("Fila", "tray.full.fill"),
    ("Recompensas", "trophy.fill"), ("Ajustes", "gearshape.fill"),
]

private enum Layout: CaseIterable {
    case side, sideIcons, top, compact

    var horizontal: Bool { self == .top || self == .compact }
    var width: CGFloat { horizontal ? (self == .top ? 124 : 56) : 184 }
    var height: CGFloat { horizontal ? 46 : 56 }
    var size: NSSize {
        let count = CGFloat(tabs.count)
        return NSSize(width: horizontal ? width * count : width,
                      height: horizontal ? height : height * count)
    }

    // AppKit's y axis starts at the bottom.
    func rect(_ index: Int) -> NSRect {
        NSRect(x: horizontal ? CGFloat(index) * width : 0,
               y: horizontal ? 0 : CGFloat(tabs.count - 1 - index) * height,
               width: width, height: height)
    }
}

@main
struct SidebarButtonTests {
    @MainActor static func main() {
        let app = TestApp.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            await checkInventoryVisibility()
            await checkWorkspace()
            for layout in Layout.allCases { await check(layout) }
            NSApp.terminate(nil)
        }
        app.run()
    }

    @MainActor private static func checkInventoryVisibility() async {
        let window = InventoryWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        var visible: Bool?
        let observer = InventoryVisibility.Observer()
        observer.report = { visible = $0 }
        window.contentView = observer
        func verify(_ event: Notification.Name, _ expected: Bool) async {
            visible = nil
            NotificationCenter.default.post(name: event, object: window)
            for _ in 0..<30 {
                try? await Task.sleep(for: .milliseconds(10))
                if visible == expected { return }
            }
            preconditionFailure("Visibility after \(event) should be \(expected)")
        }
        await verify(NSWindow.didResignKeyNotification, false)
        window.focused = true
        await verify(NSWindow.didBecomeKeyNotification, true)
        window.minimized = true
        await verify(NSWindow.didMiniaturizeNotification, false)
        window.minimized = false
        await verify(NSWindow.didDeminiaturizeNotification, true)
        window.covered = true
        await verify(NSWindow.didChangeOcclusionStateNotification, false)
        window.covered = false
        await verify(NSWindow.didChangeOcclusionStateNotification, true)
        window.focused = false
        await verify(NSWindow.didResignKeyNotification, false)
        print("PASS inventory visibility, focus, minimize, cover and restore")
    }

    @MainActor private static func checkWorkspace() async {
        let visible = NSScreen.main!.visibleFrame
        let small = visible.insetBy(dx: floor(visible.width / 6), dy: floor(visible.height / 6))
        let window = TestWindow(contentRect: small, styleMask: [.borderless, .resizable],
                                backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.hasShadow = false
        func page(_ title: String) -> some View {
            VStack(spacing: 0) {
                Text(title).frame(maxWidth: .infinity, minHeight: 46).modifier(WindowHeader())
                Spacer()
            }.background(WorkspaceWindow())
        }
        let host = NSHostingView(rootView: page("Bilhetes"))
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        func verifyFrame(_ expected: NSRect) async {
            for _ in 0..<30 {
                try? await Task.sleep(for: .milliseconds(50))
                if window.frame == expected { return }
            }
            preconditionFailure("Expected \(expected), got \(window.frame)")
        }
        func click(_ count: Int) {
            let point = NSPoint(x: 120, y: window.frame.height - 23)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: count, pressure: 1)!)
            }
        }
        await verifyFrame(visible)
        window.setFrame(small, display: true)
        host.rootView = page("Hábitos")
        host.layoutSubtreeIfNeeded()
        click(1)
        await verifyFrame(small)
        click(2)
        await verifyFrame(visible)
        click(2)
        await verifyFrame(small)
        print("PASS visible frame, resize, tab switch and double-click zoom/restore")
    }

    @MainActor private static func check(_ layout: Layout) async {
        let window = TestWindow(contentRect: NSRect(origin: .zero, size: layout.size),
                                styleMask: .borderless, backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.acceptsMouseMovedEvents = true
        if checkHover {
            // Register tracking on the cursor's display before measuring the
            // idle colors. An offscreen host can miss its first mouseEntered
            // when the pointer is close to a display edge.
            let cursor = NSEvent.mouseLocation
            window.setFrameOrigin(NSPoint(x: cursor.x - layout.width / 2, y: cursor.y - layout.height / 2))
        } else {
            window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        }

        var taps: [Int] = []
        let stack = layout.horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        let host = NSHostingView(rootView: stack {
            ForEach(tabs.indices, id: \.self) { index in
                let (title, symbol) = tabs[index]
                SidebarButton(title: title, symbol: symbol, selected: index == 1,
                              accent: Color(red: 1, green: 0.78, blue: 0.30),
                              top: layout.horizontal, compact: layout == .compact || layout == .sideIcons) {
                    taps.append(index)
                }
            }
        }.frame(width: layout.size.width).background(Color.black).environment(\.colorScheme, .dark))
        window.contentView = host
        if checkHover {
            window.level = .floating
            window.orderFrontRegardless()
        } else {
            window.orderBack(nil)
        }
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        precondition(host.fittingSize == layout.size)

        func mouse(_ type: NSEvent.EventType, _ point: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                               context: nil, eventNumber: 0, clickCount: type == .mouseMoved ? 0 : 1,
                               pressure: type == .mouseMoved ? 0 : 1)!
        }

        // Sample the background on both sides of the icon and label. Hover
        // must cover the entire visible highlight, including on the selected tab.
        func hover(_ point: NSPoint) async -> [[CGFloat]] {
            // Move the fixture under the pointer without moving the pointer.
            let cursor = NSEvent.mouseLocation
            window.setFrameOrigin(NSPoint(x: cursor.x - point.x, y: cursor.y - point.y))
            try? await Task.sleep(for: .milliseconds(45))
            let inside = host.bounds.contains(point)
            let enterExit = NSEvent.enterExitEvent(with: inside ? .mouseEntered : .mouseExited,
                location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)!
            if inside { host.mouseEntered(with: enterExit) } else { host.mouseExited(with: enterExit) }
            let move = mouse(.mouseMoved, point)
            NSApp.sendEvent(move)
            host.mouseMoved(with: move)
            try? await Task.sleep(for: .milliseconds(60))
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            let margin: CGFloat = layout.horizontal ? 8 : 20
            return tabs.indices.map { index in
                let rect = layout.rect(index)
                return [rect.minX + margin, rect.maxX - margin, rect.minX + 1, rect.maxX - 1].map { x in
                    rep.colorAt(x: Int(CGFloat(rep.pixelsWide) * x / host.bounds.width),
                                y: Int(CGFloat(rep.pixelsHigh) * (1 - rect.midY / host.bounds.height)))!.redComponent
                }
            }
        }

        if checkHover {
            let outside = NSPoint(x: -100, y: -100)
            let idle = await hover(outside)
            precondition(idle[1][0] > idle[0][0], "Selection missing in \(layout)")
            func verifyHover(_ expected: Int?, at point: NSPoint) async {
                // Allow for a change in cursor position or a delayed display pass.
                for _ in 0..<25 {
                    let colors = await hover(point)
                    let matches = tabs.indices.allSatisfy { index in
                        zip(idle[index], colors[index]).allSatisfy { before, after in
                            index == expected ? after > before + 0.03 : abs(after - before) < 0.01
                        }
                    }
                    if matches { return }
                }
                preconditionFailure("Wrong hover in \(layout) at \(expected.map { tabs[$0].0 } ?? "exit")")
            }
            for i in tabs.indices {
                let rect = layout.rect(i)
                let edge = i.isMultiple(of: 2) ? rect.minX + 7 : rect.maxX - 7
                await verifyHover(i, at: NSPoint(x: edge, y: rect.midY))
            }
            await verifyHover(nil, at: outside)
            precondition(taps.isEmpty, "Hover triggered a navigation action in \(layout)")
            print("PASS \(layout) hover across six tabs, selection and exit")
        }

        for i in tabs.indices {
            let rect = layout.rect(i)
            // Both sides of every seam, all four corners, icon, text and blank space.
            for y in [rect.minY + 1, rect.midY, rect.maxY - 1] {
                for x in [rect.minX + 1, rect.minX + rect.width / 4, rect.midX, rect.maxX - 16, rect.maxX - 1] {
                    let point = NSPoint(x: x, y: y)
                    taps.removeAll()
                    window.sendEvent(mouse(.leftMouseDown, point))
                    window.sendEvent(mouse(.leftMouseUp, point))
                    precondition(taps == [i], "Wrong \(layout) hit at \(point) for \(tabs[i].0): \(taps)")
                }
            }
        }
        print("PASS \(layout) hit areas for all six tabs")
    }
}
