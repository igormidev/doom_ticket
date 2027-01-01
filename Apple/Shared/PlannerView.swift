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
  @ObservedObject var planner: PlannerStore
  @EnvironmentObject private var account: Account
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
    let snapshot: Date?
    let waiting: Bool
  }

  var body: some View {
    let owner = account.state?.userId ?? ""
    let calendar = PlannerCalendar(account.state?.timezone ?? TimeZone.current.identifier)
    let query = Query(
      owner: owner, center: center, width: min(columnWidth, 320),
      active: phase == .active && account.page == .planner,
      refresh: account.plannerRefresh, revision: revision, snapshot: planner.today?.now,
      waiting: account.refreshing && planner.today == nil)
    VStack(spacing: 0) {
      #if os(macOS)
        toolbar(calendar)
      #endif
      if let page, page.owner == owner {
        PlannerBoard(
          layout: page.layout, calendar: page.calendar, today: account.now, jump: jump,
          show: { selected = $0 }, create: { creating = true }, toolbar: toolbar(calendar)
        )
        .id(page.center)
        .transition(.opacity)
      } else {
        #if os(iOS)
          ScrollView {
            toolbar(calendar)
            if loading || (failure == nil && planner.failure == nil) {
              ProgressView().padding(.top, 80)
            }
          }
          .workspaceScroll()
        #else
          Spacer()
          if loading || (failure == nil && planner.failure == nil) { ProgressView() }
          Spacer()
        #endif
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: page?.center)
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
      // Account.refresh preloads today's window even while this page is offscreen.
      // Rebuild from the cache first, then follow its timestamp on each refresh.
      if center == nil && planner.today == nil {
        if !account.refreshing && planner.failure == nil { await planner.preload(account) }
        return
      }
      await fetch(query)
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
        changed()
        jump += 1
      }
    }
    .sheet(item: $selected) { item in
      PlannerDetail(item: item, calendar: calendar, changed: changed)
    }
  }

  private func changed() {
    // Cancel any snapshot that started before a confirmed write.
    planner.reset()
    revision &+= 1
    Task { await planner.preload(account) }
  }

  private func toolbar(_ calendar: PlannerCalendar) -> some View {
    VStack(spacing: 0) {
      #if os(iOS)
        WorkspaceTitle(page: .planner)
      #endif
      controls(calendar)
      if let failure = failure ?? (center == nil ? planner.failure : nil) {
        HStack {
          Text(failure).font(.callout).foregroundStyle(Color.berry)
          Spacer()
          Button(L("Retry", "Tentar de novo")) {
            if center == nil { Task { await planner.preload(account) } }
            else { revision += 1 }
          }
        }.padding(.horizontal, 18).padding(.vertical, 6)
      }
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
      let response: PlannerWindow
      if let center = query.center {
        response = try await planner.window(center, account: account)
      } else if let today = planner.today {
        response = today
      } else { return }
      let calendar = PlannerCalendar(response.timezone)
      let key = query.center ?? response.today
      guard let date = calendar.date(key) else { throw Problem(L("Invalid date", "Data inválida")) }
      let items = response.items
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
  var top: CGFloat = 0
}

private struct PlannerBoard<Toolbar: View>: View {
  let layout: PlannerLayout
  let calendar: PlannerCalendar
  let today: Date
  let jump: Int
  let show: (PlannerItem) -> Void
  let create: () -> Void
  let toolbar: Toolbar
  @State private var toolbarHeight: CGFloat = 0
  @ScaledMetric private var rowHeight: CGFloat = 66
  @ScaledMetric private var headerHeight: CGFloat = 64
  @StateObject private var viewport = PlannerViewport()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var horizontal = ScrollPosition()
  @State private var vertical = ScrollPosition()
  @State private var zoom: CGFloat = 1
  #if os(iOS)
    @GestureState private var pinch: PlannerPinch?
  #endif

  var body: some View {
    GeometryReader { frame in
      let width = layout.width * zoom
      let height = max(0, frame.size.height - headerHeight)
      let row = PlannerPinch.height(rowHeight, at: zoom)
      ZStack(alignment: .top) {
        ScrollView(.horizontal) {
          ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
              #if os(iOS)
                // The heading is a regular vertical row. Counter only the horizontal
                // pan so that its controls stay aligned with the phone, not a day.
                toolbar
                  .frame(width: frame.size.width)
                  .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    toolbarHeight = $0
                  }
                  .visualEffect { content, proxy in
                    content.offset(x: -proxy.frame(in: .scrollView(axis: .horizontal)).minX)
                  }
                  .frame(width: width, alignment: .leading)
                  .background(Color.ink)
              #endif
              Section {
                ForEach(layout.lanes.indices, id: \.self) { index in
                  PlannerRow(
                    lane: layout.lanes[index], viewport: viewport,
                    available: frame.size.width, zoom: zoom, show: show
                  )
                  .frame(width: width, height: row)
                }
                // A final empty lane inside the grid leaves room for the FAB.
                // The column separators and current-time marker continue through it.
                Color.clear.frame(width: width, height: FloatingActions.clearance)
                  .accessibilityHidden(true)
              } header: {
                dates(width: width)
              }
            }.frame(width: width)
          }
          .defaultScrollAnchor(.top, for: .initialOffset)
          .scrollPosition($vertical)
          .onScrollGeometryChange(for: CGFloat.self) {
            $0.visibleRect.minY
          } action: { _, y in
            viewport.top = y
          }
          .workspaceScroll()
          .frame(width: width, height: frame.size.height)
          .background(alignment: .bottom) { grid.frame(height: height) }
          #if os(iOS)
            .background(alignment: .bottom) { marker.frame(height: height) }
          #else
            .overlay(alignment: .bottom) { marker.frame(height: height) }
          #endif
        }
        .defaultScrollAnchor(.center, for: .initialOffset)
        .scrollPosition($horizontal)
        .onScrollGeometryChange(for: CGFloat.self) {
          $0.visibleRect.minX
        } action: { _, x in
          viewport.left = x
        }
        .onAppear { viewport.left = max(0, (width - frame.size.width) / 2) }
        .onChange(of: jump) {
          withAnimation(reduceMotion ? nil : .snappy(duration: 0.32)) {
            horizontal.scrollTo(x: max(0, (width - frame.size.width) / 2))
            vertical.scrollTo(y: 0)
          }
        }
        #if os(iOS)
          .simultaneousGesture(magnify(in: CGSize(width: frame.size.width, height: height)))
        #endif
        if layout.lanes.isEmpty {
          VStack(spacing: 14) {
            Image(systemName: "calendar.badge.plus").font(.largeTitle).foregroundStyle(Color.gold)
            Text(L("No tasks in these 13 days", "Nenhuma tarefa nestes 13 dias"))
              .font(.headline).multilineTextAlignment(.center)
            Button(L("Create a task", "Criar tarefa"), action: create).buttonStyle(Primary())
          }
          .padding(24).frame(maxWidth: 320)
          .ticketSurface(Color.ink, radius: 24, border: .white.opacity(0.12))
          .padding(.horizontal, 18)
          .frame(maxHeight: .infinity).padding(.top, toolbarHeight + headerHeight)
        }
      }
    }
  }

  #if os(iOS)
    // The header follows the columns horizontally but never changes its font
    // or height. The gesture acts on content only, below that fixed header.
    private func magnify(in size: CGSize) -> some Gesture {
      MagnifyGesture()
        .updating($pinch) { value, origin, _ in
          let rowsStart = headerHeight + toolbarHeight
          if origin == nil && value.startLocation.y >= max(headerHeight, rowsStart - viewport.top) {
            origin = PlannerPinch(
              scale: zoom,
              anchor: CGPoint(x: value.startLocation.x, y: value.startLocation.y - rowsStart),
              offset: CGPoint(x: viewport.left, y: viewport.top))
          }
        }
        .onChanged { value in
          guard let pinch else { return }
          let next = pinch.zoom(
            by: value.magnification, rowHeight: rowHeight, rows: layout.lanes.count,
            width: layout.width, visible: size,
            bottomClearance: toolbarHeight + FloatingActions.clearance)
          zoom = next.scale
          horizontal.scrollTo(x: next.offset.x)
          vertical.scrollTo(y: next.offset.y)
        }
    }
  #endif

  private func dates(width: CGFloat) -> some View {
    let column = width / CGFloat(PlannerAxis.count)
    return HStack(spacing: 0) {
      ForEach(layout.axis.days, id: \.self) { day in
        let current = calendar.calendar.isDate(day, inSameDayAs: today)
        let label = calendar.header(day, abbreviated: platform == "ios")
        HStack(spacing: 8) {
          Text(label.day)
            .font(.system(.title3, design: .rounded, weight: .bold))
            .frame(minWidth: 34, minHeight: 34)
            .foregroundStyle(current ? Color.ink : Color.primary)
            .background(current ? Color.gold : Color.clear, in: Circle())
          VStack(alignment: .leading, spacing: 2) {
            Text(label.weekday)
              .font(.headline).foregroundStyle(current ? Color.gold : .primary)
            Text(label.month).font(.subheadline).foregroundStyle(.secondary)
          }.lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(width: column, height: headerHeight)
        .background(current ? Color.gold.opacity(0.08) : Color.clear)
        .overlay(alignment: .leading) { Divider() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(calendar.label(day))
        .accessibilityIdentifier("planner.header." + calendar.day(day))
      }
    }
    .background(Color.ink)
    .overlay(alignment: .bottom) { Divider() }
    .overlay(alignment: .bottomLeading) {
      if let x = layout.now {
        Circle().fill(Color.gold).frame(width: 9, height: 9).offset(x: x * zoom - 4.5, y: 4.5)
      }
    }
  }

  // These 13 native strips stay independent of the lazy rows. At high zoom
  // the grid can be wider than a single device texture.
  private var grid: some View {
    let today = layout.now.map { Int($0 * CGFloat(PlannerAxis.count) / layout.width) }
    return HStack(spacing: 0) {
      ForEach(0..<PlannerAxis.count, id: \.self) { index in
        Rectangle().fill(index == today ? Color.gold.opacity(0.04) : Color.clear)
          .overlay(alignment: .leading) { Color.white.opacity(0.10).frame(width: 1) }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  @ViewBuilder private var marker: some View {
    if let x = layout.now {
      Rectangle().fill(Color.gold.opacity(0.82)).frame(width: 1.5)
        .frame(maxWidth: .infinity, alignment: .leading).offset(x: x * zoom - 0.75)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

private struct PlannerRow: View {
  let lane: PlannerLayout.Lane
  @ObservedObject var viewport: PlannerViewport
  let available: CGFloat
  let zoom: CGFloat
  @ScaledMetric(relativeTo: .subheadline) private var labelSize: CGFloat =
    platform == "ios" ? 15 : 14
  let show: (PlannerItem) -> Void

  var body: some View {
    let left = viewport.left
    ZStack(alignment: .leading) {
      Color.clear
      ForEach(lane.bars) { bar in
        // Render only the viewport and a small margin, including for a
        // single open task spanning all 13 days. Never scale a full canvas.
        let start = max(bar.start * zoom, left - 80)
        let end = min(bar.tail * zoom, left + available + 80)
        if end > start {
          button(bar, left: left, start: start, end: end).offset(x: start)
        }
      }
    }.padding(.vertical, min(5, max(3, 5 * zoom - 0.25)))
  }

  private func button(_ bar: PlannerLayout.Bar, left: CGFloat, start: CGFloat, end: CGFloat)
    -> some View
  {
    let item = bar.item
    let solid = max(0, min(bar.end * zoom, end) - start)
    let width = end - start
    let inset = max(0, left - start)
    let visible = min(end, left + available) - start
    let solidText = min(solid, visible) - inset
    // Keep the title readable after scrolling into the dashed portion.
    let availableText = max(0, solidText >= 110 ? solidText : visible - inset)
    let extra: CGFloat = bar.continues ? 16 : 0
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
            .frame(width: width + extra)
            .frame(width: width, alignment: .leading).clipped()
        }
        RoundedRectangle(cornerRadius: 12)
          .fill(item.pending ? Color(white: item.status == "open" ? 0.31 : 0.23) : item.color)
          .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(item.color.opacity(0.4)) }
          .frame(width: solid + (solid == width ? extra : 0))
          .frame(width: solid, alignment: .leading).clipped()
        HStack(spacing: 6) {
          if availableText > 102 {
            Image(systemName: item.symbol).font(.caption.bold())
          }
          Text(item.title).font(
            .system(size: labelSize * max(0.8, zoom), weight: .semibold, design: .rounded)
          )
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
