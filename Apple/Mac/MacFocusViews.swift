import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct MacAppPicker: View {
    @Binding var selection: [String]
    @State private var error: String?
    @State private var remove: String?
    var blocking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(selection, id: \.self) { id in
                let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
                HStack(spacing: 10) {
                    if let app {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                            .resizable().frame(width: 30, height: 30)
                    } else {
                        Image(systemName: "app.dashed").font(.title2).frame(width: 30, height: 30)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app?.deletingPathExtension().lastPathComponent ?? id).font(.body.weight(.semibold))
                        Text(id).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Button {
                        if blocking { remove = id } else { selection.removeAll { $0 == id } }
                    } label: { Image(systemName: "minus.circle").font(.title3) }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(L("Remove app", "Remover aplicativo"))
                }
            }
            Button(action: choose) {
                Label(L("Choose Mac apps", "Escolher apps do Mac"), systemImage: "plus.circle")
            }.controlSize(.large)
            if let error { Text(error).font(.callout).foregroundStyle(.red) }
        }
        .confirmationDialog(L("Allow this app without a ticket?", "Liberar este app sem bilhete?"),
                            isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }),
                            titleVisibility: .visible, presenting: remove) { id in
            Button(L("Remove block", "Remover bloqueio"), role: .destructive) { selection.removeAll { $0 == id } }
            Button(L("Cancel", "Cancelar"), role: .cancel) {}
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
    @State private var clearingBrowser = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(L("Block on this Mac", "Bloquear neste Mac"), systemImage: "lock.shield.fill")
                .font(.system(.title2, design: .rounded, weight: .bold))
            Text(L("Keep Doom Ticket open. Changes take effect immediately.",
                   "Mantenha o Doom Ticket aberto. As mudanças valem na hora."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if focus.ruleLock != nil { commitment }
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Websites", "Sites")).font(.headline)
                    HStack {
                        TextField("youtube.com", text: $address)
                            .textFieldStyle(.roundedBorder).controlSize(.large)
                            .onSubmit(addDomain)
                        Button(L("Block site", "Bloquear site"), action: addDomain)
                            .controlSize(.large).disabled(address.isEmpty)
                    }
                    if invalid {
                        Text(L("Enter a full domain, like youtube.com.", "Informe um domínio completo, como youtube.com."))
                            .font(.callout).foregroundStyle(.red)
                    }
                    ForEach(focus.sites, id: \.self) { site in
                        HStack {
                            Label(site, systemImage: "globe").lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Button { remove = site } label: { Image(systemName: "minus.circle").font(.title3) }
                                .buttonStyle(.borderless).accessibilityLabel(L("Remove domain", "Remover domínio"))
                        }
                    }
                    Text(L("Includes subdomains. The browser must share the active page with Accessibility.",
                           "Inclui subdomínios. O navegador precisa informar a página ativa à Acessibilidade."))
                        .font(.callout).foregroundStyle(.secondary)
                }.padding(8)
            }.disabled(focus.ruleLock != nil)
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Applications", "Aplicativos")).font(.headline)
                    MacAppPicker(selection: Binding(get: { focus.blockedApps }, set: focus.changeApps), blocking: true)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }.disabled(focus.ruleLock != nil)
            if focus.ruleLock == nil && (!focus.sites.isEmpty || !focus.blockedApps.isEmpty) { commitment }
            Toggle(L("Open Doom Ticket at login", "Abrir o Doom Ticket ao iniciar a sessão"),
                   isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: updateLogin))
            if login == .requiresApproval {
                Button(L("Review Login Items", "Revisar Itens de Início")) { SMAppService.openSystemSettingsLoginItems() }
            }
            if let loginError { Text(loginError).foregroundStyle(.red) }
            browser
        }
        .onAppear { focus.publishPolicy() }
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
        L("For emergency access, quit Doom Ticket and disable its extension in the browser. Your list is preserved. Reopen after the timer ends to edit it.",
          "Em uma emergência, encerre o Doom Ticket e desative a extensão no navegador. Sua lista fica salva. Reabra o app depois que o prazo acabar para editá-la.")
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
                    Text(L("You can still use tickets. You cannot change this list or clear browser rules in Doom Ticket until the timer ends. ",
                           "Você pode continuar usando bilhetes. O Doom Ticket não permitirá editar a lista nem limpar as regras do navegador até acabar o prazo. ") + recovery)
                }
                Text(L("Stays locked after a restart.",
                       "A proteção continua após reiniciar."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private var browser: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                Label(L("Extra protection in Helium and Chrome", "Proteção extra no Helium e Chrome"),
                      systemImage: "puzzlepiece.extension").font(.headline)
                Text(L("The extension blocks sites and pauses media even if you delete Doom Ticket. Remove it in the browser to stop blocking.",
                       "A extensão bloqueia sites e pausa a mídia mesmo se você apagar o Doom Ticket. Para parar, remova a extensão no navegador."))
                if focus.extensionEnabled {
                    Text(L("Open chrome://extensions, turn on Developer mode and use Load unpacked to select the Browser folder in Finder.",
                           "Em chrome://extensions, ative o modo de desenvolvedor. Clique em Carregar sem compactação e escolha a pasta Browser no Finder."))
                        .foregroundStyle(.secondary).textSelection(.enabled)
                }
                HStack {
                    Button(focus.extensionEnabled ? L("Show folder again", "Mostrar pasta novamente")
                           : L("Prepare folder", "Preparar pasta")) { focus.prepareBrowser() }
                    if focus.extensionEnabled {
                        Button(L("Clear browser rules", "Limpar regras do navegador"), role: .destructive) {
                            clearingBrowser = true
                        }
                        .disabled(focus.ruleLock != nil)
                        .confirmationDialog(L("Stop sending rules to the browser?", "Parar de enviar regras ao navegador?"),
                                            isPresented: $clearingBrowser, titleVisibility: .visible) {
                            Button(L("Clear and disconnect", "Limpar e desconectar"), role: .destructive) {
                                focus.disconnectBrowser()
                            }
                            Button(L("Cancel", "Cancelar"), role: .cancel) {}
                        }
                    }
                }
                if focus.extensionEnabled {
                    Text(L("Folder ready. Check in the browser that the extension is enabled.",
                           "Pasta pronta. Confira no navegador se a extensão está ativa."))
                        .foregroundStyle(.secondary)
                }
                if let error = focus.extensionError { Text(error).foregroundStyle(.red) }
            }.fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(8)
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
