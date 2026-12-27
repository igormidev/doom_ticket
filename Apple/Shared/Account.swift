import SwiftUI
import Security

enum Keychain {
    static let key: [String:Any] = [
        kSecClass as String:kSecClassGenericPassword, kSecAttrAccount as String:"device",
        kSecAttrService as String:"com.igormirandasouza.doomticket"
    ]
    static func read() -> String? {
        var query = key
        query[kSecReturnData as String] = true
        var data:CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &data) == errSecSuccess, let bytes = data as? Data else {return nil}
        return String(data:bytes,encoding:.utf8)
    }
    static func save(_ token: String?) throws {
        guard let token else { SecItemDelete(key as CFDictionary); return }
        let value:[String:Any] = [kSecValueData as String:Data(token.utf8),kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = SecItemUpdate(key as CFDictionary,value as CFDictionary)
        if status == errSecItemNotFound {status = SecItemAdd(key.merging(value){$1} as CFDictionary, nil)}
        guard status == errSecSuccess else {throw Problem("Keychain (\(status))")}
    }
}

enum Page: String, CaseIterable, Identifiable {
    case wallet, goals, queue, charts, settings
    var id: Self {self}
    var title:String {
        switch self {
        case .wallet: return L("Tickets","Bilhetes")
        case .goals: return L("Tasks","Tarefas")
        case .queue: return L("Reviews","Fila")
        case .charts: return L("Insights","Análises")
        case .settings: return L("Settings","Ajustes")
        }
    }
    var symbol:String {
        switch self {
        case .wallet: return "ticket.fill"
        case .goals: return "checklist"
        case .queue: return "sparkles"
        case .charts: return "chart.bar.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor final class Account: ObservableObject {
    @Published private(set) var token = Keychain.read()
    @Published private(set) var state: Snapshot?
    @Published var problem: String?
    @Published var refreshing = false
    @Published var page:Page = .wallet
    @Published var blocked: String?
    @Published var selected:Ticket?
    @Published var reviewing = false
    private var lastSync: Date = .distantPast
    private var receivedAt = ContinuousClock.now
    private var acknowledged = [String:Int]()
    var now:Date {
        let interval = receivedAt.duration(to: .now).components
        return state?.now.addingTimeInterval(Double(interval.seconds) + Double(interval.attoseconds)/1e18) ?? Date()
    }
    var desktopReady:Bool {platform == "mac" || now.timeIntervalSince(state?.desktopAt ?? .distantPast) < 86400}

    func connect(email:String, password:String, register:Bool) async throws {
        let reply: TokenReply = try await API.post(register ? "register" : "login",
            ["email": email.trimmingCharacters(in:.whitespacesAndNewlines), "password":password,"timezone":TimeZone.current.identifier])
        try Keychain.save(reply.token)
        token = reply.token
        await refresh()
    }

    func forget(delete:Bool) async throws {
        if delete { let _:Empty = try await API.post("delete",["confirm":true],token:token) }
        else if token != nil { let _:Empty = try await request("logout") }
        reset()
    }
    private func reset() {
        try? Keychain.save(nil)
        token = nil
        state = nil
        acknowledged.removeAll()
        selected = nil
        page = .wallet
        blocked = nil
        #if os(macOS)
        MacFocus.shared.reset()
        #else
        PhoneControls.shared.reset()
        #endif
    }

    func request<T:Decodable>(_ action:String, _ body:[String:Any] = [:]) async throws -> T {
        guard let token else {throw Problem(L("Sign in first.","Entre na conta primeiro."))}
        let result:T = try await API.post(action,body,token:token)
        guard token == self.token else {throw CancellationError()}
        return result
    }

    @discardableResult
    func update(_ action:String, _ body:[String:Any] = [:]) async throws -> Snapshot {
        var fields = body
        if ["create","reward","cancel","apps","use","place","photo"].contains(action) {
            fields["requestId"] = body["requestId"] ?? UUID().uuidString
        }
        let result:Snapshot
        do {result = try await request(action,fields)}
        catch let error as URLError where fields["requestId"] != nil && [.networkConnectionLost,.timedOut].contains(error.code) {
            result = try await request(action,fields)
        }
        // A delayed refresh must not undo a newer redemption.
        if result.now >= state?.now ?? .distantPast {
            receivedAt = .now
            state = result
            configure()
        }
        return result
    }

    func configure() {
        guard let state else {return}
        let active = state.active(at:now)
        let expiration = active?.expiresAt.map {Date().addingTimeInterval($0.timeIntervalSince(now))}
        #if os(macOS)
        let apps = Dictionary(uniqueKeysWithValues:state.tasks.filter{$0.kind=="usage"}.map {($0.id,$0.apps["mac"] ?? [])})
        MacFocus.shared.configure(usageApps:apps,activeUntil:expiration,ticketID:active?.id,account:state.userId,timeZone:state.timezone,availableSeconds:state.available.map(\.seconds))
        #else
        PhoneControls.shared.refresh(deadline:expiration,timezone:state.timezone)
        #endif
    }

    func refresh(ifOlderThan seconds:Double = 0) async {
        guard token != nil, !refreshing, Date().timeIntervalSince(lastSync) >= seconds else {return}
        refreshing = true
        defer { refreshing = false }
        do {
            let snapshot = try await update("state")
            #if os(macOS)
            let reports = MacFocus.shared.usage()
            for activity in MacFocus.shared.activity() {
                try await update("activity",["ticketId":activity.ticketId,"targets":activity.targets])
                MacFocus.shared.markActivity(ticketId:activity.ticketId,targets:activity.targets)
            }
            #else
            let reports = PhoneControls.shared.usage()
            #endif
            for item in reports where snapshot.goal(item.taskId)?.apps[platform]?.isEmpty == false {
                let key = item.taskId + item.day
                guard acknowledged[key] != item.seconds else {continue}
                try await update("usage",["taskId":item.taskId,"day":item.day,"seconds":item.seconds])
                acknowledged[key] = item.seconds
                #if os(macOS)
                MacFocus.shared.markUsage(taskId:item.taskId,day:item.day,seconds:item.seconds)
                #endif
            }
            lastSync = Date()
            problem = nil
        } catch is CancellationError {} catch {
            if (error as? ServerError)?.error == "unauthorized" {reset()}
            problem = error.localizedDescription
        }
    }
    func openWallet(_ target:String? = nil) {
        blocked = target
        page = .wallet
        Task {await refresh()}
    }
}
