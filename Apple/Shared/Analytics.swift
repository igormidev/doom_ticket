import Charts
import SwiftUI

/// A ticket can be earned on one device and redeemed on another. Filter each
/// event independently, using the account's calendar for both boundaries.
struct TicketInsights {
    struct Day: Identifiable {
        let id: Date
        var earned = 0
        var used = 0
    }

    let calendar: Calendar
    let timeline: [Entry]
    let days: [Day]
    let tickets: [String: Ticket]
    let titles: [String: String]
    var earned = 0
    var used = 0
    var countsEarned = [TicketMetal: Int]()
    var countsUsed = [TicketMetal: Int]()
    var hours = [Int](repeating: 0, count: 24)
    var tasks = [String: Int]()
    var targets = [String: Int]()

    var dailyAverage: Double { Double(earned) / (60 * Double(days.count)) }
    var peakHour: Int? {
        guard let count = hours.max(), count > 0 else { return nil }
        return hours.firstIndex(of: count)
    }

    init(_ state: Snapshot, device: String, period: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: state.timezone) ?? .current
        calendar = cal
        let today = cal.startOfDay(for: state.analyticsNow)
        let eligible = state.events.filter { (device.isEmpty || $0.platform == device) && $0.at <= state.analyticsNow }
        let first = eligible.map(\.at).min() ?? today
        let age = cal.dateComponents([.day], from: cal.startOfDay(for: first), to: today).day ?? 0
        let length = period == 0 ? age + 1 : max(1, period)
        let dates = (1 - length...0).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
        let from = dates.first ?? today
        let events = eligible.filter { $0.at >= from }
        timeline = events.sorted { $0.at > $1.at }
        let byID = Dictionary(uniqueKeysWithValues: state.tickets.map { ($0.id, $0) })
        tickets = byID
        var taskTitles = Dictionary(uniqueKeysWithValues: state.tasks.map { ($0.id, $0.title) })
        for event in events where taskTitles[event.taskId] == nil {
            taskTitles[event.taskId] = event.taskId == "amethyst" ? TicketMetal.amethyst.name
                : event.taskId == "forge" ? L("Forged ticket", "Bilhete forjado")
                : event.taskId == "drop" ? L("Chest reward", "Recompensa de baú")
                : event.taskTitle ?? byID[event.ticketId]?.taskTitle ?? L("Deleted habit", "Hábito excluído")
        }
        titles = taskTitles
        var byDate = Dictionary(uniqueKeysWithValues: dates.map { ($0, Day(id: $0)) })
        for event in events {
            let day = cal.startOfDay(for: event.at)
            let metal: TicketMetal = event.taskId == "amethyst" ? .amethyst : .nearest(event.seconds)
            if event.kind == "earned" {
                earned += event.seconds
                countsEarned[metal, default: 0] += 1
                tasks[event.taskId, default: 0] += event.seconds
                byDate[day]?.earned += event.seconds
            } else if event.kind == "used" {
                used += event.seconds
                countsUsed[metal, default: 0] += 1
                hours[cal.component(.hour, from: event.at)] += 1
                byDate[day]?.used += event.seconds
                if event.platform == "mac", let observations = byID[event.ticketId]?.targets {
                    for (key, seconds) in observations where seconds > 0 {
                        targets[key, default: 0] += seconds
                    }
                }
            }
        }
        days = dates.compactMap { byDate[$0] }
    }
}

private let gold = Color(red: 1, green: 197 / 255, blue: 81 / 255)
private let lilac = Color(red: 0.65, green: 0.7, blue: 1)
private let rose = Color(red: 1, green: 0.55, blue: 0.75)

struct Analytics: View {
    let state: Snapshot
    @State private var device = ""
    @State private var period = 7
    @State private var selectedDay: Date?
    @State private var selectedHour: Int?
    @State private var count = 20
    @State private var reportID: String?

    var body: some View {
        let stats = TicketInsights(state, device: device, period: period)
        VStack(alignment: .leading, spacing: 16) {
            Picker(L("Device", "Dispositivo"), selection: $device) {
                Text(L("Shared", "Geral")).tag("")
                Text("Mac").tag("mac")
                Text("iPhone").tag("ios")
            }
            .labelsHidden().pickerStyle(.segmented)
            summary(stats)
            #if os(macOS)
            HStack(alignment: .top, spacing: 14) {
                histogram(stats.countsEarned, received: true)
                histogram(stats.countsUsed, received: false)
            }
            #else
            histogram(stats.countsEarned, received: true)
            histogram(stats.countsUsed, received: false)
            #endif
            if stats.timeline.isEmpty {
                Label(L("No tickets in this period.", "Nenhum bilhete neste período."), systemImage: "calendar")
                    .foregroundStyle(.secondary)
            } else {
                if !stats.tasks.isEmpty {
                    ranking(L("Time earned by task or habit", "Tempo por tarefa ou hábito"),
                            values: stats.tasks, names: stats.titles)
                }
                if stats.peakHour != nil { hourly(stats) }
                if device == "mac" {
                    ranking(L("Mac apps and sites", "Apps e sites no Mac"), values: stats.targets, names: [:])
                }
                history(stats)
            }
        }
        .environment(\.timeZone, stats.calendar.timeZone)
        .environment(\.locale, Locale(identifier: L("en_US", "pt_BR")))
        .onChange(of: device) { resetSelection() }
        .onChange(of: period) { resetSelection() }
    }

    private func resetSelection() {
        selectedDay = nil
        selectedHour = nil
        reportID = nil
        count = 20
    }

    private func summary(_ stats: TicketInsights) -> some View {
        let focus = selectedDay.flatMap { date in
            stats.days.first { stats.calendar.isDate($0.id, inSameDayAs: date) }
        }
        return VStack(alignment: .leading, spacing: 12) {
            let heading = Text(L("Daily average earned", "Média diária recebida"))
                .font(.subheadline.bold()).foregroundStyle(gold)
            let periods = Picker(L("Period", "Período"), selection: $period) {
                ForEach([7, 30, 90], id: \.self) { n in
                    Text("\(n) " + L("days", "dias")).tag(n)
                }
                Text(L("All time", "Todo o período")).tag(0)
            }
            .labelsHidden().pickerStyle(.menu).tint(gold)
            ViewThatFits(in: .horizontal) {
                HStack { heading.fixedSize(); Spacer(minLength: 6); periods.fixedSize() }
                VStack(alignment: .leading, spacing: 4) { heading; periods }
            }
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(stats.dailyAverage, format: .number.precision(.fractionLength(0...2)))
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                Text("min").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
            }
            let earned = amount(L("Earned", "Recebido"), focus?.earned ?? stats.earned, color: .mint)
            let used = amount(L("Used", "Usado"), focus?.used ?? stats.used, color: lilac)
            ViewThatFits(in: .horizontal) {
                HStack { earned.fixedSize(); Spacer(minLength: 12); used.fixedSize() }
                VStack(alignment: .leading, spacing: 10) { earned; used }
            }
            Chart(stats.days) { day in
                BarMark(x: .value(L("Day", "Dia"), day.id, unit: .day, calendar: stats.calendar),
                        y: .value(L("Minutes", "Minutos"), Double(day.earned) / 60))
                    .foregroundStyle(.mint).cornerRadius(3)
                    .position(by: .value(L("Type", "Tipo"), L("Earned", "Recebido")))
                BarMark(x: .value(L("Day", "Dia"), day.id, unit: .day, calendar: stats.calendar),
                        y: .value(L("Minutes", "Minutos"), Double(day.used) / 60))
                    .foregroundStyle(lilac).cornerRadius(3)
                    .position(by: .value(L("Type", "Tipo"), L("Used", "Usado")))
                if day.id == focus?.id {
                    RuleMark(x: .value(L("Day", "Dia"), day.id, unit: .day, calendar: stats.calendar))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .chartXAxis {
                if period == 7 {
                    AxisMarks(values: stats.days.map { $0.id.addingTimeInterval(43_200) }) { mark in
                        AxisValueLabel(anchor: .top, multiLabelAlignment: .center) {
                            if let date = mark.as(Date.self) {
                                Text(String(stats.calendar.component(.day, from: date)))
                            }
                        }
                    }
                } else {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.twoDigits))
                    }
                }
            }
            .chartXSelection(value: $selectedDay)
            .chartLegend(.hidden)
            .frame(height: 135)
            let selection = Group {
                if let focus {
                    Button { selectedDay = nil } label: {
                        HStack {
                            Text(focus.id, format: .dateTime.day().month().year())
                            Image(systemName: "xmark.circle.fill")
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Show totals for all days", "Mostrar totais de todos os dias"))
                } else {
                    Text(L("Select a day for details", "Toque em um dia para ver os totais"))
                }
            }
            let zone = Text(stats.calendar.timeZone.identifier.replacingOccurrences(of: "_", with: " "))
            ViewThatFits(in: .horizontal) {
                HStack { selection.fixedSize(); Spacer(minLength: 8); zone.fixedSize() }
                VStack(alignment: .leading, spacing: 5) { selection; zone }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(18)
        .background(LinearGradient(colors: [lilac.opacity(0.17), .white.opacity(0.045)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22))
    }

    private func amount(_ title: String, _ value: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            Text(duration(value)).font(.system(.headline, design: .rounded)).monospacedDigit()
        }.accessibilityElement(children: .combine)
    }

    private func histogram(_ counts: [TicketMetal: Int], received: Bool) -> some View {
        let peak = max(1, counts.values.max() ?? 0)
        return card(received ? L("Tickets earned", "Bilhetes recebidos") : L("Tickets used", "Bilhetes usados")) {
            ForEach(TicketMetal.allCases.filter { $0 != .amethyst || counts[$0] != nil }) { metal in
                let count = counts[metal, default: 0]
                HStack(spacing: 10) {
                    TicketMark(metal: metal).foregroundStyle(metal.color).frame(width: 23, height: 23)
                    Text(metal.name).frame(minWidth: 76, alignment: .leading)
                    meter(count, peak, tint: metal.color)
                    Text("\(count)").monospacedDigit().fontWeight(.bold)
                        .frame(minWidth: 30, alignment: .trailing)
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func meter(_ n: Int, _ total: Int, tint: Color) -> some View {
        GeometryReader { space in
            Capsule().fill(Color.white.opacity(0.075))
                .overlay(alignment: .leading) {
                    Capsule().fill(tint)
                        .frame(width: n > 0 ? max(3, space.size.width * Double(n) / Double(total)) : 0)
                }
        }
        .frame(height: 9)
    }

    private func ranking(_ title: String, values: [String: Int], names: [String: String]) -> some View {
        let items = values.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        let colors: [Color] = [gold, .mint, lilac, rose]
        return card(title) {
            if items.isEmpty {
                Text(L("No foreground activity was recorded during Mac tickets.",
                       "Nenhuma atividade em primeiro plano foi registrada durante os bilhetes do Mac."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(items.enumerated()), id: \.element.key) { i, item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(names[item.key] ?? item.key).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        Text(duration(item.value)).monospacedDigit().fontWeight(.semibold)
                            .lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
                    }
                    .font(.subheadline)
                    meter(item.value, items.first?.value ?? 1, tint: colors[i % colors.count])
                }.accessibilityElement(children: .combine)
            }
        }
    }

    private func hourly(_ stats: TicketInsights) -> some View {
        let hour = selectedHour.flatMap { (0..<24).contains($0) ? $0 : nil } ?? stats.peakHour ?? 0
        return card(L("When you use tickets", "Quando você usa os bilhetes")) {
            HStack {
                Text(String(format: "%02d:00 – %02d:59", hour, hour)).foregroundStyle(gold)
                Spacer()
                Text("\(stats.hours[hour]) ×")
            }.font(.headline.monospacedDigit())
            Chart(stats.hours.indices, id: \.self) { i in
                BarMark(x: .value(L("Hour", "Hora"), i),
                        y: .value(L("Tickets", "Bilhetes"), stats.hours[i]), width: .fixed(7))
                    .foregroundStyle(i == hour ? gold : lilac)
                    .cornerRadius(3)
            }
            .chartXScale(domain: -1...24)
            .chartXAxis { AxisMarks(values: [0, 4, 8, 12, 16, 20, 23]) }
            .chartXSelection(value: $selectedHour)
            .frame(height: 115)
        }
    }

    private func history(_ stats: TicketInsights) -> some View {
        card(L("Ticket history", "Histórico de bilhetes")) {
            ForEach(stats.timeline.prefix(count)) { event in
                let spent = event.kind == "used"
                let source = event.platform == "amethyst" ? TicketMetal.amethyst.name : event.platform == "mac" ? "Mac" : event.platform == "ios" ? "iPhone" : "API"
                let ticket = stats.tickets[event.ticketId]
                let metal: TicketMetal = event.taskId == "amethyst" ? .amethyst : .nearest(event.seconds)
                HStack(spacing: 12) {
                    TicketMark(metal: metal).foregroundStyle(metal.color).frame(width: 26, height: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stats.titles[event.taskId] ?? source).font(.subheadline.bold())
                        let timestamp = Text(event.at, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 4) { timestamp; Text("· \(source)") }.fixedSize()
                            VStack(alignment: .leading, spacing: 2) { timestamp; Text(source) }
                        }.font(.caption).foregroundStyle(.secondary)
                        if spent, let target = ticket?.target, !target.isEmpty {
                            Text(target).font(.caption).foregroundStyle(gold)
                        }
                    }
                    Spacer(minLength: 2)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text((spent ? "−" : "+") + duration(event.seconds))
                            .font(.system(.subheadline, design: .rounded, weight: .bold)).monospacedDigit()
                        Text(metal.name).font(.caption).foregroundStyle(metal.color)
                    }.lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
                }.accessibilityElement(children: .combine)
                if spent, device == "mac", let targets = ticket?.targets, !targets.isEmpty {
                    DisclosureGroup(L("Observed activity", "Atividade observada")) {
                        ForEach(targets.sorted { $0.value > $1.value }, id: \.key) { key, seconds in
                            HStack {
                                Text(key)
                                Spacer()
                                Text(duration(seconds))
                            }
                        }
                    }.font(.caption)
                }
                #if os(iOS)
                if spent, device == "ios", let end = ticket?.expiresAt {
                    Button {
                        reportID = reportID == event.id ? nil : event.id
                    } label: {
                        Label(reportID == event.id ? L("Hide apps", "Ocultar apps")
                                                 : L("View apps on this iPhone", "Ver apps neste iPhone"),
                              systemImage: "chart.bar.xaxis")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .font(.subheadline.weight(.medium)).buttonStyle(.borderless)
                    if reportID == event.id {
                        PhoneUsageReport(start: event.at, end: end)
                    }
                }
                #endif
                Divider()
            }
            if count < stats.timeline.count {
                Button(L("Show older tickets", "Ver bilhetes anteriores")) { count += 20 }
                    .buttonStyle(.borderless)
            }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(title).font(.system(.headline, design: .rounded))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 19))
    }
}

/// The settings preview needs no chart models, per-app totals, or sorted history.
struct WeekSummary {
    private(set) var earned = 0
    private(set) var used = 0
    var average: Int { Int((Double(earned) / 7).rounded()) }

    init(_ state: Snapshot) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: state.timezone) ?? .current
        let today = calendar.startOfDay(for: state.analyticsNow)
        let start = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        for event in state.events where event.at >= start && event.at <= state.analyticsNow {
            if event.kind == "earned" { earned += event.seconds }
            if event.kind == "used" { used += event.seconds }
        }
    }
}
