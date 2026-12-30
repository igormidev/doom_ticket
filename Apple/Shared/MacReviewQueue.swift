#if os(macOS)
  import SwiftUI

  /// Keep the current job and short-lived feedback across tab changes. No
  /// evidence, model output or user identifiers are retained by the notices.
  @MainActor final class ReviewActivity: ObservableObject {
    struct Notice: Identifiable {
      let id = UUID()
      let text: String
      let status: String
    }
    @Published var running: String?
    @Published private(set) var notices: [Notice] = []

    func reset() {
      running = nil
      notices.removeAll()
    }

    func finished(id: String, title: String, status: String) {
      if running == id { running = nil }
      show(Notice(text: title, status: status))
    }

    func reportFailure(_ message: String) {
      show(Notice(text: message, status: "error"))
    }

    private func show(_ notice: Notice) {
      notices.append(notice)
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(notice.status == "error" ? 6 : 3))
        self?.notices.removeAll { $0.id == notice.id }
      }
    }
  }

  private struct ReviewOutcome {
    let label: String
    let icon: String
    let color: Color

    init(_ status: String) {
      switch status {
      case "approved":
        label = L("Approved", "Aprovada")
        icon = "checkmark.circle.fill"
        color = .sea
      case "rejected":
        label = L("Declined", "Recusada")
        icon = "xmark.circle.fill"
        color = .berry
      default:
        label = L("Review failed", "Erro na análise")
        icon = "exclamationmark.triangle.fill"
        color = .orange
      }
    }
  }

  struct MacReviewQueue: View {
    let state: Snapshot
    @EnvironmentObject private var account: Account

    var body: some View {
      ReviewBoard(state: state, activity: account.reviewActivity)
        .id(state.userId)
    }
  }

  private struct ReviewBoard: View {
    let state: Snapshot
    @ObservedObject var activity: ReviewActivity
    @EnvironmentObject private var account: Account
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selecting = false
    @State private var selected = [String]()
    @State private var queuePage = 0
    @State private var historyPage = 0
    @State private var queue: ReviewPage?
    @State private var history: ReviewPage?
    @State private var failure: String?
    @State private var retry = 0
    private let pageSize = 12
    private let historyWidth: CGFloat = 276

    private var motion: Animation? { reduceMotion ? nil : .smooth(duration: 0.32) }

    private struct Request: Equatable {
      let now: Date
      let queue, history, retry: Int
    }

    var body: some View {
      GeometryReader { viewport in
        let width = max(0, viewport.size.width - 40)
        let compact = width < 646
        let layout = compact ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 20))
        layout {
          pending(width: compact ? width : max(0, width - historyWidth - 20))
          recent
            .frame(width: compact ? width : historyWidth,
                   height: compact ? max(158, viewport.size.height * 0.35) : nil)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 20).padding(.bottom, 18)
      }
      .overlay(alignment: .bottom) { notices }
      .task(id: Request(now: state.now, queue: queuePage, history: historyPage, retry: retry)) {
        await load()
      }
      .onChange(of: activity.running) { _, id in
        if let id { selected.removeAll { $0 == id } }
      }
    }

    private func load() async {
      do {
        let next: ReviewPage = try await account.request("reviewPage", [
          "section": "queue", "page": queuePage, "pageSize": pageSize,
        ])
        try Task.checkCancellation()
        let recent: ReviewPage = try await account.request("reviewPage", [
          "section": "history", "page": historyPage, "pageSize": pageSize,
        ])
        try Task.checkCancellation()
        let lastQueue = max(0, (next.total - 1) / pageSize)
        let lastHistory = max(0, (recent.total - 1) / pageSize)
        guard queuePage <= lastQueue, historyPage <= lastHistory else {
          queuePage = min(queuePage, lastQueue)
          historyPage = min(historyPage, lastHistory)
          return
        }
        account.reviewPhotos.discardResolved(in: recent.reviews)
        withAnimation(queue == nil ? nil : motion) {
          failure = nil
          queue = next
          history = recent
          selected.removeAll { id in
            recent.reviews.contains { $0.id == id }
              || (next.total <= pageSize && !next.reviews.contains { $0.id == id })
          }
          if next.total == 0 { selecting = false }
        }
      } catch {
        if !Task.isCancelled { failure = error.localizedDescription }
      }
    }

    private func pending(width: CGFloat) -> some View {
      let count = queue?.total ?? state.pendingCount ?? 0
      let columns = width >= 720 ? 3 : width >= 340 ? 2 : 1
      // Leave enough room for the hover scale at either edge of the scroll view.
      let edge = max(1, (width - CGFloat(columns - 1) * 14 - 12) / CGFloat(columns))
      return VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 8) {
          Text(L("Pending", "Na fila")).font(.headline)
          Text(count.formatted()).foregroundStyle(.secondary).monospacedDigit()
            .accessibilityIdentifier("reviews.count")
          Spacer()
          if account.reviewing { ProgressView().controlSize(.small) }
        }
        actions.disabled(count == 0 || queue == nil)
        if let failure {
          HStack {
            Text(failure).foregroundStyle(Color.berry)
            Button(L("Retry", "Tentar de novo")) { retry += 1 }
          }
        }
        if let issue = account.planReviewIssue {
          Text(issue).foregroundStyle(Color.orange)
        }
        if let queue, !queue.reviews.isEmpty {
          ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(edge), spacing: 14), count: columns), spacing: 14) {
              ForEach(queue.reviews) { review in
                let running = review.status == "running" || activity.running == review.id
                ReviewCard(
                  review: review, title: review.name(in: state), edge: edge, running: running,
                  selecting: selecting && !running, selected: selected.contains(review.id)
                ) {
                  if let index = selected.firstIndex(of: review.id) {
                    selected.remove(at: index)
                  } else {
                    selected.append(review.id)
                  }
                }
                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
              }
            }.padding(.vertical, 6)
          }
          .workspaceScroll().id(queuePage)
        } else {
          empty(L("Queue clear", "Fila em dia"), loading: queue == nil)
        }
        navigation(total: count, index: $queuePage)
      }.frame(width: width, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var actions: some View {
      HStack(spacing: 8) {
        Button {
          let ids = selecting ? selected : nil
          guard ids?.isEmpty != true else { return }
          selecting = false
          selected = []
          historyPage = 0
          Task { await account.drainQueue(selected: ids) }
        } label: {
          HStack(spacing: 7) {
            Image(systemName: "play.fill").font(.caption.bold())
            Text(selecting
              ? L("Run selected", "Rodar seleção") + " (\(selected.count))"
              : L("Run all", "Rodar todos"))
          }
          .font(.system(size: 15, weight: .bold, design: .rounded))
          .frame(maxWidth: .infinity, minHeight: 40)
          .background(Color.gold, in: RoundedRectangle(cornerRadius: 12))
          .foregroundStyle(Color.ink)
          .contentShape(Rectangle())
        }
        .disabled(account.reviewing || (selecting && selected.isEmpty))
        .accessibilityIdentifier(selecting ? "queue.runSelection" : "queue.runAll")
        Button {
          withAnimation(motion) {
            selecting.toggle()
            selected = []
          }
        } label: {
          Text(selecting ? L("Cancel", "Cancelar") : L("Select", "Selecionar"))
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .frame(minWidth: 105, minHeight: 40)
            .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("queue.select")
      }.buttonStyle(.plain)
    }

    private var recent: some View {
      VStack(alignment: .leading, spacing: 12) {
        Text(L("History", "Histórico")).font(.headline)
        if let history, !history.reviews.isEmpty {
          ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
              ForEach(history.reviews) { review in
                ReviewRecord(review: review, title: review.name(in: state))
                  .transition(.move(edge: .leading).combined(with: .opacity))
              }
            }
          }.workspaceScroll().id(historyPage)
        } else {
          empty(L("No reviews yet", "Nenhuma análise ainda"), loading: history == nil)
        }
        navigation(total: history?.total ?? 0, index: $historyPage)
      }
      .padding(14)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .ticketSurface(Color.black.opacity(0.16))
    }

    @ViewBuilder private func empty(_ title: String, loading: Bool) -> some View {
      Group {
        if loading && failure == nil { ProgressView().controlSize(.small) }
        else if !loading { Text(title).foregroundStyle(.secondary) }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func navigation(total: Int, index: Binding<Int>) -> some View {
      let pages = (total + pageSize - 1) / pageSize
      if pages > 1 {
        HStack {
          Button { index.wrappedValue -= 1 } label: {
            Image(systemName: "chevron.left").frame(width: 40, height: 28).contentShape(Rectangle())
          }
          .accessibilityLabel(L("Previous page", "Página anterior"))
          .disabled(index.wrappedValue == 0)
          Spacer()
          Text("\(index.wrappedValue + 1) / \(pages)").monospacedDigit()
          Spacer()
          Button { index.wrappedValue += 1 } label: {
            Image(systemName: "chevron.right").frame(width: 40, height: 28).contentShape(Rectangle())
          }
          .accessibilityLabel(L("Next page", "Próxima página"))
          .disabled(index.wrappedValue + 1 >= pages)
        }.buttonStyle(.plain)
      }
    }

    private var notices: some View {
      VStack(spacing: 8) {
        ForEach(activity.notices.suffix(3)) { notice in
          let outcome = ReviewOutcome(notice.status)
          HStack(spacing: 9) {
            Image(systemName: outcome.icon).foregroundStyle(outcome.color)
            Text(outcome.label).bold()
            Text(notice.text).lineLimit(2)
          }
          .padding(.horizontal, 18).padding(.vertical, 12)
          .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
          .overlay(RoundedRectangle(cornerRadius: 14).stroke(outcome.color.opacity(0.4)))
          .shadow(radius: 12, y: 5)
          .transition(.move(edge: .bottom).combined(with: .opacity))
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("queue.toast")
        }
      }.padding(24).allowsHitTesting(false)
        .animation(motion, value: activity.notices.map(\.id))
    }
  }

  private struct ReviewCard: View {
    let review: Review
    let title: String
    let edge: CGFloat
    let running: Bool
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
      // Keep the perforation in the caption, below the full-bleed photo.
      let shape = TicketCardShape(radius: 16, stripHeight: 31)
      VStack(alignment: .leading, spacing: 0) {
        if review.hasPhoto {
          ReviewThumbnail(review: review, title: title, size: edge, grid: true)
        } else {
          Image(systemName: review.symbol).font(.largeTitle).foregroundStyle(Color.iris)
            .frame(width: edge, height: edge).background(Color.iris.opacity(0.08))
        }
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.headline).lineLimit(1)
          if running {
            HStack(spacing: 6) {
              ProgressView().controlSize(.mini)
              Text(L("Reviewing…", "Analisando…")).foregroundStyle(Color.gold)
            }
          } else {
            Text(review.createdAt, format: .dateTime.day().month(.abbreviated).hour().minute())
              .foregroundStyle(.secondary).lineLimit(1)
          }
        }.padding(12)
      }
      .frame(width: edge, alignment: .leading)
      .ticketSurface(Color.white.opacity(0.08), radius: shape.radius, stripHeight: shape.stripHeight)
      .clipShape(shape)
      .opacity(selecting && !selected ? 0.60 : 1)
      .accessibilityHidden(selecting)
      .overlay {
        if selecting {
          Button(action: toggle) {
            Color.clear.overlay(alignment: .topTrailing) {
              Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title).foregroundStyle(selected ? Color.gold : Color.white)
                .background(.black.opacity(0.48), in: Circle()).padding(10)
            }.contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(title)
          .accessibilityAddTraits(selected ? .isSelected : [])
          .accessibilityIdentifier("queue.toggle.\(review.id)")
        }
      }
      .overlay {
        shape.stroke(
          selecting && (selected || hovered) ? Color.gold : Color.white.opacity(0.08),
          lineWidth: selected ? 3 : hovered && selecting ? 2 : 1
        ).allowsHitTesting(false)
      }
      .scaleEffect(selecting && hovered && !reduceMotion ? 1.03 : 1)
      .onHover { hovered = $0 }
      .animation(reduceMotion ? nil : .snappy(duration: 0.19), value: hovered)
      .animation(reduceMotion ? nil : .snappy(duration: 0.19), value: selected)
    }
  }

  private struct ReviewRecord: View {
    let review: Review
    let title: String
    @EnvironmentObject private var account: Account

    var body: some View {
      let outcome = ReviewOutcome(review.status)
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 6) {
          Label(outcome.label, systemImage: outcome.icon).foregroundStyle(outcome.color)
          Spacer(minLength: 0)
          Text(review.completedAt ?? review.createdAt, format: .dateTime.day().month(.abbreviated).hour().minute())
            .foregroundStyle(.secondary)
        }.font(.caption.weight(.semibold))
        Text(title).font(.headline).fixedSize(horizontal: false, vertical: true)
        if let message = review.message, !message.isEmpty {
          Text(message == "video_expired" ? L("Record again.", "Grave novamente.") : message)
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
        }
        if let log = review.logPath { Text(log).font(.caption.monospaced()).textSelection(.enabled) }
        if review.status == "error" && review.kind != "video" {
          HStack {
            if review.hasPhoto { ReviewThumbnail(review: review, title: title, size: 44) }
            Button(L("Retry", "Tentar de novo")) {
              Task { await account.drainQueue(retry: review.id) }
            }.disabled(account.reviewing)
          }
        }
        Divider().padding(.top, 6)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
#endif
