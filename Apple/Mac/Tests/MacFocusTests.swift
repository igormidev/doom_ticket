import SwiftUI

@main
struct MacFocusTests {
    @MainActor static func main() throws {
        for (seconds, text) in [(-1, "0"), (0, "0"), (9, "9"), (40, "40"), (59, "59"),
                                (60, "1:00"), (61, "1:01"), (200, "3:20"), (1800, "30:00"),
                                (3600, "1:00:00"), (3752, "1:02:32")] {
            precondition(desktopTime(seconds) == text)
        }
        let red = Color(red: 1, green: 0.32, blue: 0.31)
        for (seconds, color) in [(0, red), (239, red), (240, TicketMetal.bronze.color),
                                 (449, TicketMetal.bronze.color), (450, TicketMetal.silver.color),
                                 (749, TicketMetal.silver.color), (750, TicketMetal.gold.color),
                                 (1349, TicketMetal.gold.color), (1350, TicketMetal.diamond.color),
                                 (1800, TicketMetal.diamond.color)] {
            precondition(TicketMetal.timerColor(seconds) == color)
        }
        print("PASS desktop countdown format and remaining-time colors at exact midpoints")

        precondition(FocusPolicy.siteToAdd("  HTTPS://WWW.YouTube.COM./watch?v=secret  ") == "youtube.com")
        precondition(FocusPolicy.host("YouTube.com:443/path#fragment") == "youtube.com")
        precondition(FocusPolicy.host("música.com") == "xn--msica-7ua.com")
        for invalid in ["", "abc", "foo..com", "-abc.com", "youtube.com@evil.test", "file:///etc/hosts",
                        "javascript:alert(1)", "chrome://extensions", "just a search", "a.local", "127.0.0.1",
                        ".video.test", "test.com..", "ftp://youtube.com", "foo.localhost", "youtube.com\\@foo.test"] {
            precondition(FocusPolicy.host(invalid) == nil, "Expected rejection of \(invalid)")
        }
        let sites = ["youtube.com", "m.youtube.com"]
        precondition(FocusPolicy.match("www.youtube.com", in: sites) == "youtube.com")
        precondition(FocusPolicy.match("youtube.com", in: sites) == "youtube.com")
        precondition(FocusPolicy.match("m.youtube.com", in: sites) == "m.youtube.com")
        precondition(FocusPolicy.match("notyoutube.com", in: sites) == nil)
        precondition(FocusPolicy.match("youtube.com.attacker.example", in: sites) == nil)
        precondition(!FocusPolicy.canSelect("com.apple.systempreferences", ownID: "app"))
        precondition(!FocusPolicy.canSelect("app", ownID: "app"))
        precondition(FocusPolicy.canSelect("com.example.study", ownID: "app"))
        print("PASS domain normalization, URL privacy, suffix boundaries, reserved apps")

        let wallet = "http://127.0.0.1:53724/" + UUID().uuidString + "/ticket.html"
        precondition(BrowserWindow(url: wallet)?.isTicketPage == true)
        precondition(BrowserWindow(url: "http://127.0.0.1:8080/development") == nil)
        precondition(BrowserWindow(url: "https://www.youtube.com/watch?v=x")?.host == "www.youtube.com")

        let clock = ContinuousClock.now
        let stamp = Date(timeIntervalSince1970: 1000)
        let locked = FocusCountdown(until: stamp.addingTimeInterval(100_000), maximum: 86_400,
                                    now: stamp, clock: clock)!
        precondition(locked.remaining(at: clock) == 86_400)
        precondition(locked.remaining(at: clock.advanced(by: .seconds(86_399))) == 1)
        precondition(locked.remaining(at: clock.advanced(by: .seconds(86_400))) == 0)
        precondition(FocusCountdown(until: stamp, maximum: 86_400, now: stamp) == nil)
        precondition(FocusCountdown(until: nil, maximum: 1800) == nil)
        print("PASS bounded monotonic countdown, expiry and restart restoration")

        // Unique test suite. Never start observers, modify an installed
        // browser, alter system settings or interact with foreground apps.
        let suite = "DoomTicketTests." + UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        var trusted = false
        let gate = MacFocus(preferences: preferences, readAccessibility: { trusted })
        precondition(!gate.authorized)
        precondition(!gate.checkPermission())

        // A grant between the last poll and a tap must suppress every entry point.
        var prompts = 0
        trusted = true
        for _ in 0..<5 { gate.ifAccessMissing { prompts += 1 } }
        precondition(gate.authorized && prompts == 0)
        let granted = MacFocus(preferences: preferences, readAccessibility: { trusted })
        granted.ifAccessMissing { prompts += 1 }
        precondition(granted.authorized && prompts == 0)

        trusted = false
        gate.checkPermission()
        precondition(!gate.authorized)
        let revoked = MacFocus(preferences: preferences, readAccessibility: { trusted })
        precondition(!revoked.authorized)
        revoked.ifAccessMissing { prompts += 1 }
        precondition(prompts == 1)
        trusted = true
        revoked.ifAccessMissing { prompts += 1 }
        precondition(revoked.authorized && prompts == 1)
        print("PASS Accessibility denial, live preflight, relaunch, revocation and renewal")

        let focus = MacFocus(preferences: preferences)
        focus.lockRules()
        precondition(focus.ruleLock == nil)
        focus.changeSites(["study.test", "www.study.test"])
        focus.changeApps(["com.apple.finder", "com.example.Distractor"])
        focus.lockRules()
        focus.changeSites([])
        focus.changeApps([])
        focus.reset()
        let restored = MacFocus(preferences: preferences)
        precondition(restored.ruleLock != nil)
        restored.changeSites(["other.test"])
        restored.changeApps([])
        precondition(restored.sites == ["study.test"])
        precondition(restored.blockedApps == ["com.example.Distractor"])
        preferences.set(Date.distantPast, forKey: "focus.lock")
        let expired = MacFocus(preferences: preferences)
        expired.changeSites([])
        expired.changeApps([])
        precondition(expired.sites.isEmpty && expired.blockedApps.isEmpty)
        print("PASS lock enforcement across sign-out, fresh controller and expiry")

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let sample = utc.startOfDay(for: Date()).addingTimeInterval(60)
        let today = FocusLedger.day(sample, calendar: utc)
        var seeded = FocusLedger()
        seeded.record(from: sample, to: sample.addingTimeInterval(2), calendar: utc,
                      tasks: ["sent", "pending"], ticket: "pass",
                      expires: sample.addingTimeInterval(300), target: "study.test")
        preferences.set(try JSONEncoder().encode(seeded), forKey: "focus.ledger.first")
        let appPool = ["sent": ["com.example.Study"], "pending": ["com.example.Study"]]
        func signIn(_ focus: MacFocus, as id: String) {
            focus.configure(usageApps: appPool, activeUntil: nil, ticketID: nil,
                            account: id, timeZone: "UTC")
        }
        signIn(expired, as: "first")
        expired.markUsage(taskId: "sent", day: today, seconds: 2)
        expired.reset()
        precondition(expired.usage().isEmpty && expired.activity().isEmpty)
        signIn(expired, as: "second")
        precondition(expired.usage().isEmpty && expired.activity().isEmpty)
        expired.reset(delete: true)

        let relaunched = MacFocus(preferences: preferences)
        signIn(relaunched, as: "first")
        precondition(relaunched.usage().map(\.taskId) == ["pending"])
        precondition(relaunched.activity().first?.targets == ["study.test": 2])
        let persisted = preferences.data(forKey: "focus.ledger.first")!
        var resumed = try JSONDecoder().decode(FocusLedger.self, from: persisted)
        resumed.record(from: sample.addingTimeInterval(2), to: sample.addingTimeInterval(3),
                       calendar: utc, tasks: ["sent"], ticket: nil, expires: nil, target: nil)
        let next = resumed.usage(now: sample, calendar: utc).first { $0.taskId == "sent" }
        precondition(next?.seconds == 3)
        relaunched.reset(delete: true)
        precondition(preferences.data(forKey: "focus.ledger.first") == nil)
        signIn(relaunched, as: "first")
        precondition(relaunched.usage().isEmpty && relaunched.activity().isEmpty)
        print("PASS sign-out preserves counters and pending reports, account isolation, deletion")

        // A task can disappear in a live snapshot or while this Mac is signed out.
        // Keeping a task but removing its app selection must retain its daily total.
        preferences.set(try JSONEncoder().encode(seeded), forKey: "focus.ledger.cleanup")
        let cleanup = MacFocus(preferences: preferences)
        cleanup.configure(usageApps: ["pending": []], activeUntil: nil, ticketID: nil,
                          account: "cleanup", timeZone: "UTC")
        precondition(cleanup.usage().map(\.taskId) == ["pending"])
        cleanup.configure(usageApps: [:], activeUntil: Date().addingTimeInterval(120), ticketID: "pass",
                          account: "cleanup", timeZone: "UTC")
        precondition(cleanup.usage().isEmpty)
        cleanup.markUsage(taskId: "pending", day: today, seconds: 2)
        let afterRemoval = try JSONDecoder().decode(FocusLedger.self,
            from: preferences.data(forKey: "focus.ledger.cleanup")!)
        precondition(afterRemoval.usage(now: sample, calendar: utc).isEmpty)
        precondition(afterRemoval.activity().first?.targets == ["study.test": 2])
        precondition(afterRemoval.activity().first?.ticketId == "pass")
        print("PASS task deletion removes usage after remote and live changes, ticket activity survives")

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let start = ISO8601DateFormatter().date(from: "2026-02-02T02:59:59Z")!
        var ledger = FocusLedger()
        let end = start.addingTimeInterval(3)
        ledger.record(from: start, to: end, calendar: cal, tasks: ["A", "A", "B"],
                      ticket: "T", expires: start.addingTimeInterval(1.5), target: "youtube.com")
        let atMidnight = ledger.usage(now: end, calendar: cal)
        precondition(atMidnight.map(\.day) == ["2026-02-01", "2026-02-01", "2026-02-02", "2026-02-02"])
        precondition(atMidnight.map(\.seconds) == [1, 1, 2, 2])
        precondition(ledger.activity().first?.targets == ["youtube.com": 1])
        ledger.record(from: end, to: end.addingTimeInterval(3600), calendar: cal, tasks: ["A"],
                      ticket: "T", expires: end.addingTimeInterval(3600), target: "youtube.com")
        ledger.record(from: end, to: start, calendar: cal, tasks: ["A"], ticket: nil, expires: nil, target: nil)
        precondition(ledger.usage(now: end, calendar: cal).map(\.seconds) == [1, 1, 2, 2])
        precondition(ledger.activity().first?.targets == ["youtube.com": 1])
        print("PASS calendar split, duplicated pool IDs, expiry clipping, sleep and clock jumps")

        var saved = try JSONDecoder().decode(FocusLedger.self, from: JSONEncoder().encode(ledger))
        saved.record(from: end, to: end.addingTimeInterval(1.25), calendar: cal, tasks: ["A"],
                     ticket: "S", expires: end.addingTimeInterval(60), target: "app")
        for pending in atMidnight {
            saved.acknowledge(taskId: pending.taskId, day: pending.day, seconds: pending.seconds)
        }
        saved.acknowledge(ticketId: "T", targets: ["youtube.com": 1])
        saved.acknowledge(taskId: "A", day: "2026-02-02", seconds: 1)
        let rest = saved.usage(now: end, calendar: cal)
        precondition(rest.count == 1 && rest[0].taskId == "A" && rest[0].seconds == 3)
        precondition(saved.activity().count == 1 && saved.activity().first?.ticketId == "S")
        saved.acknowledge(ticketId: "S", targets: ["app": 1])
        saved.acknowledge(taskId: "A", day: "2026-02-02", seconds: 3)
        precondition(saved.activity().isEmpty && saved.usage(now: end, calendar: cal).isEmpty)
        saved.prune(now: end, calendar: cal, active: "S")
        saved.record(from: end.addingTimeInterval(1.25), to: end.addingTimeInterval(2), calendar: cal,
                     tasks: ["A"], ticket: "S", expires: end.addingTimeInterval(60), target: "app")
        precondition(saved.usage(now: end, calendar: cal).first?.seconds == 4)
        precondition(saved.activity().first?.targets["app"] == 2)
        precondition(saved.usage(now: end.addingTimeInterval(86400 * 2), calendar: cal).isEmpty)
        print("PASS persistence, late acknowledgements, fractional accumulation, yesterday backfill")

        let policy = BrowserPolicy(sites: ["youtube.com"], until: Date(timeIntervalSince1970: 10),
                                   available: [-1, 0, 30, 300, 1800, 1801, Int.max], language: "pt")
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(policy)) as! [String: Any]
        precondition(Set(json.keys) == ["sites", "expires", "available", "language"])
        precondition((json["expires"] as? Int) == 10000)
        precondition((json["available"] as? [Int]) == [30, 300, 1800, 1801])
        let withBonus = BrowserPolicy(sites: [], until: nil, available: [300, 1801],
                                      language: "pt", bonusSeconds: 1801)
        let exported = try JSONSerialization.jsonObject(with: JSONEncoder().encode(withBonus)) as! [String: Any]
        precondition((exported["bonusSeconds"] as? Int) == 1801)
        precondition((exported["available"] as? [Int]) == [300, 1801])
        let legacy = try JSONDecoder().decode(BrowserPolicy.self, from: JSONEncoder().encode(withBonus))
        precondition(!legacy.canResumeBonus)
        let paused = BrowserPolicy(sites: [], until: nil, available: [3240],
                                   language: "pt", bonusSeconds: 9, bonusPaused: true)
        let recovered = try JSONDecoder().decode(BrowserPolicy.self, from: JSONEncoder().encode(paused))
        precondition(recovered == paused && recovered.canResumeBonus)
        print("PASS legacy browser policy, forged ticket bounds and resumable bonus")
    }
}
