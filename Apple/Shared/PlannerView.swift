import SwiftUI

extension PlannerCalendar {
  init(_ zone: String) {
    self.init(zone: zone, locale: Locale(identifier: L("en_US", "pt_BR")))
  }

  func label(_ date: Date, time: Bool = false) -> String {
    date.formatted(
      Date.FormatStyle(
        date: .abbreviated, time: time ? .shortened : .omitted,
        locale: calendar.locale ?? .current, calendar: calendar, timeZone: calendar.timeZone))
  }
}

struct PlannerView: View {
  @Binding var creating: Bool
  @EnvironmentObject private var account: Account
  @Environment(\.scenePhase) private var phase
  @ScaledMetric private var columnWidth: CGFloat = 226
  @State private var selected: PlannerItem?
  @State private var center: String?
  @State private var page: PageData?
  @State private var failure: String?
  @State private var revision = 0
  @State private var jump = 0
  @State private var loading = false

  private struct PageData {
    let owner, center: String
    let layout: PlannerLayout
    let calendar: PlannerCalendar
  }

  private struct Query: Equatable {
    let owner: String
    let center: String?
    let width: CGFloat
    let active: Bool
    let refresh, revision: Int
  }

  var body: some View {
    let owner = account.state?.userId ?? ""
    let calendar = PlannerCalendar(account.state?.timezone ?? TimeZone.current.identifier)
    let query = Query(
      owner: owner, center: center, width: min(columnWidth, 320),
      active: phase == .active && account.page == .planner,
      refresh: account.plannerRefresh, revision: revision)
    VStack(spacing: 0) {
      controls(calendar)
      if let failure {
        HStack {
          Text(failure).font(.callout).foregroundStyle(Color.berry)
          Spacer()
          Button(L("Retry", "Tentar de novo")) { revision += 1 }
        }.padding(.horizontal, 18).padding(.vertical, 6)
      }
      if let page, page.owner == owner {
        PlannerBoard(
          layout: page.layout, calendar: page.calendar, today: account.now,
          show: { selected = $0 }, create: { creating = true }
        )
        .id(page.center + "-\(jump)")
      } else {
        Spacer()
        if loading { ProgressView() }
        Spacer()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .environment(\.timeZone, calendar.calendar.timeZone)
    .environment(\.locale, calendar.calendar.locale ?? .current)
    .onAppear {
      if account.page == .planner {
        center = nil
        jump += 1
      }
    }
    .task(id: query) {
      guard query.active, !owner.isEmpty else { return }
      while !Task.isCancelled {
        await fetch(query)
        do { try await Task.sleep(for: .seconds(35)) } catch { break }
      }
    }
    .onChange(of: account.page) { _, newPage in
      if newPage == .planner {
        center = nil
        jump += 1
      }
    }
    .sheet(isPresented: $creating) {
      PlannerCreator(calendar: calendar, today: account.now) { item in
        let day = calendar.day(item.start)
        center = day == calendar.day(account.now) ? nil : day
        revision += 1
        jump += 1
      }
    }
    .sheet(item: $selected) { item in
      PlannerDetail(item: item, calendar: calendar) { revision += 1 }
    }
  }

  private func controls(_ calendar: PlannerCalendar) -> some View {
    let date = center.flatMap { calendar.date($0) } ?? account.now
    let pick = Binding<Date>(get: { date }, set: { center = calendar.day($0) })
    return HStack(spacing: 6) {
      moveButton(-7, from: date, calendar: calendar)
      DatePicker(L("Center date", "Data central"), selection: pick, displayedComponents: .date)
        .datePickerStyle(.compact).labelsHidden().fixedSize()
        .accessibilityIdentifier("planner.day")
      moveButton(7, from: date, calendar: calendar)
      Spacer(minLength: 0)
      if loading && page != nil { ProgressView().controlSize(.small) }
      Button {
        center = nil
        jump += 1
      } label: {
        Text(L("Today", "Hoje")).font(.subheadline.bold())
          .foregroundStyle(Color.gold).padding(.horizontal, 14).padding(.vertical, 8)
          .background(Color.gold.opacity(0.12), in: Capsule())
          .frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityIdentifier("planner.today")
        .help(L("Return to the current day", "Voltar para o dia atual"))
    }
    .padding(.horizontal, 14).padding(.bottom, 8)
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
  }

  private func moveButton(_ count: Int, from date: Date, calendar: PlannerCalendar) -> some View {
    Button {
      center = calendar.day(calendar.adding(count, to: date))
    } label: {
      Image(systemName: count < 0 ? "chevron.left" : "chevron.right")
        .font(.headline).frame(width: 40, height: 44).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(
      count < 0 ? L("Previous week", "Semana anterior") : L("Next week", "Próxima semana")
    )
    .help(
      count < 0
        ? L("Go back seven days", "Voltar sete dias") : L("Advance seven days", "Avançar sete dias")
    )
  }

  @MainActor private func fetch(_ query: Query) async {
    loading = true
    defer { if !Task.isCancelled { loading = false } }
    do {
      var fields = [String: Any]()
      if let day = query.center { fields["day"] = day }
      var response: PlannerWindow = try await account.request("plannerWindow", fields)
      let calendar = PlannerCalendar(response.timezone)
      let key = query.center ?? response.today
      guard let date = calendar.date(key) else { throw Problem(L("Invalid date", "Data inválida")) }
      var items = response.items
      var cursors = Set<String>()
      fields["day"] = key
      while let cursor = response.nextCursor {
        try Task.checkCancellation()
        guard cursors.insert(cursor).inserted else {
          throw Problem(L("Sync interrupted", "Sincronização interrompida"))
        }
        fields["cursor"] = cursor
        response = try await account.request("plannerWindow", fields)
        items.append(contentsOf: response.items)
      }
      try Task.checkCancellation()
      let axis = PlannerAxis(center: date, calendar: calendar)
      let now = response.now
      let layout = await Task.detached(priority: .userInitiated) { [items] in
        PlannerLayout(items: items, axis: axis, now: now, dayWidth: query.width)
      }.value
      guard !Task.isCancelled, account.state?.userId == query.owner else { return }
      page = PageData(owner: query.owner, center: key, layout: layout, calendar: calendar)
      failure = nil
    } catch {
      if !Task.isCancelled, !(error is CancellationError) { failure = error.localizedDescription }
    }
  }
}

extension PlannerItem {
  var statusLabel: String {
    switch status {
    case "completed": L("Completed", "Concluída")
    case "reviewing":
      reviewStatus == "error" ? L("Review error", "Erro na análise") : L("In review", "Em análise")
    case "dismissed": L("Removed", "Removida")
    case "failed": L("Failed", "Não realizada")
    case "scheduled": L("Scheduled", "Agendada")
    default: L("Open", "Em aberto")
    }
  }

  var color: Color {
    switch status {
    case "completed": Color(red: 0.35, green: 0.84, blue: 0.61)
    case "reviewing": reviewStatus == "error" ? .berry : .iris
    case "dismissed": .gold
    case "failed": Color(red: 1, green: 0.49, blue: 0.5)
    default: Color(red: 0.68, green: 0.69, blue: 0.76)
    }
  }

  var symbol: String {
    switch status {
    case "completed": "checkmark.circle.fill"
    case "reviewing": reviewStatus == "error" ? "exclamationmark.circle.fill" : "hourglass"
    case "dismissed": "minus.circle.fill"
    case "failed": "xmark.circle.fill"
    case "scheduled": "calendar"
    default: "circle"
    }
  }
}

// Only the currently visible rows observe horizontal movement, so panning
// never rebuilds the calendar or recomputes the lane assignment.
private final class PlannerViewport: ObservableObject {
  @Published var left: CGFloat = 0
}

private struct PlannerBoard: View {
  let layout: PlannerLayout
  let calendar: PlannerCalendar
  let today: Date
  let show: (PlannerItem) -> Void
  let create: () -> Void
  @ScaledMetric private var rowHeight: CGFloat = 66
  @ScaledMetric private var headerHeight: CGFloat = 64
  @StateObject private var viewport = PlannerViewport()

  var body: some View {
    GeometryReader { frame in
      let width = layout.width
      let columns = width / Double(PlannerAxis.count)
      let height = max(0, frame.size.height - headerHeight)
      let padding = max(48, height - rowHeight * CGFloat(layout.lanes.count))
      ZStack(alignment: .top) {
        ScrollView(.horizontal) {
          ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
              Section {
                ForEach(layout.lanes.indices, id: \.self) { index in
                  PlannerRow(
                    lane: layout.lanes[index], viewport: viewport,
                    available: frame.size.width, show: show
                  )
                  .frame(width: width, height: rowHeight)
                  .background(grid.frame(height: rowHeight))
                  .overlay { marker }
                }
                grid.frame(width: width, height: padding).overlay { marker }
              } header: {
                HStack(spacing: 0) {
                  ForEach(layout.axis.days, id: \.self) { day in
                    let current = calendar.calendar.isDate(day, inSameDayAs: today)
                    HStack(spacing: 8) {
                      Text(String(calendar.calendar.component(.day, from: day)))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .frame(minWidth: 34, minHeight: 34)
                        .foregroundStyle(current ? Color.ink : Color.primary)
                        .background(current ? Color.gold : Color.clear, in: Circle())
                      VStack(alignment: .leading, spacing: 2) {
                        Text(
                          calendar.calendar.shortWeekdaySymbols[
                            calendar.calendar.component(.weekday, from: day) - 1]
                        )
                        .font(.subheadline.bold()).foregroundStyle(current ? Color.gold : .primary)
                        Text(
                          calendar.calendar.shortMonthSymbols[
                            calendar.calendar.component(.month, from: day) - 1]
                        )
                        .font(.caption).foregroundStyle(.secondary)
                      }
                    }
                    .frame(width: columns, height: headerHeight)
                    .background(current ? Color.gold.opacity(0.08) : Color.clear)
                    .overlay(alignment: .leading) { Divider() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(calendar.label(day))
                  }
                }
                .background(Color.ink)
                .overlay(alignment: .bottom) { Divider() }
                .overlay(alignment: .bottomLeading) {
                  if let x = layout.now {
                    Circle().fill(Color.gold).frame(width: 9, height: 9).offset(x: x - 4.5, y: 4.5)
                  }
                }
              }
            }.frame(width: width)
          }
          .defaultScrollAnchor(.top, for: .initialOffset)
          .frame(width: width, height: frame.size.height)
        }
        .defaultScrollAnchor(.center, for: .initialOffset)
        .onScrollGeometryChange(for: CGFloat.self) {
          $0.visibleRect.minX
        } action: { _, x in
          viewport.left = x
        }
        .onAppear { viewport.left = max(0, (width - frame.size.width) / 2) }
        if layout.lanes.isEmpty {
          VStack(spacing: 14) {
            Image(systemName: "calendar.badge.plus").font(.largeTitle).foregroundStyle(Color.gold)
            Text(L("No tasks in these 13 days", "Nenhuma tarefa nestes 13 dias"))
              .font(.headline).multilineTextAlignment(.center)
            Button(L("Create a task", "Criar tarefa"), action: create).buttonStyle(Primary())
          }
          .padding(24).frame(maxWidth: 320)
          .background(Color.ink, in: RoundedRectangle(cornerRadius: 24))
          .overlay { RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.12)) }
          .padding(.horizontal, 18)
          .frame(maxHeight: .infinity).padding(.top, headerHeight)
        }
      }
    }
  }

  private var grid: some View {
    Canvas { context, size in
      let column = size.width / CGFloat(PlannerAxis.count)
      for i in 0..<PlannerAxis.count {
        let x = CGFloat(i) * column
        if let now = layout.now, now >= x && now < x + column {
          context.fill(
            Path(CGRect(x: x, y: 0, width: column, height: size.height)),
            with: .color(Color.gold.opacity(0.04)))
        }
        context.fill(
          Path(CGRect(x: x, y: 0, width: 1, height: size.height)),
          with: .color(.white.opacity(0.10)))
      }
    }
  }

  @ViewBuilder private var marker: some View {
    if let x = layout.now {
      Rectangle().fill(Color.gold.opacity(0.82)).frame(width: 1.5)
        .frame(maxWidth: .infinity, alignment: .leading).offset(x: x - 0.75)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

private struct PlannerRow: View {
  let lane: PlannerLayout.Lane
  @ObservedObject var viewport: PlannerViewport
  let available: CGFloat
  let show: (PlannerItem) -> Void

  var body: some View {
    let left = viewport.left
    ZStack(alignment: .leading) {
      Color.clear
      ForEach(lane.bars) { bar in
        if bar.tail >= left - 80 && bar.start <= left + available + 80 {
          button(bar, left: left).offset(x: bar.start)
        }
      }
    }.padding(.vertical, 5)
  }

  private func button(_ bar: PlannerLayout.Bar, left: CGFloat) -> some View {
    let item = bar.item
    let solid = bar.end - bar.start
    let width = bar.tail - bar.start
    let inset = max(0, left - bar.start)
    let availableText = max(
      0, min(solid > 0 ? bar.end : bar.tail, left + available) - bar.start - inset)
    return Button {
      show(item)
    } label: {
      ZStack(alignment: .leading) {
        if width > solid {
          // A later deadline continues beyond the last day. Clip the closing
          // corners outside the window so it doesn't imply a deadline here.
          RoundedRectangle(cornerRadius: 12)
            .strokeBorder(
              item.color.opacity(0.65), style: StrokeStyle(lineWidth: 1.4, dash: [5, 5])
            )
            .frame(width: width + (bar.continues ? 16 : 0))
            .frame(width: width, alignment: .leading).clipped()
        }
        RoundedRectangle(cornerRadius: 12)
          .fill(item.pending ? Color(white: item.status == "open" ? 0.31 : 0.23) : item.color)
          .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(item.color.opacity(0.4)) }
          .frame(width: solid)
        HStack(spacing: 6) {
          if availableText > 102 {
            Image(systemName: item.symbol).font(.caption.bold())
          }
          Text(item.title).font(.system(.subheadline, design: .rounded, weight: .semibold))
            .lineLimit(2).minimumScaleFactor(0.82)
        }
        .foregroundStyle(item.pending ? Color.white : Color.ink)
        .padding(.horizontal, 8)
        .frame(width: availableText, alignment: .leading)
        .clipped().offset(x: inset)
      }
      .frame(width: width, alignment: .leading).contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityIdentifier("planner.item." + item.id)
    .accessibilityLabel(item.title).accessibilityValue(item.statusLabel)
    .help(L("View dates and update progress", "Consultar datas e atualizar o progresso"))
  }
}
