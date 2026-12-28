import SwiftUI

struct TaskEditor: View {
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  // Keep the opening values stable while the other device refreshes the account.
  @State private var original: Goal
  @State private var text: TaskText
  @State private var schedule: HabitSchedule
  @State private var latitude: Double
  @State private var longitude: Double
  @State private var radius: Double
  @State private var query = ""
  @State private var saving = false
  @State private var failure: String?

  init(goal: Goal) {
    _original = State(initialValue: goal)
    _schedule = State(initialValue: HabitSchedule(goal))
    _text = State(initialValue: TaskText(
      title: goal.title, details: goal.description, question: goal.question))
    _latitude = State(initialValue: goal.latitude ?? 0)
    _longitude = State(initialValue: goal.longitude ?? 0)
    _radius = State(initialValue: goal.radius ?? 150)
  }

  private var needsAI: Bool { Method(rawValue: original.kind)?.needsAI == true }
  private var visiting: Bool { account.state?.goal(original.id)?.startedAt != nil }
  private var moved: Bool {
    original.kind == "place"
      && (latitude != original.latitude || longitude != original.longitude || radius != original.radius)
  }

  private var changes: [String: Any] {
    var fields: [String: Any] = [:]
    let title = text.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let details = text.details.trimmingCharacters(in: .whitespacesAndNewlines)
    let question = text.question.trimmingCharacters(in: .whitespacesAndNewlines)
    if title != original.title { fields["title"] = title }
    if details != original.description { fields["description"] = details }
    if needsAI && question != original.question { fields["question"] = question }
    fields.merge(schedule.fields(changedFrom: HabitSchedule(original))) { _, new in new }
    if moved {
      fields["latitude"] = latitude
      fields["longitude"] = longitude
      fields["radius"] = radius
    }
    return fields
  }

  private var canSave: Bool {
    !saving && text.valid(needsAI: needsAI)
      && !(visiting && (moved || schedule != HabitSchedule(original))) && !changes.isEmpty
  }

  var body: some View {
    NavigationStack {
      Form {
        TaskFields(text: $text, needsAI: needsAI, editing: true)
        if original.kind == "place" {
          Section(L("Location", "Local")) {
            if visiting {
              Text(L("End the visit to change the location or schedule.", "Encerre a visita para mudar o local ou a frequência."))
                .foregroundStyle(.secondary)
              if moved || schedule != HabitSchedule(original) {
                Button(L("Keep location and schedule", "Manter local e frequência")) {
                  latitude = original.latitude ?? 0
                  longitude = original.longitude ?? 0
                  radius = original.radius ?? 150
                  schedule = HabitSchedule(original)
                  query = ""
                }
              }
            } else {
              PlacePicker(latitude: $latitude, longitude: $longitude, radius: $radius, query: $query)
            }
          }
        }
        if !visiting {
          HabitScheduleEditor(
            value: $schedule, countsDays: original.timed && original.kind == "usage",
            showDailyQuota: HabitSchedule.needsDailyQuota(
              timed: original.timed, usage: original.kind == "usage",
              limit: original.dailyLimit, existing: original.dailyQuota ?? 0),
            legacyDays: original.quotaUnit == "day" && original.kind != "usage")
        }
        if let failure { Text(failure).foregroundStyle(Color.berry) }
        Section {
          RewardButton(title: L("Save changes", "Salvar alterações"), saving: saving, action: save)
            .disabled(!canSave).accessibilityIdentifier("task.save")
        }
      }
      .formStyle(.grouped)
      .scrollDismissesKeyboard(.interactively)
      .disabled(saving)
      .navigationTitle(L("Edit habit", "Editar hábito"))
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Close", "Fechar")) { dismiss() }.disabled(saving)
        }
      }
    }
    .interactiveDismissDisabled(saving)
    #if os(macOS)
      .frame(width: 530, height: original.kind == "place" ? 615 : 540)
    #endif
  }

  private func save() {
    guard canSave else { return }
    var fields = changes
    fields["taskId"] = original.id
    failure = nil
    saving = true
    Task {
      defer { saving = false }
      do {
        try await account.update("editTask", fields)
        dismiss()
      } catch { failure = error.localizedDescription }
    }
  }
}
