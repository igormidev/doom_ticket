import Foundation

#if os(macOS)
  let platform = "mac"
#else
  let platform = "ios"
#endif

var portuguese: Bool {
  let code =
    UserDefaults.standard.string(forKey: "language") ?? Locale.preferredLanguages.first ?? "en"
  return code.hasPrefix("pt")
}
func L(_ en: String, _ pt: String) -> String { portuguese ? pt : en }
func duration(_ seconds: Int) -> String {
  let n = max(0, seconds)
  if n < 60 { return "\(n)s" }
  return "\(n/60) min" + (n % 60 > 0 ? " \(n%60)s" : "")
}
func clockText(_ seconds: TimeInterval) -> String {
  let n = max(0, Int(ceil(seconds)))
  return (n >= 3600 ? "\(n/3600):" : "") + String(format: "%02d:%02d", n / 60 % 60, n % 60)
}

struct DailyBonus: Decodable, Identifiable {
  let day: String
  let previousCentiseconds, earnedCentiseconds, balanceCentiseconds: Int
  var id: String { day }
}

// A cancelled URL load isn't always bridged as Swift's CancellationError.
func isCancelledRequest(_ error: Error) -> Bool {
  if error is CancellationError { return true }
  let ns = error as NSError
  return (ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled)
    || (ns.domain == NSCocoaErrorDomain && ns.code == NSUserCancelledError)
}

struct Snapshot: Decodable {
  let userId: String
  var apiId: String
  let timezone: String
  var email: String
  var agentKey: String?
  var pendingCount: Int?
  var pendingPlans: Int?
  let now: Date
  let desktopAt: Date?
  var agentReviewerAt: Date?
  func hasPhotoReviewer(at date: Date) -> Bool {
    let latest = max(desktopAt ?? .distantPast, agentReviewerAt ?? .distantPast)
    return date.timeIntervalSince(latest) < 86400
  }
  var tasks: [Goal]
  let tickets: [Ticket]
  let reviews: [Review]
  var events: [Entry]
  var bonus: DailyBonus?
  // A separate history request can finish after local midnight. Keep its
  // cutoff independent of the clock used to calculate ticket lifetimes.
  var historyAsOf: Date?
  var analyticsNow: Date { historyAsOf ?? now }
  func goal(_ id: String) -> Goal? { tasks.first { $0.id == id } }
  var available: [Ticket] { available(at: now) }
  func available(at date: Date) -> [Ticket] {
    tickets.filter { $0.usedAt == nil && ($0.validUntil ?? .distantFuture) > date }
  }
  func active(at date: Date) -> Ticket? {
    tickets.first { $0.usedOn == platform && ($0.expiresAt ?? .distantPast) > date }
  }
}
func rewardText(_ reward: Int, per unit: Int) -> String {
  duration(reward) + (unit > 0 ? " / \(duration(unit))" : "")
}

struct HabitDay: Decodable, Identifiable {
  let day: String
  let completions, done, progressSeconds: Int
  let started: Bool
  var id: String { day }
}

struct Goal: Decodable, Identifiable {
  let id, title, description, kind, question: String
  let rewardSeconds, unitSeconds, dailyLimit, goalSeconds: Int
  var done: Int
  let progressSeconds: Int?
  var weekdays: [Int]?
  var period: String?
  var quota, periodDone: Int?
  var dailyQuota, weeklyQuota, monthlyQuota: Int?
  var dailyDone, weeklyDone, monthlyDone, remaining: Int?
  var quotaUnit: String?
  var canRecord: Bool?
  var availableToday, carried, quotaRest: Bool?
  var createdDay, historyDay: String?
  var hasHistory: Bool?
  var history: [HabitDay]?
  let latitude, longitude, radius: Double?
  let apps: [String: [String]]
  struct Change: Decodable {
    let rewardSeconds: Int
    let unitSeconds: Int?
    let at: Date
  }
  let pending: Change?
  let startedAt: Date?
  var dailyTarget, dailyTargetProgress: Int?
  var icon: String?
  var streakPercent, streakDays: Int?
  var shields: Int?
  var complete: Bool {
    if let dailyQuota, dailyQuota > 0, (dailyDone ?? 0) >= dailyQuota { return true }
    return dailyLimit > 0 && done >= dailyLimit && canRecord != true
  }
  var timed: Bool { unitSeconds > 0 }
  var reward: String { rewardText(rewardSeconds, per: unitSeconds) }

  func increasesRate(reward: Int, unit: Int) -> Bool {
    timed ? reward * unitSeconds > rewardSeconds * unit : reward > rewardSeconds
  }
  var progress: String {
    if timed { return "\(duration(done)) / \(duration(dailyLimit))" }
    if dailyLimit == 0 {
      let count = dailyDone ?? 0
      return count == 1 ? L("1 completion", "1 conclusão") : L("\(count) completions", "\(count) conclusões")
    }
    return "\(done) / \(dailyLimit)" + (dailyLimit == 1 ? L(" ticket", " bilhete") : L(" tickets", " bilhetes"))
  }
}
struct Ticket: Decodable, Identifiable {
  let id, taskId, platform: String
  var taskTitle: String?
  let seconds: Int
  let earnedAt: Date
  let usedAt, expiresAt: Date?
  let usedOn, target: String?
  let targets: [String: Int]?
  var isAmethyst: Bool?
  var centiseconds: Int?
  var validUntil: Date?
  var paused: Bool?
  var canResume: Bool { paused == true && seconds > 0 }
  var originTitle: String {
    switch taskId {
    case "forge": return L("Forged ticket", "Bilhete forjado")
    case "drop": return L("Chest reward", "Recompensa de baú")
    default: return taskTitle ?? "Doom Ticket"
    }
  }
}
struct Review: Decodable, Identifiable {
  let id, taskId, kind, platform, status: String
  let createdAt: Date
  let message, logPath, model: String?
  let seconds: Int?
  var title: String?
  var hasImage: Bool?
  var completedAt: Date?

  var hasPhoto: Bool {
    (kind == "photo" || (kind == "planner" && hasImage == true))
      && ["pending", "running", "error"].contains(status)
  }
}
struct Entry: Decodable, Identifiable {
  let id, taskId, ticketId, platform, kind: String
  let at: Date
  let seconds: Int
  var taskTitle: String?
}
struct TokenReply: Decodable { let token: String }

struct Lease: Decodable {
  let reviewId, lease, image: String?
  let title, description, question: String?
  var kind, evidence: String?
  var seconds: Int?
  var taskId: String?
}
struct Empty: Decodable {}
struct Problem: LocalizedError {
  let text: String
  init(_ text: String) { self.text = text }
  var errorDescription: String? { text }
}
struct ServerError: Decodable, LocalizedError {
  let error: String
  var errorDescription: String? {
    switch error {
    case "daily_limit", "limit_reached": return L("Daily limit reached.", "Limite diário atingido.")
    case "outside", "outside_place":
      return L("You're outside the selected area.", "Você está fora da área selecionada.")
    case "visit_active":
      return L("End the visit to change the location.", "Encerre a visita para mudar o local.")
    case "unknown_task":
      return L("This task no longer exists.", "Esta tarefa já foi excluída.")
    case "invalid_weekdays", "invalid_dates", "invalid_monthDays", "invalid_schedule",
      "invalid_day":
      return L("Choose valid days from today onward.", "Escolha dias válidos a partir de hoje.")
    case "invalid_dueDays", "invalid_dueTime", "invalid_deadline":
      return L("Set a deadline after the start.", "O prazo precisa ser posterior ao início.")
    case "invalid_title", "invalid_description":
      return L("Check the title and description.", "Confira o título e a descrição.")
    case "invalid_question":
      return L("Check the review criteria.", "Confira o critério de validação.")
    case "invalid_minutes":
      return L("Enter 1 to 1440 whole minutes.", "Informe de 1 a 1440 minutos inteiros.")
    case "invalid_image":
      return L("Attach a valid image.", "Anexe uma imagem válida.")
    case "evidence_required":
      return L("Include text or an image.", "Inclua um texto ou uma imagem.")
    case "invalid_evidence":
      return L("Check your proof of completion.", "Confira o comprovante enviado.")
    case "reward_used":
      return L("This reward has already been used. Completion can't be undone.",
        "Você já usou essa recompensa. A conclusão não pode ser desfeita.")
    case "invalid_quota", "invalid_period", "invalid_dailyQuota", "invalid_weeklyQuota", "invalid_monthlyQuota":
      return L("Check the target and period.", "Confira a meta e o período.")
    case "invalid_dailyLimit":
      return L("Check the daily reward limit.", "Confira o limite diário de recompensa.")
    case "invalid_seconds":
      return L("Check the duration.", "Confira a duração.")
    case "period_limit":
      return L("You’ve reached this period’s goal.", "Você já atingiu a meta do período.")
    case "not_scheduled":
      return L("This habit isn't due today.", "Este hábito não está previsto para hoje.")
    case "review_pending":
      return L("Waiting for your review.", "Aguarde o resultado da análise.")
    case "expired", "already_closed":
      return L("This task has already ended.", "Esta tarefa já foi encerrada.")
    case "unknown_item":
      return L("Refresh to see the latest tasks.", "Atualize para ver as tarefas atuais.")
    case "not_started":
      return L("This hasn’t started yet.", "Ainda não começou.")
    case "invalid_email": return L("Enter a valid email address.", "Informe um e-mail válido.")
    case "invalid_password": return L("Choose a longer password.", "Use uma senha mais longa.")
    case "invalid_credentials":
      return L("Check your email and password.", "Confira o e-mail e a senha.")
    case "email_in_use":
      return L("This email already has an account.", "Já existe uma conta com esse e-mail.")
    case "too_many_attempts":
      return L(
        "Too many attempts. Wait a little and try again.",
        "Muitas tentativas. Aguarde um pouco antes de tentar novamente.")
    case "desktop_required":
      return L("Open Doom Ticket on your Mac or have your agent check the queue.", "Abra o Doom Ticket no Mac ou peça ao agente para consultar a fila.")
    case "timer_ended", "wrong_platform":
      return L("This timer has already ended or is running on another device.",
               "O timer já terminou ou está em outro dispositivo.")
    case "expired_ticket", "unknown_ticket", "already_used":
      return L("This ticket has expired or was already used.", "Este bilhete venceu ou já foi usado.")
    case "bonus_pending":
      return L("A multiplier is already set for tomorrow.", "Já há um multiplicador para amanhã.")
    case "bonus_empty":
      return L("Collect some bonus time first.", "Acumule tempo bônus primeiro.")
    case "forge_active":
      return L("A forge upgrade is already active.", "Você já tem uma melhoria de forja ativa.")
    case "forge_changed":
      return L("The forge changed. Check the new total.", "A forja mudou. Confira o novo total.")
    case "streak_too_high":
      return L("Boost a habit with a lower streak first.", "Aumente uma ofensiva menor primeiro.")
    case "chest_unavailable":
      return L("This chest is no longer available.", "Este baú já não está disponível.")
    case "item_unavailable", "invalid_modifier":
      return L("This modifier is no longer available.", "Este modificador já não está disponível.")
    case "invalid_selection", "bonus_not_allowed", "invalid_duration":
      return L("Check your selection and try again.", "Confira a seleção e tente novamente.")
    case "bonus_minimum":
      return L("Save at least 1 minute of bonus time before using it.",
        "Junte pelo menos 1 minuto de tempo bônus para usar este bilhete.")
    case "bonus_changed":
      return L("Your bonus balance changed. Refresh and select it again.",
        "Seu saldo de bônus mudou. Atualize e selecione o bilhete novamente.")
    case "invalid_icon":
      return L("Choose an icon from the list.", "Escolha um ícone da lista.")
    case "active_ticket": return L("A ticket is already active.", "Um bilhete já está em uso.")
    case "unauthorized": return L("Sign in again.", "Entre novamente.")
    default:
      return L("Request failed", "Falha na solicitação")
        + " (\(error.replacingOccurrences(of: "_", with: " ")))."
    }
  }
}

enum API {
  #if WALLET_HOST && targetEnvironment(simulator)
    static let base: String = {
      if let value = ProcessInfo.processInfo.environment["DOOM_TEST_PORT"], let port = UInt16(value) {
        return "http://127.0.0.1:\(port)/v1/"
      }
      return "https://doomticket.serverpod.space/v1/"
    }()
  #else
    static let base = "https://doomticket.serverpod.space/v1/"
  #endif
  static func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
    let decoder = JSONDecoder()
    let precise = ISO8601DateFormatter()
    precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let simple = ISO8601DateFormatter()
    decoder.dateDecodingStrategy = .custom { d in
      let raw = try d.singleValueContainer().decode(String.self)
      guard let date = precise.date(from: raw) ?? simple.date(from: raw) else {
        throw Problem("ISO 8601")
      }
      return date
    }
    return try decoder.decode(type, from: data)
  }

  static func post<T: Decodable>(
    _ action: String, _ body: [String: Any] = [:], token: String? = nil,
    timeout: TimeInterval = 40, session: URLSession = .shared
  ) async throws -> T {
    var fields = body
    fields["platform"] = platform
    var request = URLRequest(
      url: URL(string: base + action)!, cachePolicy: .reloadIgnoringLocalCacheData,
      timeoutInterval: timeout)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    request.httpBody = try JSONSerialization.data(withJSONObject: fields)
    let (data, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
      if let failure = try? decode(ServerError.self, data) { throw failure }
      throw Problem(L("Server unavailable. Try again.", "Servidor indisponível. Tente outra vez."))
    }
    return try decode(T.self, data)
  }
}
