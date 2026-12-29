import AppKit
import Carbon

/// Target only a running Helium process. The guard never launches the browser,
/// moves focus, uses the clipboard or runs JavaScript in a user's page.
@MainActor
final class HeliumTabs {
    private(set) var status = "idle"
    private var prompting = false
    private var retryAfter = ContinuousClock.now

    private var browserPID: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "net.imput.helium")
            .first { $0.isFinishedLaunching && !$0.isTerminated }?.processIdentifier
    }

    /// Called only by the explicit setup action. TCC may take as long as the
    /// user needs to answer. It must never stall the guard's clock.
    func requestAccess() {
        guard !prompting else { return }
        guard let pid = browserPID else { status = "idle"; return }
        prompting = true
        status = "pending"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let target = NSAppleEventDescriptor(processIdentifier: pid)
            func permission(ask: Bool) -> OSStatus {
                AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
            }
            let initial = permission(ask: false)
            let result = initial == errAEEventWouldRequireUserConsent ? permission(ask: true) : initial
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.prompting = false
                self.retryAfter = .now
                self.status = Self.permissionStatus(Int(result))
            }
        }
    }

    private static func permissionStatus(_ result: Int) -> String {
        switch result {
        case Int(noErr): return "ready"
        case errAEEventNotPermitted, errAETargetAddressNotPermitted: return "denied"
        case errAEEventWouldRequireUserConsent: return "pending"
        case procNotFound: return "idle"
        default: return "error"
        }
    }

    func check(sites: [String], blocked: Bool, wallet: (String) -> URL) {
        guard blocked, !sites.isEmpty, !prompting, ContinuousClock.now >= retryAfter else { return }
        guard let pid = browserPID else { status = "idle"; return }
        do {
            let events = HeliumEvents(pid: pid)
            try events.redirect(sites: sites, wallet: wallet)
            status = "ready"
        } catch {
            status = Self.permissionStatus((error as NSError).code)
            if status == "denied" || status == "pending" {
                retryAfter = .now.advanced(by: .seconds(5))
            }
        }
    }
}

/// Helium's scripting.sdef exposes the Chromium cwin → CrTb → URL property.
/// One batch read covers all windows, including background tabs. URLs live for
/// the duration of this call only. The wallet sees only the configured domain.
struct HeliumEvents {
    typealias Descriptor = NSAppleEventDescriptor
    static let tabClass: DescType = 0x43725462 // CrTb
    private static let urlProperty: DescType = 0x55524C20 // URL followed by a space
    private let send: (Descriptor, String?) throws -> Descriptor

    init(send: @escaping (Descriptor, String?) throws -> Descriptor) {
        self.send = send
    }

    init(pid: pid_t) {
        let target = Descriptor(processIdentifier: pid)
        let deadline = ContinuousClock.now.advanced(by: .milliseconds(200))
        send = { object, url in
            guard ContinuousClock.now < deadline else {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(errAETimeout))
            }
            let event = Descriptor(eventClass: kAECoreSuite,
                                   eventID: url == nil ? kAEGetData : kAESetData,
                                   targetDescriptor: target, returnID: AEReturnID(kAutoGenerateReturnID),
                                   transactionID: AETransactionID(kAnyTransactionID))
            event.setParam(object, forKeyword: keyDirectObject)
            if let url { event.setParam(Descriptor(string: url), forKeyword: keyAEData) }
            // A revoked or not-yet-granted permission must never open a
            // prompt during periodic checks, even in a newly launched browser.
            let reply = try event.sendEvent(options: [
                .waitForReply, .neverInteract, .dontRecord,
                .init(rawValue: UInt(kAEDoNotPromptForUserConsent))
            ], timeout: 0.15)
            if let code = reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value, code != 0 {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(code))
            }
            return reply.paramDescriptor(forKeyword: keyDirectObject) ?? .null()
        }
    }

    static func specifier(_ type: DescType, in container: Descriptor,
                          form: DescType, key: Descriptor) throws -> Descriptor {
        let record = Descriptor.record()
        record.setDescriptor(Descriptor(typeCode: type), forKeyword: UInt32(keyAEDesiredClass))
        record.setDescriptor(container, forKeyword: UInt32(keyAEContainer))
        record.setDescriptor(Descriptor(enumCode: form), forKeyword: UInt32(keyAEKeyForm))
        record.setDescriptor(key, forKeyword: UInt32(keyAEKeyData))
        guard let object = record.coerce(toDescriptorType: typeObjectSpecifier) else {
            throw CocoaError(.coderInvalidValue)
        }
        return object
    }

    private func addresses(_ tab: Descriptor) throws -> Descriptor {
        try Self.specifier(cProperty, in: tab, form: UInt32(formPropertyID), key: Descriptor(typeCode: Self.urlProperty))
    }

    private func flattened(_ value: Descriptor) -> [Descriptor] {
        guard value.descriptorType == typeAEList else { return [value] }
        return (0..<value.numberOfItems).compactMap { value.atIndex($0 + 1) }.flatMap(flattened)
    }

    func redirect(sites: [String], wallet: (String) -> URL) throws {
        guard let all = Descriptor(descriptorType: typeAbsoluteOrdinal, data: Descriptor(enumCode: UInt32(kAEAll)).data) else {
            throw CocoaError(.coderInvalidValue)
        }
        let windows = try Self.specifier(cWindow, in: .null(), form: UInt32(formAbsolutePosition), key: all)
        let tabs = try Self.specifier(Self.tabClass, in: windows, form: UInt32(formAbsolutePosition), key: all)
        let urls = try flattened(send(addresses(tabs), nil))
        let matches = urls.enumerated().compactMap { index, item -> (Int, String, String)? in
            guard let url = item.stringValue, let host = FocusPolicy.host(url),
                  let site = FocusPolicy.match(host, in: sites) else { return nil }
            return (index, url, site)
        }
        guard !matches.isEmpty else { return }

        // Only Helium's own unique ID references are safe to write to. A
        // window, tab or URL may have changed between the two snapshots.
        let references = try flattened(send(tabs, nil))
        guard references.count == urls.count else { return }
        for (index, original, site) in matches {
            let tab = references[index]
            guard tab.descriptorType == typeObjectSpecifier,
                  tab.forKeyword(UInt32(keyAEDesiredClass))?.typeCodeValue == Self.tabClass,
                  tab.forKeyword(UInt32(keyAEKeyForm))?.enumCodeValue == UInt32(formUniqueID) else { continue }
            let destination = wallet(site)
            guard destination.scheme == "http", destination.host == "127.0.0.1",
                  destination.port != nil, destination.user == nil, destination.password == nil else { continue }
            let url = try addresses(tab)
            guard try send(url, nil).stringValue == original else { continue }
            _ = try send(url, destination.absoluteString)
        }
    }
}
