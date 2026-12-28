import AppKit
import ApplicationServices
import SwiftUI

/// Reads the foreground browser's document URL only. Never reads arbitrary
/// text fields (which can include search text, messages or credentials).
struct BrowserWindow: Sendable {
    let host: String
    let frame: CGRect?

    static let supported: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview", "com.google.Chrome",
        "com.google.Chrome.canary", "org.chromium.Chromium", "net.imput.helium",
        "com.brave.Browser", "com.microsoft.edgemac", "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser", "org.mozilla.firefox", "app.zen-browser.zen"
    ]

    static func read(pid: pid_t) -> BrowserWindow? {
        // This runs off-main. Permission can change after the poll scheduled us.
        guard AXIsProcessTrusted() else { return nil }
        // AX messaging can stall while another process is busy. Run off-main
        // with a bounded timeout and stop at a web area's root.
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.06)
        func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
            return value
        }
        guard let value = attribute(app, kAXFocusedWindowAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let window = value as! AXUIElement
        func bounds() -> CGRect? {
            guard let position = attribute(window, kAXPositionAttribute),
                  let dimensions = attribute(window, kAXSizeAttribute),
                  CFGetTypeID(position) == AXValueGetTypeID(),
                  CFGetTypeID(dimensions) == AXValueGetTypeID() else { return nil }
            var origin = CGPoint.zero
            var size = CGSize.zero
            guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
                  AXValueGetValue(dimensions as! AXValue, .cgSize, &size),
                  size.width > 0, size.height > 0 else { return nil }
            return CGRect(origin: origin, size: size)
        }
        func resolve(_ value: CFTypeRef?) -> BrowserWindow? {
            guard let url = (value as? URL)?.absoluteString ?? (value as? String),
                  let domain = FocusPolicy.host(url) else { return nil }
            return BrowserWindow(host: domain, frame: bounds())
        }
        if let current = resolve(attribute(window, kAXDocumentAttribute)) { return current }
        let started = ProcessInfo.processInfo.systemUptime
        var queue = [window]
        var index = 0
        while index < queue.count, ProcessInfo.processInfo.systemUptime - started < 0.12 {
            let node = queue[index]
            index += 1
            guard let role = attribute(node, kAXRoleAttribute) as? String else { continue }
            if role == "AXWebArea" { return resolve(attribute(node, kAXURLAttribute)) }
            guard ["AXWindow", "AXGroup", "AXScrollArea", "AXSplitGroup", "AXTabGroup", "AXLayoutArea"].contains(role),
                  let children = attribute(node, kAXChildrenAttribute) as? [AXUIElement] else { continue }
            queue.append(contentsOf: children.prefix(80 - queue.count))
        }
        return nil
    }
}

/// Leave the tab strip accessible so users can switch away without closing
/// the browser or losing a draft. No keystrokes, navigation or process kills.
@MainActor
final class BrowserCover {
    private var panel: NSPanel?
    private var site: String?

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
        site = nil
    }

    func present(site: String, frame: CGRect?, wallet: @escaping () -> Void) {
        guard let screen = NSScreen.screens.first else { return }
        let window = frame.map { rect in
            CGRect(x: rect.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        } ?? screen.visibleFrame
        let size = CGRect(x: window.minX, y: window.minY, width: window.width,
                          height: max(1, window.height - min(108, window.height / 3)))
        if self.site != site || panel == nil {
            dismiss()
            self.site = site
            let overlay = NSPanel(contentRect: size, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
            overlay.isReleasedWhenClosed = false
            overlay.hidesOnDeactivate = false
            overlay.level = .floating
            overlay.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
            overlay.contentView = NSHostingView(rootView: VStack(spacing: 16) {
                Image(systemName: "ticket.fill").font(.system(size: 52)).foregroundStyle(.orange)
                Text(site).font(.title.bold())
                Text(L("Use a ticket to continue or switch tabs.",
                       "Use um bilhete para continuar ou mude de aba."))
                    .font(.headline).multilineTextAlignment(.center)
                Button(L("Choose a ticket", "Escolher um bilhete"), action: wallet)
                    .buttonStyle(.borderedProminent).controlSize(.large)
            }.padding().frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.white).background(Color(red: 0.09, green: 0.09, blue: 0.12)))
            panel = overlay
        }
        panel?.setFrame(size, display: true)
        panel?.orderFrontRegardless()
    }
}
