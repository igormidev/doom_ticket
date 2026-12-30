import SwiftUI

private struct ReviewPreview: View {
  let state: Snapshot
  @EnvironmentObject private var account: Account

  var body: some View {
    let pending = state.reviews.filter { ["pending", "running"].contains($0.status) }
    let count = state.pendingCount ?? pending.count
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(L("Review queue", "Fila de análises")).font(.headline)
        Spacer()
        if account.habitsLoaded {
          Text(count.formatted()).monospacedDigit().foregroundStyle(.secondary)
            .accessibilityIdentifier("reviews.count")
        }
      }
      if !account.habitsLoaded {
        Text(L("Couldn’t load the queue.", "Não foi possível carregar a fila."))
          .font(.subheadline).foregroundStyle(.secondary)
      } else if count == 0 {
        Text(L("All caught up.", "Nenhuma análise pendente."))
          .font(.subheadline).foregroundStyle(.secondary)
      }
      ForEach(pending.prefix(5)) { review in
        let title = review.name(in: state)
        HStack(spacing: 12) {
          if review.hasPhoto {
            ReviewThumbnail(review: review, title: title, size: 52)
          } else {
            Image(systemName: review.symbol).foregroundStyle(.secondary).accessibilityHidden(true)
          }
          HStack(spacing: 6) {
            Text(title).lineLimit(2)
            Spacer(minLength: 4)
            if review.status == "running" {
              ProgressView().controlSize(.small)
            } else {
              Text(review.createdAt, style: .relative).foregroundStyle(.secondary)
            }
          }
          .accessibilityElement(children: .combine).accessibilityIdentifier("reviews.pending")
        }.font(.subheadline)
      }
      #if os(macOS)
        if let issue = account.planReviewIssue {
          Text(issue).font(.callout).foregroundStyle(Color.orange)
        }
        if count > 0 { ReviewAction() }
      #endif
      Divider()
      Button {
        account.showReviews = true
      } label: {
        HStack {
          Text(L("Show all", "Mostrar tudo"))
          Spacer()
          Image(systemName: "chevron.right").font(.caption.bold())
        }.contentShape(Rectangle()).frame(minHeight: 32)
      }
      .buttonStyle(.plain).foregroundStyle(Color.gold)
      .accessibilityIdentifier("reviews.open")
    }.panel()
  }
}

#if os(macOS)
  private struct ReviewAction: View {
    @EnvironmentObject private var account: Account
    var body: some View {
      Button {
        Task { await account.drainQueue() }
      } label: {
        if account.reviewing {
          ProgressView().controlSize(.small)
        } else {
          Text(L("Review in order", "Analisar em ordem de chegada"))
        }
      }.buttonStyle(Primary()).disabled(account.reviewing)
    }
  }
#endif

struct ReviewHistory: View {
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @State private var page = 0
  @State private var result: ReviewPage?
  @State private var failure: String?
  @State private var retry = 0
  private let pageSize = 20

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        if let failure {
          Text(failure).foregroundStyle(Color.berry)
          Button(L("Retry", "Tentar novamente")) { retry += 1 }
        } else if let result, let state = account.state {
          if result.total == 0 {
            ContentUnavailableView(
              L("No submissions yet", "Nenhum envio ainda"), systemImage: "tray")
          } else {
            ScrollView {
              LazyVStack(alignment: .leading, spacing: 12) {
                #if os(macOS)
                  if (state.pendingCount ?? 0) > 0
                    || state.reviews.contains(where: { $0.status == "pending" })
                  {
                    ReviewAction()
                  }
                #endif
                ReviewList(state: state, reviews: result.reviews)
              }.padding()
            }.id(page).refreshable { await load() }
            if result.total > pageSize {
              Divider()
              HStack {
                Button {
                  page -= 1
                } label: {
                  Image(systemName: "chevron.backward").frame(width: 44, height: 44)
                }.disabled(page == 0)
                  .accessibilityLabel(L("Previous page", "Página anterior"))
                  .accessibilityIdentifier("reviews.previous")
                Spacer()
                Text("\(page + 1) / \((result.total + pageSize - 1) / pageSize)")
                  .font(.subheadline).monospacedDigit()
                Spacer()
                Button {
                  page += 1
                } label: {
                  Image(systemName: "chevron.forward").frame(width: 44, height: 44)
                }.disabled((page + 1) * pageSize >= result.total)
                  .accessibilityLabel(L("Next page", "Próxima página"))
                  .accessibilityIdentifier("reviews.next")
              }.padding(.horizontal, 16).buttonStyle(.plain)
            }
          }
        } else {
          ProgressView()
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle(L("All reviews", "Todas as análises"))
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Close", "Fechar")) { dismiss() }
        }
      }
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
    }
    #if os(macOS)
      .frame(width: 540, height: 590)
    #endif
    .task(id: [page, retry]) {
      result = nil
      await load()
    }
    .onChange(of: account.state?.now) {
      Task { await load() }
    }
    .onChange(of: account.reviewing) {
      if !account.reviewing { Task { await load() } }
    }
  }

  @State private var requestID = UUID()
  private func load() async {
    let id = UUID()
    requestID = id
    failure = nil
    do {
      let data: ReviewPage = try await account.request(
        "reviewPage", ["page": page, "pageSize": pageSize])
      guard id == requestID, !Task.isCancelled else { return }
      if page > 0 && page * pageSize >= data.total {
        page = max(0, (data.total - 1) / pageSize)
      } else {
        account.reviewPhotos.discardResolved(in: data.reviews)
        result = data
      }
    } catch {
      if id == requestID && !Task.isCancelled { failure = error.localizedDescription }
    }
  }
}

private struct ReviewList: View {
  let state: Snapshot
  let reviews: [Review]
  @EnvironmentObject var account: Account
  var body: some View {
    ForEach(reviews) { review in
      VStack(alignment: .leading, spacing: 10) {
        let name = review.name(in: state)
        HStack(spacing: 14) {
          if review.hasPhoto {
            ReviewThumbnail(review: review, title: name, size: 76)
          }
          VStack(alignment: .leading, spacing: 7) {
            let title = Text(name).font(.headline)
            ViewThatFits(in: .horizontal) {
              HStack {
                title.fixedSize()
                Spacer(minLength: 10)
                status(review).fixedSize()
              }
              VStack(alignment: .leading, spacing: 6) {
                title
                status(review)
              }
            }
            Label {
              HStack(spacing: 4) {
                Text(review.createdAt, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                if review.kind == "planner", let seconds = review.seconds, seconds > 0 {
                  Text("· \(duration(seconds))").fixedSize()
                }
              }
            } icon: {
              Image(systemName: review.symbol)
            }
            .foregroundStyle(.secondary).font(.caption)
            .environment(\.locale, Locale(identifier: L("en_US", "pt_BR")))
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
        if let message = review.message, !message.isEmpty {
          if review.status == "rejected" {
            Text(L("Reason for rejection", "Motivo da recusa"))
              .font(.subheadline.bold()).foregroundStyle(Color.berry)
          }
          Text(
            message == "video_expired"
              ? L("Video unavailable. Record again.", "Vídeo indisponível. Grave novamente.")
              : message
          ).textSelection(.enabled)
        }
        if let model = review.model {
          Text(model).font(.caption.monospaced()).foregroundStyle(.secondary)
        }
        #if os(macOS)
          if let log = review.logPath {
            Text(log).textSelection(.enabled).font(.caption.monospaced())
          }
          if review.status == "error" && ["photo", "planner"].contains(review.kind) {
            Button(L("Retry", "Tentar de novo")) {
              Task { await account.drainQueue(retry: review.id) }
            }.disabled(account.reviewing)
          }
        #endif
      }.panel()
    }
  }

  @ViewBuilder private func status(_ review: Review) -> some View {
    switch review.status {
    case "approved": Text(L("Approved", "Aprovada")).foregroundStyle(Color.sea)
    case "rejected": Text(L("Declined", "Recusada")).foregroundStyle(Color.berry)
    case "error": Text(L("Error", "Erro")).foregroundStyle(Color.orange)
    case "running": ProgressView().controlSize(.small)
    default: Text(L("Waiting", "Na fila")).foregroundStyle(Color.gold)
    }
  }
}

#if os(macOS)
  extension Account {
    var reviewer: Reviewer { Reviewer.settings(for: state?.userId ?? "") }
    func drainQueue(
      retry: String? = nil, plannerOnly: Bool = false, selected: [String]? = nil
    ) async {
      guard !reviewing, let session = token, selected?.isEmpty != true else { return }
      reviewing = true
      defer {
        if token == session {
          reviewActivity.running = nil
          reviewing = false
        }
      }
      do {
        guard await reviewer.status() == .ready else {
          throw Problem(
            L(
              "Sign in to your CLI in Settings first.",
              "Confira o login da CLI nos Ajustes primeiro."))
        }
        guard token == session else { return }
        planReviewIssue = nil
        var fields: [String: Any] = ["planner": true]
        if plannerOnly { fields["plannerOnly"] = true }
        if let retry { fields["reviewId"] = retry }
        var ids = (selected ?? []).makeIterator()
        repeat {
          guard token == session else { return }
          if selected != nil {
            // Do not accidentally continue with a FIFO claim after the final
            // selected item, or when another Mac finished an item first.
            guard let target = ids.next() else { break }
            fields["selected"] = true
            fields["reviewId"] = target
          }
          let job: Lease = try await request("claim", fields)
          guard let id = job.reviewId else {
            if selected != nil { continue }
            break
          }
          reviewActivity.running = id
          if job.kind == "planner" {
            try await decide(job)
            plannerRefresh &+= 1
            continue
          }
          guard !plannerOnly else { break }
          var goal = job.taskId.flatMap { state?.goal($0) }
          if goal == nil {
            // New habit on another device, or a pre-selection server.
            let snapshot = try await update("state", ["reviewPreview": true])
            let target = job.taskId ?? snapshot.reviews.first(where: { $0.id == id })?.taskId
            goal = target.flatMap { snapshot.goal($0) }
          }
          guard let goal else { continue }
          guard let photo = job.image.flatMap({ Data(base64Encoded: $0) })
          else { throw Problem(L("Photo unavailable.", "Foto indisponível.")) }
          try await decide(job, goal: goal, images: [photo], seconds: 0)
        } while retry == nil && !Task.isCancelled
      } catch {
        guard token == session else { return }
        if plannerOnly {
          planReviewIssue = error.localizedDescription
        } else {
          reviewActivity.reportFailure(
            (error as? ServerError)?.error == "review_busy"
              ? L("Another Mac is reviewing. Try again shortly.", "Outro Mac está analisando. Tente em instantes.")
              : error.localizedDescription)
        }
      }
    }
    func reviewVideo(goal: Goal, images: [Data], seconds: Int) async throws {
      guard let session = token, !reviewing, await reviewer.status() == .ready,
        session == token, !reviewing
      else {
        throw Problem(
          L(
            "Check your CLI login and wait for other reviews.",
            "Confira o login da CLI e aguarde as outras análises."))
      }
      reviewing = true
      defer { if token == session { reviewing = false } }
      let job: Lease = try await request("video", ["taskId": goal.id, "seconds": seconds])
      try await decide(job, goal: goal, images: images, seconds: seconds)
    }
    private func decide(
      _ job: Lease, goal: Goal? = nil, images: [Data] = [], seconds: Int = 0
    ) async throws {
      guard let session = token, let id = job.reviewId, let lease = job.lease else {
        throw Problem(L("Missing review.", "Análise ausente."))
      }
      let engine = reviewer
      var fields: [String: Any] = ["reviewId": id, "lease": lease, "model": engine.label]
      do {
        let verdict: Verdict
        if let goal {
          verdict = try await engine.judge(
            goal: goal, submission: job, images: images, seconds: seconds)
        } else {
          verdict = try await engine.judge(task: job)
        }
        fields["status"] = verdict.approved ? "approved" : "rejected"
        fields["message"] = verdict.reason
      } catch {
        fields["status"] = "error"
        fields["message"] = error.localizedDescription
        fields["logPath"] = engine.saveLog(id: id, error: error)
      }
      guard session == token else { throw CancellationError() }
      do {
        fields["reviewPreview"] = true
        try await update("result", fields)
        reviewActivity.finished(
          id: id, title: job.title ?? goal?.title ?? L("Task", "Tarefa"),
          status: fields["status"] as? String ?? "error")
      } catch let error as ServerError where error.error == "unknown_review" {
        // A removed task also removes in-flight reviews. Continue with the queue.
        let snapshot = try await update("state")
        if let goal, snapshot.goal(goal.id) != nil { throw error }
      }
    }
  }

  struct ProviderSettings: View {
    let accountId: String
    @AppStorage("provider") var provider = "codex"
    @AppStorage("codexModel") var codexModel = ""
    @AppStorage("claudeModel") var claudeModel = ""
    @AppStorage("effort") var effort = "medium"
    @AppStorage("fast") var fast = false
    @State var status: Reviewer.Status?
    @State private var refresh = 0
    var codex: Bool { provider == "codex" }
    var body: some View {
      VStack(alignment: .leading, spacing: 14) {
        Label(L("AI on this Mac", "IA neste Mac"), systemImage: "sparkles").font(.title2.bold())
        Picker(L("Provider", "Provedor"), selection: $provider) {
          Text("Codex").tag("codex")
          Text("Claude Code").tag("claude")
        }.pickerStyle(.segmented)
        HStack {
          switch status {
          case .ready:
            Label(L("Signed in", "Sessão ativa"), systemImage: "checkmark.circle.fill")
              .foregroundStyle(Color.sea)
          case .missing:
            Text(L("CLI not installed", "CLI não instalada")).foregroundStyle(Color.berry)
          case .subscriptionRequired:
            Text(
              L(
                "Sign in with a subscription. API billing is disabled.",
                "Entre com uma assinatura. A cobrança por API está desativada.")
            )
            .foregroundStyle(Color.berry)
          case .loggedOut:
            Text(
              L("Run in Terminal", "Execute no Terminal") + " · "
                + (codex ? "codex login" : "claude auth login")
            ).textSelection(.enabled)
          case nil: ProgressView().controlSize(.small)
          }
          Spacer()
          Button(L("Recheck", "Verificar")) { refresh += 1 }
        }
        Link(
          L("Installation and sign-in guide", "Guia de instalação e login"),
          destination: URL(
            string: codex
              ? "https://developers.openai.com/codex/cli/"
              : "https://code.claude.com/docs/en/quickstart")!)
        TextField(
          L("Model ID (blank uses CLI default)", "ID do modelo (vazio usa o padrão da CLI)"),
          text: codex ? $codexModel : $claudeModel
        ).textFieldStyle(.roundedBorder)
        Picker(L("Reasoning effort", "Esforço de raciocínio"), selection: $effort) {
          Text(L("Low", "Baixo")).tag("low")
          Text(L("Medium", "Médio")).tag("medium")
          Text(L("High", "Alto")).tag("high")
        }
        if codex { Toggle(L("Fast service tier", "Modo rápido"), isOn: $fast) }
        Text(
          L(
            "This Mac automatically sends task evidence to the selected provider. Habit photos wait for manual review. Your plan’s limits apply. Anyone using this macOS profile shares its CLI login.",
            "Este Mac envia automaticamente as provas de tarefas ao provedor escolhido. Fotos de hábitos aguardam sua solicitação. Valem os limites do plano. Quem usar este perfil do macOS compartilha o login da CLI."
          )
        )
        .font(.callout).foregroundStyle(.secondary)
      }.panel().task(id: provider + String(refresh)) {
        status = nil
        let check = Reviewer(provider: provider, model: "", effort: effort, fast: fast)
        let result = await check.status()
        if !Task.isCancelled { status = result }
      }
    }
  }
#endif

struct APIEndpoint: View {
  let method: String
  let path: String

  var body: some View {
    let verb = Text(verbatim: method).font(.caption.bold().monospaced())
      .foregroundStyle(Color.sea)
    let address = Text(verbatim: API.base + path)
      .font(.footnote).textSelection(.enabled)
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) {
        verb
        address
      }.fixedSize()
      VStack(alignment: .leading, spacing: 5) {
        verb
        address.fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

struct Preferences: View {
  #if os(macOS)
    @AppStorage("navigationOnTop") private var navigationOnTop = false
  #endif
  let state: Snapshot
  @AppStorage("language") var language = portuguese ? "pt-BR" : "en"
  @AppStorage("guideComplete") var guideComplete = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      let email = Text(verbatim: state.email).lineLimit(1).textSelection(.enabled)
      ViewThatFits(in: .horizontal) {
        email.font(.headline).fixedSize()
        email.font(.subheadline.weight(.semibold)).fixedSize()
        ScrollView(.horizontal, showsIndicators: false) {
          email.font(.subheadline.weight(.semibold)).fixedSize()
        }
      }
      Picker(L("Language", "Idioma"), selection: $language) {
        Text("English").tag("en")
        Text("Português").tag("pt-BR")
      }.pickerStyle(.segmented)
      #if os(macOS)
        Picker(L("Navigation", "Navegação"), selection: $navigationOnTop) {
          Text(L("Sidebar", "Barra lateral")).tag(false)
          Text(L("Top tabs", "Abas no topo")).tag(true)
        }.pickerStyle(.segmented).accessibilityIdentifier("settings.navigation")
      #endif
      Label(state.timezone.replacingOccurrences(of: "_", with: " "), systemImage: "globe")
        .font(.caption).foregroundStyle(.secondary)
      #if os(iOS)
        Button { guideComplete = false } label: {
          Label(L("Replay setup guide", "Rever guia de configuração"), systemImage: "play.circle")
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }.accessibilityIdentifier("settings.guide")
      #endif
    }.panel()
    #if os(iOS)
      ReviewPreview(state: state)
    #endif
    InsightsPreview(state: state)
    #if os(macOS)
      MacBlockingView().panel()
      ProviderSettings(accountId: state.userId).defaultAppStorage(
        Reviewer.preferences(state.userId))
    #else
      PhoneBlockPicker().panel()
    #endif
    VStack(alignment: .leading, spacing: 10) {
      Label(L("Integrations", "Integração"), systemImage: "puzzlepiece.extension.fill")
        .font(.system(.headline, design: .rounded))
      AgentSettings(state: state).integrationPanel()
      legacyAPI.integrationPanel()
    }.panel()
    AccountActions().padding(.horizontal, 4)
  }

  private var legacyAPI: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 10) {
        Text(
          L(
            "This legacy ID lists today’s API habits and grants access to their rewards.",
            "Este ID permite listar os hábitos de API de hoje e liberar suas recompensas."
          )
        ).font(.callout).foregroundStyle(.secondary)
        PrivateID(value: state.apiId)
        APIEndpoint(method: "POST", path: "list")
        Link(
          destination: URL(
            string: "https://github.com/igormidev/doom_ticket/blob/main/docs/api.md")!
        ) {
          Label(L("API guide", "Guia da API"), systemImage: "arrow.up.right.square")
            #if os(iOS)
              .frame(minHeight: 44)
            #endif
        }
      }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
    } label: {
      Text(L("Legacy API", "API anterior")).font(.headline)
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
    }
  }
}

private extension View {
  func integrationPanel() -> some View {
    disclosureGroupStyle(CardDisclosureStyle(inset: true))
      .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 14))
  }
}

private struct InsightsPreview: View {
  let state: Snapshot
  @EnvironmentObject private var account: Account
  @Environment(\.dynamicTypeSize) private var textSize
  @State private var expanded = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label(L("Insights", "Análises"), systemImage: "chart.bar.fill")
        .font(.system(.headline, design: .rounded))
      Text(L("Last 7 days · all devices", "Últimos 7 dias · todos os dispositivos"))
        .font(.subheadline).foregroundStyle(.secondary)
      if account.analyticsLoaded {
        let totals = WeekSummary(state)
        let layout = textSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
          : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
          metric(L("Earned", "Recebido"), value: duration(totals.earned),
                 symbol: "arrow.down.left", tint: .sea)
          metric(L("Used", "Usado"), value: duration(totals.used),
                 symbol: "arrow.up.right", tint: .iris)
          metric(L("Daily avg.", "Média/dia"), value: duration(totals.average),
                 symbol: "calendar", tint: .gold)
        }
      } else if account.refreshing {
        ProgressView().frame(maxWidth: .infinity, minHeight: 60)
      } else {
        Button(L("Retry insights", "Recarregar análises")) { Task { await account.refresh() } }
          .buttonStyle(.borderless).frame(minHeight: 44)
      }
      Button { expanded = true } label: {
        HStack {
          Text(L("See more", "Ver mais"))
          Spacer()
          Image(systemName: "chevron.forward").font(.subheadline.weight(.heavy))
        }.frame(minHeight: 44).contentShape(Rectangle())
      }
      .font(.headline).buttonStyle(.plain).foregroundStyle(Color.gold)
      .accessibilityIdentifier("settings.insights")
      .accessibilityHint(L("Show charts and ticket history", "Abrir gráficos e histórico de bilhetes"))
    }
    .panel()
    .sheet(isPresented: $expanded) { FullInsights() }
  }

  private func metric(_ title: String, value: String, symbol: String, tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      Image(systemName: symbol).font(.headline).foregroundStyle(tint)
      Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
      Text(value).font(.system(.subheadline, design: .rounded, weight: .bold))
        .minimumScaleFactor(0.78).monospacedDigit()
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    .accessibilityElement(children: .combine)
  }
}

private struct FullInsights: View {
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        if let state = account.state, account.analyticsLoaded {
          Analytics(state: state).padding(18).frame(maxWidth: 930)
        } else if account.refreshing {
          ProgressView().frame(maxWidth: .infinity, minHeight: 180)
        } else {
          Button(L("Try again", "Tentar de novo")) { Task { await account.refresh() } }
            .buttonStyle(Primary()).padding()
        }
      }
      .refreshable { await account.refresh() }
      .navigationTitle(L("Insights", "Análises"))
      .background(Color.ink.ignoresSafeArea())
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button(L("Done", "Concluir")) { dismiss() }
            .accessibilityIdentifier("insights.done")
        }
      }
    }
    .onAppear { account.trackInsights() }
    #if os(macOS)
      .frame(minWidth: 560, idealWidth: 760, minHeight: 400, idealHeight: 680)
    #endif
  }
}
