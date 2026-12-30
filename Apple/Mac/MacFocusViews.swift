import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct MacAppPicker: View {
    @Binding var selection: [String]
    @State private var error: String?
    @State private var remove: String?
    var blocking = false

    var locked = false
    @State private var expanded = false
    @Namespace private var icons
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if blocking && !selection.isEmpty {
                let count = selection.count
                let title = count == 1 ? L("1 app selected", "1 app selecionado")
                                       : L("\(count) apps selected", "\(count) apps selecionados")
                DisclosureGroup(isExpanded: $expanded) {
                    VStack(alignment: .leading, spacing: 10) { rows }.padding(.top, 8)
                } label: {
                    if expanded {
                        Text(title).font(.headline)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 36, maximum: 42), spacing: 4)],
                                  alignment: .leading, spacing: 5) {
                            ForEach(selection, id: \.self) { id in appIcon(id) }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(title)
                    }
                }
                .transaction { transaction in
                    if reduced { transaction.animation = nil }
                    else if transaction.animation != nil { transaction.animation = .snappy(duration: 0.34) }
                }
            } else {
                rows
            }
            Button(action: choose) {
                Label(L("Choose Mac apps", "Escolher apps do Mac"), systemImage: "plus.circle")
            }.controlSize(.large).disabled(locked)
            if let error { Text(error).font(.callout).foregroundStyle(.red) }
        }
        .confirmationDialog(L("Allow this app without a ticket?", "Liberar este app sem bilhete?"),
                            isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }),
                            titleVisibility: .visible, presenting: remove) { id in
            Button(L("Remove block", "Remover bloqueio"), role: .destructive) { selection.removeAll { $0 == id } }
            Button(L("Cancel", "Cancelar"), role: .cancel) {}
        }
    }

    private func appIcon(_ id: String) -> some View {
        Group {
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable()
            } else {
                Image(systemName: "app.dashed").font(.title2)
            }
        }
        .frame(width: 34, height: 34)
        .matchedGeometryEffect(id: id, in: icons)
        .accessibilityHidden(true)
    }

    private var rows: some View {
        ForEach(selection, id: \.self) { id in
            let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            HStack(spacing: 10) {
                appIcon(id)
                VStack(alignment: .leading, spacing: 1) {
                    Text(app?.deletingPathExtension().lastPathComponent ?? id).font(.body.weight(.semibold))
                    Text(id).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                Button {
                    if blocking { remove = id } else { selection.removeAll { $0 == id } }
                } label: { Image(systemName: "minus.circle").font(.title3) }
                    .buttonStyle(.borderless).disabled(locked)
                    .accessibilityLabel(L("Remove app", "Remover aplicativo"))
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.applicationBundle]
        panel.prompt = L("Add apps", "Adicionar apps")
        guard panel.runModal() == .OK else { return }
        error = nil
        var chosen = Set(selection)
        for app in panel.urls {
            guard let id = Bundle(url: app)?.bundleIdentifier,
                  FocusPolicy.canSelect(id, ownID: Bundle.main.bundleIdentifier) else {
                error = L("Some system apps and Doom Ticket can’t be selected.",
                          "Alguns apps do sistema e o Doom Ticket não podem ser selecionados.")
                continue
            }
            if !blocking && chosen.count >= 100 && !chosen.contains(id) {
                error = L("Choose up to 100 apps for each task.", "Selecione até 100 apps por tarefa.")
                continue
            }
            chosen.insert(id)
        }
        selection = chosen.sorted()
    }
}

struct MacBlockingView: View {
    @ObservedObject private var focus = MacFocus.shared
    @State private var address = ""
    @State private var invalid = false
    @State private var remove: String?
    @State private var login = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var confirmingLock = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(L("Block on this Mac", "Bloquear neste Mac"), systemImage: "lock.shield.fill")
                .font(.system(.title2, design: .rounded, weight: .bold))
            if focus.ruleLock != nil { commitment }
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Label(L("Websites", "Sites"), systemImage: "globe").font(.headline)
                    browser
                    Divider()
                    HStack {
                        TextField("youtube.com", text: $address)
                            .textFieldStyle(.roundedBorder).controlSize(.large)
                            .onSubmit(addDomain)
                        Button(L("Block site", "Bloquear site"), action: addDomain)
                            .controlSize(.large).disabled(address.isEmpty)
                    }.disabled(focus.ruleLock != nil)
                    if invalid {
                        Text(FocusPolicy.host(address).map(FocusPolicy.isMusic) == true
                             ? L("YouTube Music is exempt.", "O YouTube Music é uma exceção.")
                             : L("Enter a full domain, like youtube.com.", "Informe um domínio completo, como youtube.com."))
                            .font(.callout).foregroundStyle(.red)
                    }
                    ForEach(focus.sites, id: \.self) { site in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Label(site, systemImage: "globe").lineLimit(1).truncationMode(.middle)
                                if site == "youtube.com" {
                                    Text(L("YouTube Music stays available", "YouTube Music continua liberado"))
                                        .font(.callout).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button { remove = site } label: { Image(systemName: "minus.circle").font(.title3) }
                                .buttonStyle(.borderless).accessibilityLabel(L("Remove domain", "Remover domínio"))
                        }.disabled(focus.ruleLock != nil)
                    }
                }.padding(8)
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Applications", "Aplicativos")).font(.headline)
                    Text(L("Keep Doom Ticket running to block Mac apps.",
                           "Mantenha o Doom Ticket aberto para bloquear apps do Mac."))
                        .font(.callout).foregroundStyle(.secondary)
                    MacAppPicker(selection: Binding(get: { focus.blockedApps }, set: focus.changeApps),
                                 blocking: true, locked: focus.ruleLock != nil)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }
            if focus.ruleLock == nil && (!focus.sites.isEmpty || !focus.blockedApps.isEmpty) { commitment }
            Toggle(L("Open Doom Ticket at login", "Abrir o Doom Ticket ao iniciar a sessão"),
                   isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: updateLogin))
            if login == .requiresApproval {
                Button(L("Review Login Items", "Revisar Itens de Início")) { SMAppService.openSystemSettingsLoginItems() }
            }
            if let loginError { Text(loginError).foregroundStyle(.red) }
        }
        .task {
            while !Task.isCancelled {
                focus.checkGuard()
                try? await Task.sleep(for: .seconds(3))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login = SMAppService.mainApp.status
        }
        .confirmationDialog(L("Allow this site without a ticket?", "Liberar este site sem bilhete?"),
                            isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }),
                            titleVisibility: .visible, presenting: remove) { site in
            Button(L("Remove block", "Remover bloqueio"), role: .destructive) {
                focus.changeSites(focus.sites.filter { $0 != site })
            }
            Button(L("Cancel", "Cancelar"), role: .cancel) {}
        }
    }

    private var recovery: String {
        L("An installed Guard keeps blocking sites after you quit. You can edit the list again when the timer ends.",
          "Com o Guard instalado, os sites continuam bloqueados ao fechar o app. Você pode editar a lista de novo quando o prazo acabar.")
    }

    private var commitment: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let lock = focus.ruleLock {
                HStack {
                    Label(L("Block list locked", "Lista de bloqueio protegida"), systemImage: "lock.fill")
                        .font(.headline)
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(clockText(lock.remaining())).font(.headline.monospacedDigit())
                    }
                }
                Text(L("You can still spend tickets.", "Você ainda pode usar bilhetes."))
                Text(recovery).font(.callout).foregroundStyle(.secondary)
            } else {
                Button { confirmingLock = true } label: {
                    Label(L("Lock this list for 24 hours", "Proteger esta lista por 24 horas"),
                          systemImage: "lock.shield")
                }
                .controlSize(.large)
                .confirmationDialog(L("Keep these blocks for 24 hours?", "Manter estes bloqueios por 24 horas?"),
                                    isPresented: $confirmingLock, titleVisibility: .visible) {
                    Button(L("Lock for 24 hours", "Proteger por 24 horas")) { focus.lockRules() }
                    Button(L("Cancel", "Cancelar"), role: .cancel) {}
                } message: {
                    Text(L("You can still spend tickets. ", "Você ainda pode usar bilhetes. ") + recovery)
                }
                Text(L("Stays locked after a restart.",
                       "A proteção continua após reiniciar."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private var guardMessage: String {
        switch focus.guardStatus {
        case "ready": return L("Protection active · Helium connected", "Proteção ativa · Helium conectado")
        case "idle": return L("Protection active · Open Helium", "Proteção ativa · Abra o Helium")
        case "pending", "denied": return L("Network protected · Allow automation to see tickets in Helium.",
                                          "Rede protegida · Autorize a Automação para ver os bilhetes no Helium.")
        case "noAgent", "error": return L("Network protected · Helium unavailable", "Rede protegida · Helium indisponível")
        case "network": return L("Couldn’t apply network rules", "Falha ao aplicar regras de rede")
        case "locked": return L("The list is still locked", "A lista ainda está protegida")
        case "invalid": return L("Check the domain list", "Verifique a lista de domínios")
        default: return L("Guard unavailable · Install it using the Mac guide.",
                          "Guard indisponível · Instale pelo guia do Mac.")
        }
    }

    @ViewBuilder private var browser: some View {
        let ready = focus.guardStatus == "ready"
        Label(guardMessage, systemImage: ready ? "checkmark.shield.fill" : "info.circle")
            .foregroundStyle(ready ? Color.green : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
        Text(focus.paired
             ? L("Sites stay blocked for all Mac users. Spend tickets in Helium even after quitting.",
                 "Os sites ficam bloqueados para todos no Mac. Use bilhetes no Helium mesmo com o app fechado.")
             : L("The browser wallet needs the updated Guard and a signed-in account.",
                 "A carteira do navegador precisa do Guard atualizado e da sua conta conectada."))
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        if ["idle", "pending", "error", "denied"].contains(focus.guardStatus) {
            HStack {
                Button(L("Connect Helium", "Conectar Helium")) { focus.checkGuard(authorize: true) }
                if focus.guardStatus == "denied" {
                    Button(L("Open Automation Settings", "Abrir ajustes de Automação")) {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                    }
                }
            }
        } else if !ready {
            Button(L("Try again", "Tentar de novo")) { focus.publishPolicy() }
        }
    }

    private func addDomain() {
        guard let site = FocusPolicy.siteToAdd(address) else { invalid = true; return }
        focus.changeSites(focus.sites + [site])
        invalid = false
        address = ""
    }

    private func updateLogin(_ enabled: Bool) {
        loginError = nil
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { loginError = error.localizedDescription }
        login = SMAppService.mainApp.status
    }
}
