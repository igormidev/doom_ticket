import SwiftUI

struct HabitIcon: Identifiable {
  let id, pt, en: String
  var label: String { L(en, pt) }
  private let terms: [Substring]

  init(id: String, pt: String, en: String, keywords: String) {
    self.id = id
    self.pt = pt
    self.en = en
    terms = Self.words("\(pt) \(en) \(keywords) \(id)")
  }

  private static func words(_ text: String) -> [Substring] {
    text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
      .split { !$0.isLetter && !$0.isNumber }
  }

  // Keep newer icons out of the grid on older OS releases. An unrecognised
  // selection is displayed as the method icon and preserved until edited.
  static let available = habitIconIndex.filter {
    #if os(macOS)
      NSImage(systemSymbolName: $0.id, accessibilityDescription: nil) != nil
    #else
      UIImage(systemName: $0.id) != nil
    #endif
  }

  static func selected(_ id: String?) -> HabitIcon? {
    guard let id else { return nil }
    return available.first { $0.id == id }
  }

  static func search(_ query: String) -> [HabitIcon] {
    let words = words(query)
    guard !words.isEmpty else { return available }
    let fillers: Set<Substring> = ["a", "o", "os", "as", "de", "do", "da", "ir", "na", "no",
                                   "ao", "para", "the", "to", "my", "go"]
    let significant = words.filter { !fillers.contains($0) }
    let terms = significant.isEmpty ? words : significant
    return available.filter { icon in
      terms.allSatisfy { term in icon.terms.contains { $0.hasPrefix(term) } }
    }
  }
}

struct HabitIconButton: View {
  @Binding var icon: String?
  let fallback: String
  let color: Color
  @State private var choosing = false

  var body: some View {
    let selected = HabitIcon.selected(icon)
    Button { choosing = true } label: {
      Image(systemName: selected?.id ?? fallback)
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(color)
        .frame(width: 46, height: 46)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: "pencil.circle.fill")
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(.black, color)
            .offset(x: 2, y: 2)
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Choose a habit icon", "Escolher ícone do hábito"))
    .accessibilityValue(selected?.label ?? L("Default", "Padrão"))
    .accessibilityIdentifier("habit.icon")
    .sheet(isPresented: $choosing) {
      HabitIconPicker(icon: $icon, fallback: fallback, color: color)
        #if os(iOS)
          .presentationDetents([.medium, .large])
          .presentationDragIndicator(.visible)
        #else
          .frame(width: 480, height: 510)
        #endif
    }
  }
}

private struct HabitIconPicker: View {
  @Binding var icon: String?
  let fallback: String
  let color: Color
  @Environment(\.dismiss) private var dismiss
  @State private var query = ""
  @State private var hovered: String?
  @ScaledMetric(relativeTo: .body) private var cellWidth: CGFloat = 58

  var body: some View {
    let matches = HabitIcon.search(query)
    VStack(spacing: 12) {
      HStack {
        Text(L("Habit icon", "Ícone do hábito")).font(.title3.bold()).accessibilityAddTraits(.isHeader)
        Spacer()
        Button { dismiss() } label: {
          Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
            .frame(width: 40, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).keyboardShortcut(.cancelAction)
        .accessibilityLabel(L("Cancel", "Cancelar"))
      }
      searchField
      ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cellWidth), spacing: 8)], spacing: 8) {
          if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            choice(nil, selected: icon == nil)
          }
          ForEach(matches) { item in
            choice(item, selected: icon == item.id)
          }
        }
        .padding(.vertical, 4)
      }
      .id(query)
      .scrollDismissesKeyboard(.interactively)
      .overlay {
        if matches.isEmpty {
          ContentUnavailableView(
            L("No icons found", "Nenhum ícone encontrado"), systemImage: "magnifyingglass",
            description: Text(L("Try an activity or an object.", "Busque por uma atividade ou um objeto.")))
        }
      }
    }
    .padding(.horizontal, 18).padding(.top, 18)
  }

  private var searchField: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
      TextField(L("Search icons", "Buscar ícones"), text: $query)
        .textFieldStyle(.plain).autocorrectionDisabled()
        .accessibilityIdentifier("habit.icon.search")
        #if os(iOS)
          .textInputAutocapitalization(.never).submitLabel(.search)
        #endif
      if !query.isEmpty {
        Button { query = "" } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            .frame(width: 32, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(L("Clear search", "Limpar busca"))
      }
    }
    .padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 44)
    .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
  }

  private func choice(_ item: HabitIcon?, selected: Bool) -> some View {
    let label = item?.label ?? L("Default", "Padrão")
    let key = item?.id ?? "default"
    return Button {
      icon = item?.id
      dismiss()
    } label: {
      VStack(spacing: 5) {
        Image(systemName: item?.id ?? fallback).font(.title2)
        if item == nil { Text(label).font(.caption2.bold()) }
      }
      .foregroundStyle(selected ? color : Color.primary)
      .frame(maxWidth: .infinity, minHeight: cellWidth)
      .background(selected ? color.opacity(0.15) : Color.secondary.opacity(hovered == key ? 0.28 : 0.1),
                  in: RoundedRectangle(cornerRadius: 12))
      .overlay {
        if selected { RoundedRectangle(cornerRadius: 12).strokeBorder(color, lineWidth: 2) }
      }
      .overlay(alignment: .topTrailing) {
        if selected {
          Image(systemName: "checkmark.circle.fill").font(.caption2.bold())
            .foregroundStyle(color).padding(3)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("habit.icon." + key)
    #if os(macOS)
      .onHover { inside in
        if inside { hovered = key }
        else if hovered == key { hovered = nil }
      }
    #endif
  }
}

/// The percentage on the ticket has already settled. Today's approved work
/// only changes the flame and the preview for tomorrow.
struct HabitStreak {
  enum State { case idle, retained, increased, maximum }
  let percent: Int
  let state: State

  init(_ goal: Goal) {
    percent = min(21, max(0, goal.streakPercent ?? 0))
    let today = goal.history?.last.flatMap { $0.day == goal.historyDay ? $0 : nil }
    let completions = goal.dailyDone ?? today?.completions ?? 0
    // goal.done may include reserved tickets for photos or videos awaiting review.
    let earned = today?.done ?? 0
    let activity = today?.progressSeconds ?? (goal.timed ? goal.dailyTargetProgress : nil) ?? 0
    let canCountActivity = goal.availableToday != false && goal.carried != true
    guard earned > 0 || completions > 0 || (canCountActivity && activity > 0) else {
      state = .idle
      return
    }
    let full: Bool
    if let target = goal.dailyTarget, target > 0 {
      full = (goal.dailyTargetProgress ?? (goal.timed ? activity : completions)) >= target
    } else {
      full = goal.dailyLimit > 0 && (goal.timed ? earned : completions) >= goal.dailyLimit
    }
    state = full ? (percent == 21 ? .maximum : .increased) : .retained
  }

  var summary: String {
    switch state {
    case .idle:
      L("No progress today.", "Sem progresso hoje.")
    case .retained:
      L("Progress keeps your bonus at \(percent)%.", "Seu progresso mantém o bônus em \(percent)%.")
    case .increased:
      L("Your bonus rises to \(percent + 1)% tomorrow.", "Amanhã o bônus sobe para \(percent + 1)%.")
    case .maximum:
      L("You kept the maximum bonus of 21%.", "Você manteve o bônus máximo de 21%.")
    }
  }
}

// Solid center so the foil never shows through the percentage.
private struct FlameShape: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.move(to: CGPoint(x: 50, y: 100))
    path.addCurve(to: CGPoint(x: 5, y: 61), control1: CGPoint(x: 21, y: 100), control2: CGPoint(x: 5, y: 85))
    path.addCurve(to: CGPoint(x: 18, y: 27), control1: CGPoint(x: 5, y: 46), control2: CGPoint(x: 18, y: 42))
    path.addQuadCurve(to: CGPoint(x: 31, y: 39), control: CGPoint(x: 29, y: 31))
    path.addQuadCurve(to: CGPoint(x: 26, y: 0), control: CGPoint(x: 42, y: 19))
    path.addCurve(to: CGPoint(x: 95, y: 61), control1: CGPoint(x: 68, y: 6), control2: CGPoint(x: 95, y: 32))
    path.addCurve(to: CGPoint(x: 50, y: 100), control1: CGPoint(x: 95, y: 85), control2: CGPoint(x: 79, y: 100))
    path.closeSubpath()
    return path.applying(.init(scaleX: rect.width / 100, y: rect.height / 100))
  }
}

struct HabitFlame: View {
  let streak: HabitStreak
  let size: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var flame: some View {
    let colors = streak.state == .idle
      ? [Color(white: 0.54), Color(white: 0.29), Color(white: 0.22)]
      : [Color(red: 1, green: 0.58, blue: 0.06), Color(red: 0.78, green: 0.19, blue: 0.02),
         Color(red: 0.56, green: 0.07, blue: 0.02)]
    return FlameShape()
      .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
      .frame(width: size, height: size)
  }

  var body: some View {
    ZStack {
      if streak.state == .idle || reduceMotion {
        flame
      } else {
        flame.phaseAnimator([false, true]) { content, rising in
          content.scaleEffect(x: rising ? 0.98 : 1, y: rising ? 1.04 : 0.98, anchor: .bottom)
            .rotationEffect(.degrees(rising ? 2 : -2), anchor: .bottom)
        } animation: { _ in .easeInOut(duration: 0.82) }
      }
      Text("\(streak.percent)%")
        .font(.system(size: size * 0.29, weight: .heavy, design: .rounded))
        .monospacedDigit().foregroundStyle(.white)
        .offset(y: size * 0.14)
    }
    .frame(width: size, height: size)
    .overlay(alignment: .topTrailing) {
      if streak.state == .increased || streak.state == .maximum {
        Image(systemName: streak.state == .increased ? "arrow.up" : "checkmark")
          .font(.system(size: size * 0.21, weight: .black))
          .foregroundStyle(.white)
          .frame(width: size * 0.34, height: size * 0.34)
          .background(Color(red: 0.32, green: 0.14, blue: 0.54), in: Circle())
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(L("Bonus \(streak.percent)%. ", "Bônus de \(streak.percent)%. ") + streak.summary)
  }
}
