import SwiftUI

struct Stub: View {
  let metal: TicketMetal
  var body: some View {
    GeometryReader { g in
      let cut = g.size.width * 0.76
      let height = g.size.height
      ZStack {
        metal.foil
        TicketMark(metal: metal)
          .frame(width: height * 1.04, height: height * 1.04)
          .rotationEffect(.degrees(-12))
          .foregroundStyle(Color.ink.opacity(0.13))
          .position(x: cut - height * 0.48, y: height * 0.53)
        Path { path in
          path.move(to: CGPoint(x: cut, y: 0))
          path.addLine(to: CGPoint(x: cut, y: height))
        }.stroke(Color.ink.opacity(0.48), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
      }
      .frame(width: g.size.width, height: height)
      .clipShape(TicketOutline())
      .overlay { TicketOutline().stroke(.white.opacity(0.35), lineWidth: 1) }
    }
  }
}

struct Pass: View {
  let seconds: Int
  let title: String
  var serial = "DEMO"
  var torn = false
  var face: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        let metal = TicketMetal.nearest(seconds)
        Stub(metal: metal)
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 7) {
            TicketMark(metal: metal).frame(width: 22, height: 22)
            Text(metal.name.uppercased())
              .font(.system(size: 13, weight: .black, design: .monospaced)).tracking(1.8)
          }
          Text(duration(seconds)).font(.system(size: 46, weight: .black, design: .rounded))
            .minimumScaleFactor(0.56).lineLimit(1)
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
              ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: h)), with: .color(.ink))
              y += h + CGFloat(b % 3) + 1
              if y >= size.height { break }
            }
          }.frame(width: 36, height: 67).clipped()
          Text(String(serial.prefix(5)).uppercased()).font(
            .system(size: 10, weight: .heavy, design: .monospaced))
        }.frame(width: g.size.width * 0.24).offset(x: g.size.width * 0.76)
      }.foregroundStyle(Color.ink)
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
      .accessibilityLabel("\(title), \(duration(seconds)), \(TicketMetal.nearest(seconds).name)")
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
      if let active = state.active(at: account.now), let until = active.expiresAt {
        let metal = TicketMetal.nearest(active.seconds)
        HStack(spacing: 14) {
          TicketMark(metal: metal).frame(width: 44, height: 44)
          VStack(alignment: .leading) {
            Text(L("Time left", "Tempo restante")).font(.headline)
            Text(clockText(until.timeIntervalSince(account.now)))
              .font(.system(size: 40, weight: .black, design: .rounded)).monospacedDigit()
              .lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText(countsDown: true))
          }
          Spacer()
          Image(systemName: "lock.open.fill")
        }.foregroundStyle(metal.color).panel().accessibilityValue(metal.name)
      } else {
        VStack(alignment: .leading, spacing: 7) {
          Text(L("Available time", "Tempo disponível")).foregroundStyle(.secondary)
          HStack(alignment: .center) {
            Text(duration(state.available.reduce(0) { $0 + $1.seconds }))
              .font(.system(size: 43, weight: .black, design: .rounded)).minimumScaleFactor(0.6)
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
            Pass(seconds: ticket.seconds, title: title, serial: ticket.id)
              .matchedGeometryEffect(id: ticket.id, in: hero)
          }
          if let goal, goal.hasHistory == true {
            HabitDots(goal: goal).padding(.leading, 19)
          }
        }
        .contentShape(Rectangle())
      }.buttonStyle(.plain)
        .accessibilityLabel("\(title), \(duration(ticket.seconds)), \(TicketMetal.nearest(ticket.seconds).name)")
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
  @State private var sweep = false
  @State private var requestID = UUID().uuidString

  var body: some View {
    ViewThatFits(in: .vertical) {
      content.fixedSize(horizontal: false, vertical: true)
      ScrollView { content }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.ink.ignoresSafeArea())
  }

  private var content: some View {
    VStack(spacing: 24) {
      Text(torn ? L("Unlocked", "Liberado") : L("Tear to start", "Rasgue para começar"))
        .font(.system(.largeTitle, design: .rounded, weight: .black)).multilineTextAlignment(
          .center)
      ZStack {
        Pass(seconds: ticket.seconds, title: title, serial: ticket.id, torn: torn)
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
        .accessibilityElement(children: .ignore).accessibilityLabel(
          L("Tear ticket", "Rasgar bilhete") + " " + duration(ticket.seconds)
        )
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
            #if os(iOS)
            .font(.body.weight(.semibold))
            .frame(minWidth: 120, minHeight: 44).contentShape(Rectangle())
            #endif
        }.keyboardShortcut(.cancelAction)
      }
    }.padding(24).frame(maxWidth: 460)
  }
  func close() {
    withAnimation(reduced ? nil : .spring(duration: 0.4)) { account.selected = nil }
  }
  func spend() {
    guard !spending, let session = account.token else { return }
    spending = true
    error = nil
    Task {
      do {
        guard session == account.token else { return }
        if account.state?.active(at: account.now)?.id == ticket.id {
          // Retry local activation only, including after a lost HTTP response.
          account.configure()
        } else {
          #if os(iOS)
            try account.prepareUnlock(ticket.seconds)
          #endif
          var body: [String: Any] = ["ticketId": ticket.id, "requestId": requestID]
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
        withAnimation(reduced ? nil : .easeIn(duration: 0.55)) { torn = true }
        try? await Task.sleep(for: .seconds(1.6))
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
