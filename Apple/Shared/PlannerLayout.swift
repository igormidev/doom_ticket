import Foundation

struct PlannerSchedule: Decodable, Sendable {
  let mode: String
  let weekdays, monthDays: [Int]?
  let dates: [String]?

  var recurring: Bool { mode != "dates" || (dates?.count ?? 0) > 1 }
}

struct PlannerItem: Decodable, Sendable, Identifiable {
  let id, seriesId, title, description: String
  let createdAt, start: Date
  let deadline, expiresAt, end: Date?
  let status: String
  let schedule: PlannerSchedule
  let carry: String
  let dueDays: Int?
  let dueTime: String?
  let stopped: Bool
  let question: String
  let rewardSeconds, unitSeconds: Int
  let minutes: Int?
  let awardedSeconds: Int
  let reviewStatus, reviewMessage, reviewId: String?

  var pending: Bool { status == "open" || status == "scheduled" }
  var reviewing: Bool { status == "reviewing" }
  var timed: Bool { unitSeconds == 60 }
}

struct PlannerEvidence: Equatable {
  var text = ""
  var image: Data?
  var minutes = ""
  var note: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
  var durationMinutes: Int? {
    guard minutes.allSatisfy(\.isNumber), let value = Int(minutes), (1...1440).contains(value)
    else { return nil }
    return value
  }
  func valid(for item: PlannerItem) -> Bool {
    guard item.status == "open", text.utf16.count <= 2048 else { return false }
    let attached = image?.isEmpty == false
    return (attached || !note.isEmpty) && (!item.timed || durationMinutes != nil)
  }

  func fields(for item: PlannerItem) -> [String: Any]? {
    guard valid(for: item) else { return nil }
    var fields: [String: Any] = ["id": item.id, "status": "completed"]
    if !note.isEmpty { fields["evidence"] = note }
    if let image, !image.isEmpty { fields["image"] = image.base64EncodedString() }
    if item.timed, let durationMinutes { fields["minutes"] = durationMinutes }
    return fields
  }
}

struct PlannerWindow: Decodable, Sendable {
  let timezone, today: String
  let now: Date
  let items: [PlannerItem]
  let nextCursor: String?
}

struct PlannerResult: Decodable, Sendable {
  let item: PlannerItem
}

struct PlannerCalendar: Sendable {
  let calendar: Calendar

  init(zone: String, locale: Locale = .current) {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: zone) ?? .gmt
    cal.locale = locale
    cal.firstWeekday = 2
    calendar = cal
  }

  func day(_ date: Date) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }

  func date(_ day: String) -> Date? {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3,
      let date = calendar.date(
        from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
      self.day(date) == day
    else { return nil }
    return calendar.startOfDay(for: date)
  }

  func adding(_ days: Int, to date: Date) -> Date {
    calendar.startOfDay(for: calendar.date(byAdding: .day, value: days, to: date) ?? date)
  }

  func distance(from start: Date, to end: Date) -> Int {
    calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: start),
      to: calendar.startOfDay(for: end)
    ).day ?? 0
  }
}

/// A column is a calendar day in the account's time zone, not a fixed number
/// of seconds. Split at local noon to keep it centered even across DST changes.
struct PlannerAxis: Sendable {
  static let count = 13
  static let middle = 6
  let days: [Date]
  private let noons: [Date]
  let end: Date

  init(center: Date, calendar: PlannerCalendar) {
    days = (-Self.middle...Self.middle).map { calendar.adding($0, to: center) }
    noons = days.map { day in
      calendar.calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)
        ?? day.addingTimeInterval(43200)
    }
    end = calendar.adding(Self.middle + 1, to: center)
  }

  /// Fractional column, clipped to the thirteen-day window.
  func position(_ date: Date) -> Double {
    guard date > days[0] else { return 0 }
    guard date < end else { return Double(Self.count) }
    var lo = 0
    var hi = Self.count
    while lo + 1 < hi {
      let mid = (lo + hi) / 2
      if days[mid] <= date { lo = mid } else { hi = mid }
    }
    let noon = noons[lo]
    let afternoon = date >= noon
    let start = afternoon ? noon : days[lo]
    let finish = afternoon ? (hi == Self.count ? end : days[hi]) : noon
    return Double(lo) + (afternoon ? 0.5 : 0)
      + 0.5 * date.timeIntervalSince(start) / max(1, finish.timeIntervalSince(start))
  }
}

struct PlannerLayout: Sendable {
  struct Bar: Identifiable, Sendable {
    var id: String { item.id }
    let item: PlannerItem
    let start, end, tail: Double
    let continues: Bool
  }

  struct Lane: Sendable {
    var bars = [Bar]()
    var oldestOpen: Date?
  }

  let axis: PlannerAxis
  let width: Double
  let now: Double?
  let lanes: [Lane]

  init(items: [PlannerItem], axis: PlannerAxis, now: Date, dayWidth: Double) {
    self.axis = axis
    let width = dayWidth * Double(PlannerAxis.count)
    self.width = width
    self.now = now >= axis.days[0] && now < axis.end ? axis.position(now) * dayWidth : nil
    let sorted = items.sorted { a, b in
      if a.start != b.start { return a.start < b.start }
      if a.pending != b.pending { return a.pending }
      let aEnd = a.end ?? a.deadline ?? .distantFuture
      let bEnd = b.end ?? b.deadline ?? .distantFuture
      if aEnd != bEnd { return aEnd > bEnd }
      return a.id < b.id
    }
    var lanes = [Lane]()
    // Keep the earliest available lane at the root. Interval partitioning
    // allocates a new lane only when every existing one is occupied.
    var heap = [Int]()
    for item in sorted {
      // Removing a future occurrence records the decision before its start.
      // Keep its marker at the scheduled date so it can still be restored.
      let finish = max(item.start, item.end ?? now)
      let through = item.pending ? max(finish, item.deadline ?? finish) : finish
      if item.start >= axis.end || through < axis.days[0] { continue }
      let x = axis.position(item.start) * dayWidth
      let firstWord = item.title.prefix { !$0.isWhitespace }.count
      let minimum = min(dayWidth * 0.84, Double(max(72, 32 + firstWord * 9)))
      let start = min(x, max(0, width - minimum))
      let end =
        finish < axis.days[0]
        ? 0 : min(width, max(start + minimum, axis.position(finish) * dayWidth))
      let tail = max(end, axis.position(through) * dayWidth)
      let bar = Bar(
        item: item, start: start, end: end, tail: tail,
        continues: item.pending && through > axis.end)

      if let first = heap.first, lanes[first].bars.last!.tail + 5 <= start {
        lanes[first].bars.append(bar)
      } else {
        let index = lanes.count
        lanes.append(Lane(bars: [bar]))
        heap.append(index)
        var indexInHeap = heap.count - 1
        while indexInHeap > 0 {
          let parent = (indexInHeap - 1) / 2
          guard lanes[heap[parent]].bars.last!.tail > tail else { break }
          heap.swapAt(parent, indexInHeap)
          indexInHeap = parent
        }
        if item.status == "open" { lanes[index].oldestOpen = item.start }
        continue
      }
      let lane = heap[0]
      if item.status == "open", lanes[lane].oldestOpen == nil {
        lanes[lane].oldestOpen = item.start
      }
      var parent = 0
      while parent * 2 + 1 < heap.count {
        var child = parent * 2 + 1
        if child + 1 < heap.count,
          lanes[heap[child + 1]].bars.last!.tail < lanes[heap[child]].bars.last!.tail
        {
          child += 1
        }
        if lanes[heap[child]].bars.last!.tail >= tail { break }
        heap.swapAt(child, parent)
        parent = child
      }
    }
    // All active intervals overlap at now. Moving entire lanes keeps their
    // non-overlapping past and future neighbors intact.
    self.lanes = lanes.sorted {
      ($0.oldestOpen ?? .distantFuture) < ($1.oldestOpen ?? .distantFuture)
    }
  }
}
