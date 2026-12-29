import SwiftUI

private extension Ticket {
  var walletMetal: TicketMetal { isAmethyst == true ? .amethyst : .nearest(seconds) }
  var walletCentiseconds: Int { centiseconds ?? seconds * 100 }
}

private func walletDuration(_ centiseconds: Int) -> String {
  let whole = centiseconds / 100
  let fraction = centiseconds % 100
  guard fraction != 0 else { return duration(whole) }
  let minutes = whole >= 60 ? "\(whole / 60) min " : ""
  return minutes + "\(whole % 60)" + L(".", ",") + String(format: "%02ds", fraction)
}

private struct BonusFoil: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase

  var body: some View {
    LinearGradient(
      colors: [Color(red: 0.31, green: 0.14, blue: 0.60),
               Color(red: 0.42, green: 0.19, blue: 0.71),
               Color(red: 0.24, green: 0.09, blue: 0.47)],
      startPoint: .topLeading, endPoint: .bottomTrailing
    )
    .overlay {
      // Both halves sample the same clock, even across a screen change.
      TimelineView(.animation(minimumInterval: 1 / 24, paused: reduced || phase != .active)) { frame in
        Canvas { context, size in
          let t = reduced ? 0.19 : frame.date.timeIntervalSinceReferenceDate / 11
          let h = size.height
          for offset in [0.0, 0.5] {
            let cycle = (t + offset).truncatingRemainder(dividingBy: 1)
            let x = cycle * (size.width + h * 1.4) - h * 0.7
            var wave = Path()
            wave.move(to: CGPoint(x: x + h * 0.18, y: -h * 0.12))
            wave.addCurve(to: CGPoint(x: x, y: h * 0.5),
                          control1: CGPoint(x: x + h * 0.55, y: h * 0.21),
                          control2: CGPoint(x: x - h * 0.36, y: h * 0.20))
            wave.addCurve(to: CGPoint(x: x - h * 0.18, y: h * 1.12),
                          control1: CGPoint(x: x + h * 0.36, y: h * 0.80),
                          control2: CGPoint(x: x - h * 0.55, y: h * 0.79))
            for width in 1...6 {
              context.stroke(wave, with: .color(.white.opacity(0.022)),
                             lineWidth: h * CGFloat(width) * 0.055)
            }
            let shine = Gradient(colors: [.white.opacity(0.03), .white.opacity(0.22), .clear])
            context.stroke(wave, with: .linearGradient(shine, startPoint: .zero,
                          endPoint: CGPoint(x: 0, y: h)), lineWidth: 1.3)
          }
        }
      }
    }
  }
}

private struct BonusDigit: View, Animatable {
  let radix: Int
  var animatableData: Double

  var body: some View {
    let index = Int(animatableData)
    Text("0").hidden().overlay {
      GeometryReader { slot in
        VStack(spacing: 0) {
          Text(String(index % radix))
          Text(String((index + 1) % radix))
        }
        .fixedSize()
        .offset(y: -slot.size.height * (animatableData - Double(index)))
      }
    }.mask {
      LinearGradient(stops: [
        .init(color: .clear, location: 0), .init(color: .white, location: 0.13),
        .init(color: .white, location: 0.87), .init(color: .clear, location: 1)
      ], startPoint: .top, endPoint: .bottom)
    }
  }
}

private struct BonusCounter: View {
  let bonus: DailyBonus
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var finished = false
  private var total: Int { bonus.previousCentiseconds + bonus.earnedCentiseconds }

  private func digit(_ place: Int, radix: Int = 10) -> some View {
    let start = bonus.previousCentiseconds / place
    let delta = total / place - start
    // Always roll upward. Cap full revolutions so large credits still read clearly.
    let steps = min(delta, radix + delta % radix)
    let position = start % radix + (finished || reduced ? steps : 0)
    return BonusDigit(radix: radix, animatableData: Double(position))
  }

  var body: some View {
    let places = max(2, String(total / 6_000).count)
    GeometryReader { bounds in
      let size = min(56, bounds.size.width / (CGFloat(places + 4) * 0.70 + 2.1))
      let unit = Font.system(size: size * 0.42, weight: .bold, design: .rounded)
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        ForEach((0..<places).reversed(), id: \.self) { column in
          digit(6_000 * Int(pow(10, Double(column))))
        }
        Text(" min ").font(unit)
        digit(1_000, radix: 6)
        digit(100)
        Text(L(".", ","))
        digit(10)
        digit(1)
        Text(" s").font(unit)
      }
      .font(.system(size: size, weight: .black, design: .rounded)).monospacedDigit()
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(height: 68)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(walletDuration(total))
    .onAppear {
      guard !reduced, bonus.earnedCentiseconds > 0 else { return }
      withAnimation(.timingCurve(0.22, 0.6, 0.24, 1, duration: 1.55).delay(0.45)) {
        finished = true
      }
    }
  }
}

struct DailyBonusView: View {
  let bonus: DailyBonus
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    ViewThatFits(in: .vertical) {
      content.fixedSize(horizontal: false, vertical: true)
      ScrollView { content }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.ink.ignoresSafeArea())
    .accessibilityAction(.escape) { dismiss() }
    #if os(macOS)
      .frame(width: 450, height: 410)
    #else
      .presentationDetents([.height(510), .large])
      .presentationDragIndicator(.visible)
    #endif
  }

  private var content: some View {
    let changed = bonus.balanceCentiseconds != bonus.previousCentiseconds + bonus.earnedCentiseconds
    return VStack(spacing: 16) {
      HStack(spacing: 8) {
        TicketMark(metal: .amethyst).frame(width: 35, height: 35)
          .foregroundStyle(TicketMetal.amethyst.color)
        Text(TicketMetal.amethyst.name)
          .font(.system(.largeTitle, design: .rounded, weight: .black))
          .accessibilityAddTraits(.isHeader)
      }
      VStack(spacing: 4) {
        Text(changed
          ? L("Opening balance", "Saldo no início do dia")
          : L("Accumulated time", "Tempo acumulado")).font(.headline)
        BonusCounter(bonus: bonus)
        let earned = walletDuration(bonus.earnedCentiseconds)
        Text(bonus.earnedCentiseconds > 0
          ? L("+\(earned) from your habits", "+\(earned) pelos seus hábitos")
          : L("No new bonus today", "Sem bônus novo hoje"))
          .font(.subheadline.weight(.semibold))
        if changed {
          let current = walletDuration(bonus.balanceCentiseconds)
          Text(L("\(current) available now", "Saldo atual de \(current)")).font(.subheadline)
        }
      }
      .foregroundStyle(.white)
      .padding(16)
      .background { BonusFoil() }
      .clipShape(RoundedRectangle(cornerRadius: 22))
      .overlay { RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.25)) }
      Text(L(
        "Reach your goal to add one percentage point tomorrow, up to 21%. Doing some keeps your rate. Skip a scheduled day and it resets.",
        "Bata a meta e ganhe mais 1 ponto percentual amanhã, até 21%. Fazer parte mantém a taxa. Pular um dia previsto zera o bônus daquele hábito."
      ))
      .foregroundStyle(.white.opacity(0.78)).fixedSize(horizontal: false, vertical: true)
      Button(L("Continue", "Continuar")) { dismiss() }
        .buttonStyle(Primary(color: TicketMetal.amethyst.color))
        .keyboardShortcut(.defaultAction)
    }
    .multilineTextAlignment(.center)
    .padding(24)
  }
}

struct Stub: View {
  let metal: TicketMetal
  var body: some View {
    GeometryReader { g in
      let cut = g.size.width * 0.76
      let height = g.size.height
      let ink = metal == .amethyst ? Color.white : Color.ink
      ZStack {
        if metal == .amethyst { BonusFoil() } else { metal.foil }
        TicketMark(metal: metal)
          .frame(width: height * 1.04, height: height * 1.04)
          .rotationEffect(.degrees(-12))
          .foregroundStyle(ink.opacity(0.13))
          .position(x: cut - height * 0.48, y: height * 0.53)
        Path { path in
          path.move(to: CGPoint(x: cut, y: 0))
          path.addLine(to: CGPoint(x: cut, y: height))
        }.stroke(ink.opacity(0.48), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
      }
      .frame(width: g.size.width, height: height)
      .clipShape(TicketOutline())
      .overlay { TicketOutline().stroke(.white.opacity(0.35), lineWidth: 1) }
    }
  }
}

struct Pass: View {
  let metal: TicketMetal
  let amount: String
  let title: String
  let serial: String
  let torn: Bool
  var label: String {
    metal == .amethyst ? "\(metal.name), \(amount), \(title)" : "\(title), \(amount), \(metal.name)"
  }

  init(seconds: Int, title: String, serial: String = "DEMO", torn: Bool = false) {
    metal = .nearest(seconds)
    amount = duration(seconds)
    self.title = title
    self.serial = serial
    self.torn = torn
  }

  init(ticket: Ticket, title: String, torn: Bool = false) {
    metal = ticket.walletMetal
    amount = torn ? duration(ticket.seconds) : walletDuration(ticket.walletCentiseconds)
    self.title = ticket.isAmethyst == true
      ? (ticket.walletCentiseconds < 6_000
          ? L("Collect 1 min to use", "Junte 1 min para usar")
          : L("From your habits", "Dos seus hábitos"))
      : title
    serial = ticket.id
    self.torn = torn
  }

  var face: some View {
    GeometryReader { g in
      let ink = metal == .amethyst ? Color.white : Color.ink
      ZStack(alignment: .leading) {
        Stub(metal: metal)
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 7) {
            TicketMark(metal: metal).frame(width: 22, height: 22)
            Text(metal.name.uppercased())
              .font(.system(size: 13, weight: .black, design: .monospaced)).tracking(1.8)
          }
          Text(amount).font(.system(size: 46, weight: .black, design: .rounded))
            .minimumScaleFactor(0.36).lineLimit(1)
          Text(title).font(.subheadline.weight(.semibold)).lineLimit(2)
            .minimumScaleFactor(0.85).multilineTextAlignment(.leading)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }.padding(.horizontal, 19).frame(width: g.size.width * 0.76, alignment: .leading)
        VStack(spacing: 8) {
          Text("DOOM").font(.system(size: 10, weight: .black, design: .monospaced)).tracking(2)
          Canvas { ctx, size in
            var y: CGFloat = 0
            for b in (serial + serial + serial).utf8 {
              let h = CGFloat(b % 4) + 1
              ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: h)), with: .color(ink))
              y += h + CGFloat(b % 3) + 1
              if y >= size.height { break }
            }
          }.frame(width: 36, height: 67).clipped()
          Text(String(serial.prefix(5)).uppercased()).font(
            .system(size: 10, weight: .heavy, design: .monospaced))
        }.frame(width: g.size.width * 0.24).offset(x: g.size.width * 0.76)
      }.foregroundStyle(ink)
    }
  }
  var body: some View {
    GeometryReader { g in
      let cut = g.size.width * 0.76
      ZStack {
        face.mask(alignment: .leading) { Rectangle().frame(width: cut) }
          .offset(x: torn ? (g.size.width - cut) / 2 : 0)
          .rotationEffect(.degrees(torn ? -7 : 0))
        face.mask(alignment: .trailing) { Rectangle().frame(width: g.size.width - cut) }
          .rotationEffect(.degrees(torn ? 35 : 0), anchor: .bottomTrailing)
          .offset(x: torn ? 55 : 0, y: torn ? 100 : 0).opacity(torn ? 0 : 1)
      }
    }.frame(height: 146).contentShape(Rectangle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(label)
  }
}
struct Wallet: View {
  let state: Snapshot
  let hero: Namespace.ID
  @EnvironmentObject var account: Account
  @Environment(\.accessibilityReduceMotion) var reduced
  var body: some View {
    if let target = account.blocked {
      Label(
        L("Use a ticket to open ", "Use um bilhete para abrir ") + target, systemImage: "lock.fill"
      )
      .font(.headline).foregroundStyle(Color.gold).panel()
    }
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      let now = account.now
      if let active = state.active(at: now), let until = active.expiresAt {
        let metal = active.walletMetal
        #if os(macOS)
          let seconds = Int(ceil(until.timeIntervalSince(now)))
          let clock = desktopTime(seconds)
          let tint = TicketMetal.timerColor(seconds)
        #else
          let clock = clockText(until.timeIntervalSince(now))
          let tint = metal.color
        #endif
        HStack(spacing: 14) {
          TicketMark(metal: metal).frame(width: 44, height: 44)
          VStack(alignment: .leading) {
            Text(metal == .amethyst
              ? L("Bonus time left", "Tempo bônus restante")
              : L("Time left", "Tempo restante")
            ).font(.headline)
            Text(clock)
              .font(.system(size: 40, weight: .black, design: .rounded)).monospacedDigit()
              .lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText(countsDown: true))
          }
          Spacer()
          Image(systemName: "lock.open.fill")
        }.foregroundStyle(tint).panel().accessibilityValue(metal.name)
      } else {
        VStack(alignment: .leading, spacing: 7) {
          Text(L("Available time", "Tempo disponível")).foregroundStyle(.secondary)
          HStack(alignment: .center) {
            Text(walletDuration(state.available.reduce(0) { $0 + $1.walletCentiseconds }))
              .font(.system(size: 43, weight: .black, design: .rounded)).minimumScaleFactor(0.4)
              .lineLimit(1)
            Spacer()
            Label(String(state.available.count), systemImage: "ticket.fill").font(.title2.bold())
              .foregroundStyle(Color.gold).lineLimit(1).layoutPriority(1)
          }
        }.panel()
      }
    }
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      let active = state.active(at: account.now) != nil
      if state.available.isEmpty {
        VStack(spacing: 15) {
          Image(systemName: "ticket").font(.system(size: 52)).rotationEffect(.degrees(-15))
            .foregroundStyle(Color.gold)
          Text(
            state.tickets.isEmpty
              ? L("Earn tickets with tasks and habits.", "Ganhe bilhetes com tarefas e hábitos.")
              : L("Earn your next ticket.", "Ganhe seu próximo bilhete.")
          )
          .font(.title2.bold()).multilineTextAlignment(.center)
          Button(L("See habits", "Ver hábitos")) { account.page = .goals }.buttonStyle(Primary())
          Button(L("See tasks", "Ver tarefas")) { account.page = .planner }
            .buttonStyle(.borderless).font(.headline).frame(minHeight: 44)
        }.frame(maxWidth: 360).padding(.vertical, 38).frame(maxWidth: .infinity)
      } else {
        Text(
          active
            ? L("Saved for later", "Guardados para depois")
            : L("Choose a ticket to tear", "Escolha um bilhete para rasgar")
        ).font(.headline)
        ticketGrid.disabled(active).opacity(active ? 0.7 : 1)
      }
    }
  }

  @ViewBuilder private var ticketGrid: some View {
    #if os(macOS)
      MacCardGrid { tickets }
    #else
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 264, maximum: 450), spacing: 14)], spacing: 14
      ) { tickets }
    #endif
  }

  private var tickets: some View {
    ForEach(state.available) { ticket in
      let goal = state.goal(ticket.taskId)
      let title = goal?.title ?? ticket.taskTitle ?? "Doom Ticket"
      let pass = Pass(ticket: ticket, title: title)
      Button {
        guard state.active(at: account.now) == nil else { return }
        withAnimation(reduced ? nil : .spring(duration: 0.49, bounce: 0.15)) {
          account.selected = ticket
        }
      } label: {
        VStack(alignment: .leading, spacing: 8) {
          // Only the ticket moves to the tear screen. Preserve the row's footprint.
          if account.selected?.id == ticket.id {
            Color.clear.frame(height: 146)
          } else {
            pass.matchedGeometryEffect(id: ticket.id, in: hero)
          }
          if let goal, goal.hasHistory == true {
            HabitDots(goal: goal).padding(.leading, 19)
          }
        }
        .contentShape(Rectangle())
      }.buttonStyle(.plain)
        .accessibilityLabel(pass.label)
    }
  }
}

struct TearView: View {
  let ticket: Ticket
  let title: String
  let hero: Namespace.ID
  @EnvironmentObject var account: Account
  @Environment(\.accessibilityReduceMotion) var reduced
  @State private var progress: CGFloat = 0
  @State private var spending = false
  @State private var torn = false
  @State private var error: String?
  #if os(iOS)
    @State private var sweep = false
  #endif
  @State private var requestID = UUID().uuidString

  var body: some View {
    ViewThatFits(in: .vertical) {
      content.fixedSize(horizontal: false, vertical: true)
      ScrollView { content }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.ink.ignoresSafeArea())
  }

  #if os(macOS)
  private var content: some View {
    VStack(spacing: 20) {
      Pass(ticket: ticket, title: title, torn: torn)
        .matchedGeometryEffect(id: ticket.id, in: hero)
        .overlay {
          if spending && !reduced && !torn {
            GeometryReader { bounds in
              let length = progress * (bounds.size.height - 20)
              Capsule()
                .fill(.white)
                .frame(width: 4, height: length)
                .shadow(color: .white, radius: 5)
                .position(x: bounds.size.width * 0.76, y: 10 + length / 2)
            }
          }
        }
        .shadow(color: ticket.walletMetal.color.opacity(0.16), radius: 28)

      if let error {
        Text(error).foregroundStyle(Color.berry)
      } else if let fractionNotice {
        Text(fractionNotice).foregroundStyle(.secondary).opacity(torn ? 0 : 1)
      }
      VStack(spacing: 8) {
        if torn {
          Label(L("Unlocked", "Liberado"), systemImage: "lock.open.fill")
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundStyle(ticket.walletMetal.color)
            .frame(height: 50)
            .transition(.identity)
        } else if spending {
          ProgressView().controlSize(.small)
            .frame(height: 50)
            .accessibilityLabel(L("Using ticket", "Usando bilhete"))
            .transition(.identity)
        } else {
          Button(L("Tear", "Rasgar"), action: spend)
            .buttonStyle(Primary(color: ticket.walletMetal.color))
            .accessibilityLabel(tearLabel)
            .accessibilityIdentifier("wallet.tear")
            .keyboardShortcut(.defaultAction)
        }
        Button(action: close) {
          Text(L("Cancel", "Cancelar")).font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        .disabled(spending)
        .opacity(spending ? 0 : 1)
      }
      .frame(maxWidth: 280)
    }
    .multilineTextAlignment(.center)
    .padding(24)
    .frame(maxWidth: 460)
  }
  #else
  private var content: some View {
    VStack(spacing: 24) {
      Text(torn ? L("Unlocked", "Liberado") : L("Tear to start", "Rasgue para começar"))
        .font(.system(.largeTitle, design: .rounded, weight: .black)).multilineTextAlignment(
          .center)
      ZStack {
        Pass(ticket: ticket, title: title, torn: torn)
          .matchedGeometryEffect(id: ticket.id, in: hero)
        if !torn {
          GeometryReader { g in
            ZStack(alignment: .top) {
              Color.white.opacity(0.001)
              Capsule().fill(.white).frame(width: 5, height: progress * 146)
              Capsule().fill(.white).frame(width: 5, height: 32)
                .shadow(color: .white, radius: 6).offset(y: sweep ? 106 : 8)
                .opacity(progress == 0 ? 1 : 0)
              Image(systemName: "arrow.down.circle.fill")
                .font(.title2).symbolRenderingMode(.palette).foregroundStyle(Color.ink, .white)
                .offset(y: max(-12, progress * 146 - 12))
            }
            .frame(width: 70, height: 146)
            .contentShape(Rectangle())
            .gesture(
              DragGesture(minimumDistance: 2).onChanged { value in
                guard !spending, value.startLocation.y < 55 else { return }
                progress = min(1, max(0, value.location.y / 146))
              }.onEnded { _ in
                if progress > 0.86 { spend() } else { withAnimation { progress = 0 } }
              }
            ).position(x: g.size.width * 0.76, y: 73)
          }
        }
      }.frame(height: 146)
        .accessibilityElement(children: .ignore).accessibilityLabel(tearLabel)
        .accessibilityAddTraits(.isButton).accessibilityAction { spend() }
        .onAppear {
          if !reduced {
            withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: false)) {
              sweep = true
            }
          }
        }
      if spending && !torn { ProgressView() }
      if let error { Text(error).foregroundStyle(Color.berry).multilineTextAlignment(.center) }
      if let fractionNotice, !torn {
        Text(fractionNotice).multilineTextAlignment(.center)
      }
      Text(
        torn
          ? L(
            "Your apps are available. The timer keeps running.",
            "Seus apps estão disponíveis. O tempo continua correndo.")
          : L(
            "Swipe down the perforation. Time keeps running even if you switch apps.",
            "Deslize para baixo no pontilhado. O tempo continua correndo mesmo se trocar de app.")
      )
      .foregroundStyle(.secondary).multilineTextAlignment(.center)
      if !spending {
        Button(action: close) {
          Text(L("Cancel", "Cancelar"))
            .font(.body.weight(.semibold))
            .frame(minWidth: 120, minHeight: 44).contentShape(Rectangle())
        }.keyboardShortcut(.cancelAction)
      }
    }.padding(24).frame(maxWidth: 460)
  }
  #endif

  private var tearLabel: String {
    L("Tear ticket", "Rasgar bilhete") + " " + walletDuration(ticket.walletCentiseconds)
  }

  private var fractionNotice: String? {
    guard ticket.isAmethyst == true, ticket.seconds >= 60, ticket.walletCentiseconds % 100 > 0
    else { return nil }
    return L("You'll use \(duration(ticket.seconds)). The fraction of a second stays in your wallet.",
             "Você vai usar \(duration(ticket.seconds)). A fração de segundo fica na carteira.")
  }

  func close() {
    withAnimation(reduced ? nil : .spring(duration: 0.4)) { account.selected = nil }
  }
  func spend() {
    guard !spending else { return }
    if ticket.isAmethyst == true, ticket.seconds < 60 {
      let required = walletDuration(6_000 - ticket.walletCentiseconds)
      error = L("Collect 1 min of bonus time to use this ticket. You need \(required) more.",
                "Junte 1 min de tempo bônus para usar este bilhete. Falta acumular \(required).")
      progress = 0
      return
    }
    guard let session = account.token else { return }
    spending = true
    error = nil
    Task {
      do {
        guard session == account.token else { return }
        if account.state?.active(at: account.now)?.id == ticket.id {
          // Retry local activation only, including after a lost HTTP response.
          account.configure()
        } else {
          var body: [String: Any] = ["ticketId": ticket.id, "requestId": requestID]
          if ticket.isAmethyst == true {
            // A daily credit can change the balance while this ticket is on screen.
            let available = account.state?.available.first { $0.id == ticket.id }
            guard available?.isAmethyst == true, available?.seconds == ticket.seconds else {
              throw Problem(L("Your bonus changed. Close this ticket and check your wallet.",
                              "Seu bônus mudou. Feche o bilhete e confira a carteira."))
            }
            body["expectedSeconds"] = ticket.seconds
          }
          #if os(iOS)
            try account.prepareUnlock(ticket.seconds)
          #endif
          if let target = account.blocked { body["target"] = target }
          try await account.update("use", body)
        }
        guard account.state?.active(at: account.now)?.id == ticket.id else {
          throw Problem(L("This ticket is no longer active.", "Este bilhete não está mais ativo."))
        }
        #if os(iOS)
          try account.confirmUnlock()
        #endif
        account.blocked = nil
        #if os(macOS)
          if !reduced {
            withAnimation(.easeIn(duration: 0.2)) { progress = 1 }
            try? await Task.sleep(for: .milliseconds(200))
          }
          withAnimation(reduced ? nil : .easeIn(duration: 0.38)) { torn = true }
          try? await Task.sleep(for: .milliseconds(670))
        #else
          withAnimation(reduced ? nil : .easeIn(duration: 0.55)) { torn = true }
          try? await Task.sleep(for: .seconds(1.6))
        #endif
        if account.token == session, account.selected?.id == ticket.id { close() }
      } catch {
        guard session == account.token else { return }
        await account.refresh()
        if account.state?.active(at: account.now)?.id == ticket.id {
          // The server has already started the clock. Refresh retries the
          // local monitor and the wallet shows any remaining system error.
          account.blocked = nil
          close()
          return
        }
        self.error = error.localizedDescription
        progress = 0
        spending = false
      }
    }
  }
}
