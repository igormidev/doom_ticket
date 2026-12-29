import Security
import SwiftUI

enum Keychain {
  #if os(macOS) && DEBUG
    private static let service = "com.igormirandasouza.doomticket.debug"
  #else
    private static let service = "com.igormirandasouza.doomticket"
  #endif
  static let key: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: "device",
    kSecAttrService as String: service,
  ]
  static func read() -> String? {
    var query = key
    query[kSecReturnData as String] = true
    var data: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &data) == errSecSuccess,
      let bytes = data as? Data
    else { return nil }
    return String(data: bytes, encoding: .utf8)
  }
  static func save(_ token: String?) throws {
    guard let token else {
      SecItemDelete(key as CFDictionary)
      return
    }
    let value: [String: Any] = [
      kSecValueData as String: Data(token.utf8),
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(key as CFDictionary, value as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(key.merging(value) { $1 } as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw Problem("Keychain (\(status))") }
  }
}

enum Page: String, CaseIterable, Identifiable {
  case wallet, goals, planner
  #if os(macOS)
    case queue
  #endif
  case charts, settings
  var id: Self { self }
  var title: String {
    switch self {
    case .wallet: return L("Tickets", "Bilhetes")
    case .goals: return L("Habits", "Hábitos")
    case .planner: return L("Tasks", "Tarefas")
    #if os(macOS)
      case .queue: return L("Queue", "Fila")
    #endif
    case .charts: return L("Insights", "Análises")
    case .settings: return L("Settings", "Ajustes")
    }
  }
  var symbol: String {
    switch self {
    case .wallet: return "ticket.fill"
    case .goals: return "repeat"
    case .planner: return "calendar.day.timeline.left"
    #if os(macOS)
      case .queue: return "tray.full.fill"
    #endif
    case .charts: return "chart.bar.fill"
    case .settings: return "gearshape.fill"
    }
  }
}

struct AppNotice: Identifiable {
  let id = UUID()
  let context, detail: String
}

@MainActor final class Account: ObservableObject {
  @Published private(set) var token = Keychain.read()
  @Published private(set) var state: Snapshot?
  // Blocking errors belong only to initial connection. Background refreshes
  // must never displace the content of every tab.
  @Published var problem: String?
  @Published var notice: AppNotice?
  private var lastRefreshFailure: String?

  func report(_ error: Error, context: String) {
    guard !isCancelledRequest(error) else { return }
    notice = AppNotice(context: context, detail: error.localizedDescription)
  }
  @Published var refreshing = false
  @Published var page: Page = .wallet
  @Published var showReviews = false
  @Published var plannerRefresh = 0
  @Published var blocked: String?
  @Published var selected: Ticket?
  @Published var reviewing = false
  let reviewPhotos = ReviewPhotos()
  #if os(macOS)
    @Published var planReviewIssue: String?
    let reviewActivity = ReviewActivity()
    private var nextPlanReview: ContinuousClock.Instant?
  #endif
  private var lastSync: Date = .distantPast
  private var receivedAt = ContinuousClock.now
  private var acknowledged = [String: [String: Int]]()
  #if os(iOS)
    let prepareUnlock: @MainActor (Int) throws -> Void
    let confirmUnlock: @MainActor () throws -> Void
    init(
      prepareUnlock: @escaping @MainActor (Int) throws -> Void = {
        try PhoneControls.shared.prepareUnlock(seconds: $0)
      },
      confirmUnlock: @escaping @MainActor () throws -> Void = {
        try PhoneControls.shared.confirmUnlock()
      }
    ) {
      self.prepareUnlock = prepareUnlock
      self.confirmUnlock = confirmUnlock
    }
  #endif
  var now: Date {
    let interval = receivedAt.duration(to: .now).components
    return state?.now.addingTimeInterval(
      Double(interval.seconds) + Double(interval.attoseconds) / 1e18) ?? Date()
  }
  var desktopReady: Bool {
    platform == "mac" || now.timeIntervalSince(state?.desktopAt ?? .distantPast) < 86400
  }

  func connect(email: String, password: String, register: Bool) async throws {
    guard token == nil else { throw CancellationError() }
    let reply: TokenReply = try await API.post(
      register ? "register" : "login",
      [
        "email": email.trimmingCharacters(in: .whitespacesAndNewlines), "password": password,
        "timezone": TimeZone.current.identifier,
      ])
    guard token == nil else { throw CancellationError() }
    try Keychain.save(reply.token)
    problem = nil
    token = reply.token
    await refresh()
  }

  func forget(delete: Bool) async throws {
    guard let token else { return }
    do {
      let _: Empty = try await request(
        delete ? "delete" : "logout", delete ? ["confirm": true] : [:])
    } catch let error as ServerError where error.error == "unauthorized" {
      // This device's session has already been revoked.
      if token == self.token { reset() }
      return
    }
    if token == self.token { reset(delete: delete) }
  }
  private func reset(delete: Bool = false) {
    try? Keychain.save(nil)
    #if os(macOS)
      if delete, let id = state?.userId {
        UserDefaults.standard.removePersistentDomain(
          forName: "com.igormirandasouza.doomticket.reviewer." + id)
      }
    #endif
    reviewPhotos.synchronize(with: nil)
    token = nil
    state = nil
    refreshing = false
    lastSync = .distantPast
    reviewing = false
    problem = nil
    notice = nil
    lastRefreshFailure = nil
    acknowledged.removeAll()
    selected = nil
    page = .wallet
    showReviews = false
    blocked = nil
    #if os(macOS)
      requestedDuration = nil
      nextPlanReview = nil
      planReviewIssue = nil
      reviewActivity.reset()
      MacFocus.shared.reset(delete: delete)
    #else
      PhoneControls.shared.reset(delete: delete)
    #endif
  }

  func request<T: Decodable & Sendable>(_ action: String, _ body: [String: Any] = [:]) async throws
    -> T
  {
    guard let token else { throw Problem(L("Sign in first.", "Entre na conta primeiro.")) }
    do {
      let result: T = try await API.post(action, body, token: token)
      guard token == self.token else { throw CancellationError() }
      return result
    } catch {
      guard token == self.token else { throw CancellationError() }
      throw error
    }
  }

  @discardableResult
  func update(_ action: String, _ body: [String: Any] = [:]) async throws -> Snapshot {
    let session = token
    var fields = body
    if [
      "create", "habitCheck", "rotateAgentKey", "editTask", "deleteTask", "reward", "cancel",
      "apps", "use", "place", "photo", "result",
    ].contains(action) {
      fields["requestId"] = body["requestId"] ?? UUID().uuidString
    }
    let result: Snapshot
    do { result = try await request(action, fields) } catch let error as URLError
      where fields["requestId"] != nil && [.networkConnectionLost, .timedOut].contains(error.code)
    {
      guard session == token else { throw CancellationError() }
      result = try await request(action, fields)
    }
    guard session == token else { throw CancellationError() }
    // A delayed refresh must not undo a newer redemption.
    if result.now >= state?.now ?? .distantPast {
      receivedAt = .now
      reviewPhotos.synchronize(with: result)
      state = result
      configure()
      #if os(macOS)
        schedulePlanReview(result)
      #endif
    }
    return result
  }

  func configure() {
    guard let state else { return }
    let usageIDs = Set(state.tasks.lazy.filter { $0.kind == "usage" }.map(\.id))
    acknowledged = acknowledged.filter { usageIDs.contains($0.key) }
    let active = state.active(at: now)
    let expiration = active?.expiresAt.map { Date().addingTimeInterval($0.timeIntervalSince(now)) }
    #if os(macOS)
      let apps = Dictionary(
        uniqueKeysWithValues: state.tasks.filter { $0.kind == "usage" }.map {
          ($0.id, $0.apps["mac"] ?? [])
        })
      MacFocus.shared.refreshWallet = { [weak self] in
        Task { await self?.refresh() }
      }
      MacFocus.shared.configure(
        usageApps: apps, activeUntil: expiration, ticketID: active?.id, account: state.userId,
        timeZone: state.timezone,
        availableSeconds: state.available.filter { $0.isAmethyst != true }.map(\.seconds),
        activeSeconds: active?.seconds ?? 1800,
        bonusSeconds: state.available.first { $0.isAmethyst == true }?.seconds,
        session: token, serverTime: state.now)
    #else
      PhoneControls.shared.refresh(
        deadline: expiration, timezone: state.timezone, account: state.userId, tasks: state.tasks,
        ticketSeconds: active?.seconds, isAmethyst: active?.isAmethyst == true)
    #endif
  }

  func refresh(ifOlderThan seconds: Double = 0) async {
    guard let session = token, !refreshing else { return }
    if Date().timeIntervalSince(lastSync) < seconds, let state {
      let calendar = PlannerCalendar(zone: state.timezone).calendar
      guard !calendar.isDate(state.now, inSameDayAs: now) else { return }
    }
    refreshing = true
    defer { if token == session { refreshing = false } }
    do {
      try await update("state", ["reviewPreview": true])
      #if os(macOS)
        let reports = MacFocus.shared.usage()
        for activity in MacFocus.shared.activity() {
          do {
            try await update(
              "activity", ["ticketId": activity.ticketId, "targets": activity.targets])
          } catch let error as ServerError where error.error == "unknown_ticket" {
            // An obsolete report must not prevent syncing other tickets or usage.
          }
          MacFocus.shared.markActivity(ticketId: activity.ticketId, targets: activity.targets)
        }
      #else
        let reports = PhoneControls.shared.usage()
      #endif
      var needsReconciliation = false
      for item in reports {
        // A response earlier in this loop can remove a later task.
        guard state?.goal(item.taskId)?.apps[platform]?.isEmpty == false,
          acknowledged[item.taskId]?[item.day] != item.seconds
        else { continue }
        do {
          try await update(
            "usage", ["taskId": item.taskId, "day": item.day, "seconds": item.seconds])
        } catch let error as ServerError
          where ["unknown_task", "apps_required", "not_scheduled", "period_limit"].contains(
            error.error)
        {
          // Another device changed the task between our snapshot and upload.
          needsReconciliation = true
          continue
        }
        guard state?.goal(item.taskId) != nil else { continue }
        acknowledged[item.taskId, default: [:]][item.day] = item.seconds
        #if os(macOS)
          MacFocus.shared.markUsage(taskId: item.taskId, day: item.day, seconds: item.seconds)
        #endif
      }
      if needsReconciliation { try await update("state") }
      lastSync = Date()
      #if os(macOS)
        selectRequestedTicket()
      #endif
      problem = nil
      lastRefreshFailure = nil
    } catch {
      guard token == session, !isCancelledRequest(error) else { return }
      if (error as? ServerError)?.error == "unauthorized" { reset() }
      if state == nil {
        problem = error.localizedDescription
      } else if lastRefreshFailure != error.localizedDescription || seconds == 0 {
        lastRefreshFailure = error.localizedDescription
        report(error, context: L("Couldn't sync changes", "Falha ao sincronizar alterações"))
      }
    }
  }
  #if os(macOS)
    private var requestedDuration: Int?
    private var requestedBonus = false

    // A task submission explicitly requests verification. Leave habit photos
    // for the manual action, even if they precede the task on the first page.
    private func schedulePlanReview(_ snapshot: Snapshot) {
      guard let count = snapshot.pendingPlans else { return }
      guard count > 0 else {
        nextPlanReview = nil
        if planReviewIssue != nil { planReviewIssue = nil }
        return
      }
      // Leave pending proofs alone while this Mac is choosing a batch.
      guard page != .queue, !reviewing, let session = token else { return }
      if let nextPlanReview, nextPlanReview > .now { return }
      // Back off if the CLI is unavailable or a different Mac owns the queue.
      nextPlanReview = .now + .seconds(90)
      Task {
        guard token == session, page != .queue else { return }
        await drainQueue(plannerOnly: true)
      }
    }

    func handleWalletLink(_ url: URL) {
      guard url.scheme == "doomtickettickets", url.host == "wallet" else { return }
      let fields = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
      let site = fields.first { $0.name == "site" }?.value
      guard let site, MacFocus.shared.sites.contains(site) else {
        requestedDuration = nil
        openWallet()
        return
      }
      requestedBonus = fields.contains { $0.name == "bonus" && $0.value == "1" }
      requestedDuration = fields.first { $0.name == "seconds" }?.value.flatMap(Int.init)
      openWallet(site)
    }

    func selectRequestedTicket() {
      guard let requestedDuration, let state, page == .wallet else { return }
      self.requestedDuration = nil
      guard selected == nil, state.active(at: now) == nil,
        let ticket = state.available.first(where: {
          $0.seconds == requestedDuration && ($0.isAmethyst == true) == requestedBonus
        })
      else { return }
      withAnimation(.spring(duration: 0.45)) { selected = ticket }
    }
  #endif

  func openWallet(_ target: String? = nil) {
    blocked = target
    page = .wallet
    Task { await refresh() }
  }
}
