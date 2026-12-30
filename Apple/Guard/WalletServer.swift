import Foundation
import Network

struct WalletChoice: Equatable {
    let seconds: Int
    let bonus: Bool
    init?(_ header: String) {
        bonus = header.hasPrefix("bonus:")
        let raw = bonus ? String(header.dropFirst(6)) : header
        guard let value = Int(raw), String(value) == raw,
              BrowserPolicy.durations.contains(value) else { return nil }
        seconds = value
    }
}

/// Loopback view of the wallet. Only the native agent knows the API session.
/// Each listed site gets an unguessable URL valid only for this agent session.
@MainActor
final class WalletServer {
    private let server: LocalWallet
    private var keys: [String: String] = [:]

    var refresh: (() -> Void)?
    var redeem: ((String, WalletChoice) async -> String?)?

    init(directory: URL) throws {
        server = try LocalWallet(directory: directory)
        server.onRead = { [weak self] in self?.refresh?() }
        server.onRedeem = { [weak self] site, choice in
            guard let handler = self?.redeem else { return "unavailable" }
            return await handler(site, choice)
        }
        try server.start()
    }

    deinit { server.stop() }

    func url(site: String) -> URL {
        let key = keys[site] ?? "unavailable"
        return URL(string: "http://\(server.host)/\(key)/ticket.html")!
    }

    func update(_ policy: BrowserPolicy, reset: Bool = false, error: String? = nil) {
        if reset { keys.removeAll() }
        let sites = Set(policy.sites.filter { FocusPolicy.host($0) == $0 })
        keys = keys.filter { sites.contains($0.key) }
        for site in sites where keys[site] == nil {
            keys[site] = UUID().uuidString
        }
        server.publish(policy, error: error, routes: Dictionary(uniqueKeysWithValues: keys.map { ($1, $0) }))
    }
}

// Network callbacks and all mutable request state stay on one serial queue.
// Slow or malformed requests must never stall the agent's expiry timer.
private final class LocalWallet: @unchecked Sendable {
    private let queue = DispatchQueue(label: "DoomTicket.Wallet")
    private let listener: NWListener
    private let assets: [String: (String, Data)]
    private var routes: [String: String] = [:]
    // Installed once before starting the listener.
    var onRead: (@MainActor () -> Void)?
    var onRedeem: (@MainActor (String, WalletChoice) async -> String?)?
    private var policy: BrowserPolicy?
    private var walletError: String?
    private var revision = UUID().uuidString
    private var redeeming = false
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private(set) var host = ""

    init(directory: URL) throws {
        let files = ["ticket.html": "text/html", "ticket.js": "text/javascript", "ticket.css": "text/css"]
        assets = try Dictionary(uniqueKeysWithValues: files.map { name, type in
            (name, (type, try Data(contentsOf: directory.appendingPathComponent(name))))
        })
        let tcp = NWParameters.tcp
        tcp.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: tcp)
    }

    func start() throws {
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready, .failed: ready.signal()
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self, self.connections.count < 24 else { connection.cancel(); return }
            self.connections[ObjectIdentifier(connection)] = connection
            connection.start(queue: self.queue)
            self.queue.asyncAfter(deadline: .now() + 25) { [weak self, weak connection] in
                if let connection { self?.close(connection) }
            }
            self.read(connection, Data())
        }
        listener.start(queue: queue)
        guard ready.wait(timeout: .now() + 3) == .success, let port = listener.port else {
            listener.cancel()
            throw URLError(.cannotConnectToHost)
        }
        queue.sync { host = "127.0.0.1:\(port.rawValue)" }
    }

    func stop() {
        listener.cancel()
        queue.async { self.connections.values.forEach { self.close($0) } }
    }

    func publish(_ policy: BrowserPolicy, error: String?, routes: [String: String]) {
        queue.async {
            if self.policy != policy || self.routes != routes || self.walletError != error {
                self.revision = UUID().uuidString
            }
            self.walletError = error
            self.policy = policy
            self.routes = routes
        }
    }

    private func close(_ connection: NWConnection) {
        if connections.removeValue(forKey: ObjectIdentifier(connection)) != nil { connection.cancel() }
    }

    private func read(_ connection: NWConnection, _ partial: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192 - partial.count) {
            [weak self] bytes, _, complete, error in
            guard let self else { connection.cancel(); return }
            guard error == nil, let bytes, !bytes.isEmpty else { self.close(connection); return }
            let data = partial + bytes
            if let delimiter = data.range(of: Data("\r\n\r\n".utf8)) {
                let request = String(decoding: data.prefix(upTo: delimiter.lowerBound), as: UTF8.self)
                guard delimiter.upperBound == data.endIndex, let route = self.route(request) else {
                    self.respond(connection, nil)
                    return
                }
                self.serve(connection, route)
            } else if complete || data.count >= 8192 {
                self.close(connection)
            } else {
                self.read(connection, data)
            }
        }
    }

    private struct Route {
        let key: String
        let resource: String
        let revision: String?
        let choice: WalletChoice?
    }

    private func route(_ request: String) -> Route? {
        let lines = request.components(separatedBy: "\r\n")
        let parts = lines[0].components(separatedBy: " ")
        guard parts.count == 3, parts[2] == "HTTP/1.1" else { return nil }
        let path = parts[1].components(separatedBy: "/")
        guard path.count == 3, path[0].isEmpty, routes[path[1]] != nil else { return nil }
        var headers = [String: String]()
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":"), colon != line.startIndex,
                  line[..<colon].allSatisfy({ !$0.isWhitespace }) else { return nil }
            let name = line[..<colon].lowercased()
            guard headers[name] == nil else { return nil }
            headers[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        guard headers["host"] == host, headers["transfer-encoding"] == nil else { return nil }
        let origin = "http://" + host
        if parts[0] == "GET" {
            guard headers["content-length"] == nil,
                  headers["origin"] == nil || headers["origin"] == origin,
                  [nil, "none", "same-origin"].contains(headers["sec-fetch-site"]) else { return nil }
            return Route(key: path[1], resource: path[2], revision: nil, choice: nil)
        }
        // Bodyless, non-simple POST from this specific wallet only. No CORS,
        // redirects, user-provided targets, ticket IDs or credentials in JS.
        guard parts[0] == "POST", path[2] == "redeem", headers["origin"] == origin,
              headers["sec-fetch-site"] == "same-origin",
              (headers["content-length"] ?? "0") == "0",
              let version = headers["x-doom-revision"], UUID(uuidString: version) != nil,
              let field = headers["x-doom-ticket"], let choice = WalletChoice(field) else { return nil }
        return Route(key: path[1], resource: path[2], revision: version, choice: choice)
    }

    private func serve(_ connection: NWConnection, _ route: Route) {
        guard let choice = route.choice else {
            if route.resource == "wallet.json" {
                if let onRead { Task { @MainActor in onRead() } }
                respond(connection, snapshot(route.key))
            } else { respond(connection, assets[route.resource]) }
            return
        }
        func reject(_ code: String) { respond(connection, snapshot(route.key, error: code)) }
        if let walletError { reject(walletError); return }
        guard !redeeming else { reject("busy"); return }
        guard revision == route.revision, let site = routes[route.key], let policy else { reject("stale"); return }
        guard policy.expires == 0 else { reject("active_ticket"); return }
        guard choice.bonus ? policy.bonusSeconds == choice.seconds : policy.available.contains(choice.seconds)
        else { reject("stale"); return }
        if choice.bonus && choice.seconds < 60 && !policy.canResumeBonus { reject("bonus_minimum"); return }
        guard let onRedeem else { reject("unavailable"); return }
        redeeming = true
        revision = UUID().uuidString
        Task {
            let error = await onRedeem(site, choice)
            queue.async {
                self.redeeming = false
                self.respond(connection, self.snapshot(route.key, error: error))
            }
        }
    }

    private func snapshot(_ key: String, error: String? = nil) -> (String, Data)? {
        guard let site = routes[key], let policy else { return nil }
        let snapshot = WalletSnapshot(site: site, expires: walletError == nil ? policy.expires : 0,
                                      available: walletError == nil ? policy.available : [],
                                      language: policy.language, bonusSeconds: walletError == nil ? policy.bonusSeconds : nil,
                                      bonusPaused: walletError == nil ? policy.bonusPaused : nil,
                                      revision: revision, error: error ?? walletError)
        guard let json = try? JSONEncoder().encode(snapshot) else { return nil }
        return ("application/json", json)
    }

    private struct WalletSnapshot: Encodable {
        let site: String
        let expires: Int64
        let available: [Int]
        let language: String
        let bonusSeconds: Int?
        let bonusPaused: Bool?
        let revision: String
        let error: String?
    }

    private func respond(_ connection: NWConnection, _ resource: (String, Data)?) {
        let (type, body) = resource ?? ("text/plain", Data())
        let status = resource == nil ? "404 Not Found" : "200 OK"
        let headers = [
            "HTTP/1.1 \(status)", "Content-Type: \(type); charset=utf-8", "Content-Length: \(body.count)",
            "Connection: close", "Cache-Control: private, no-store", "Referrer-Policy: no-referrer",
            "X-Frame-Options: DENY", "X-Content-Type-Options: nosniff",
            "Cross-Origin-Resource-Policy: same-origin", "Cross-Origin-Opener-Policy: same-origin",
            "Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
            "", ""
        ].joined(separator: "\r\n")
        connection.send(content: Data(headers.utf8) + body, completion: .contentProcessed { [weak self] _ in
            self?.close(connection)
        })
    }
}
