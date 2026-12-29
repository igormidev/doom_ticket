import AppKit
import ApplicationServices

/// Reads the foreground browser's document URL only. Never reads arbitrary
/// text fields (which can include search text, messages or credentials).
struct BrowserWindow: Sendable {
    let host: String?
    let isTicketPage: Bool

    init?(url: String) {
        if let page = URL(string: url), page.scheme == "http", page.host == "127.0.0.1", page.port != nil,
           page.pathComponents.count == 3, UUID(uuidString: page.pathComponents[1]) != nil,
           page.lastPathComponent == "ticket.html" {
            host = nil
            isTicketPage = true
        } else {
            guard let domain = FocusPolicy.host(url) else { return nil }
            host = domain
            isTicketPage = false
        }
    }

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
        func resolve(_ value: CFTypeRef?) -> BrowserWindow? {
            guard let url = (value as? URL)?.absoluteString ?? (value as? String) else { return nil }
            return BrowserWindow(url: url)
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
