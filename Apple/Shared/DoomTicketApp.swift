import SwiftUI

struct Primary: ButtonStyle {
  var color: Color = .gold
  @ScaledMetric(relativeTo: .title3) private var labelSize: CGFloat = platform == "mac" ? 19 : 21
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: labelSize, weight: .heavy, design: .rounded))
      .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, 16).padding(.vertical, 12)
      .frame(maxWidth: .infinity, minHeight: platform == "mac" ? 50 : 56)
      .background(color, in: RoundedRectangle(cornerRadius: 15))
      .contentShape(Rectangle())
      .foregroundStyle(Color.ink).opacity(enabled ? 1 : 0.45)
      .scaleEffect(configuration.isPressed ? 0.97 : 1)
  }
}

extension View {
  func panel() -> some View {
    self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .ticketSurface(radius: 22).contentShape(Rectangle())
  }

  fileprivate func fieldPanel() -> some View {
    self.padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22))
  }
}

struct RowHighlight: ViewModifier {
  var radius: CGFloat = 10
  #if os(macOS)
    @State private var hovered = false
  #endif
  func body(content: Content) -> some View {
    #if os(macOS)
      content
        .background(.white.opacity(hovered ? 0.08 : 0), in: RoundedRectangle(cornerRadius: radius))
        .onHover { hovered = $0 }
    #else
      content
    #endif
  }
}

struct Wordmark: View {
  var body: some View {
    HStack(spacing: 9) {
      Image(systemName: "ticket.fill").font(.title2).foregroundStyle(Color.gold).rotationEffect(
        .degrees(-17))
      Text("Doom Ticket").font(.system(.title3, design: .rounded, weight: .black))
        .lineLimit(1).minimumScaleFactor(0.8).allowsTightening(true)
    }
  }
}
struct Root: View {
  @EnvironmentObject var account: Account
  @Environment(\.scenePhase) var phase
  #if os(macOS)
    @ObservedObject var focus = MacFocus.shared
  #else
    @ObservedObject var phone = PhoneControls.shared
    @AppStorage("guideComplete") var guideComplete = false
  #endif
  var body: some View {
    Group {
      if account.token == nil {
        Login()
      } else if let state = account.state {
        #if os(macOS)
          if focus.authorized {
            Workspace(state: state)
          } else {
            MacPermissionsView()
          }
        #else
          if phone.approved && guideComplete {
            Workspace(state: state)
          } else {
            PhoneGuide().safeAreaInset(edge: .bottom, spacing: 0) {
              AccountActions(compact: true).frame(maxWidth: .infinity).background(Color.ink)
            }
          }
        #endif
      } else {
        VStack(spacing: 18) {
          Wordmark()
          if let problem = account.problem {
            Text(problem)
            Button(L("Try again", "Tentar de novo")) { Task { await account.refresh() } }
            AccountActions(compact: true)
          } else {
            ProgressView()
          }
        }.padding()
      }
    }
    .task {
      #if os(macOS)
        focus.start { target in
          account.openWallet(target)
          NSApp.activate(ignoringOtherApps: true)
          NSApp.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
        }
      #endif
      await account.refresh()
      while !Task.isCancelled {
        // Wake just after the account's midnight, even when the last sync
        // was seconds ago. Never assume a calendar day lasts 24 hours.
        var delay: TimeInterval = 30
        if let state = account.state {
          let calendar = PlannerCalendar(zone: state.timezone)
          let now = account.now
          delay = min(delay, calendar.adding(1, to: now).timeIntervalSince(now) + 0.5)
        }
        do { try await Task.sleep(for: .seconds(max(1, delay))) } catch { return }
        #if os(iOS)
          guard phase == .active else { continue }
        #endif
        await account.refresh(ifOlderThan: 25)
      }
    }
    .modifier(RefreshOnActivation())
  }
}

struct RefreshOnActivation: ViewModifier {
  @EnvironmentObject private var account: Account
  @Environment(\.scenePhase) private var phase

  func body(content: Content) -> some View {
    content
    #if os(macOS)
      // The main window can stay in the active scene while another app has focus.
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
        MacFocus.shared.checkPermission()
        account.plannerRefresh &+= 1
        account.configure()
        Task { await account.refresh() }
      }
    #else
      .onChange(of: phase) { _, new in
        guard new == .active else { return }
        account.plannerRefresh &+= 1
        account.configure()
        if PhoneControls.shared.consumeOpenRequest() {
          account.openWallet()
        } else {
          Task { await account.refresh() }
        }
      }
    #endif
  }
}

struct AccountActions: View {
  var compact = false
  @EnvironmentObject private var account: Account
  @Environment(\.dynamicTypeSize) private var textSize
  @State private var pending: Owner?
  @State private var signOutSession: String?
  @State private var busy: Action?
  @State private var failure: String?

  private struct Owner {
    let id: String
    let email: String
  }
  private enum Action { case signOut, delete }

  private var buttonHeight: CGFloat? {
    #if os(iOS)
      44
    #else
      compact ? 44 : nil
    #endif
  }

  var body: some View {
    VStack(spacing: 4) {
      if let failure { Text(failure).font(.callout).foregroundStyle(Color.berry) }
      if textSize.isAccessibilitySize {
        VStack(spacing: 6) { buttons }
          .multilineTextAlignment(.center).frame(maxWidth: .infinity)
      } else if compact {
        HStack(spacing: 20) { buttons }
          .font(.footnote).buttonStyle(.plain).multilineTextAlignment(.center)
          .foregroundStyle(.secondary).padding(.horizontal, 12)
      } else {
        HStack { buttons }.buttonStyle(.plain).font(.body.weight(.semibold))
      }
    }
    .disabled(busy != nil || account.reviewing)
    .alert(
      L("Sign out on this device?", "Sair deste dispositivo?"),
      isPresented: Binding(
        get: { signOutSession != nil }, set: { if !$0 { signOutSession = nil } }),
      presenting: signOutSession
    ) { session in
      Button(L("Sign out", "Sair"), role: .destructive) {
        if session == account.token { leave(.signOut) }
      }
      Button(L("Cancel", "Cancelar"), role: .cancel) {}
    } message: { _ in
      Text(L("Your data stays in your account.", "Seus dados continuam salvos na conta."))
    }
    .alert(
      L("Delete account?", "Excluir conta?"),
      isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
      presenting: pending
    ) { owner in
      Button(L("Delete permanently", "Excluir definitivamente"), role: .destructive) {
        leave(.delete, owner: owner)
      }.accessibilityIdentifier("account.delete.confirm")
      Button(L("Cancel", "Cancelar"), role: .cancel) {}
    } message: { owner in
      Text(
        verbatim: owner.email + "\n\n"
          + L(
            "This permanently deletes the account, habits, tasks, tickets and history on every device.",
            "Isso exclui definitivamente a conta, os hábitos, as tarefas, os bilhetes e o histórico em todos os dispositivos."
          ))
    }
  }

  @ViewBuilder private var buttons: some View {
    if let state = account.state {
      Button(role: .destructive) {
        pending = Owner(id: state.userId, email: state.email)
      } label: {
        if busy == .delete {
          ProgressView().controlSize(.small)
        } else {
          HStack(spacing: 7) {
            if !compact { Image(systemName: "trash").accessibilityHidden(true) }
            Text(L("Delete account", "Excluir conta"))
          }
          .frame(minHeight: buttonHeight).contentShape(Rectangle())
          .foregroundStyle(Color.berry)
        }
      }.accessibilityIdentifier("account.delete")
      if !compact && !textSize.isAccessibilitySize { Spacer(minLength: 8) }
    }
    Button {
      signOutSession = account.token
    } label: {
      if busy == .signOut {
        ProgressView().controlSize(.small)
      } else {
        HStack(spacing: 7) {
          Text(compact ? L("Switch accounts", "Trocar de conta") : L("Sign out", "Sair"))
          if !compact { Image(systemName: "rectangle.portrait.and.arrow.right").accessibilityHidden(true) }
        }
        .frame(minWidth: 44, minHeight: buttonHeight).contentShape(Rectangle())
      }
    }.accessibilityIdentifier(compact ? "account.switch" : "account.logout")
  }

  private func leave(_ action: Action, owner: Owner? = nil) {
    guard let token = account.token, busy == nil, !account.reviewing else { return }
    busy = action
    failure = nil
    Task {
      defer { busy = nil }
      guard token == account.token, !account.reviewing else { return }
      if action == .delete {
        guard let owner, owner.id == account.state?.userId, owner.email == account.state?.email
        else { return }
      }
      do { try await account.forget(delete: action == .delete) } catch {
        if token == account.token { failure = error.localizedDescription }
      }
    }
  }
}

struct Login: View {
  @EnvironmentObject var account: Account
  @Environment(\.scenePhase) private var phase
  @AppStorage("language") var language = portuguese ? "pt-BR" : "en"
  @State private var register = false
  @State private var email = ""
  @State private var password = ""
  @State private var passwordVisible = false
  #if os(macOS)
    @FocusState private var passwordFocused: Bool
  #endif
  @State private var busy = false
  @State private var failure: String?
  private var duplicateAtSign: Bool {
    let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
    return !address.hasPrefix("\"") && address.firstIndex(of: "@") != address.lastIndex(of: "@")
  }
  var valid: Bool {
    email.contains("@") && !duplicateAtSign && password.count >= 8 && password.count <= 256
      && password == password.trimmingCharacters(in: .whitespacesAndNewlines)
  }
  private var languageButton: some View {
    Button {
      language = portuguese ? "en" : "pt-BR"
    } label: {
      Text(portuguese ? "English" : "Português")
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(minHeight: 44).contentShape(Rectangle())
    }
    .buttonStyle(.plain).font(.subheadline.bold()).foregroundStyle(Color.gold)
    .padding(.vertical, -8)
  }
  var body: some View {
    GeometryReader { bounds in
      let narrow = bounds.size.width < 390
      ScrollView {
        VStack(spacing: narrow ? 16 : 22) {
          ViewThatFits(in: .horizontal) {
            HStack {
              Wordmark()
              Spacer(minLength: 4)
              languageButton
            }
            VStack(spacing: 14) {
              Wordmark()
              languageButton
            }
          }
          .padding(.bottom, 8)
          ZStack {
            Stub(metal: .copper).rotationEffect(.degrees(9)).offset(x: 10, y: -5)
            Stub(metal: .diamond).rotationEffect(.degrees(-4)).offset(x: -6, y: 0)
            Stub(metal: .gold).overlay {
              HStack {
                Image(systemName: "face.smiling").font(.system(size: 55, weight: .bold))
                Spacer()
                Image(systemName: "sparkle").font(.title.bold()).offset(x: 10)
              }.padding(23).foregroundStyle(Color.ink)
            }.rotationEffect(.degrees(-14)).offset(x: -8, y: 9)
          }.frame(width: 180, height: 101).scaleEffect(narrow ? 0.86 : 1)
            .padding(.vertical, narrow ? 9 : 22).accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 9) {
            Text(
              register
                ? L("Create an account", "Crie sua conta")
                : L("Earn your scroll.", "Ganhe seu tempo.")
            )
            .font(.system(size: 34, weight: .black, design: .rounded))
            .lineLimit(1).minimumScaleFactor(0.8).allowsTightening(true)
            Text(L("One wallet for iPhone and Mac.", "Uma carteira para iPhone e Mac."))
              .foregroundStyle(.secondary)
          }.frame(maxWidth: .infinity, alignment: .leading)
          VStack(alignment: .leading, spacing: 12) {
            HStack {
              Image(systemName: "envelope").frame(width: 25).foregroundStyle(.secondary)
              TextField(L("Email", "E-mail"), text: $email)
                .accessibilityIdentifier("account.email").textContentType(.emailAddress)
                #if os(iOS)
                  .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
            }.fieldPanel()
            if duplicateAtSign {
              Text(
                L(
                  "Check the email address. It contains more than one @.",
                  "Confira o e-mail. Há mais de um @ no endereço.")
              )
              .font(.callout).foregroundStyle(Color.berry)
              .accessibilityIdentifier("account.email.duplicateAt")
            }
            HStack {
              Image(systemName: "lock").frame(width: 25).foregroundStyle(.secondary)
              passwordInput
              Button(action: togglePassword) {
                Image(systemName: passwordVisible ? "eye.slash" : "eye")
                  .foregroundStyle(passwordVisible ? Color.gold : Color.secondary)
                  // Keep the hit target above 44 pt after pixel rounding on 3x displays.
                  .frame(width: 46, height: 46).contentShape(Rectangle())
              }
              .buttonStyle(.plain).padding(.vertical, -11).padding(.trailing, -9)
              .disabled(busy).accessibilityIdentifier("account.password.toggle")
              .accessibilityLabel(
                passwordVisible
                  ? L("Hide password", "Ocultar senha") : L("Show password", "Mostrar senha")
              )
              .help(
                passwordVisible
                  ? L("Mask the characters again", "Voltar a ocultar os caracteres")
                  : L("Check what you typed", "Conferir o que você digitou"))
            }.fieldPanel()
            if register {
              Text(
                L(
                  "8–256 characters. Keep your password safe. No email recovery is available.",
                  "De 8 a 256 caracteres. Guarde sua senha. Não há recuperação por e-mail.")
              )
              .font(.caption).foregroundStyle(.secondary)
            }
            if let message = failure ?? account.problem {
              Text(message).foregroundStyle(Color.berry).font(.callout)
            }
          }.textFieldStyle(.plain)
          Button(action: signIn) {
            if busy {
              ProgressView().controlSize(.small)
            } else {
              Text(register ? L("Create account", "Criar conta") : L("Sign in", "Entrar"))
            }
          }.buttonStyle(Primary()).disabled(busy || !valid).accessibilityIdentifier(
            "account.submit")
          Button(
            register
              ? L("Already registered? Sign in", "Já tem conta? Entrar")
              : L("New here? Create an account", "Primeira vez? Criar conta")
          ) {
            passwordVisible = false
            register.toggle()
            failure = nil
            account.problem = nil
          }.buttonStyle(.plain).foregroundStyle(Color.gold)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .disabled(busy).accessibilityIdentifier("account.mode")
        }.frame(maxWidth: 398).padding(narrow ? 18 : 24)
          .frame(maxWidth: .infinity, minHeight: bounds.size.height)
      }
    }
    .background(
      RadialGradient(
        colors: [.iris.opacity(0.16), .clear], center: .top, startRadius: 0, endRadius: 530
      ).ignoresSafeArea()
    )
    .onChange(of: phase) { _, value in
      if value != .active { passwordVisible = false }
    }
  }

  @ViewBuilder private var passwordInput: some View {
    #if os(iOS)
      PasswordInput(text: $password, visible: passwordVisible, register: register, submit: signIn)
        .fixedSize(horizontal: false, vertical: true)
        .privacySensitive()
    #else
      Group {
        if passwordVisible {
          TextField(L("Password", "Senha"), text: $password)
        } else {
          SecureField(L("Password", "Senha"), text: $password)
        }
      }
      .focused($passwordFocused).accessibilityIdentifier("account.password")
      .textContentType(register ? .newPassword : .password)
      .autocorrectionDisabled().privacySensitive().onSubmit(signIn)
    #endif
  }

  private func togglePassword() {
    #if os(macOS)
      let restoreFocus = passwordFocused
      let window = NSApp.keyWindow
      let selection = (window?.firstResponder as? NSTextView)?.selectedRange()
    #endif
    passwordVisible.toggle()
    #if os(macOS)
      if restoreFocus {
        Task { @MainActor in
          await Task.yield()
          passwordFocused = true
          // AppKit selects all text when switching between field editors.
          // Restore the previous insertion point after the new editor opens.
          DispatchQueue.main.async {
            guard passwordFocused, let window, window.isKeyWindow,
              let editor = window.firstResponder as? NSTextView, editor.isFieldEditor,
              editor.string == password, let selection,
              NSMaxRange(selection) <= password.utf16.count
            else { return }
            editor.setSelectedRange(selection)
          }
        }
      }
    #endif
  }

  #if os(iOS)
    // Keep a single first responder so toggling visibility doesn't dismiss
    // the keyboard, discard the insertion point or recreate the AutoFill field.
    private struct PasswordInput: UIViewRepresentable {
      @Binding var text: String
      let visible: Bool
      let register: Bool
      let submit: () -> Void

      @MainActor final class Coordinator: NSObject, UITextFieldDelegate {
        var input: PasswordInput
        init(_ input: PasswordInput) { self.input = input }
        @objc func changed(_ field: UITextField) {
          let value = field.text ?? ""
          if input.text != value { input.text = value }
        }
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
          input.submit()
          return false
        }
      }

      func makeCoordinator() -> Coordinator { Coordinator(self) }

      func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.isSecureTextEntry = !visible
        field.accessibilityIdentifier = "account.password"
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.clearsOnBeginEditing = false
        field.returnKeyType = .go
        field.delegate = context.coordinator
        field.addTarget(
          context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        return field
      }

      func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.input = self
        field.placeholder = L("Password", "Senha")
        field.accessibilityLabel = field.placeholder
        let contentType: UITextContentType = register ? .newPassword : .password
        if field.textContentType != contentType { field.textContentType = contentType }
        if field.isSecureTextEntry == visible {
          let selection = field.selectedTextRange
          field.isSecureTextEntry = !visible
          // A newly secure UITextField can replace its entire previous value
          // on the next keystroke. Reinsert it through the text input system.
          if field.isFirstResponder && !visible && !text.isEmpty {
            let current = text
            field.text = nil
            field.insertText(current)
          } else {
            field.text = text
          }
          if field.isFirstResponder { field.selectedTextRange = selection }
        } else if field.text != text {
          field.text = text
        }
      }
    }
  #endif

  func signIn() {
    guard !busy, valid else { return }
    passwordVisible = false
    busy = true
    failure = nil
    Task {
      defer { busy = false }
      do { try await account.connect(email: email, password: password, register: register) } catch {
        failure = error.localizedDescription
      }
    }
  }
}

// The platform disclosure style adds a one-sided inset to expanded content.
// Our cards already supply their own symmetric margins.
struct CardDisclosureStyle: DisclosureGroupStyle {
  @Environment(\.accessibilityReduceMotion) private var reduced
  var inset = false

  @ViewBuilder func makeBody(configuration: Configuration) -> some View {
    let group = VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(reduced ? nil : .easeInOut(duration: 0.18)) { configuration.isExpanded.toggle() }
      } label: {
        HStack {
          configuration.label
          Spacer(minLength: 4)
          Image(systemName: "chevron.forward").font(.subheadline.weight(.heavy))
            .frame(width: 30, height: 30).background(Color.gold.opacity(0.13), in: Circle())
            .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
            .foregroundStyle(Color.gold).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.horizontal, inset ? 14 : 0)
        .padding(.vertical, inset ? 4 : 0)
        .contentShape(Rectangle())
        .modifier(RowHighlight())
      }
      .buttonStyle(.plain)
      .accessibilityValue(configuration.isExpanded ? L("Expanded", "Expandido") : L("Collapsed", "Recolhido"))
      if configuration.isExpanded {
        configuration.content.frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, inset ? 14 : 0)
          .padding(.bottom, inset ? 8 : 0)
      }
    }
    // Non-inset disclosures already live inside their parent's panel.
    if inset { group.ticketSurface(Color.black.opacity(0.22), radius: 14) }
    else { group }
  }
}

struct WorkspaceTitle: View {
  let page: Page

  private var title: String {
    #if os(macOS)
      if page == .queue { return L("Review queue", "Fila de análises") }
    #endif
    return page.title
  }

  var body: some View {
    Text(title).font(.system(.largeTitle, design: .rounded, weight: .black))
      .lineLimit(1).minimumScaleFactor(0.7).allowsTightening(true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityAddTraits(.isHeader)
      .accessibilityIdentifier("workspace.title." + page.rawValue)
      #if os(iOS)
        .padding(.horizontal, 22).padding(.vertical, 15)
      #endif
  }
}

struct Workspace: View {
  let state: Snapshot
  @EnvironmentObject var account: Account
  @Namespace var hero
  @State private var adding = false
  @State private var creatingTask = false
  @State private var forging = false
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Namespace private var tabSelection
  @Environment(\.scenePhase) private var phase
  @State private var pendingBonus: DailyBonus?
  private var seenKey: String { "lastBonus." + state.userId }

  private func presentBonus() {
    guard phase == .active, !account.refreshing, pendingBonus == nil,
      account.page == .wallet, account.showChest == nil, account.activeModifier == nil, !forging,
      account.selected == nil, !account.showReviews, !adding, !creatingTask,
      let bonus = state.bonus, UserDefaults.standard.string(forKey: seenKey) != bonus.day,
      // A conversion during the day changes the wallet, not the daily recap.
      bonus.earnedCentiseconds > 0 || bonus.previousCentiseconds > 0
        || state.tasks.contains(where: { ($0.createdDay ?? bonus.day) < bonus.day })
    else { return }
    pendingBonus = bonus
  }
  #if os(macOS)
    @State private var hiddenTitles = Set<Page>()
    @AppStorage("navigationOnTop") private var navigationOnTop = false
  #endif
  #if os(iOS)
    @ObservedObject var phone = PhoneControls.shared
    @State private var openedPages = Set<Page>()
    @State private var lift = TicketLift()
  #endif
  var body: some View {
    ZStack {
      #if os(macOS)
        GeometryReader { bounds in
          let horizontal = navigationOnTop
          let layout = horizontal ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
          layout {
            if horizontal {
              HStack(spacing: 0) {
                Color.clear.frame(width: 86).modifier(WindowHeader())
                macTabs(top: true, compact: bounds.size.width < 825)
                Color.clear.frame(width: 18).modifier(WindowHeader())
              }
              .frame(height: 48).background(.black.opacity(0.18))
            } else {
              VStack(alignment: .leading, spacing: 0) {
                Wordmark().padding(.horizontal, 22).padding(.top, 30).padding(.bottom, 14)
                  .frame(maxWidth: .infinity, alignment: .leading).modifier(WindowHeader())
                macTabs(top: false, compact: false)
                Spacer(minLength: 4)
                Text(state.email).font(.caption).lineLimit(1).truncationMode(.middle)
                  .foregroundStyle(.secondary).padding(.horizontal, 22).padding(.bottom, 12)
              }
              .frame(width: bounds.size.width < 900 ? 184 : 210).background(.black.opacity(0.18))
            }
            page(account.page)
              .overlay(alignment: .bottomTrailing) { floatingActions }
          }
        }
        .ignoresSafeArea(.container, edges: .top)
        .opacity(account.selected == nil ? 1 : 0)
        .allowsHitTesting(account.selected == nil)
        .accessibilityHidden(account.selected != nil)
      #else
        phoneTabs
          .allowsHitTesting(account.selected == nil)
          .accessibilityHidden(account.selected != nil)
      #endif
      if let ticket = account.selected {
        TearView(
          ticket: ticket, title: state.goal(ticket.taskId)?.title ?? ticket.originTitle, hero: hero
        )
        #if os(macOS)
          .id(ticket.id)
        #else
          .transition(.identity)
        #endif
        .zIndex(10)
      }
    }
    #if os(iOS)
      .coordinateSpace(name: TicketLift.space)
      .onGeometryChange(for: CGSize.self) { $0.size } action: { lift.viewport = $0 }
      .environment(lift)
    #endif
    .overlay(alignment: .top) { NoticeOverlay() }
    .allowsHitTesting(account.showChest == nil && account.activeModifier == nil)
    .accessibilityHidden(account.showChest != nil || account.activeModifier != nil)
    .overlay {
      if let opening = account.showChest {
        ChestOpeningView(opening: opening)
          .id(opening.id)
          .ignoresSafeArea()
          .transition(.opacity)
      } else if let item = account.activeModifier {
        UseModifier(item: item)
          .id(item.id)
          .transition(.opacity)
      }
    }
    .onChange(of: account.activeModifier) { _, _ in presentBonus() }
    .onChange(of: account.showChest?.id) { _, _ in presentBonus() }
    .sheet(item: $pendingBonus) { bonus in
      DailyBonusView(bonus: bonus)
        .onAppear { UserDefaults.standard.set(bonus.day, forKey: seenKey) }
    }
    .onChange(of: state.bonus?.day, initial: true) { _, _ in presentBonus() }
    .onChange(of: account.refreshing) { _, _ in presentBonus() }
    .onChange(of: phase) { _, _ in presentBonus() }
    .onChange(of: account.selected?.id) { _, _ in presentBonus() }
    .onChange(of: account.page) { _, page in
      #if os(macOS)
        hiddenTitles.remove(page)
      #endif
      presentBonus()
      if account.state != nil { Task { await account.refresh() } }
    }
    .sheet(isPresented: $adding, onDismiss: presentBonus) { NewGoal() }
    .sheet(isPresented: $forging, onDismiss: presentBonus) { ForgeView() }
    #if os(macOS)
      .onChange(of: MacFocus.shared.blockedApps.count, initial: true) { _, count in
        account.trackBlocked(count)
      }
    #endif
    #if os(iOS)
      .sheet(isPresented: $account.showReviews) { ReviewHistory() }
      .onAppear {
        // Screen Time authorization can recreate this workspace mid-lift.
        if lift.source == nil && account.selected != nil { account.selected = nil }
        account.trackBlocked(PhoneBlockPicker.blockedAppsCount)
      }
      .onChange(of: phone.problem, initial: true) { _, problem in
        guard let problem else { return }
        account.notice = AppNotice(context: L("Screen Time", "Tempo de Uso"), detail: problem)
      }
    #endif
    .disclosureGroupStyle(CardDisclosureStyle())
  }
  private var floatingActions: some View {
    FloatingActions(adding: $adding, creatingTask: $creatingTask, forging: $forging)
  }

  private func selectPage(_ item: Page) {
    account.page = item
    account.blocked = nil
  }

  private var loadingFirstCount: Bool { account.game == nil && account.gameLoading }

  private var rewardValue: String {
    if loadingFirstCount { return L("Refreshing", "Atualizando") }
    let count = account.game?.notificationCount ?? 0
    return count == 0 ? "" : L("\(count) notifications", "\(count) notificações")
  }

  @ViewBuilder private func indicator(_ item: Page) -> some View {
    if item == .rewards {
      RewardsIndicator(loading: loadingFirstCount, count: account.game?.notificationCount ?? 0)
    }
  }

  #if os(macOS)
    private func macTabs(top: Bool, compact: Bool) -> some View {
      ForEach(Page.allCases) { item in
        SidebarButton(title: item.title, symbol: item.symbol, selected: account.page == item,
                      accent: .gold, top: top, compact: compact) {
          selectPage(item)
        }
        .overlay(alignment: .topTrailing) {
          indicator(item).padding(.trailing, top ? 2 : 9).padding(.top, top ? 0 : 4)
        }
        .accessibilityValue(item == .rewards ? rewardValue : "")
        .accessibilityIdentifier("sidebar.\(item.rawValue)")
      }
    }

    private var syncButton: some View {
      Button {
        if account.page == .planner { account.plannerRefresh &+= 1 }
        Task { await account.refresh() }
      } label: {
        Group {
          if account.refreshing {
            ProgressView().controlSize(.small)
          } else {
            Image(systemName: "arrow.clockwise").font(.headline)
          }
        }.frame(width: 42, height: 42).contentShape(Circle())
      }
      .background(.white.opacity(0.08), in: Circle())
      .buttonStyle(.plain)
      .disabled(account.refreshing).accessibilityLabel(L("Sync now", "Sincronizar agora"))
      .help(L("Sync with your other devices", "Sincronizar com os outros dispositivos"))
    }
  #else
    private var phoneTabs: some View {
      GeometryReader { bounds in
        let bottomGap: CGFloat = bounds.safeAreaInsets.bottom == 0 ? 12 : 2
        let barHeight: CGFloat = 64
        let top = bounds.safeAreaInsets.top
        let scrollHeight = top + bounds.size.height + bounds.safeAreaInsets.bottom
        // Keep visited pages mounted to retain scroll positions and sheets.
        // Move inactive scroll views outside the viewport as well as hiding
        // their accessibility children. Opacity alone leaves overlapping
        // native scroll views in the hit-test tree.
        ZStack {
          ForEach(Page.allCases.filter { openedPages.contains($0) || account.page == $0 }) { item in
            let current = account.page == item
            page(item)
              .environment(\.workspaceTopInset, top)
              .safeAreaPadding(.bottom, barHeight + bottomGap + bounds.safeAreaInsets.bottom)
              .frame(width: bounds.size.width, height: scrollHeight)
              .offset(x: current ? 0 : -bounds.size.width)
              .allowsHitTesting(current)
              .accessibilityElement(children: current ? .contain : .ignore)
              .accessibilityHidden(!current)
              .zIndex(current ? 1 : 0)
          }
        }
        // Clip only the scrollable pages at the physical screen edge. The
        // glass floats in the safe area above the full-bleed scroll content.
        .clipped()
        .offset(y: -top)
        .frame(width: bounds.size.width, height: bounds.size.height, alignment: .top)
        .onChange(of: account.page, initial: true) { _, page in openedPages.insert(page) }
        // Let the list scroll behind the glass, but keep its final row above
        // the controls. The floating buttons never intercept the tab strip.
        .overlay(alignment: .bottomTrailing) {
          floatingActions.padding(.bottom, barHeight + bottomGap)
            .opacity(lift.raised ? 0 : 1)
        }
        .overlay(alignment: .bottom) {
          if !lift.raised {
            phoneNavigation
              .frame(height: barHeight)
              .modifier(PhoneTabSurface())
              .frame(maxWidth: 530)
              .padding(.horizontal, bounds.size.width < 370 ? 9 : 15)
              .padding(.bottom, bottomGap)
              .transition(.opacity)
          }
        }
      }
    }

    private var phoneNavigation: some View {
      HStack(spacing: 0) {
        ForEach(Page.allCases) { item in
          let selected = account.page == item
          Button { selectPage(item) } label: {
            VStack(spacing: 3) {
              Image(systemName: item.symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 26, height: 24)
                .overlay(alignment: .topLeading) {
                  indicator(item).fixedSize().offset(x: 21, y: -5)
                }
              Text(item.title).font(.caption2.bold()).lineLimit(1)
                .allowsTightening(true).minimumScaleFactor(0.66)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
              if selected {
                Capsule()
                  .fill(.white.opacity(0.14))
                  .matchedGeometryEffect(id: "active", in: tabSelection)
              }
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .foregroundStyle(selected ? Color.gold : Color.primary.opacity(0.84))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(item.title)
          .accessibilityValue(item == .rewards ? rewardValue : "")
          .accessibilityAddTraits(selected ? .isSelected : [])
          .accessibilityIdentifier("navigation.\(item.rawValue)")
        }
      }
      .padding(4)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isTabBar)
      .dynamicTypeSize(...DynamicTypeSize.xLarge)
      .animation(reduced ? nil : .snappy(duration: 0.24), value: account.page)
    }
  #endif

  @ViewBuilder private func page(_ item: Page) -> some View {
    #if os(macOS)
      let hidden = Binding<Bool>(
        get: { hiddenTitles.contains(item) },
        set: { value in
          withAnimation(reduced ? nil : .easeInOut(duration: 0.18)) {
            if value { hiddenTitles.insert(item) } else { hiddenTitles.remove(item) }
          }
        })
      VStack(spacing: 0) {
        if !hiddenTitles.contains(item) {
          HStack(spacing: 14) {
            WorkspaceTitle(page: item).frame(minHeight: 46).modifier(WindowHeader())
            syncButton
          }
          .padding(.horizontal, 22).padding(.vertical, 8)
          .fixedSize(horizontal: false, vertical: true)
          .transition(reduced ? .identity : .move(edge: .top).combined(with: .opacity))
          .background(Color.ink)
          .zIndex(1)
        }
        pageContent(item)
      }
      .environment(\.workspaceHeaderHidden, hidden)
    #else
      pageContent(item)
    #endif
  }

  @ViewBuilder private func pageContent(_ item: Page) -> some View {
    switch item {
    case .planner:
      PlannerView(creating: $creatingTask, planner: account.planner)
    case .rewards:
      RewardsView(covered: pendingBonus != nil || adding || forging || creatingTask
        || account.showChest != nil || account.showReviews || account.selected != nil)
    #if os(macOS)
      case .queue:
        MacReviewQueue(state: state)
    #endif
    default:
      scrollingPage(item)
    }
  }

  private func scrollingPage(_ item: Page) -> some View {
    let current = account.state ?? state
    return ScrollView {
      #if os(iOS)
        WorkspaceTitle(page: item).opacity(lift.raised ? 0 : 1)
      #endif
      VStack(alignment: .leading, spacing: 16) {
        switch item {
        case .wallet:
          #if os(iOS)
            Wallet(state: lift.source?.wallet ?? current, hero: hero)
          #else
            Wallet(state: current, hero: hero)
          #endif
        case .goals where account.habitsLoaded:
          #if os(iOS)
            if !account.photoReviewerReady {
              Label(
                L(
                  "To enable photos, open Doom Ticket on your Mac or have your agent check the queue.",
                  "Para liberar fotos, abra o Doom Ticket no Mac ou peça ao agente para consultar a fila."),
                systemImage: "macbook"
              ).font(.subheadline).foregroundStyle(Color.gold).panel()
            }
          #endif
          GoalList(state: current, adding: $adding)
        case .settings where account.settingsLoaded:
          Preferences(state: current)
        default:
          if account.refreshing {
            ProgressView().frame(maxWidth: .infinity, minHeight: 140)
          } else {
            Button(L("Try again", "Tentar de novo")) { Task { await account.refresh() } }
              .buttonStyle(Primary())
          }
        }
        if item == .wallet || item == .goals {
          Color.clear.frame(maxWidth: .infinity).frame(height: FloatingActions.clearance)
            .fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
        }
      }
      .padding(.horizontal, 20).padding(.bottom, item == .settings ? 24 : 0)
      .frame(maxWidth: platform == "mac" && item != .settings ? .infinity : 930)
    }
    #if os(iOS)
      .scrollClipDisabled(item == .wallet && lift.source != nil)
    #endif
    .workspaceScroll()
    .id(item)
  }
}

private struct NoticeOverlay: View {
  @EnvironmentObject private var account: Account
  @State private var details: AppNotice?

  var body: some View {
    VStack(spacing: 0) {
      if let notice = account.notice {
        Button {
          details = notice
          account.notice = nil
        } label: {
          HStack(spacing: 12) {
            Image(systemName: notice.reward ? "gift.fill" : "exclamationmark.circle.fill")
              .foregroundStyle(notice.reward ? Color.gold : Color.berry)
            Text(notice.context).font(.headline).multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.callout.bold()).foregroundStyle(.secondary)
          }
          .padding(16).frame(maxWidth: 440)
          .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain).shadow(color: .black.opacity(0.24), radius: 14, y: 5)
        .accessibilityHint(notice.reward ? L("See reward details", "Ver detalhes da recompensa")
                                        : L("Show error details", "Ver detalhes do erro"))
        .accessibilityIdentifier("sync.notice")
        .padding(.horizontal, 18).padding(.top, 10)
        .transition(.move(edge: .top).combined(with: .opacity))
        .task(id: notice.id) {
          do { try await Task.sleep(for: .seconds(7)) } catch { return }
          if notice.id == account.notice?.id { account.notice = nil }
        }
      }
    }
    .animation(.easeOut(duration: 0.22), value: account.notice?.id)
    .alert(details?.context ?? "", isPresented: Binding(
      get: { details != nil }, set: { if !$0 { details = nil } }
    )) {
      Button(L("Close", "Fechar"), role: .cancel) {}
    } message: { Text(details?.detail ?? "") }
  }
}
