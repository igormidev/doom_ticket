import AppKit
import Carbon

/// Synthetic Apple event replies only. No browser process or permission needed.
@main
enum HeliumTests {
    typealias Descriptor = NSAppleEventDescriptor

    static func list(_ items: [Descriptor]) -> Descriptor {
        let value = Descriptor.list()
        for item in items { value.insert(item, at: 0) }
        return value
    }

    static func tab(_ id: String, stable: Bool = true) throws -> Descriptor {
        let window = try HeliumEvents.specifier(cWindow, in: .null(), form: UInt32(formUniqueID),
                                              key: Descriptor(string: "4"))
        return try HeliumEvents.specifier(HeliumEvents.tabClass, in: window,
                                         form: UInt32(stable ? formUniqueID : formAbsolutePosition),
                                         key: Descriptor(string: id))
    }

    static func main() throws {
        let page = URL(string: "http://127.0.0.1:4550/ticket.html?site=video.test")!
        let blocked = Descriptor(string: "https://www.video.test/watch?v=123")
        let alternate = Descriptor(string: "https://m.video.test/watch?v=456")
        let allowed = Descriptor(string: "https://video.test.example.org/")
        let music = Descriptor(string: "https://music.youtube.com/watch?v=123")
        let sites = ["video.test", "youtube.com"]
        let primary = try tab("11")
        let secondary = try tab("22")
        let third = try tab("33")
        let fourth = try tab("44")

        func scan(_ replies: [Descriptor], to url: URL = page) throws -> [String] {
            var queue = replies
            var writes = [String]()
            var walletCalls = 0
            let events = HeliumEvents { target, value in
                guard let value else { return queue.removeFirst() }
                precondition(value == url.absoluteString)
                let tab = target.forKeyword(UInt32(keyAEContainer))!
                precondition(tab.forKeyword(UInt32(keyAEKeyForm))?.enumCodeValue == UInt32(formUniqueID))
                writes.append(tab.forKeyword(UInt32(keyAEKeyData))!.stringValue!)
                return .null()
            }
            try events.redirect(sites: sites) { site in
                precondition(site == "video.test")
                walletCalls += 1
                return url
            }
            precondition(queue.isEmpty)
            precondition(walletCalls >= writes.count)
            return writes
        }

        let single = list([blocked])
        let ids = list([primary])
        let background = try scan([
            list([list([allowed, blocked]), list([alternate, allowed])]),
            list([list([primary, secondary]), list([third, fourth])]), blocked, alternate
        ])
        precondition(background == ["22", "33"])
        let changed = try scan([single, ids, allowed])
        precondition(changed.isEmpty)
        let closed = try scan([single, list([])])
        precondition(closed.isEmpty)
        let ambiguous = try scan([single, list([try tab("1", stable: false)])])
        precondition(ambiguous.isEmpty)
        let external = try scan([single, ids], to: URL(string: "https://external.test/")!)
        precondition(external.isEmpty)
        let skipped = try scan([list([list([]), list([allowed, music, Descriptor(string: "helium://settings")])])])
        precondition(skipped.isEmpty)
        print("PASS Helium tab IDs, multiple windows, Music, URL changes and closed tabs")
    }
}
