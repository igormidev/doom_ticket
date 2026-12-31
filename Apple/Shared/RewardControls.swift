import SwiftUI

struct CreationProgress: View {
  let index: Int
  let count: Int

  var body: some View {
    HStack(spacing: 5) {
      ForEach(0..<count, id: \.self) { item in
        Capsule().fill(item <= index ? Color.gold : Color.secondary.opacity(0.3))
          .frame(height: 4)
      }
    }.padding(.horizontal, 22).padding(.vertical, 14)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(L("Step \(index + 1) of \(count)", "Passo \(index + 1) de \(count)"))
  }
}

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
  var perMinute = false
  let select: (EarningMode) -> Void

  private var fixed: (String, String) {
    if perMinute {
      return (L("Per task", "Por tarefa"), L("One ticket per approval.", "Um bilhete por aprovação."))
    }
    return switch method {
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
        L("One ticket per check-in.", "Um bilhete por conclusão.")
      )
    }
  }

  private var timed: (String, String) {
    if perMinute {
      return (L("Per minute", "Por minuto"), L("Show the duration with text or an image.", "Comprove o tempo com texto ou imagem."))
    }
    return switch method {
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
      #if os(macOS)
        .padding(.horizontal, 10)
      #endif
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
  var isTarget = false
  private var maximum: Int { isInterval ? 1440 : 30 }
  private var id: String { isTarget ? "target" : (isInterval ? "interval" : "reward") }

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
    let field = isTarget ? L("Daily target", "Meta diária")
      : (isInterval ? L("Interval", "Intervalo") : L("Reward", "Recompensa"))
    let name = field + " · " + label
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
        // A native tick at each minute produces a second solid bar at 1440 steps.
        // Round at the binding so even the longest interval keeps a single track.
        Slider(
          value: Binding(
            get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) }),
          in: 0...Double(end)
        )
        .labelsHidden()
        .frame(width: 116).rotationEffect(.degrees(-90)).frame(width: 34, height: 116)
        .accessibilityLabel(name)
        .accessibilityIdentifier(id + "." + component)
      }
      .padding(.vertical, 8).frame(maxWidth: .infinity)
    #endif
  }
}

/// Keep a newly expanded picker in view on shorter phones and Mac sheets.
struct RewardForm<Content: View>: View {
  let custom: Bool
  @ViewBuilder var content: () -> Content
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ScrollViewReader { proxy in
      Form(content: content)
        .formStyle(.grouped)
        .modifier(CountDialog())
        .onChange(of: custom) { _, expanded in
          guard expanded else { return }
          withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            proxy.scrollTo("reward.duration", anchor: .center)
          }
        }
    }
  }
}

/// A fixed award is chosen by denomination. Only an explicit choice of
/// Custom opens the wheels, even if their current value matches a preset.
struct TicketChoices: View {
  @Binding var reward: Int
  @Binding var custom: Bool
  var onPick: (() -> Void)?

  var body: some View {
    Section {
      VStack(spacing: 12) {
        ForEach(TicketMetal.presets, id: \.seconds) { metal in
          let selected = !custom && reward == metal.seconds
          Button {
            reward = metal.seconds
            custom = false
            onPick?()
          } label: {
            TicketOption(metal: metal, selected: selected)
              .padding(.horizontal, 4)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(metal.name + ", " + duration(metal.seconds))
          .accessibilityAddTraits(selected ? .isSelected : [])
          .accessibilityIdentifier("reward.ticket.\(metal.seconds)")
        }
        Button {
          withAnimation(.easeInOut(duration: 0.2)) { custom = true }
        } label: {
          HStack(spacing: 10) {
            Image(systemName: "slider.horizontal.3")
            Text(L("Custom", "Personalizado")).fontWeight(.medium)
            Spacer()
            if custom {
              Text(duration(reward)).monospacedDigit()
              Image(systemName: "checkmark").font(.body.bold())
            } else {
              Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
            }
          }
          .padding(.horizontal, 16).frame(minHeight: 50)
          .foregroundStyle(custom ? TicketMetal.nearest(reward).color : Color.primary)
          .background(Color.secondary.opacity(0.14), in: RoundedRectangle(cornerRadius: 13))
          .padding(.horizontal, 4)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(custom ? .isSelected : [])
        .accessibilityIdentifier("reward.custom")
      }
      // Keep the first and last contours inside the grouped form's rounded mask.
      // Horizontal insets stay inside the labels so the buttons still span the row.
      .padding(.vertical, 12)
      .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
    } header: {
      Question(L("Which ticket do you earn?", "Qual bilhete você ganha?"))
    }
  }
}

private struct CountSelection {
  let title: String
  let count: Binding<Int>
  let range: ClosedRange<Int>
}

@Observable private final class CountEditor {
  var selection: CountSelection?
  var showing = false
  var draft = ""

  func edit(_ request: CountSelection) {
    selection = request
    draft = ""
    showing = true
  }
}

// Keep the alert and its save action alive when the keyboard causes the
// Form to recycle the row that requested it.
struct CountDialog: ViewModifier {
  @State private var editor = CountEditor()

  func body(content: Content) -> some View {
    content
      .environment(editor)
      .alert(editor.selection?.title ?? "", isPresented: $editor.showing, presenting: editor.selection) { entry in
        TextField(String(entry.count.wrappedValue), text: $editor.draft)
          #if os(iOS)
            .keyboardType(.numberPad)
          #endif
          .accessibilityIdentifier("count.input")
        Button(L("Cancel", "Cancelar"), role: .cancel) {}
        Button(L("Save", "Salvar")) {
          if let valid = value(in: entry.range) { entry.count.wrappedValue = valid }
        }.disabled(value(in: entry.range) == nil)
      } message: { entry in
        Text(L("Enter a number from \(entry.range.lowerBound) to \(entry.range.upperBound).",
               "Digite um número de \(entry.range.lowerBound) a \(entry.range.upperBound)."))
      }
  }

  private func value(in range: ClosedRange<Int>) -> Int? {
    guard editor.draft.allSatisfy(\.isNumber), let number = Int(editor.draft), range.contains(number) else { return nil }
    return number
  }
}

struct CountEntry: View {
  let title, label: String
  @Binding var count: Int
  let range: ClosedRange<Int>
  let id: String
  @Environment(CountEditor.self) private var editor

  var body: some View {
    Button {
      editor.edit(CountSelection(title: title, count: $count, range: range))
    } label: {
      Text(label).monospacedDigit().contentTransition(.numericText())
        .frame(minHeight: 36).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(id)
    .accessibilityHint(L("Enter an exact number", "Digitar um valor exato"))
  }
}

struct DailyLimit: View {
  let timed: Bool
  @Binding var limit: Int
  private var title: String {
    timed ? L("Daily time earned limit", "Limite diário de tempo ganho")
      : L("Daily ticket limit", "Limite diário de bilhetes")
  }

  private static let timeStops =
    (Array(1...60) + Array(stride(from: 65, through: 240, by: 5))
    + Array(stride(from: 255, through: 1440, by: 15))).map { $0 * 60 }

  private var ticketValue: Binding<Double> {
    Binding(get: { Double(min(10, limit)) }, set: { limit = Int($0.rounded()) })
  }

  private var timeSlider: some View {
    let stops = Self.timeStops
    let selection = Binding<Double>(
      get: { Double(stops.firstIndex(where: { $0 >= limit }) ?? stops.count - 1) },
      set: { limit = stops[Int($0.rounded())] })
    let range = 0...Double(stops.count - 1)
    #if os(macOS)
      return Slider(value: selection, in: range).labelsHidden()
    #else
      return Slider(value: selection, in: range, step: 1)
    #endif
  }

  private var scale: some View {
    HStack(spacing: 0) {
      #if os(macOS)
        // The stepped macOS slider already draws a mark for every value.
        Text("0").frame(width: 18)
        Spacer()
        Text("5")
        Spacer()
        Text("10").frame(width: 18)
      #else
        ForEach(0...10, id: \.self) { tick in
          Group {
            if tick.isMultiple(of: 5) {
              Text(String(tick)).font(.caption.monospacedDigit())
            } else {
              Capsule().frame(width: 1.5, height: 6)
            }
          }.frame(maxWidth: .infinity)
        }
      #endif
    }
    #if os(macOS)
      .font(.caption.monospacedDigit())
    #endif
    .foregroundStyle(.secondary).accessibilityHidden(true)
  }

  var body: some View {
    let label = timed ? duration(limit)
      : (limit == 1 ? L("1 ticket", "1 bilhete") : L("\(limit) tickets", "\(limit) bilhetes"))
    Section {
      VStack(spacing: 2) {
        LabeledContent {
          if timed {
            CountEntry(title: L("Daily reward in minutes", "Limite diário em minutos"), label: label,
                       count: Binding(get: { (limit + 59) / 60 }, set: { limit = $0 * 60 }),
                       range: 1...1440, id: "daily.value")
          } else {
            CountEntry(title: title, label: label, count: $limit, range: 0...100, id: "daily.value")
          }
        } label: {
          Text(title).fontWeight(.medium)
        }
        .font(.body.weight(.semibold))
        if timed {
          timeSlider
            .accessibilityLabel(title).accessibilityValue(label)
            .accessibilityIdentifier("daily.limit")
        } else {
          Slider(value: ticketValue, in: 0...10, step: 1)
            #if os(macOS)
              .labelsHidden()
            #endif
            .accessibilityLabel(title).accessibilityValue(label)
            .accessibilityIdentifier("daily.limit")
          scale
        }
      }
      .tint(.gold)
      .listRowBackground(Color.clear.ticketSurface(radius: 14))
    } footer: {
      if !timed && limit == 0 {
        Text(L("Completions are recorded without tickets.", "As conclusões contam, mas não rendem bilhetes."))
      }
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
    : L("Custom duration", "Duração personalizada")
}

var intervalQuestion: String {
  L("How long is each interval?", "Quanto dura cada intervalo?")
}

#if os(macOS)
  struct MacCreationHeader: View {
    let title: String
    let index: Int
    let count: Int

    var body: some View {
      VStack(spacing: 0) {
        Text(title)
          .font(.system(size: 25, weight: .bold, design: .rounded))
          .multilineTextAlignment(.center)
          .accessibilityAddTraits(.isHeader)
          .padding(.horizontal, 22).padding(.top, 18)
        if count > 0 { CreationProgress(index: index, count: count) }
      }
      .frame(maxWidth: .infinity).padding(.bottom, count > 0 ? 0 : 16)
    }
  }

  struct MacCreationFooter: View {
    let first: Bool
    let title: String
    let enabled: Bool
    let saving: Bool
    let id: String
    let back: () -> Void
    let action: () -> Void

    var body: some View {
      Divider()
      HStack(spacing: 18) {
        Button(action: back) {
          HStack(spacing: 8) {
            Image(systemName: first ? "xmark" : "chevron.backward")
            Text(first ? L("Close", "Fechar") : L("Back", "Voltar"))
          }
          .font(.system(size: 16, weight: .semibold, design: .rounded))
          .padding(.horizontal, 14).frame(minHeight: 46)
          .contentShape(Rectangle()).modifier(RowHighlight())
        }
        .buttonStyle(.plain).disabled(saving).keyboardShortcut(.cancelAction)
        Spacer(minLength: 0)
        Button(action: action) {
          if saving { ProgressView().controlSize(.small) } else { Text(title) }
        }
        .buttonStyle(Primary()).frame(maxWidth: 236)
        .disabled(!enabled || saving).accessibilityIdentifier(id)
      }
      .padding(.horizontal, 20).padding(.vertical, 14)
    }
  }
#endif

struct HabitEditSheet<Content: View>: View {
  let title: String
  let saveTitle: String
  let enabled: Bool
  let saving: Bool
  let id: String
  let save: () -> Void
  @ViewBuilder let content: () -> Content
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Group {
      #if os(macOS)
        VStack(spacing: 0) {
          MacCreationHeader(title: title, index: 0, count: 0)
          content()
          MacCreationFooter(first: true, title: saveTitle, enabled: enabled, saving: saving,
                            id: id, back: { dismiss() }, action: save)
        }.frame(width: 550, height: 640)
      #else
        NavigationStack {
          content()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                Button(L("Close", "Fechar")) { dismiss() }.disabled(saving)
              }
            }
        }
      #endif
    }
    .interactiveDismissDisabled(saving)
  }
}
