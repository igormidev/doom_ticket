import Foundation

@main struct PlannerLayoutChecks {
  static func occurrence(
    _ id: String, start: Date, end: Date? = nil, status: String = "open", deadline: Date? = nil,
    expiresAt: Date? = nil, timed: Bool = false
  ) -> PlannerItem {
    PlannerItem(
      id: id, seriesId: id, title: "Read a chapter", description: "Finish chapter one",
      createdAt: start, start: start, deadline: deadline, expiresAt: expiresAt ?? deadline,
      end: end,
      status: status,
      schedule: PlannerSchedule(mode: "daily", weekdays: nil, monthDays: nil, dates: nil),
      carry: "stack", dueDays: nil, dueTime: nil, stopped: false,
      question: "Is the chapter summary accurate?", rewardSeconds: timed ? 20 : 300,
      unitSeconds: timed ? 60 : 0, minutes: nil, awardedSeconds: 0,
      reviewStatus: nil, reviewMessage: nil, reviewId: nil)
  }

  static func checkEvidence() {
    let fixed = occurrence("A", start: .now)
    let timed = occurrence("B", start: .now, timed: true)
    let waiting = occurrence("C", start: .now, end: .now, status: "reviewing")
    precondition(waiting.reviewing && !waiting.pending)
    var proof = PlannerEvidence(text: " \n ")
    precondition(proof.fields(for: fixed) == nil)
    precondition(PlannerEvidence(minutes: "25").fields(for: timed) == nil)
    precondition(
      PlannerEvidence(text: " \n ", image: Data(), minutes: "25").fields(for: timed) == nil)
    proof.text = "  Some evidence  "
    precondition(proof.fields(for: timed) == nil)
    let text = proof.fields(for: fixed)!
    precondition(text["evidence"] as? String == "Some evidence")
    precondition(text["status"] as? String == "completed" && text["id"] as? String == fixed.id)
    precondition(text["image"] == nil && text["minutes"] == nil && text["verified"] == nil)
    proof.minutes = "25"
    let written = proof.fields(for: timed)!
    precondition(
      written["minutes"] as? Int == 25 && written["evidence"] as? String == "Some evidence")
    precondition(written["image"] == nil && written["verified"] == nil)
    proof.image = Data([12, 20])
    let both = proof.fields(for: timed)!
    precondition(both["minutes"] as? Int == 25 && both["evidence"] as? String == "Some evidence")
    precondition(both["image"] as? String == proof.image!.base64EncodedString())
    precondition(proof.fields(for: waiting) == nil)
    proof.text = ""
    precondition(proof.valid(for: timed) && proof.valid(for: fixed))
    precondition(proof.fields(for: fixed)!["minutes"] == nil)
    precondition(proof.fields(for: fixed)!["evidence"] == nil)
    for value in ["0", "1441", "-1", "1.5", "1,5", "", " 9", "1000000000000000000000"] {
      proof.minutes = value
      precondition(proof.fields(for: timed) == nil)
    }
    for value in ["1", "1440"] {
      proof.minutes = value
      precondition(proof.valid(for: timed))
    }
    proof.text = String(repeating: "a", count: 2049)
    precondition(!proof.valid(for: timed) && !proof.valid(for: fixed))
  }

  static func checkCalendar() {
    let pt = PlannerCalendar(zone: "America/Sao_Paulo", locale: Locale(identifier: "pt_BR"))
    let day = pt.date("2026-12-28")!
    let desktop = pt.header(day, abbreviated: false)
    precondition(
      desktop.day == "28" && desktop.weekday == "Segunda-feira" && desktop.month == "Dezembro")
    let mobile = pt.header(day, abbreviated: true)
    precondition(mobile.day == "28" && mobile.weekday == "Seg" && mobile.month == "Dez")
    let zone = PlannerCalendar(zone: "America/New_York")
    precondition(zone.date("2025-02-29") == nil)
    precondition(zone.date("2028-02-29") != nil)
    for (day, hours) in [("2026-03-08", 23), ("2026-11-01", 25)] {
      let middle = zone.date(day)!
      let axis = PlannerAxis(center: middle, calendar: zone)
      precondition(axis.days.count == 13)
      precondition(axis.days[6] == middle)
      precondition(zone.day(middle) == day)
      precondition(axis.days[7].timeIntervalSince(middle) == Double(hours) * 3600)
      precondition(zone.distance(from: axis.days[0], to: axis.end) == 13)
      for (index, date) in axis.days.enumerated() {
        precondition(axis.position(date) == Double(index))
        let noon = zone.calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)!
        precondition(axis.position(noon) == Double(index) + 0.5)
      }
    }
  }

  static func checkGeometry(axis: PlannerAxis, now: Date) {
    let due = axis.end.addingTimeInterval(3600)
    let morning = axis.days[6].addingTimeInterval(6 * 3600)
    let early = axis.days[0].addingTimeInterval(-7200)
    let items = [
      occurrence("tomorrow", start: axis.days[7], status: "scheduled"),
      occurrence("recent", start: now.addingTimeInterval(-1)),
      occurrence("complete", start: axis.days[1], end: axis.days[2], status: "completed"),
      occurrence("late", start: morning),
      occurrence("old", start: early, deadline: due),
      occurrence("failed", start: axis.days[4], end: axis.days[5], status: "failed"),
      occurrence("out", start: axis.end, status: "scheduled"),
      occurrence("past", start: early, end: early.addingTimeInterval(900), status: "dismissed"),
    ]
    let layout = PlannerLayout(items: items, axis: axis, now: now, dayWidth: 200)
    precondition(layout.now == 1300)
    precondition(layout.lanes.count == 4)
    precondition(layout.lanes[0].bars.first?.id == "old")
    precondition(layout.lanes[1].oldestOpen == morning)
    let bars = layout.lanes.flatMap(\.bars)
    precondition(bars.count == 6)
    let old = bars.first { $0.id == "old" }!
    precondition(old.start == 0 && old.end == 1300 && old.tail == layout.width && old.continues)
    let late = bars.first { $0.id == "late" }!
    precondition(
      late.start == 1250 && late.tail == late.end && late.end == layout.width && late.continues)
    let recent = bars.first { $0.id == "recent" }!
    precondition(recent.end == layout.width && recent.continues)
    let far = PlannerAxis(
      center: axis.end.addingTimeInterval(86400 * 8),
      calendar: PlannerCalendar(zone: "UTC"))
    let future = PlannerLayout(items: items, axis: far, now: now, dayWidth: 200)
    precondition(future.lanes.count == 4 && future.now == nil)
    // Pending tasks also cross future windows. A real deadline leaves only
    // a dashed trace when the current time is before the entire window.
    let forecast = PlannerLayout(
      items: [
        occurrence("ongoing", start: morning),
        occurrence("with-deadline", start: morning, deadline: far.days[4]),
        occurrence("skipped", start: far.days[7], end: now, status: "dismissed"),
      ], axis: far, now: now, dayWidth: 200)
    let next = forecast.lanes.flatMap(\.bars)
    precondition(forecast.lanes.count == 2 && next.count == 3)
    let ongoing = next.first { $0.id == "ongoing" }!
    let deadline = next.first { $0.id == "with-deadline" }!
    let skipped = next.first { $0.id == "skipped" }!
    precondition(ongoing.end == forecast.width && ongoing.continues)
    precondition(deadline.end == 0 && deadline.tail == 800 && !deadline.continues)
    precondition(skipped.start == 1400 && skipped.end > 1400 && !skipped.continues)

    let limited = PlannerLayout(
      items: [
        occurrence("day", start: morning, expiresAt: axis.days[7]),
        occurrence("replace", start: axis.days[7], status: "scheduled", expiresAt: axis.days[10]),
        occurrence("last", start: axis.days[10], status: "scheduled"),
        occurrence("explicit", start: early, deadline: axis.days[8]),
        occurrence("earlier", start: morning, deadline: due, expiresAt: axis.days[7]),
        occurrence("short", start: now, expiresAt: now.addingTimeInterval(60)),
        occurrence("done", start: early, end: axis.days[3], status: "completed", deadline: due),
      ], axis: axis, now: now, dayWidth: 200)
    let limits = Dictionary(uniqueKeysWithValues: limited.lanes.flatMap(\.bars).map { ($0.id, $0) })
    precondition(limits["day"]!.tail == 1400 && limits["day"]!.end == 1400)
    precondition(limits["replace"]!.start == 1400 && limits["replace"]!.end == 2000)
    precondition(!limits["replace"]!.continues && limits["last"]!.continues)
    precondition(limits["explicit"]!.end == 1300 && limits["explicit"]!.tail == 1600)
    precondition(limits["earlier"]!.tail == 1400 && limits["earlier"]!.end == 1400)
    precondition(limits["short"]!.tail < 1301 && limits["short"]!.tail > 1300)
    precondition(limits["done"]!.end == 600 && limits["done"]!.tail == 600)

    let adjacent = PlannerLayout(
      items: [
        occurrence("prior", start: morning, expiresAt: axis.days[7]),
        occurrence("next", start: axis.days[7], status: "scheduled", expiresAt: axis.days[8]),
      ], axis: axis, now: now, dayWidth: 200)
    precondition(adjacent.lanes.count == 1 && adjacent.lanes[0].bars.count == 2)
  }

  static func checkPinch() {
    let anchor = CGPoint(x: 150, y: 180)
    let original = CGPoint(x: 1210, y: 480)
    let screen = CGSize(width: 390, height: 660)
    let pinch = PlannerPinch(scale: 1, anchor: anchor, offset: original)
    let enlarged = pinch.zoom(by: 1.75, rowHeight: 66, rows: 100, width: 2938, visible: screen)
    precondition(enlarged.offset.x + anchor.x == (original.x + anchor.x) * 1.75)
    precondition(enlarged.offset.y + anchor.y == (original.y + anchor.y) * 1.75)
    let reverse = PlannerPinch(scale: enlarged.scale, anchor: anchor, offset: enlarged.offset)
    let restored = reverse.zoom(
      by: 1 / 1.75, rowHeight: 66, rows: 100, width: 2938, visible: screen)
    precondition(
      restored.offset.x == original.x && restored.offset.y == original.y && restored.scale == 1)
    let smallest = pinch.zoom(by: 0.01, rowHeight: 66, rows: 2, width: 2938, visible: screen)
    precondition(smallest.scale == 0.625 && smallest.offset.y == 0)
    precondition(PlannerPinch.height(66, at: smallest.scale) >= 50)
    let largest = pinch.zoom(by: 8, rowHeight: 66, rows: 100, width: 2938, visible: screen)
    precondition(largest.scale == 2.25)
    let last = pinch.zoom(by: 1, rowHeight: 66, rows: 10, width: 2938, visible: screen,
                          bottomClearance: 88)
    precondition(last.offset.y == 88, "Pinching must leave space for the last row above the FAB")
  }

  static func checkScale(axis: PlannerAxis, now: Date) {
    let items = (0..<100_000).map { i -> PlannerItem in
      let offset = (i * 7919) % (6 * 86400)
      let start = axis.days[0].addingTimeInterval(Double(offset))
      if i.isMultiple(of: 5) { return occurrence(String(i), start: start) }
      let end = start.addingTimeInterval(Double(60 + i % 3600))
      return occurrence(String(i), start: start, end: end, status: "completed")
    }
    let started = ContinuousClock.now
    let layout = PlannerLayout(items: items, axis: axis, now: now, dayWidth: 220)
    let elapsed = started.duration(to: .now)
    var sorted = Date.distantPast
    var events = [(Double, Int)]()
    for lane in layout.lanes {
      if let active = lane.oldestOpen {
        precondition(active >= sorted)
        sorted = active
      } else {
        sorted = .distantFuture
      }
      var end = -Double.infinity
      for bar in lane.bars {
        precondition(bar.start >= end && bar.end > bar.start && bar.tail <= layout.width)
        end = bar.tail
        events.append((bar.start, 1))
        events.append((bar.tail, -1))
      }
    }
    precondition(events.count == items.count * 2)
    // Independent sweep gives the minimum possible number of rows.
    events.sort { $0 < $1 }
    var active = 0
    var peak = 0
    for (_, change) in events {
      active += change
      peak = max(peak, active)
    }
    precondition(peak == layout.lanes.count)
    print("Packed \(items.count) occurrences into \(peak) lanes in \(elapsed).")
  }

  static func main() {
    checkEvidence()
    checkCalendar()
    checkPinch()
    let calendar = PlannerCalendar(zone: "UTC")
    let center = calendar.date("2026-12-28")!
    let axis = PlannerAxis(center: center, calendar: calendar)
    let now = center.addingTimeInterval(43200)
    checkGeometry(axis: axis, now: now)
    checkScale(axis: axis, now: now)
    print("Planner evidence, calendar, clipping, ordering and minimal lane checks passed.")
  }
}
