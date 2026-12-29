import Foundation

@main
struct EnforcementTests {
    static func main() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let clock = ContinuousClock.now
        let sites = ["youtube.com"]
        for input in ["youtube.com", "www.youtube.com", "m.youtube.com", "youtu.be/x",
                      "www.youtube-nocookie.com/embed", "notmusic.youtube.com", "www.youtube.com./shorts"] {
            precondition(FocusPolicy.match(FocusPolicy.host(input), in: sites) == "youtube.com", input)
        }
        for input in ["music.youtube.com", "HTTPS://MUSIC.YouTube.com./watch?v=x",
                      "a.music.youtube.com", "notyoutube.com", "youtube.com.test",
                      "www.google.com", "youtubei.googleapis.com", "a.googlevideo.com"] {
            precondition(FocusPolicy.match(FocusPolicy.host(input), in: sites) == nil, input)
        }
        let domains = Set(FocusPolicy.networkDomains(sites))
        precondition(domains.isSuperset(of: ["youtube.com", "www.youtube.com", "m.youtube.com",
                                            "youtu.be", "www.youtube-nocookie.com"]))
        precondition(domains.isDisjoint(with: ["music.youtube.com", "googlevideo.com", "google.com"]))
        precondition(FocusPolicy.networkDomains(["music.youtube.com"]).isEmpty)
        print("PASS YouTube aliases, Music precedence, trailing dots, shared media and unrelated domains")

        func update(_ seconds: Double?, sites: [String] = ["youtube.com"], lock: Double? = nil) -> GuardUpdate {
            GuardUpdate(policy: BrowserPolicy(sites: sites, until: seconds.map(date.addingTimeInterval),
                                              available: [300, 600], language: "pt", bonusSeconds: 60),
                        lockedUntil: lock.map(date.addingTimeInterval))
        }
        var guardState = try Enforcement(update(nil, lock: 86400), date: date, clock: clock)
        precondition(Set(guardState.blockedDomains) == domains)
        do {
            try guardState.replace(with: update(nil, sites: []), date: date, clock: clock)
            preconditionFailure("Removed a locked rule")
        } catch Enforcement.Failure.locked {}
        try guardState.replace(with: update(20), date: date, clock: clock)
        precondition(guardState.blockedDomains.isEmpty && guardState.state.lockedUntil != nil)
        let disk = try JSONEncoder().encode(guardState.state)
        let restored = try Enforcement(JSONDecoder().decode(GuardUpdate.self, from: disk),
                                       date: date.addingTimeInterval(5), clock: clock.advanced(by: .seconds(5)))
        precondition(restored.blockedDomains.isEmpty)
        let rolledBack = date.addingTimeInterval(-600)
        try guardState.replace(with: update(20), date: rolledBack, clock: clock.advanced(by: .seconds(10)))
        precondition(guardState.expire(date: rolledBack, clock: clock.advanced(by: .seconds(20))))
        precondition(Set(guardState.blockedDomains) == domains && guardState.state.policy.expires == 0)
        var afterSleep = try Enforcement(JSONDecoder().decode(GuardUpdate.self, from: disk),
                                         date: date.addingTimeInterval(21), clock: clock)
        precondition(afterSleep.expire(date: date.addingTimeInterval(21), clock: clock))
        precondition(Set(afterSleep.blockedDomains) == domains)
        guardState.expire(date: date, clock: clock.advanced(by: .seconds(86401)))
        try guardState.replace(with: update(nil, sites: []), date: date, clock: clock.advanced(by: .seconds(86402)))
        precondition(guardState.blockedDomains.isEmpty)
        print("PASS balance alone stays blocked, restore, expiry, rollback, sleep, lock and removal")
    }
}
