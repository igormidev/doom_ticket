import AppKit

// Opt in with DOOM_TICKET_TEST_MENU=1 on a Mac with room in its menu bar.
// Only this process's status item is created and inspected.
@main @MainActor
struct MenuCountdownTests {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let timer = MenuCountdown()
        defer { timer.update(0) }

        func visibleButtons(_ view: NSView) -> [NSStatusBarButton] {
            if let button = view as? NSStatusBarButton { return [button] }
            return view.subviews.flatMap(visibleButtons)
        }
        func tick(_ expiry: Int64) -> [NSStatusBarButton] {
            timer.update(expiry)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
            return app.windows.filter(\.isVisible).compactMap(\.contentView).flatMap(visibleButtons)
        }
        precondition(tick(0).isEmpty)
        for mode in [NSAppearance.Name.aqua, .darkAqua] {
            var previous: NSStatusBarButton?
            for seconds in [1800, 900, 450, 449, 9] {
                let expiry = Int64((Date().timeIntervalSince1970 + Double(seconds) - 0.1) * 1000)
                let buttons = tick(expiry)
                precondition(buttons.count == 1)
                let button = buttons[0]
                precondition(previous == nil || previous === button)
                previous = button
                button.appearance = NSAppearance(named: mode)
                precondition(button.accessibilityLabel() == "Doom Ticket")
                precondition(button.accessibilityValue() as? String == duration(seconds))
                precondition(button.image?.isTemplate == false)
                let image = button.bitmapImageRepForCachingDisplay(in: button.bounds)!
                button.cacheDisplay(in: button.bounds, to: image)
                let y = image.pixelsHigh / 2
                let fill = image.colorAt(x: image.pixelsWide * 22 / 100, y: y)!.usingColorSpace(.sRGB)!
                // Allow display profile conversion, but distinguish the five actual tints.
                let (r, g, b) = (fill.redComponent, fill.greenComponent, fill.blueComponent)
                switch seconds {
                case 1800: precondition(b > g && g > r + 0.15)
                case 900: precondition(r > 0.93 && g > 0.75 && b < 0.55)
                case 450: precondition(b > 0.8 && fill.saturationComponent < 0.2)
                case 449: precondition(r < 0.93 && r > g && g > b + 0.10)
                default: precondition(r > 0.85 && max(g, b) < 0.55)
                }
                // The digits must survive compositing in both appearances.
                precondition((image.pixelsWide / 4 ..< image.pixelsWide * 3 / 4).contains { x in
                    let pixel = image.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                    return pixel.alphaComponent > 0.95 && pixel.brightnessComponent < 0.3
                })
            }
            let end = mode == .aqua ? 0 : Int64(Date().timeIntervalSince1970 * 1000) - 1
            precondition(tick(end).isEmpty)
            precondition(previous?.window?.isVisible != true)
        }
        print("PASS native menu clock, light and dark digits, 7:30 / 7:29 colors, expiry and removal")
    }
}
