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
  case rewards, settings
  var id: Self { self }
  var title: String {
    switch self {
    case .wallet: return L("Tickets", "Bilhetes")
    case .goals: return L("Habits", "Hábitos")
    case .planner: return L("Tasks", "Tarefas")
    #if os(macOS)
      case .queue: return L("Queue", "Fila")
    #endif
    case .rewards: return L("Rewards", "Recompensas")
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
    case .rewards: return "trophy.fill"
    case .settings: return "gearshape.fill"
    }
  }
}

struct AppNotice: Identifiable {
  let id = UUID()
  let context, detail: String
  var reward = false
}

private struct ChestPreview: Decodable, Sendable {
  let item: String
}

@MainActor final class ChestOpening: ObservableObject, Identifiable {
  struct Attempt: Codable {
    let id: String
    var requestId = UUID().uuidString
    var taps = 0
    var dismissed = false
  }
  let id: String
  @Published fileprivate(set) var attempt: Attempt
  @Published fileprivate(set) var prize: Prize?
  @Published fileprivate(set) var failure: String?
  fileprivate var credited = false
  fileprivate var busy = false
  fileprivate var deferred = false

  init(_ attempt: Attempt) {
    self.attempt = attempt
    id = attempt.id
  }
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
  @Published private(set) var game: GameState?
  @Published private(set) var showChest: ChestOpening?
  @Published var activeModifier: Prize?
  let chestSound = RewardSound()
  @Published private(set) var gameLoading = false
  @Published private(set) var habitsLoaded = false
  @Published private(set) var analyticsLoaded = false
  @Published private(set) var settingsLoaded = false
  let planner = PlannerStore()
  private var pendingSeenVersion: Int?
  private var gameRequests = 0
  private var openings: [String: ChestOpening] = [:]
  private var queuedRefresh: [CheckedContinuation<Void, Never>] = []
  private var pendingHabits = Set<String>()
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
    openings.removeAll()
    if delete { saveOpenings() }
    token = nil
    state = nil
    game = nil
    showChest = nil
    activeModifier = nil
    habitsLoaded = false
    settingsLoaded = false
    analyticsLoaded = false
    planner.reset()
    pendingSeenVersion = nil
    gameRequests = 0
    gameLoading = false
    chestSound.stop()
    pendingHabits.removeAll()
    queuedRefresh.forEach { $0.resume() }
    queuedRefresh.removeAll()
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
      #if WALLET_HOST && targetEnvironment(simulator)
        try await WalletFixtureNetwork.beforeRequest(action)
      #endif
      let result: T = try await API.post(
        action, body, token: token, timeout: action == "prepareChest" ? 8 : 40)
      #if WALLET_HOST && targetEnvironment(simulator)
        try WalletFixtureNetwork.afterResponse(action, body: body)
      #endif
      guard token == self.token else { throw CancellationError() }
      if action == "plannerCreate" {
        Task { await refreshGame() }
      }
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
      "apps", "use", "place", "photo", "result", "forge", "pauseBonus", "modifier",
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
      if action == "wallet" {
        // A partial snapshot cannot erase usage subscriptions or account keys.
        guard !habitsLoaded else { return result }
      } else {
        if action == "habitState" && (settingsLoaded || analyticsLoaded) { return result }
        habitsLoaded = true
        if action != "habitState" {
          analyticsLoaded = true
          settingsLoaded = true
        }
        reviewPhotos.synchronize(with: result)
      }
      receivedAt = .now
      let initial = state == nil
      state = result
      if initial { resumeOpenings(for: result.userId) }
      #if os(macOS)
        // Handle a browser request as soon as its balance is authoritative.
        selectRequestedTicket()
      #endif
      configure()
      #if os(macOS)
        schedulePlanReview(result)
      #endif
    }
    if ["habitCheck", "create", "editTask", "deleteTask", "place", "usage", "result", "forge", "modifier"].contains(action) {
      Task { await refreshGame(showLoading: false) }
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
      guard habitsLoaded else { return }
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
        bonusPaused: state.available.contains { $0.canResume },
        session: token, serverTime: state.now)
    #else
      PhoneControls.shared.refresh(
        deadline: expiration, timezone: state.timezone, account: state.userId, tasks: habitsLoaded ? state.tasks : nil,
        ticketSeconds: active?.seconds, isAmethyst: active?.isAmethyst == true)
    #endif
  }

  func refresh(ifOlderThan seconds: Double = 0) async {
    guard let session = token else { return }
    if refreshing {
      // A manual pull needs a response newer than the gesture. All pulls
      // during this request share a single subsequent round trip.
      if seconds == 0 { await withCheckedContinuation { queuedRefresh.append($0) } }
      return
    }
    if Date().timeIntervalSince(lastSync) < seconds, let state {
      let calendar = PlannerCalendar(zone: state.timezone).calendar
      guard !calendar.isDate(state.now, inSameDayAs: now) else { return }
    }
    refreshing = true
    defer {
      if token == session {
        refreshing = false
        if !queuedRefresh.isEmpty {
          let waiting = queuedRefresh
          queuedRefresh.removeAll()
          Task {
            if token == session { await refresh() }
            waiting.forEach { $0.resume() }
          }
        }
      }
    }
    do {
      if state == nil {
        do { try await update("wallet") }
        catch let error as ServerError where error.error == "not_found" {
          // Keep sign-in and unlock working during a rolling server upgrade.
          try await update("state", ["reviewPreview": true])
        }
      }
      guard session == token else { return }
      await preload(session)
      guard habitsLoaded, session == token else { return }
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
      guard token == session else { return }
      lastSync = Date()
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
        let ticket = state.available(at: now).first(where: {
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

private struct EventHistory: Decodable { let now: Date; let events: [Entry] }
private struct SettingsKeys: Decodable { let now: Date; let email, apiId, agentKey: String }

extension Account {
  // Cold starts publish the wallet first. Each subsequent response owns only
  // its slice. A concurrent write can publish a newer, complete snapshot.
  private func preload(_ session: String) async {
    async let plans: Void = planner.preload(self)
    async let rewards: Void = refreshGame()
    func failed(_ error: Error, _ context: String) {
      guard session == token else { return }
      if (error as? ServerError)?.error == "unauthorized" { reset() }
      else { report(error, context: context) }
    }
    // A subsequent full snapshot preserves all other loaded sections while
    // retrying a failed one. The first round isolates each fetch instead.
    let full = habitsLoaded || analyticsLoaded || settingsLoaded
    do {
      if full {
        try await update("state", ["reviewPreview": true])
      } else {
        try await update("habitState")
      }
    } catch {
      failed(error, L("Couldn't sync changes", "Falha ao sincronizar alterações"))
    }
    await plans
    if session == token && !analyticsLoaded {
      do {
        let history: EventHistory = try await request("analytics")
        if !analyticsLoaded && history.now >= state?.now ?? .distantPast {
          state?.events = history.events
          state?.historyAsOf = history.now
          analyticsLoaded = true
        }
      } catch {
        failed(error, L("Couldn't load insights", "Falha ao carregar análises"))
      }
    }
    if session == token && !settingsLoaded {
      do {
        let keys: SettingsKeys = try await request("preferences")
        if !settingsLoaded && keys.now >= state?.now ?? .distantPast {
          state?.email = keys.email
          state?.apiId = keys.apiId
          state?.agentKey = keys.agentKey
          settingsLoaded = true
        }
      } catch {
        failed(error, L("Couldn't load settings", "Falha ao carregar ajustes"))
      }
    }
    await rewards
  }

  private func publish(_ response: GameState) {
    guard response.now >= game?.now ?? .distantPast else { return }
    var next = response
    if let pendingSeenVersion, pendingSeenVersion == next.unseenVersion {
      next.unseen = [:]
    }
    game = next
  }

  func refreshGame(showLoading: Bool = true) async {
    guard let session = token else { return }
    if showLoading {
      gameRequests += 1
      gameLoading = true
    }
    defer {
      if session == token && showLoading {
        gameRequests -= 1
        gameLoading = gameRequests > 0
      }
    }
    do {
      // The Mac still monitors usage and the wallet while another app is in
      // front. That polling must not earn daily visits on an unattended Mac.
      #if os(macOS)
        let visiting = NSApp.isActive && NSApp.windows.contains {
          $0.isVisible && !$0.isMiniaturized && $0.canBecomeMain
        }
      #else
        let visiting = UIApplication.shared.applicationState == .active
      #endif
      let response: GameState = try await request("game", ["visit": visiting])
      publish(response)
      for opening in openings.values where opening.attempt.dismissed { requestPrize(opening) }
    } catch {
      if game == nil || page == .rewards {
        report(error, context: L("Couldn't load rewards", "Falha ao carregar recompensas"))
      }
    }
  }

  private func recordEvent(_ fields: [String: Any]) {
    let owner = token
    Task {
      guard let owner, owner == token else { return }
      do {
        let response: GameState = try await request("gameEvent", fields)
        publish(response)
      } catch {
        report(error, context: L("Couldn't update objectives", "Falha ao atualizar objetivos"))
      }
    }
  }

  // Optimistic manual progress is presentation only. Tickets and Screen Time
  // access always come from the committed response. Roll back just this
  // habit, and only if no newer server snapshot has replaced the preview.
  func logHabit(_ id: String, fields: [String: Any]) {
    guard let session = token, var copy = state, let index = copy.tasks.firstIndex(where: { $0.id == id }),
          pendingHabits.insert(id).inserted else { return }
    let previous = copy.tasks[index]
    let progress = fields["seconds"] as? Int ?? 1
    var preview = previous
    preview.dailyTargetProgress = (previous.dailyTargetProgress ?? 0) + progress
    preview.dailyDone = (previous.dailyDone ?? 0) + 1
    if !preview.timed {
      preview.done = min(preview.dailyLimit, preview.done + 1)
      preview.remaining = previous.remaining.map { max(0, $0 - 1) }
    }
    preview.canRecord = false
    copy.tasks[index] = preview
    state = copy
    Task {
      guard session == token else { return }
      defer { if session == token { pendingHabits.remove(id) } }
      do {
        try await update("habitCheck", fields.merging(["taskId": id]) { $1 })
      } catch {
        guard session == token else { return }
        if state?.now == copy.now, state?.tasks.indices.contains(index) == true,
           state?.tasks[index].id == id { state?.tasks[index] = previous }
        report(error, context: L("Couldn't log habit", "Não foi possível registrar o hábito"))
        await refresh()
      }
    }
  }

  func trackInsights() {
    if game?.objectives.first(where: { $0.id == "insights" })?.value != 1 {
      recordEvent(["insights": true])
    }
  }

  func trackBlocked(_ count: Int) {
    guard count > (game?.objectives.first(where: { $0.id == "blocked" })?.value ?? 0) else { return }
    recordEvent(["blocked": count])
  }

  func seeItems() {
    guard let session = token, let current = game, !current.unseen.isEmpty,
          let version = current.unseenVersion, pendingSeenVersion != version else { return }
    pendingSeenVersion = version
    game?.unseen = [:]
    Task {
      guard session == token else { return }
      do {
        let response: GameState = try await request("seenItems", ["version": version])
        if pendingSeenVersion == version { pendingSeenVersion = nil }
        publish(response)
      } catch {
        guard session == token, pendingSeenVersion == version else { return }
        pendingSeenVersion = nil
        if game?.unseenVersion == version { game?.unseen = current.unseen }
        report(error, context: L("Couldn't sync items", "Falha ao sincronizar itens"))
      }
    }
  }

  // Persist only the server grant, request identity and animation progress.
  // A confirmed award remains resumable until the user sees it and taps Done.
  private func saveOpenings() {
    guard let user = state?.userId else { return }
    let key = "chests." + user
    if openings.isEmpty {
      UserDefaults.standard.removeObject(forKey: key)
    } else {
      UserDefaults.standard.set(try? JSONEncoder().encode(openings.values.map(\.attempt)), forKey: key)
    }
  }

  private func resumeOpenings(for user: String) {
    guard let data = UserDefaults.standard.data(forKey: "chests." + user),
      let saved = try? JSONDecoder().decode([ChestOpening.Attempt].self, from: data)
    else { return }
    for attempt in saved {
      let opening = ChestOpening(attempt)
      openings[opening.id] = opening
      if attempt.dismissed { requestPrize(opening) }
    }
    presentNextOpening()
  }

  private func presentNextOpening() {
    let next = openings.values.first { !$0.attempt.dismissed && !$0.deferred }
    withAnimation(.easeOut(duration: 0.2)) { showChest = next }
    if let next { requestPrize(next) }
  }

  func presentChest(_ chest: Chest) {
    guard showChest == nil, state != nil else { return }
    let opening = openings[chest.id] ?? ChestOpening(.init(id: chest.id))
    openings[chest.id] = opening
    opening.deferred = false
    if !opening.attempt.dismissed { showChest = opening }
    saveOpenings()
    requestPrize(opening)
  }

  func knock(_ opening: ChestOpening) {
    guard opening === showChest, opening.attempt.taps < 4 else { return }
    opening.attempt.taps += 1
    saveOpenings()
  }

  func finishChest(_ opening: ChestOpening) {
    guard opening === showChest else { return }
    // On a failed preview there is still an unopened grant. Let the next
    // explicit tap (or relaunch) resume it with the same request key.
    opening.attempt.dismissed = opening.prize != nil || opening.credited
    opening.deferred = !opening.attempt.dismissed
    if opening.credited { openings[opening.id] = nil }
    saveOpenings()
    presentNextOpening()
  }

  func requestPrize(_ opening: ChestOpening) {
    guard !opening.busy, !opening.credited, let session = token else { return }
    opening.failure = nil
    opening.busy = true
    let fields = ["id": opening.id, "requestId": opening.attempt.requestId]
    Task {
      defer { opening.busy = false }
      guard session == token else { return }
      do {
        // The read returns just the server's draw. Show it on the fourth tap
        // even if the second request is still committing the award.
        let preview: ChestPreview = try await request("prepareChest", fields)
        opening.prize = Prize(rawValue: preview.item)
        let reply: GameState
        do {
          reply = try await request("openChest", fields)
        } catch let error as URLError where [.networkConnectionLost, .timedOut].contains(error.code) {
          guard token == session else { return }
          reply = try await request("openChest", fields)
        }
        guard reply.item == preview.item else {
          throw Problem(L("Unable to confirm the reward.", "Não foi possível confirmar o prêmio."))
        }
        publish(reply)
        opening.credited = true
        if opening.prize == nil {
          notice = AppNotice(context: L("Reward collected", "Recompensa recebida"),
                             detail: L("Update the app to view it.", "Atualize o app para ver o item."), reward: true)
          finishChest(opening)
        }
        if opening.attempt.dismissed {
          openings[opening.id] = nil
          saveOpenings()
        }
        if preview.item.hasPrefix("ticket") {
          do { try await update("state", ["reviewPreview": true]) }
          catch { if token == session { report(error, context: L("Refresh your wallet", "Atualize a carteira")) } }
        }
      } catch {
        guard session == token else { return }
        if (error as? ServerError)?.error == "chest_unavailable" {
          openings[opening.id] = nil
          if showChest === opening { presentNextOpening() }
          saveOpenings()
          report(error, context: L("This chest is no longer available.", "Este baú já foi aberto."))
          await refresh()
        } else if opening.attempt.dismissed {
          report(error, context: L("Couldn't sync reward. We'll retry.", "Falha ao sincronizar o prêmio. Vamos tentar de novo."))
        } else {
          opening.failure = error.localizedDescription
        }
      }
    }
  }

  func useItem(_ item: String, requestID: String, ticketIds: [String] = [], habitIds: [String] = [],
               expectedCentiseconds: Int? = nil) async throws {
    var fields: [String: Any] = ["item": item, "requestId": requestID,
                                 "ticketIds": ticketIds, "habitIds": habitIds]
    if let expectedCentiseconds { fields["expectedCentiseconds"] = expectedCentiseconds }
    guard let previous = game, let count = previous.inventory[item], count > 0 else {
      // A sync after a lost reply can already reflect the last unit spent.
      // Let the server check this request's receipt before rejecting the retry.
      try await update("modifier", fields)
      return
    }
    var preview = previous
    preview.inventory[item] = count == 1 ? nil : count - 1
    if item.hasPrefix("next") { preview.nextBonus = Int(item.dropFirst(4)) }
    if item == "forgeLegend" || item == "forgeGold" {
      preview.forge = item == "forgeLegend" ? "legend" : "gold"
      preview.forgeUntil = now.addingTimeInterval(86_400)
    }
    game = preview
    do {
      try await update("modifier", fields)
    } catch {
      if game == preview { game = previous }
      Task { await refreshGame(showLoading: false) }
      throw error
    }
  }
}
