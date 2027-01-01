import Foundation

enum Prize: String, Identifiable, CaseIterable {
  case boost1, boost2, boost3, boost5
  case shieldBronze, shieldSilver, shieldGold, shieldDiamond
  case next2, next3, next5
  case ticket3, ticket5, ticket10, ticket15, ticket30
  case forgeGold, forgeLegend
  case current150, current200, current300
  case convert
  case extend1x48, extend3x48, extend1x168, extend3x168

  var id: String { rawValue }

  enum Effect: Equatable {
    case boost(Int), shield(Int), allShields(Int), next(Int), ticket(Int), forge(String)
    case current(Int), convert, extend(count: Int, hours: Int)
  }
  var effect: Effect {
    switch self {
    case .boost1: .boost(1)
    case .boost2: .boost(2)
    case .boost3: .boost(3)
    case .boost5: .boost(5)
    case .shieldBronze: .shield(1)
    case .shieldSilver: .shield(3)
    case .shieldGold: .allShields(1)
    case .shieldDiamond: .allShields(2)
    case .next2: .next(2)
    case .next3: .next(3)
    case .next5: .next(5)
    case .ticket3: .ticket(3)
    case .ticket5: .ticket(5)
    case .ticket10: .ticket(10)
    case .ticket15: .ticket(15)
    case .ticket30: .ticket(30)
    case .forgeGold: .forge("gold")
    case .forgeLegend: .forge("legend")
    case .current150: .current(150)
    case .current200: .current(200)
    case .current300: .current(300)
    case .convert: .convert
    case .extend1x48: .extend(count: 1, hours: 48)
    case .extend3x48: .extend(count: 3, hours: 48)
    case .extend1x168: .extend(count: 1, hours: 168)
    case .extend3x168: .extend(count: 3, hours: 168)
    }
  }

  var title: String {
    switch effect {
    case .boost(let points): L("Streak +\(points)%", "Ofensiva +\(points)%")
    case .shield(1): L("Bronze shield", "Escudo de bronze")
    case .shield: L("Silver shield", "Escudo de prata")
    case .allShields(1): L("Gold shield", "Escudo de ouro")
    case .allShields: L("Diamond shield", "Escudo de diamante")
    case .next(let factor): L("Next bonus ×\(factor)", "Próximo bônus ×\(factor)")
    case .ticket(let minutes): L("\(minutes)-minute ticket", "Bilhete de \(minutes) min")
    case .forge("gold"): L("Golden forge", "Forja dourada")
    case .forge: L("Legendary forge", "Forja lendária")
    case .current(150): L("Bonus +50%", "Bônus +50%")
    case .current(let percent): L("Bonus ×\(percent/100)", "Bônus ×\(percent/100)")
    case .convert: L("Conversion", "Conversão")
    case .extend(let count, let hours):
      L(
        "\(count) ticket\(count > 1 ? "s" : "") +\(hours == 48 ? "48h" : "7 days")",
        "\(count) bilhete\(count > 1 ? "s" : "") +\(hours == 48 ? "48h" : "7 dias")")
    }
  }

  var detail: String {
    switch effect {
    case .boost(let points):
      return L(
        "Add \(points)% to one streak. You can go beyond 21%. Choose a habit within 5 percentage points of your lowest streak.",
        "Some \(points)% à ofensiva de um hábito, mesmo acima de 21%. Escolha um hábito até 5 pontos percentuais acima da sua menor ofensiva."
      )
    case .shield, .allShields:
      let action: String
      switch self {
      case .shieldBronze: action = L("Protect one habit.", "Proteja um hábito.")
      case .shieldSilver: action = L("Protect three habits.", "Proteja três hábitos.")
      case .shieldGold: action = L("Give every habit one shield.", "Dê um escudo a cada hábito.")
      default: action = L("Give every habit two shields.", "Dê dois escudos a cada hábito.")
      }
      return action
        + L(
          " Shields stack. If you miss a day, a shield breaks to save your streak.",
          " Os escudos se acumulam. Se você perder um dia, um escudo se quebra para salvar a ofensiva."
        )
    case .next(let factor):
      return L(
        "Tomorrow, when the new day begins, you'll earn \(factor) times your streak bonus. This won't change your current balance.",
        "Amanhã, na virada do dia, você receberá \(factor) vezes o bônus das suas ofensivas. O saldo atual continua igual."
      )
    case .ticket:
      return L(
        "Already in Tickets. Use it within 48 hours.", "Já está em Bilhetes. Use em até 48 horas.")
    case .forge("gold"):
      return L(
        "For 24 hours, merge tickets without losing time.",
        "Durante 24 horas, junte bilhetes sem perder tempo.")
    case .forge:
      return L(
        "For 24 hours, the forge adds back as extra time what it would normally subtract.",
        "Durante 24 horas, a forja dá como tempo extra o que normalmente descontaria.")
    case .current:
      return L(
        "Increase your available Amethyst balance immediately.",
        "Aumente agora o saldo disponível no bilhete Ametista.")
    case .convert:
      return L(
        "Move all the time from one ticket to Amethyst. The original ticket is consumed. Bonus time never expires.",
        "Transfira todo o tempo de um bilhete para a Ametista. O bilhete original será consumido. O tempo bônus nunca expira."
      )
    case .extend(let count, let hours):
      let span = hours == 48 ? "48 h" : L("7 days", "7 dias")
      return count == 1
        ? L(
          "Extend the expiration date of one ticket by \(span).",
          "Estenda a validade de um bilhete em \(span).")
        : L(
          "Extend the expiration date of three tickets by \(span) each.",
          "Estenda a validade de três bilhetes em \(span) cada.")
    }
  }

  var targetLimit: Int {
    switch effect {
    case .boost, .convert: 1
    case .extend(let count, _), .shield(let count): count
    default: 0
    }
  }

  func permits(streak: Int, lowest: Int) -> Bool {
    if case .boost = effect { return streak <= lowest + 5 }
    return true
  }

  func projectedBalance(_ balance: Int, seconds: Int) -> Int {
    switch effect {
    case .current(let percent): (balance * percent + 50) / 100
    case .convert: balance + seconds * 100
    default: balance
    }
  }
}

enum PrizeTab: String, CaseIterable {
  case objectives, modifiers

  // Returning to the window must acknowledge the same version even when
  // the newest award arrived during a passive background refresh.
  func readableVersion(_ version: Int?, onPage: Bool, active: Bool, visible: Bool, covered: Bool) -> Int? {
    self == .modifiers && onPage && active && visible && !covered ? version : nil
  }

  var title: String {
    self == .objectives ? L("Objectives", "Objetivos") : L("Modifiers", "Modificadores")
  }

  static func preferred(chests: Int, unseen: Int, last: Self) -> Self {
    if chests > 0 { return .objectives }
    if unseen > 0 { return .modifiers }
    return last
  }
}

extension Objective {
  var nextStage: Milestone? { stages.first { value < $0.target } }

  var title: String {
    switch id {
    case "free": L("Daily chest", "Baú diário")
    case "habitDone": L("A little variety", "Um pouco de cada")
    case "habitGoal": L("On target", "Na mira")
    case "habitLimit": L("Full speed", "Ritmo máximo")
    case "habitRepeat": L("One more step", "Mais um passo")
    case "habitTime": L("Time well spent", "Tempo bem usado")
    case "login": L("Show up", "Presença marcada")
    case "streak": L("Keep the spark", "Chama acesa")
    case "streak2": L("Twin flames", "Chama dupla")
    case "streak3": L("Blazing trio", "Trio em chamas")
    case "forge": L("At the anvil", "Na bigorna")
    case "gold": L("Goldsmith", "Ourives")
    case "legend": L("Living legend", "Lenda viva")
    case "merge": L("Big batch", "Fusão em massa")
    case "pair30": L("Double diamond", "Diamante duplo")
    case "habits": L("Building blocks", "Criando rotina")
    case "plans": L("Planner", "Planejamento")
    case "place": L("Out and about", "Pé na estrada")
    case "photo": L("Snapshot", "Um clique")
    case "video": L("Action!", "Em cena")
    case "usage": L("Time online", "Tempo de tela")
    case "insights": L("Take stock", "De olho nos dados")
    case "blocked": L("Focus mode", "Foco total")
    case "opened": L("Treasure hunter", "Caça ao tesouro")
    case "shields": L("Safety first", "Proteção extra")
    case "shields2": L("Double guard", "Guarda dupla")
    case "shields3": L("Fortress", "Fortaleza")
    case "boost": L("Momentum", "Embalando")
    case "boost5": L("Power surge", "Força máxima")
    case "next5": L("High five", "Toque de mestre")
    case "extend": L("More time", "Tempo de sobra")
    case "planDays": L("Plan ahead", "Dia após dia")
    default: L("Challenge", "Desafio")
    }
  }

  func requirement(_ n: Int) -> String {
    let plural = n == 1 ? "" : "s"
    let times = n == 1 ? L("once", "uma vez") : L("\(n) times", "\(n) vezes")
    switch id {
    case "free":
      return L(
        "Open the app each day for a free chest.", "Abra o app todo dia para ganhar um baú grátis.")
    case "habitDone":
      return L("Log \(n) different habit\(plural) today.", "Registre \(n) hábito\(plural) hoje.")
    case "habitGoal":
      return L(
        "Reach \(n) habit target\(plural) today.", "Bata \(n) meta\(plural) de hábitos hoje.")
    case "habitLimit":
      return L(
        "Reach the limit for \(n) habit\(plural) today.",
        "Atinja o limite de \(n) hábito\(plural) hoje.")
    case "habitRepeat": return L("Log habits \(times) today.", "Registre hábitos \(times) hoje.")
    case "habitTime":
      return L("Spend \(n) min on habits today.", "Pratique hábitos por \(n) min hoje.")
    case "login": return L("Open the app \(n) days in a row.", "Abra o app por \(n) dias seguidos.")
    case "streak": return L("Reach a \(n)% streak.", "Alcance uma ofensiva de \(n)%.")
    case "streak2", "streak3":
      let count = id == "streak2" ? 2 : 3
      return L(
        "Reach \(n)% on \(count) habits at once.",
        "Chegue a \(n)% em \(count) hábitos ao mesmo tempo.")
    case "forge": return L("Use the forge \(times).", "Use a forja \(times).")
    case "gold": return L("Use the golden forge \(times).", "Use a forja dourada \(times).")
    case "legend": return L("Use the legendary forge \(times).", "Use a forja lendária \(times).")
    case "merge": return L("Merge \(n) tickets at once.", "Junte \(n) bilhetes de uma vez.")
    case "pair30":
      return L(
        "Merge two 30-minute tickets together.", "Use dois bilhetes de 30 min na mesma fusão.")
    case "habits": return L("Create \(n) habit\(plural).", "Crie \(n) hábito\(plural).")
    case "plans": return L("Create \(n) task\(plural).", "Crie \(n) tarefa\(plural).")
    case "place": return L("Create a place habit.", "Crie um hábito de ir a um local.")
    case "photo": return L("Create a photo habit.", "Crie um hábito com foto.")
    case "video": return L("Create a video habit.", "Crie um hábito com vídeo.")
    case "usage": return L("Create an app usage habit.", "Crie um hábito de usar um app.")
    case "insights": return L("Visit Insights in Settings.", "Veja suas análises em Ajustes.")
    case "blocked":
      return L("Add \(n) apps to your block list.", "Adicione \(n) apps à lista de bloqueio.")
    case "opened": return L("Open \(n) chest\(plural).", "Abra \(n) \(n == 1 ? "baú" : "baús").")
    case "shields": return L("Give one habit \(n) shields.", "Acumule \(n) escudos em um hábito.")
    case "shields2", "shields3":
      let count = id == "shields2" ? 2 : 3
      return L(
        "Give \(count) habits \(n) shields each.",
        "Tenha \(n) escudos em cada um de \(count) hábitos.")
    case "boost":
      return L("Use a streak booster \(times).", "Use um aumentador de ofensiva \(times).")
    case "boost5": return L("Use a +5% streak booster.", "Use um aumentador de ofensiva de 5%.")
    case "next5": return L("Multiply your next bonus by five.", "Quintuplique o próximo bônus.")
    case "extend":
      return L("Extend the life of \(n) tickets.", "Prolongue a validade de \(n) bilhetes.")
    case "planDays":
      return L("Create a task \(n) days in a row.", "Crie uma tarefa por \(n) dias seguidos.")
    default: return L("Reach \(n) steps.", "Conclua \(n) etapas.")
    }
  }
}

/// A stage occupies one equally sized segment, even when its target is much
/// further away. Interpolate within that segment as work is recorded.
struct RewardScale {
  let stops: [Int]
  var positions: [Double] { stops.indices.map { Double($0 + 1) / Double(stops.count) } }
  func progress(_ value: Int) -> Double {
    var prior = 0
    for (index, limit) in stops.enumerated() {
      if value < limit {
        let partial = Double(max(0, value - prior)) / Double(max(1, limit - prior))
        return (Double(index) + partial) / Double(stops.count)
      }
      prior = limit
    }
    return stops.isEmpty ? 0 : 1
  }
}

struct DailyTrail {
  enum Status { case rest, empty, started, goal, complete, limit }
  let status: Status
  let current, cap: Int
  let stops: [(kind: String, amount: Int)]

  // Convert the reward budget into activity. Never round down a partial second.
  static func activityLimit(limit: Int, unit: Int, reward: Int) -> Int {
    let rate = max(1, reward)
    return (limit * unit + rate - 1) / rate
  }

  init(_ habit: Goal) {
    let target = habit.dailyTarget ?? 0
    if habit.timed {
      cap = Self.activityLimit(limit: habit.dailyLimit, unit: habit.unitSeconds, reward: habit.rewardSeconds)
      current = habit.dailyTargetProgress ?? habit.progressSeconds ?? 0
    } else {
      let quota = habit.dailyQuota ?? 0
      cap = quota > 0 ? quota : habit.dailyLimit
      current = habit.dailyTargetProgress ?? habit.dailyDone ?? habit.done
    }
    var thresholds: [(String, Int)] = []
    if target > 0 { thresholds.append(("goal", target)) }
    if cap > 0 && cap != target { thresholds.append(("limit", cap)) }
    stops = thresholds.sorted { $0.1 < $1.1 }
    // A day excluded by the schedule is not a missed goal. A goal without
    // a daily cap is the final milestone, not a partially filled day.
    if habit.quotaRest == true || (habit.availableToday == false && current == 0) {
      status = .rest
    } else if current <= 0 {
      status = .empty
    } else if cap > 0 && current >= cap {
      status = .limit
    } else if target > 0 && current >= target {
      status = cap > 0 ? .goal : .complete
    } else {
      status = .started
    }
  }
  var end: Int { stops.last?.amount ?? 1 }
  var progress: Double { min(1, max(0, Double(current) / Double(end))) }
}

/// Geometry shared by the two rails on a habit ticket. The base runs under
/// every icon. Only the visible space between adjacent icons measures work.
struct HabitRailLayout {
  let targets: [Int]
  let centers: [CGFloat]
  let start, end, cell, chestSize: CGFloat
  var flameSize: CGFloat { min(32, chestSize * 1.24) }

  init(width: CGFloat, targets: [Int], streak: Bool) {
    self.targets = targets
    let slot = min(44, max(1, width / 7)) // flame and six streak milestones
    let cell = streak ? slot : min(44, max(1, width / 3))
    self.cell = cell
    chestSize = min(26, slot * 0.64)
    start = streak ? slot / 2 : 0
    let last = max(start, width - slot / 2)
    end = last
    // Streak stages have equal widths. Daily markers use the activity scale,
    // reserving a separate hit area even for nearly identical targets.
    centers = targets.indices.map { i in
      if i == targets.count - 1 { return last }
      if streak { return last - (last - cell / 2) * CGFloat(targets.count - i - 1) / CGFloat(targets.count) }
      let x = last * CGFloat(targets[i]) / CGFloat(max(1, targets.last ?? 1))
      return min(max(x, cell * CGFloat(i + 1)), last - cell * CGFloat(targets.count - i - 1))
    }
  }

  func position(_ value: Int) -> CGFloat {
    guard value > 0 else { return start }
    var previous = 0
    var left = start == 0 ? start : start + chestSize / 2
    for (target, center) in zip(targets, centers) {
      if value == target { return center }
      if value < target {
        let fraction = CGFloat(value - previous) / CGFloat(target - previous)
        return left + fraction * (center - chestSize / 2 - left)
      }
      previous = target
      left = center + chestSize / 2
    }
    return end
  }

  /// Keep milestone labels unconditionally. Fit ordinary counts or whole
  /// time intervals into the remaining space without crowding those labels.
  func intermediateValues(timed: Bool) -> [Int] {
    guard let last = targets.last, last > 1 else { return [] }
    let spacing: CGFloat = timed ? 39 : (last <= 8 ? 16 : 25)
    let capacity = max(1, min(8, Int((end - start) / spacing)))
    let intervals = timed
      ? [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 10800, 21600, 43200]
      : [1, 2, 3, 5, 10, 20, 25, 50]
    let step = intervals.first { $0 * capacity >= last } ?? last
    var values = [Int]()
    var prior = -spacing / 2
    for amount in stride(from: step, to: last, by: step) {
      let x = position(amount)
      guard x - prior >= spacing, centers.allSatisfy({ abs($0 - x) >= spacing }) else { continue }
      values.append(amount)
      prior = x
    }
    return values
  }
}

extension Objective {
  // A remaining day is harder than another log, and a rare modifier takes
  // longer to find than a common one. Recompute after every milestone.
  func difficulty(_ target: Int, relativeToProgress: Bool) -> Double {
    let weight: Double
    switch id {
    case "free": weight = 0
    case "habitDone", "habitGoal", "habitLimit", "habitRepeat", "habitTime": weight = 0.15
    case "insights", "habits", "plans", "opened": weight = 0.5
    case "place", "photo", "usage", "video", "blocked": weight = 1
    case "streak", "forge", "login", "planDays", "merge": weight = 2
    case "streak2", "boost", "extend", "shields": weight = 3
    case "streak3", "shields2", "gold": weight = 5
    case "legend", "shields3", "pair30": weight = 8
    case "boost5", "next5": weight = 20
    default: weight = 1
    }
    let steps = relativeToProgress ? max(0, target - value) : target
    return weight * (Double(steps) + (relativeToProgress ? 0.03 * Double(target) : 0))
  }
}

struct PrizeBoard {
  struct Badge: Identifiable {
    let objective: Objective
    let stage: Milestone
    var id: String { "\(objective.id)/\(stage.target)" }
  }
  struct Card: Identifiable {
    let objective: Objective
    let pending: [Chest]
    var id: String { objective.id }
    var target: Int { pending.first?.target ?? objective.nextStage?.target ?? 1 }
  }
  struct Outstanding: Identifiable {
    let first: Chest
    let count: Int
    var id: String { first.id }
  }
  let badges: [Badge]
  let ready, upcoming: [Card]
  let outstanding: [Outstanding]

  init(_ state: GameState) {
    let objectives = state.objectives
    let live = Set(objectives.map(\.id))
    var matched = [String: [Chest]]()
    var extra = [String: [Chest]]()
    for chest in state.chests {
      if chest.habitId == nil, live.contains(chest.source),
        chest.day == nil || chest.day == state.day
      {
        matched[chest.source, default: []].append(chest)
      } else {
        // Keep previous daily challenges and every habit grant reachable
        // even after a target edit, streak reset or a new set of missions.
        let key = (chest.habitId ?? "") + "/" + chest.source
        extra[key, default: []].append(chest)
      }
    }
    outstanding = extra.values.compactMap {
      guard let first = $0.first else { return nil }
      return Outstanding(first: first, count: $0.count)
    }.sorted { ($0.first.day ?? "", $0.id) > ($1.first.day ?? "", $1.id) }

    let cards = objectives.map { Card(objective: $0, pending: matched[$0.id] ?? []) }
      .sorted {
        $0.objective.difficulty($0.target, relativeToProgress: true)
          < $1.objective.difficulty($1.target, relativeToProgress: true)
      }
    ready = cards.filter { !$0.pending.isEmpty }
    upcoming = cards.filter { $0.pending.isEmpty && $0.objective.nextStage != nil }
    badges = objectives.flatMap { objective in
      objective.stages.map { Badge(objective: objective, stage: $0) }
    }.sorted {
      $0.objective.difficulty($0.stage.target, relativeToProgress: false)
        < $1.objective.difficulty($1.stage.target, relativeToProgress: false)
    }
  }
}
