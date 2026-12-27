import SwiftUI

struct ReviewList: View {
  let state: Snapshot
  @EnvironmentObject var account: Account
  var body: some View {
    #if os(macOS)
      Button {
        Task { await account.drainQueue() }
      } label: {
        if account.reviewing {
          ProgressView().controlSize(.small)
        } else {
          Label(L("Review oldest first", "Analisar em ordem de chegada"), systemImage: "sparkles")
        }
      }.buttonStyle(Primary()).disabled(
        account.reviewing || !state.reviews.contains { $0.status == "pending" })
    #else
      Text(
        L(
          "Run reviews on your Mac. Results appear here automatically.",
          "Execute as análises no Mac. Os resultados aparecerão aqui automaticamente.")
      )
      .foregroundStyle(.secondary)
    #endif
    if state.reviews.isEmpty {
      Label(L("No submissions yet", "Nenhum envio ainda"), systemImage: "tray").panel()
    }
    ForEach(
      state.reviews.sorted { a, b in
        let ranks = ["running": 0, "pending": 1, "error": 2]
        let x = ranks[a.status] ?? 3
        let y = ranks[b.status] ?? 3
        if x != y { return x < y }
        return x == 3 ? a.createdAt > b.createdAt : a.createdAt < b.createdAt
      }
    ) { review in
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text(state.goal(review.taskId)?.title ?? "—").font(.headline)
          Spacer()
          switch review.status {
          case "approved": Text(L("Approved", "Aprovada")).foregroundStyle(Color.sea)
          case "rejected": Text(L("Declined", "Recusada")).foregroundStyle(Color.berry)
          case "error": Text(L("Error", "Erro")).foregroundStyle(Color.orange)
          case "running": ProgressView().controlSize(.small)
          default: Text(L("Waiting", "Na fila")).foregroundStyle(Color.gold)
          }
        }
        Label(
          review.createdAt.formatted(date: .abbreviated, time: .shortened),
          systemImage: review.kind == "photo" ? "camera" : "video"
        )
        .foregroundStyle(.secondary).font(.caption)
        if let message = review.message, !message.isEmpty {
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
          if review.status == "error" && review.kind == "photo" {
            Button(L("Retry", "Tentar de novo")) {
              Task { await account.drainQueue(retry: review.id) }
            }.disabled(account.reviewing)
          }
        #endif
      }.panel()
    }
  }
}

#if os(macOS)
  extension Account {
    var reviewer: Reviewer { Reviewer.settings(for: state?.userId ?? "") }
    func drainQueue(retry: String? = nil) async {
      guard !reviewing, let session = token else { return }
      reviewing = true
      defer { if token == session { reviewing = false } }
      do {
        guard await reviewer.status() == .ready else {
          throw Problem(
            L(
              "Sign in to your CLI in Settings first.",
              "Confira o login da CLI nos Ajustes primeiro."))
        }
        repeat {
          guard token == session else { return }
          let job: Lease = try await request("claim", retry.map { ["reviewId": $0] } ?? [:])
          guard let id = job.reviewId else { break }
          let snapshot = try await update("state")
          guard let row = snapshot.reviews.first(where: { $0.id == id }),
            let goal = snapshot.goal(row.taskId),
            let photo = job.image.flatMap({ Data(base64Encoded: $0) })
          else { throw Problem(L("Photo unavailable.", "Foto indisponível.")) }
          try await decide(job, goal: goal, images: [photo], seconds: 0)
        } while retry == nil && !Task.isCancelled
      } catch { if token == session { problem = error.localizedDescription } }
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
    private func decide(_ job: Lease, goal: Goal, images: [Data], seconds: Int) async throws {
      guard let session = token, let id = job.reviewId, let lease = job.lease else {
        throw Problem(L("Missing review.", "Análise ausente."))
      }
      let engine = reviewer
      var fields: [String: Any] = ["reviewId": id, "lease": lease, "model": engine.label]
      do {
        let verdict = try await engine.judge(goal: goal, images: images, seconds: seconds)
        fields["status"] = verdict.approved ? "approved" : "rejected"
        fields["message"] = verdict.reason
      } catch {
        fields["status"] = "error"
        fields["message"] = error.localizedDescription
        fields["logPath"] = engine.saveLog(id: id, error: error)
      }
      guard session == token else { throw CancellationError() }
      try await update("result", fields)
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
            "Images go to the selected provider through your signed-in CLI. Your plan’s limits apply. Anyone using this macOS profile shares its CLI login.",
            "As imagens vão ao provedor pela CLI conectada. Valem os limites do plano. Quem usar este perfil do macOS compartilha o login da CLI."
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

struct Preferences: View {
  let state: Snapshot
  @EnvironmentObject var account: Account
  @AppStorage("language") var language = portuguese ? "pt-BR" : "en"
  @AppStorage("guideComplete") var guideComplete = false
  @State var deleting = false
  @State var busy = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(state.email).font(.headline)
      Picker(L("Language", "Idioma"), selection: $language) {
        Text("English").tag("en")
        Text("Português").tag("pt-BR")
      }.pickerStyle(.segmented)
      Text(state.timezone).font(.caption.monospaced()).foregroundStyle(.secondary)
    }.panel()
    #if os(macOS)
      MacBlockingView().panel()
      ProviderSettings(accountId: state.userId).defaultAppStorage(
        Reviewer.preferences(state.userId))
    #else
      VStack(alignment: .leading, spacing: 14) {
        PhoneBlockPicker()
        Button(L("Replay setup guide", "Rever guia de configuração")) { guideComplete = false }
      }.panel()
    #endif
    VStack(alignment: .leading, spacing: 10) {
      Label(L("Personal automation", "Automação pessoal"), systemImage: "lock.shield").font(
        .headline)
      Text(
        L(
          "This ID lets an agent list all API tasks and award time. Share only with a trusted agent.",
          "Com este ID, um agente pode listar tarefas de API e liberar tempo. Compartilhe só com agentes de confiança."
        ))
      PrivateID(value: state.apiId)
      Text("POST " + API.base + "list").textSelection(.enabled).font(.caption.monospaced())
      Link(
        L("API guide", "Guia da API"),
        destination: URL(string: "https://github.com/igormidev/doom_ticket/blob/main/docs/api.md")!)
    }.panel()
    HStack {
      Button(L("Sign out", "Sair")) { leave(false) }
      Spacer()
      Button(L("Delete account", "Excluir conta"), role: .destructive) { deleting = true }
    }.disabled(busy || account.reviewing).panel()
      .confirmationDialog(
        L(
          "Delete all tasks, tickets and history on every device?",
          "Excluir tarefas, bilhetes e histórico em todos os dispositivos?"),
        isPresented: $deleting, titleVisibility: .visible
      ) {
        Button(L("Delete permanently", "Excluir definitivamente"), role: .destructive) {
          leave(true)
        }
        Button(L("Cancel", "Cancelar"), role: .cancel) {}
      }
  }
  func leave(_ delete: Bool) {
    busy = true
    Task {
      defer { busy = false }
      do { try await account.forget(delete: delete) } catch {
        account.problem = error.localizedDescription
      }
    }
  }
}
