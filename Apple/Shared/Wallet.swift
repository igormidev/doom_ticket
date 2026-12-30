import SwiftUI

private extension Ticket {
  var walletMetal: TicketMetal { isAmethyst == true ? .amethyst : .nearest(seconds) }
  var walletCentiseconds: Int { centiseconds ?? seconds * 100 }
}

func walletDuration(_ centiseconds: Int) -> String {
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
        "Meet your goal to add one percentage point tomorrow, up to 21%. Partial progress keeps your rate. A missed day costs a shield or resets your streak. Days off after a weekly or monthly limit leave both unchanged.",
        "Bata a meta e ganhe 1 ponto percentual amanhã, até 21%. Fazer parte mantém a taxa. Uma falta gasta um escudo ou zera a ofensiva. Nos dias sem hábito por limite semanal ou mensal, a ofensiva e os escudos ficam iguais."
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
      ? (ticket.walletCentiseconds < 6_000 && !ticket.canResume
          ? L("Collect 1 min to use", "Junte 1 min para usar")
          : ticket.canResume ? L("Resume bonus", "Retomar bônus") : L("From your habits", "Dos seus hábitos"))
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
  #if os(iOS)
    @Environment(TicketLift.self) private var lift
    @State private var rowWidth: CGFloat = 0
    private var now: Date { lift.source?.time ?? account.now }
    private var listing: Double { lift.raised ? 0 : 1 }
  #else
    private var now: Date { account.now }
    private var listing: Double { 1 }
  #endif

  var body: some View {
    if let target = account.blocked {
      Label(
        L("Use a ticket to open ", "Use um bilhete para abrir ") + target, systemImage: "lock.fill"
      )
      .font(.headline).foregroundStyle(Color.gold).panel().opacity(listing)
    }
    TimelineView(.periodic(from: .now, by: 1)) { _ in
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
        VStack(spacing: 16) {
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
          }.foregroundStyle(tint).accessibilityValue(metal.name)
          if metal == .amethyst {
            PauseBonus(ticket: active, until: until, remaining: until.timeIntervalSince(now))
              .id(active.id)
          }
        }.panel()
      } else {
        VStack(alignment: .leading, spacing: 7) {
          Text(L("Available time", "Tempo disponível")).foregroundStyle(.secondary)
          HStack(alignment: .center) {
            Text(walletDuration(state.available(at: now).reduce(0) { $0 + $1.walletCentiseconds }))
              .font(.system(size: 43, weight: .black, design: .rounded)).minimumScaleFactor(0.4)
              .lineLimit(1)
            Spacer()
            Label(String(state.available(at: now).count), systemImage: "ticket.fill").font(.title2.bold())
              .foregroundStyle(Color.gold).lineLimit(1).layoutPriority(1)
          }
        }.panel()
      }
    }
    .opacity(listing)
    TimelineView(.periodic(from: .now, by: 1)) { _ in
      let active = state.active(at: now) != nil
      if state.available(at: now).isEmpty {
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
        ).font(.headline).opacity(listing)
        ticketGrid.disabled(active).saturation(active ? 0 : 1).opacity(active ? 0.63 : 1)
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
    ForEach(state.available(at: now)) { ticket in
      let goal = state.goal(ticket.taskId)
      let title = goal?.title ?? ticket.originTitle
      #if os(iOS)
        let selected = lift.source?.id == ticket.id
        let pass = Pass(ticket: ticket, title: title, torn: selected && lift.torn)
      #else
        let pass = Pass(ticket: ticket, title: title)
      #endif
      Button {
        #if os(iOS)
          lift.open(ticket, wallet: state, width: rowWidth, account: account, reduced: reduced)
        #else
          guard state.active(at: now) == nil else { return }
          withAnimation(reduced ? nil : .spring(duration: 0.49, bounce: 0.15)) {
            account.selected = ticket
          }
        #endif
      } label: {
        VStack(alignment: .leading, spacing: 8) {
          #if os(iOS)
            LiftedPass(pass: pass, destination: selected && lift.raised ? lift.upright : nil)
              .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
          #else
            if account.selected?.id == ticket.id {
              Color.clear.frame(height: 146)
            } else {
              pass.matchedGeometryEffect(id: ticket.id, in: hero)
            }
          #endif
          HStack(spacing: 8) {
            if let until = ticket.validUntil {
              Spacer(minLength: 2)
              let life = until.timeIntervalSince(now)
              Label(expiryLabel(life), systemImage: "hourglass")
                .font(.caption.weight(.semibold)).monospacedDigit()
                .foregroundStyle(life < 3600 ? Color.berry : Color.secondary)
            }
          }.padding(.horizontal, 16).opacity(listing)
        }
        .contentShape(Rectangle())
      }.buttonStyle(.plain)
        #if os(iOS)
          .opacity(selected ? 1 : listing)
          .zIndex(selected ? 2 : 0)
        #endif
        .accessibilityLabel(pass.label)
        .accessibilityValue(ticket.validUntil.map { expiryLabel($0.timeIntervalSince(now)) } ?? "")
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
  @State private var error: String?
  #if os(iOS)
    @Environment(TicketLift.self) private var lift
    @State private var waiting = false
    private var torn: Bool { lift.torn }
  #else
    @State private var torn = false
  #endif
  @State private var requestID = UUID().uuidString

  var body: some View {
    #if os(iOS)
      content
    #else
      ViewThatFits(in: .vertical) {
        content.fixedSize(horizontal: false, vertical: true)
        ScrollView { content }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color.ink.ignoresSafeArea())
    #endif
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
  // Only controls live here. The original Pass stays mounted in the wallet.
  private var content: some View {
    let card = lift.upright
    return GeometryReader { bounds in
      ZStack(alignment: .bottom) {
        Color.clear.contentShape(Rectangle())
          .gesture(tearGesture(card))
        VStack(spacing: 0) {
          TearHeading(ready: lift.ready && !torn)
            .padding(.top, max(0, card.minY - 67))
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .allowsHitTesting(false)
        if lift.ready && !torn {
          TearGuide(progress: progress, active: !spending)
            .frame(width: card.width, height: card.height)
            .position(x: card.midX, y: card.midY)
            .transition(.opacity)
          Color.clear
            .frame(width: card.width, height: card.height)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tearLabel)
            .accessibilityHint(fractionNotice ?? L(
              "Swipe right along the dotted line.", "Deslize para a direita sobre o pontilhado."))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("wallet.tear")
            .accessibilityAction { spend() }
            .gesture(tearGesture(card))
            .position(x: card.midX, y: card.midY)
        }
        if lift.ready {
          VStack(spacing: 4) {
            if let error {
              Text(error).foregroundStyle(Color.berry)
                .font(.subheadline).multilineTextAlignment(.center)
                .minimumScaleFactor(0.72)
                .frame(maxHeight: max(40, bounds.size.height - card.maxY - 64))
                .padding(.horizontal, 20)
            }
            if !spending {
              Button(L("Back", "Voltar"), action: close)
                .font(.headline).foregroundStyle(.white.opacity(0.82))
                .frame(minWidth: 130, minHeight: 48)
                .accessibilityIdentifier("wallet.tear.back")
                .keyboardShortcut(.cancelAction)
            } else if !torn && waiting {
              ProgressView().controlSize(.small).frame(height: 48)
                .accessibilityLabel(L("Using ticket", "Usando bilhete"))
            }
          }
          .padding(.bottom, 8)
          .transition(.opacity)
        }
      }
      .frame(width: bounds.size.width, height: bounds.size.height)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isModal)
      .accessibilityAction(.escape) { if !spending { close() } }
      .task(id: spending && !torn) {
        waiting = false
        guard spending, !torn else { return }
        do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
        waiting = true
      }
    }
  }

  private func tearGesture(_ card: CGRect) -> some Gesture {
    let seam = card.minY + card.height * 0.24
    return DragGesture(minimumDistance: 4, coordinateSpace: .named(TicketLift.space))
      .onChanged { value in
        guard lift.ready, !spending, !torn,
              abs(value.startLocation.y - seam) <= 34,
              value.startLocation.x >= card.minX - 50,
              value.startLocation.x <= card.minX + card.width * 0.34 else { return }
        progress = abs(value.location.y - seam) <= 48
          ? min(1, max(0, (value.location.x - card.minX) / card.width)) : 0
      }.onEnded { value in
        guard !spending else { return }
        if progress > 0.86 && value.translation.width > card.width * 0.5
            && abs(value.location.y - seam) <= 48 {
          spend()
        } else {
          withAnimation(reduced ? nil : .easeOut(duration: 0.17)) { progress = 0 }
        }
      }
  }
  #endif

  private var tearLabel: String {
    L("Tear ticket", "Rasgar bilhete") + " " + walletDuration(ticket.walletCentiseconds)
  }

  private var fractionNotice: String? {
    guard ticket.isAmethyst == true, ticket.seconds >= 60 || ticket.canResume, ticket.walletCentiseconds % 100 > 0
    else { return nil }
    return L("You'll use \(duration(ticket.seconds)). The fraction of a second stays in your wallet.",
             "Você vai usar \(duration(ticket.seconds)). A fração de segundo fica na carteira.")
  }

  func close() {
    #if os(iOS)
      lift.close(account, reduced: reduced)
    #else
      withAnimation(reduced ? nil : .spring(duration: 0.4)) { account.selected = nil }
    #endif
  }
  func spend() {
    guard !spending else { return }
    #if os(iOS)
      guard lift.ready, account.selected?.id == ticket.id else { return }
    #endif
    if ticket.isAmethyst == true, ticket.seconds < 60, !ticket.canResume {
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
      } catch {
        guard session == account.token else { return }
        await account.refresh()
        guard session == account.token, account.selected?.id == ticket.id else { return }
        guard account.state?.active(at: account.now)?.id == ticket.id else {
          self.error = error.localizedDescription
          progress = 0
          spending = false
          return
        }
        // A recovered receipt means the clock has started. Finish the same
        // tear even if we lost both replies or had to retry the local monitor.
      }
      guard session == account.token, account.selected?.id == ticket.id else { return }
      account.blocked = nil
      #if os(macOS)
        if !reduced {
          withAnimation(.easeIn(duration: 0.2)) { progress = 1 }
          try? await Task.sleep(for: .milliseconds(200))
        }
        withAnimation(reduced ? nil : .easeIn(duration: 0.38)) { torn = true }
        try? await Task.sleep(for: .milliseconds(670))
      #else
        withAnimation(reduced ? nil : .easeIn(duration: 0.48)) { lift.torn = true }
        try? await Task.sleep(for: .milliseconds(reduced ? 150 : 750))
      #endif
      if account.token == session, account.selected?.id == ticket.id { close() }
    }
  }
}

func expiryLabel(_ life: TimeInterval) -> String {
  guard life > 0 else { return L("Expired", "Vencido") }
  let whole = Int(ceil(life))
  let text = whole >= 3600 ? "\(whole / 3600)h \(whole % 3600 / 60)min" : clockText(life)
  return L("Expires in \(text)", "Vence em \(text)")
}

private struct PauseBonus: View {
  let ticket: Ticket
  let until: Date
  let remaining: TimeInterval
  @EnvironmentObject private var account: Account
  @State private var confirming = false
  @State private var submitting = false
  @State private var requestID = UUID().uuidString

  var body: some View {
    VStack(spacing: 6) {
      Button {
        guard until.timeIntervalSince(account.now) >= 20 else { return }
        confirming = true
      } label: {
        if submitting {
          ProgressView().tint(.ink)
        } else {
          Label(L("Pause timer", "Pausar timer"), systemImage: "pause.fill")
        }
      }
      .accessibilityIdentifier("bonus.pause")
      .buttonStyle(Primary(color: TicketMetal.amethyst.color))
      .disabled(remaining < 20 || submitting)
      .opacity(remaining < 20 ? 0.5 : 1)
      if remaining < 20 {
        Text(L("Can't pause in the last 20 seconds.", "Não é possível pausar nos últimos 20 segundos."))
          .font(.caption).foregroundStyle(.secondary)
      }
    }
    .alert(L("Pause bonus time?", "Pausar tempo bônus?"), isPresented: $confirming) {
      Button(L("Cancel", "Cancelar"), role: .cancel) {}
      Button(L("Pause", "Pausar"), action: pause)
    } message: {
      Text(L("Apps will lock again. The remaining time goes back to your bonus.",
             "Os apps voltam a ser bloqueados. O tempo restante volta para a Ametista."))
    }
    .task(id: confirming) {
      guard confirming else { return }
      do { try await Task.sleep(for: .seconds(max(0, until.timeIntervalSince(account.now)))) }
      catch { return }
      confirming = false
    }
    .onDisappear { confirming = false }
  }

  private func pause() {
    guard !submitting else { return }
    submitting = true
    let session = account.token
    Task {
      defer { submitting = false }
      do {
        guard session == account.token else { return }
        try await account.update("pauseBonus", ["ticketId": ticket.id, "requestId": requestID])
      } catch {
        guard session == account.token else { return }
        let ended = (error as? ServerError)?.error == "timer_ended"
        account.report(error, context: ended
          ? L("Bonus time ended before the pause.", "O tempo bônus acabou antes da pausa.")
          : L("Couldn't pause", "Não foi possível pausar"))
        await account.refresh()
      }
    }
  }
}
