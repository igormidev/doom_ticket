import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct MacPermissionsView: View {
    @ObservedObject private var focus = MacFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var asked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 32, weight: .medium)).foregroundStyle(.orange)
                        .symbolEffect(.pulse, isActive: asked && !reduceMotion)
                        .frame(width: 68, height: 68)
                        .background(.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 19))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DOOM TICKET  /  MAC").font(.caption.weight(.heavy)).tracking(1.2)
                            .foregroundStyle(.secondary)
                        Text(L("Allow Accessibility", "Permitir Acessibilidade"))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    }
                }
                Text(L("This lets Doom Ticket recognize a blocked site in your front browser window and bring up your tickets. You choose which apps and sites to track.",
                       "Assim o Doom Ticket reconhece um site bloqueado na janela ativa e mostra seus bilhetes. Você escolhe quais apps e sites acompanhar."))
                    .font(.title3).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 16) {
                    instruction(1, L("Open Privacy & Security → Accessibility.",
                                     "Abra Privacidade e Segurança → Acessibilidade."))
                    instruction(2, L("Turn on Doom Ticket. If it’s missing, use + and select Doom Ticket in Applications.",
                                     "Ative o Doom Ticket. Se não aparecer, use + e selecione o Doom Ticket em Aplicativos."))
                    instruction(3, L("Return here. The app continues automatically. If macOS asks, quit and reopen Doom Ticket.",
                                     "Volte para cá. O app continua automaticamente. Se o macOS solicitar, encerre e reabra o Doom Ticket."))
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 18))
                HStack(spacing: 14) {
                    Button {
                        if !asked { focus.checkPermission(prompt: true) }
                        asked = true
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label(L("Open System Settings", "Abrir Ajustes do Sistema"), systemImage: "gearshape")
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    Button(L("Check again", "Verificar de novo")) { focus.checkPermission() }
                        .buttonStyle(.borderless)
                }
                Label(L("Only selected domains and app IDs with time totals are synced. No page content or full URLs.",
                        "Só sincronizamos domínios e IDs de apps escolhidos com o tempo total. O conteúdo das páginas e URLs completas ficam de fora."),
                      systemImage: "lock.shield")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 565, alignment: .leading)
            .padding(32).frame(maxWidth: .infinity)
        }
        .onAppear { focus.checkPermission() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            focus.checkPermission()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            if !focus.authorized { focus.checkPermission() }
        }
    }

    private func instruction(_ index: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(index)).font(.system(.body, design: .rounded, weight: .bold))
                .frame(width: 25, height: 25).background(.orange.opacity(0.2), in: Circle())
            Text(text).fixedSize(horizontal: false, vertical: true).padding(.top, 3)
        }
    }
}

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
            Text(L("When a ticket expires, selected apps are hidden and blocked pages are covered. Keep Doom Ticket running. Your changes apply right away.",
                   "Quando o bilhete vence, os apps selecionados são ocultados e as páginas bloqueadas são cobertas. Mantenha o Doom Ticket aberto. Suas alterações valem na hora."))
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
                    Text(L("Includes subdomains. Detection depends on the browser exposing the active page to Accessibility.",
                           "Inclui subdomínios. A detecção depende de o navegador informar a página ativa à Acessibilidade."))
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
                Text(L("Optional. Prevent changes to this Mac’s block list for a full day, even after a restart.",
                       "Opcional. Evite mudanças na lista deste Mac por um dia inteiro, mesmo depois de reiniciar."))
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
                Text(L("Optional browser extension. Once loaded, it keeps blocking new visits even if you delete Doom Ticket. It uses a local copy of selected domains and ticket durations, covers matching tabs and pauses media when time runs out. Remove the extension in your browser to stop it.",
                       "Extensão opcional. Depois de carregada, continua bloqueando novas visitas mesmo se você apagar o Doom Ticket. Usa uma cópia local dos domínios e tempos dos bilhetes, cobre as abas desses sites e pausa a mídia quando o tempo acaba. Para interromper, remova a extensão no navegador."))
                Text(L("1. Prepare the folder below.\n2. Open chrome://extensions and enable Developer mode.\n3. Choose Load unpacked and select the Browser folder shown in Finder.",
                       "1. Prepare a pasta abaixo.\n2. Abra chrome://extensions e ative o modo de desenvolvedor.\n3. Clique em Carregar sem compactação e selecione a pasta Browser indicada no Finder."))
                    .foregroundStyle(.secondary).textSelection(.enabled)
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
