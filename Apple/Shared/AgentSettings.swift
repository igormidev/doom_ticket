import SwiftUI

struct AgentSettings: View {
  let state: Snapshot
  @EnvironmentObject private var account: Account
  @State private var confirming = false
  @State private var rotating = false
  @State private var failure: String?

  var body: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 12) {
        Text(
          L(
            "The agent can manage tasks, create habits, edit rewards and limits, log API habits and review queued photos and task proofs.",
            "O agente pode gerenciar tarefas, criar hábitos, editar recompensas e limites, registrar hábitos de API e analisar fotos e comprovantes da fila."
          )
        ).font(.callout).foregroundStyle(.secondary)
        if let key = state.agentKey {
          #if os(macOS)
            LinkLocalAgent(key: key)
          #endif
          PrivateID(value: key, isKey: true)
          Button(L("Replace key", "Trocar chave"), role: .destructive) { confirming = true }
            .disabled(rotating)
          if let failure { Text(failure).foregroundStyle(Color.berry) }
        } else {
          Text(L("Sync to load your key.", "Sincronize para obter a chave."))
        }
      }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
    } label: {
      Text(L("Personal agent · MCP", "Agente pessoal · MCP")).font(.headline)
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
    }
      .alert(L("Replace the agent key?", "Trocar a chave do agente?"), isPresented: $confirming) {
        Button(L("Replace key", "Trocar chave"), role: .destructive) {
          rotating = true
          failure = nil
          Task {
            defer { rotating = false }
            do { try await account.update("rotateAgentKey", ["confirm": true]) } catch {
              failure = error.localizedDescription
            }
          }
        }
        Button(L("Cancel", "Cancelar"), role: .cancel) {}
      } message: {
        Text(
          L("Existing connections will stop working.", "As conexões atuais deixarão de funcionar."))
      }
  }
}

#if os(macOS)
  struct LinkLocalAgent: View {
    let key: String
    @EnvironmentObject private var account: Account
    @State private var confirming = false
    @State private var linked = false
    @State private var failed = false

    var body: some View {
      VStack(alignment: .leading) {
        Button(L("Connect local MCP", "Conectar MCP neste Mac")) { confirming = true }
          .accessibilityIdentifier("agent.connect")
        if linked {
          Text(L("Key saved on this Mac.", "Chave salva neste Mac.")).foregroundStyle(Color.sea)
        }
        if failed {
          Text(L("Couldn’t save key.", "Não foi possível salvar a chave.")).foregroundStyle(
            Color.berry)
        }
      }
      .onChange(of: key) { linked = false }
      .alert(L("Connect this account?", "Conectar esta conta?"), isPresented: $confirming) {
        Button(L("Connect", "Conectar")) {
          guard account.state?.agentKey == key else { return }
          failed = false
          linked = false
          do {
            try LocalAgentFile.save(key)
            linked = true
          } catch { failed = true }
        }
        Button(L("Cancel", "Cancelar"), role: .cancel) {}
      } message: {
        Text(
          L(
            "This replaces the local MCP key. Programs running as your Mac user can use it to manage tasks, log habits and review submitted proofs, even after sign-out. Replace the key in Settings to revoke it.",
            "Substitui a chave local do MCP. Programas do seu usuário no Mac poderão organizar tarefas, registrar hábitos e analisar provas enviadas mesmo após sair. Para revogar o acesso, troque a chave em Ajustes."
          ))
      }
    }
  }

  private enum LocalAgentFile {
    static func save(_ key: String) throws {
      let fm = FileManager.default
      let dir = try fm.url(
        for: .applicationSupportDirectory, in: .userDomainMask,
        appropriateFor: nil, create: true
      ).appendingPathComponent("Doom Ticket/MCP", isDirectory: true)
      try fm.createDirectory(
        at: dir, withIntermediateDirectories: true,
        attributes: [.posixPermissions: 0o700])
      let attributes = try fm.attributesOfItem(atPath: dir.path)
      guard attributes[.type] as? FileAttributeType == .typeDirectory,
        attributes[.ownerAccountID] as? UInt32 == getuid(), UUID(uuidString: key) != nil
      else { throw CocoaError(.fileWriteNoPermission) }
      try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
      let url = dir.appendingPathComponent("agent-key")
      try Data(key.utf8).write(to: url, options: .atomic)
      try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
  }
#endif
