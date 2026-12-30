import Foundation

/// Exercise the actual server payload decoder and wallet selector with
/// no live account, browser process or installed Guard.
@main
struct WalletLedgerTests {
    static func main() throws {
        let payload = Data("""
        {
          "now":"2027-03-10T21:40:00Z",
          "tickets":[
            {"id":"later","taskId":"forge","platform":"ios","seconds":3540,
             "earnedAt":"2027-03-10T21:20:00Z","validUntil":"2027-03-13T22:00:00Z"},
            {"id":"sooner","taskId":"forge","platform":"mac","seconds":3540,
             "earnedAt":"2027-03-10T21:10:00Z","validUntil":"2027-03-11T23:00:00Z"},
            {"id":"expired","taskId":"habit","platform":"mac","seconds":60,
             "earnedAt":"2027-03-08T21:40:00Z","validUntil":"2027-03-10T21:40:00Z"},
            {"id":"redeemed","taskId":"habit","platform":"ios","seconds":60,
             "earnedAt":"2027-03-09T21:20:00Z","usedAt":"2027-03-10T21:10:00Z"},
            {"id":"paused","taskId":"amethyst","platform":"amethyst","seconds":1,
             "earnedAt":"2027-02-10T21:20:00Z","isAmethyst":true,"paused":true}
          ]
        }
        """.utf8)
        let ledger = try API.decode(WalletLedger.self, payload)
        let policy = BrowserPolicy(sites: ["video.test"], until: nil, available: [], language: "pt")
        let update = ledger.update(for: GuardUpdate(policy: policy, lockedUntil: nil))
        precondition(ledger.active == nil && update.policy.expires == 0)
        precondition(update.policy.available == [3540, 3540])
        precondition(update.policy.bonusSeconds == 1 && update.policy.canResumeBonus)
        precondition(ledger.ticket(for: WalletChoice("bonus:1")!)?.id == "paused")
        precondition(ledger.ticket(for: WalletChoice("1")!) == nil)
        precondition(ledger.ticket(for: WalletChoice("60")!) == nil)
        precondition(ledger.ticket(for: WalletChoice("3540")!)?.id == "sooner")
        for invalid in ["0", "bonus:0", "bonus:-1", "01", "2.0", String(Int.max)] {
            precondition(WalletChoice(invalid) == nil)
        }
        print("PASS wallet decoding, forged duplicates, first expiry, bonus resume and malformed choices")
    }
}
