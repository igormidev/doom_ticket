import SwiftUI

extension Color {
  static let ink = Color(red: 0.08, green: 0.077, blue: 0.14)
  static let gold = Color(red: 1, green: 0.78, blue: 0.30)
  static let iris = Color(red: 0.66, green: 0.66, blue: 1)
  static let berry = Color(red: 1, green: 0.59, blue: 0.70)
  static let sea = Color(red: 0.38, green: 0.89, blue: 0.76)
}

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
    .onChange(of: phase) { _, new in
      if new == .active {
        #if os(macOS)
          focus.checkPermission()
        #endif
        account.configure()
        #if os(iOS)
          if phone.consumeOpenRequest() { account.openWallet() }
        #endif
        Task { await account.refresh(ifOlderThan: 600) }
      }
    }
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
        HStack { buttons }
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
    Button {
      signOutSession = account.token
    } label: {
      if busy == .signOut {
        ProgressView().controlSize(.small)
      } else {
        Text(compact ? L("Switch accounts", "Trocar de conta") : L("Sign out", "Sair"))
          .frame(minWidth: 44, minHeight: buttonHeight).contentShape(Rectangle())
      }
    }.accessibilityIdentifier(compact ? "account.switch" : "account.logout")
    if let state = account.state {
      if !compact && !textSize.isAccessibilitySize { Spacer(minLength: 8) }
      Button(role: .destructive) {
        pending = Owner(id: state.userId, email: state.email)
      } label: {
        if busy == .delete {
          ProgressView().controlSize(.small)
        } else {
          Text(L("Delete account", "Excluir conta"))
            .frame(minHeight: buttonHeight).contentShape(Rectangle())
            .foregroundStyle(Color.berry)
        }
      }.accessibilityIdentifier("account.delete")
    }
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
            }.panel()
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
            }.panel()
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
private struct CardDisclosureStyle: DisclosureGroupStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(.easeInOut(duration: 0.18)) { configuration.isExpanded.toggle() }
      } label: {
        HStack {
          configuration.label
          Spacer(minLength: 4)
          Image(systemName: "chevron.forward").font(.caption.bold())
            .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
            .foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .contentShape(Rectangle())
        .modifier(RowHighlight())
      }
      .buttonStyle(.plain)
      .accessibilityValue(configuration.isExpanded ? L("Expanded", "Expandido") : L("Collapsed", "Recolhido"))
      if configuration.isExpanded {
        configuration.content.frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
}

struct Workspace: View {
  let state: Snapshot
  @EnvironmentObject var account: Account
  @Namespace var hero
  @State private var adding = false
  @State private var creatingTask = false
  @Environment(\.scenePhase) private var phase
  @State private var pendingBonus: DailyBonus?
  private var seenKey: String { "lastBonus." + state.userId }

  private func presentBonus() {
    guard phase == .active, !account.refreshing, pendingBonus == nil,
      account.selected == nil, !account.showReviews, !adding, !creatingTask,
      let bonus = state.bonus, UserDefaults.standard.string(forKey: seenKey) != bonus.day,
      bonus.earnedCentiseconds > 0 || bonus.balanceCentiseconds > 0
        || state.tasks.contains(where: { ($0.createdDay ?? bonus.day) < bonus.day })
    else { return }
    pendingBonus = bonus
  }
  #if os(macOS)
    @AppStorage("navigationOnTop") private var navigationOnTop = false
  #endif
  #if os(iOS)
    @ObservedObject var phone = PhoneControls.shared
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
          }
        }
        .ignoresSafeArea(.container, edges: .top)
        .opacity(account.selected == nil ? 1 : 0)
        .allowsHitTesting(account.selected == nil)
        .accessibilityHidden(account.selected != nil)
      #else
        phoneTabs
          .opacity(account.selected == nil ? 1 : 0)
          .allowsHitTesting(account.selected == nil)
          .accessibilityHidden(account.selected != nil)
      #endif
      if let ticket = account.selected {
        TearView(
          ticket: ticket, title: state.goal(ticket.taskId)?.title ?? ticket.taskTitle ?? "Doom Ticket", hero: hero
        )
        #if os(macOS)
          .id(ticket.id)
        #endif
        .zIndex(10)
      }
    }
    .overlay(alignment: .top) { NoticeOverlay() }
    .sheet(item: $pendingBonus) { bonus in
      DailyBonusView(bonus: bonus)
        .onAppear { UserDefaults.standard.set(bonus.day, forKey: seenKey) }
    }
    .onChange(of: state.bonus?.day, initial: true) { _, _ in presentBonus() }
    .onChange(of: account.refreshing) { _, _ in presentBonus() }
    .onChange(of: phase) { _, _ in presentBonus() }
    .onChange(of: account.selected?.id) { _, _ in presentBonus() }
    .sheet(isPresented: $adding) { NewGoal() }
    #if os(iOS)
      .sheet(isPresented: $account.showReviews) { ReviewHistory() }
      .onChange(of: phone.problem, initial: true) { _, problem in
        guard let problem else { return }
        account.notice = AppNotice(context: L("Screen Time", "Tempo de Uso"), detail: problem)
      }
    #endif
    .disclosureGroupStyle(CardDisclosureStyle())
  }
  #if os(iOS)
    @ViewBuilder private var phoneTabs: some View {
      if #available(iOS 26, *) {
        // Bind directly to the account so a new task, a review or a shield
        // action can switch tabs without discarding the other scroll positions.
        TabView(selection: Binding(get: { account.page }, set: selectPage)) {
          ForEach(Page.allCases) { item in
            Tab(item.title, systemImage: item.symbol, value: item) {
              page(item).background(Color.ink.ignoresSafeArea())
            }
          }
        }
        .tint(Color.gold)
      } else {
        VStack(spacing: 0) {
          page(account.page)
          HStack(spacing: 0) { nav }
            .padding(.vertical, 7).padding(.horizontal, 5)
            .background(.ultraThinMaterial)
        }
      }
    }
  #endif
  private func selectPage(_ item: Page) {
    account.page = item
    account.blocked = nil
  }
  #if os(macOS)
    private func macTabs(top: Bool, compact: Bool) -> some View {
      ForEach(Page.allCases) { item in
        SidebarButton(title: item.title, symbol: item.symbol, selected: account.page == item,
                      accent: .gold, top: top, compact: compact) {
          selectPage(item)
        }
        .accessibilityIdentifier("sidebar.\(item.rawValue)")
      }
    }
  #else
  var nav: some View {
    ForEach(Page.allCases) { item in
      let selected = account.page == item
        Button {
          selectPage(item)
        } label: {
          VStack(spacing: 6) {
            Image(systemName: item.symbol).font(.system(size: 19, weight: .semibold)).frame(
              height: 23)
            Text(item.title).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
          }.frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(selected ? Color.gold : Color.secondary)
          .accessibilityAddTraits(selected ? .isSelected : [])
    }
  }
  #endif
  private var actionSize: CGFloat {
    #if os(iOS)
      44
    #else
      42
    #endif
  }
  private var bottomClearance: CGFloat {
    #if os(iOS)
      // Leave a gap between the last actionable row and the floating tab bar.
      if #available(iOS 26, *) { return 52 }
    #endif
    return 24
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
      }.frame(width: actionSize, height: actionSize).contentShape(Circle())
    }.disabled(account.refreshing).accessibilityLabel(L("Sync now", "Sincronizar agora"))
      .help(L("Sync with your other devices", "Sincronizar com os outros dispositivos"))
  }
  private func addButton(_ item: Page) -> some View {
    Button {
      if item == .planner { creatingTask = true } else { adding = true }
    } label: {
      Image(systemName: "plus").font(.title3.bold()).foregroundStyle(Color.ink)
        .frame(width: actionSize, height: actionSize).contentShape(Circle())
    }
    .accessibilityLabel(
      item == .planner ? L("Create a task", "Criar tarefa") : L("Create a habit", "Criar hábito")
    )
    .accessibilityIdentifier(item == .planner ? "planner.create" : "habit.create")
  }
  @ViewBuilder private func headerActions(for item: Page) -> some View {
    let canAdd = item == .wallet || item == .goals || item == .planner
    #if os(iOS)
      if #available(iOS 26, *) {
        GlassEffectContainer(spacing: 8) {
          HStack(spacing: 12) {
            syncButton.glassEffect(.regular.interactive(), in: Circle())
            if canAdd {
              addButton(item).glassEffect(.regular.tint(Color.gold).interactive(), in: Circle())
            }
          }
        }
      } else {
        standardActions(item, canAdd: canAdd)
      }
    #else
      standardActions(item, canAdd: canAdd)
    #endif
  }
  @ViewBuilder private func standardActions(_ item: Page, canAdd: Bool) -> some View {
    syncButton.background(.white.opacity(0.08), in: Circle())
    if canAdd { addButton(item).background(Color.gold, in: Circle()) }
  }
  private func page(_ item: Page) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 14) {
        Text(pageTitle(item)).font(.system(.largeTitle, design: .rounded, weight: .black))
          .lineLimit(1).minimumScaleFactor(0.7).allowsTightening(true)
          .frame(maxWidth: .infinity, alignment: .leading)
          #if os(macOS)
            .frame(minHeight: 46).modifier(WindowHeader())
          #endif
        headerActions(for: item).fixedSize()
          .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      }.buttonStyle(.plain).padding(.horizontal, 22).padding(.vertical, platform == "mac" ? 8 : 15)
      if item == .planner {
        PlannerView(creating: $creatingTask)
      } else {
        #if os(macOS)
          if item == .queue {
            MacReviewQueue(state: state)
          } else {
            scrollingPage(item)
          }
        #else
          scrollingPage(item)
        #endif
      }
    }
  }
  private func pageTitle(_ item: Page) -> String {
    #if os(macOS)
      if item == .queue { return L("Review queue", "Fila de análises") }
    #endif
    return item.title
  }
  private func scrollingPage(_ item: Page) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        #if os(iOS)
          if !account.desktopReady && item == .goals {
            Label(
              L(
                "Open Doom Ticket on Mac every 24 hours to enable AI reviews.",
                "Abra o Doom Ticket no Mac a cada 24 horas para habilitar análises por IA."),
              systemImage: "macbook"
            )
            .font(.subheadline).foregroundStyle(Color.gold).panel()
          }
        #endif
        switch item {
        case .wallet: Wallet(state: state, hero: hero)
        case .goals: GoalList(state: state, adding: $adding)
        case .planner: EmptyView()
        #if os(macOS)
          case .queue: EmptyView()
        #endif
        case .charts: Analytics(state: state)
        case .settings: Preferences(state: state)
        }
      }.padding(.horizontal, 20).padding(.bottom, bottomClearance)
        .frame(maxWidth: platform == "mac" && (item == .wallet || item == .goals) ? .infinity : 930)
    }.id(item).refreshable { await account.refresh() }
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
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.berry)
            Text(notice.context).font(.headline).multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.callout.bold()).foregroundStyle(.secondary)
          }
          .padding(16).frame(maxWidth: 440)
          .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain).shadow(color: .black.opacity(0.24), radius: 14, y: 5)
        .accessibilityHint(L("Show error details", "Ver detalhes do erro"))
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
