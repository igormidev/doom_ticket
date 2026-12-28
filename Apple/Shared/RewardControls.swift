import SwiftUI

struct Question: View {
  let title: String
  init(_ title: String) { self.title = title }
  var body: some View {
    Text(title)
      .font(.headline).foregroundStyle(.primary).textCase(nil)
      .fixedSize(horizontal: false, vertical: true)
  }
}

enum EarningMode {
  case fixed, timed
}

struct EarningChoice: View {
  let method: Method
  let selection: EarningMode?
  let select: (EarningMode) -> Void

  private var fixed: (String, String) {
    switch method {
    case .place:
      (
        L("On arrival", "Ao chegar"),
        L("Check in to get a ticket.", "Confirme a chegada e ganhe um bilhete.")
      )
    case .usage:
      (
        L("When I reach my goal", "Ao atingir a meta"),
        L("Earn once you hit your goal.", "Ganhe ao completar o tempo de uso.")
      )
    case .video:
      (
        L("Per approved session", "Por sessão aprovada"),
        L("One ticket per approval.", "Um bilhete a cada aprovação.")
      )
    default:
      (
        L("Per completion", "Por conclusão"),
        L("One ticket per check-in.", "Um bilhete por tarefa concluída.")
      )
    }
  }

  private var timed: (String, String) {
    switch method {
    case .place:
      (
        L("By time at the location", "Por minutos no local"),
        L("Earn for as long as you stay.", "Ganhe enquanto estiver lá.")
      )
    case .usage:
      (
        L("By time in apps", "Por tempo de uso"),
        L("Earn while using the apps.", "Ganhe enquanto usa os apps.")
      )
    case .video:
      (
        L("By session length", "Por tempo de sessão"),
        L("Earn for time approved.", "Ganhe pelo tempo aprovado.")
      )
    default:
      (L("By time", "Por tempo"), L("Earn for time reported.", "Ganhe pelo tempo registrado."))
    }
  }

  var body: some View {
    Section {
      choice(.fixed, fixed)
      choice(.timed, timed)
    } header: {
      Question(L("How do you want to earn minutes?", "Como você quer ganhar os minutos?"))
    }
  }

  private func choice(_ mode: EarningMode, _ labels: (String, String)) -> some View {
    let chosen = selection == mode
    return Button {
      if !chosen { select(mode) }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: chosen ? "circle.inset.filled" : "circle")
          .font(.title3).foregroundStyle(chosen ? Color.gold : Color.secondary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(labels.0).font(.body.weight(.medium))
          Text(labels.1).font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
      }
      .padding(.vertical, 5).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(mode == .timed ? "mode.timed" : "mode.fixed")
    .accessibilityAddTraits(chosen ? .isSelected : [])
  }
}

/// The same two controls edit elapsed time and earned time. Keep the model in
/// seconds so an edit never rounds an existing interval to a whole minute.
struct RewardInput: View {
  @Binding var reward: Int
  var isInterval = false
  private var maximum: Int { isInterval ? 1440 : 30 }
  private var id: String { isInterval ? "interval" : "reward" }

  private var minutes: Binding<Int> {
    Binding(
      get: { reward / 60 },
      set: { value in
        reward = min(maximum * 60, max(0, value) * 60 + reward % 60)
      })
  }
  private var seconds: Binding<Int> {
    Binding(
      get: { reward % 60 },
      set: { value in
        reward = min(maximum * 60, reward / 60 * 60 + min(59, max(0, value)))
      })
  }

  var body: some View {
    HStack(spacing: 8) {
      column(minutes, maximum, "min", L("Minutes", "Minutos"), "minutes")
      column(seconds, 59, "s", L("Seconds", "Segundos"), "seconds")
        .disabled(reward == maximum * 60)
    }
    if reward == 0 {
      Text(L("Choose at least 1 second.", "Escolha pelo menos 1 segundo."))
        .font(.footnote).foregroundStyle(Color.berry)
    }
  }

  @ViewBuilder private func column(
    _ value: Binding<Int>, _ end: Int, _ unit: String,
    _ label: String, _ component: String
  ) -> some View {
    let name = (isInterval ? L("Interval", "Intervalo") : L("Reward", "Recompensa")) + " · " + label
    #if os(iOS)
      Picker(name, selection: value) {
        ForEach(0...end, id: \.self) { n in
          Text(verbatim: "\(n) \(unit)").monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
            .tag(n)
        }
      }
      .pickerStyle(.wheel).labelsHidden()
      .frame(maxWidth: .infinity).frame(height: 138).clipped()
      .accessibilityIdentifier(id + "." + component)
    #else
      VStack(spacing: 10) {
        HStack(spacing: 5) {
          TextField(name, value: value, format: .number.grouping(.never))
            .labelsHidden().textFieldStyle(.roundedBorder).monospacedDigit()
            .multilineTextAlignment(.trailing).frame(width: 58)
          Text(unit).foregroundStyle(.secondary)
        }
        Slider(
          value: Binding(
            get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) }),
          in: 0...Double(end), step: 1
        )
        .frame(width: 116).rotationEffect(.degrees(-90)).frame(width: 34, height: 116)
        .accessibilityLabel(name)
        .accessibilityIdentifier(id + "." + component)
      }
      .padding(.vertical, 8).frame(maxWidth: .infinity)
    #endif
  }
}

struct DailyLimit: View {
  let timed: Bool
  @Binding var limit: Int

  // Give the most common limits a full minute of precision even on a narrow
  // screen. Higher stops advance in five and then fifteen minute increments.
  private static let timeStops =
    (Array(1...60) + Array(stride(from: 65, through: 240, by: 5))
    + Array(stride(from: 255, through: 1440, by: 15))).map { $0 * 60 }
  private static let counts = Array(1...100)

  var body: some View {
    let stops = timed ? Self.timeStops : Self.counts
    let label =
      timed
      ? duration(limit)
      : (limit == 1 ? L("1 ticket", "1 bilhete") : L("\(limit) tickets", "\(limit) bilhetes"))
    Section {
      VStack(spacing: 8) {
        Text(label).font(.title3.bold().monospacedDigit())
          .contentTransition(.numericText()).accessibilityHidden(true)
        Slider(
          value: Binding(
            get: { Double(stops.firstIndex(where: { $0 >= limit }) ?? stops.count - 1) },
            set: { limit = stops[Int($0.rounded())] }),
          in: 0...Double(stops.count - 1), step: 1
        )
        .tint(.gold)
        .accessibilityLabel(L("Daily limit", "Limite diário"))
        .accessibilityValue(label)
        .accessibilityIdentifier("daily.limit")
      }.padding(.vertical, 6)
    } header: {
      Question(L("What's your daily limit?", "Qual é o seu limite diário?"))
    }
  }
}

struct RewardButton: View {
  let title: String
  var saving = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      if saving { ProgressView() } else { Text(title) }
    }
    .buttonStyle(Primary())
    .listRowInsets(EdgeInsets())
    .listRowBackground(Color.clear)
  }
}

func rewardQuestion(timed: Bool) -> String {
  timed
    ? L("How much do you earn per interval?", "Quanto você ganha por intervalo?")
    : L("How much do you earn each time?", "Quanto você ganha por vez?")
}

var intervalQuestion: String {
  L("How long is each interval?", "Quanto dura cada intervalo?")
}
