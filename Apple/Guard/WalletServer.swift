import Foundation
import Network

/// Read-only, loopback-only wallet. No route can grant access or spend a ticket.
/// Each listed site gets an unguessable URL valid only for this agent session.
@MainActor
final class WalletServer {
    private let server: LocalWallet
    private var keys: [String: String] = [:]

    init(directory: URL) throws {
        server = try LocalWallet(directory: directory)
        try server.start()
    }

    deinit { server.stop() }

    func url(site: String) -> URL {
        let key = keys[site] ?? "unavailable"
        return URL(string: "http://\(server.host)/\(key)/ticket.html")!
    }

    func update(_ policy: BrowserPolicy) {
        let sites = Set(policy.sites.filter { FocusPolicy.host($0) == $0 })
        keys = keys.filter { sites.contains($0.key) }
        for site in sites where keys[site] == nil {
            keys[site] = UUID().uuidString
        }
        server.publish(policy, routes: Dictionary(uniqueKeysWithValues: keys.map { ($1, $0) }))
    }
}

// Network callbacks and all mutable request state stay on one serial queue.
// Slow or malformed requests must never stall the agent's expiry timer.
private final class LocalWallet {
    private let queue = DispatchQueue(label: "DoomTicket.Wallet")
    private let listener: NWListener
    private let assets: [String: (String, Data)]
    private var routes: [String: String] = [:]
    private var policy: BrowserPolicy?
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
            self.queue.asyncAfter(deadline: .now() + 5) { [weak self, weak connection] in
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

    func publish(_ policy: BrowserPolicy, routes: [String: String]) {
        queue.async {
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
                let resource = delimiter.upperBound == data.endIndex ? self.resource(request) : nil
                self.respond(connection, resource)
            } else if complete || data.count >= 8192 {
                self.close(connection)
            } else {
                self.read(connection, data)
            }
        }
    }

    private func resource(_ request: String) -> (String, Data)? {
        let lines = request.components(separatedBy: "\r\n")
        let parts = lines[0].components(separatedBy: " ")
        guard parts.count == 3, parts[0] == "GET", parts[2] == "HTTP/1.1" else { return nil }
        let path = parts[1].components(separatedBy: "/")
        guard path.count == 3, path[0].isEmpty, let site = routes[path[1]] else { return nil }

        var foundHost = false
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":"), colon != line.startIndex,
                  line[..<colon].allSatisfy({ !$0.isWhitespace }) else { return nil }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch line[..<colon].lowercased() {
            case "host":
                guard !foundHost, value == host else { return nil }
                foundHost = true
            case "origin":
                guard value == "http://" + host else { return nil }
            case "sec-fetch-site":
                guard value == "none" || value == "same-origin" else { return nil }
            case "transfer-encoding", "content-length": return nil
            default: break
            }
        }
        guard foundHost else { return nil }
        if path[2] == "wallet.json", let policy {
            // The other configured domains never leave this process.
            let snapshot = WalletSnapshot(site: site, expires: policy.expires, available: policy.available,
                                          language: policy.language, bonusSeconds: policy.bonusSeconds)
            guard let json = try? JSONEncoder().encode(snapshot) else { return nil }
            return ("application/json", json)
        }
        return assets[path[2]]
    }

    private struct WalletSnapshot: Encodable {
        let site: String
        let expires: Int64
        let available: [Int]
        let language: String
        let bonusSeconds: Int?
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
