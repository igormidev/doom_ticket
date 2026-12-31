import SwiftUI

struct TaskEditor: View {
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  // Keep the opening values stable while the other device refreshes the account.
  @State private var original: Goal
  @State private var text: TaskText
  @State private var schedule: HabitSchedule
  @State private var target: TargetDraft
  @State private var limit: Int
  @State private var latitude: Double
  @State private var longitude: Double
  @State private var radius: Double
  @State private var query = ""
  @State private var saving = false
  @State private var failure: String?

  init(goal: Goal) {
    _original = State(initialValue: goal)
    _schedule = State(initialValue: HabitSchedule(goal))
    _target = State(initialValue: TargetDraft(goal))
    _limit = State(initialValue: goal.dailyLimit)
    _text = State(initialValue: TaskText(
      title: goal.title, details: goal.description, question: goal.question, icon: goal.icon))
    _latitude = State(initialValue: goal.latitude ?? 0)
    _longitude = State(initialValue: goal.longitude ?? 0)
    _radius = State(initialValue: goal.radius ?? 150)
  }

  private var method: Method { Method(rawValue: original.kind) ?? .api }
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
    if text.icon != original.icon { fields["icon"] = text.icon ?? "" }
    if details != original.description { fields["description"] = details }
    if method.needsAI && question != original.question { fields["question"] = question }
    fields.merge(finalSchedule.fields(changedFrom: HabitSchedule(original))) { _, new in new }
    if limit != original.dailyLimit { fields["dailyLimit"] = limit }
    if target.value != (original.dailyTarget ?? 0) { fields["dailyTarget"] = target.value }
    if moved {
      fields["latitude"] = latitude
      fields["longitude"] = longitude
      fields["radius"] = radius
    }
    return fields
  }

  private var separateDailyLimit: Bool {
    HabitSchedule.needsDailyQuota(timed: original.timed, usage: original.kind == "usage",
                                 limit: limit, existing: original.dailyQuota ?? 0)
  }

  private var finalSchedule: HabitSchedule {
    schedule.forSubmission(includeDaily: separateDailyLimit)
  }

  private var milestones: DailyMilestones {
    DailyMilestones(limit: limit, quota: finalSchedule.daily, target: target.value,
                    unit: original.unitSeconds, reward: original.rewardSeconds)
  }

  // Keep unrelated edits possible for legacy habits without a daily milestone.
  private var dailyChanged: Bool {
    limit != original.dailyLimit || finalSchedule.daily != (original.dailyQuota ?? 0)
      || target.value != (original.dailyTarget ?? 0)
  }

  private var canSave: Bool {
    !saving && text.valid(needsAI: method.needsAI)
      && (!dailyChanged || milestones.issue == nil) && (!target.enabled || target.amount > 0)
      && !(visiting && (moved || finalSchedule != HabitSchedule(original))) && !changes.isEmpty
  }

  private var content: some View {
    Form {
      TaskFields(text: $text, method: method, editing: true)
      DailyLimit(timed: original.timed, limit: $limit)
      HabitTargetEditor(draft: $target, milestones: milestones)
      if original.kind == "place" {
        Section(L("Location", "Local")) {
          if visiting {
            Text(L("End the visit to change the location or schedule.", "Encerre a visita para mudar o local ou a frequência."))
              .foregroundStyle(.secondary)
            if moved || finalSchedule != HabitSchedule(original) {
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
              .listRowBackground(Color.clear.ticketSurface(radius: 14))
          }
        }
      }
      HabitScheduleEditor(
        value: $schedule, countsDays: original.timed && original.kind == "usage",
        showDailyQuota: separateDailyLimit,
        legacyDays: original.quotaUnit == "day" && original.kind != "usage")
        .disabled(visiting)
      if let failure { Text(failure).foregroundStyle(Color.berry) }
      #if os(iOS)
        Section {
          RewardButton(title: saveTitle, saving: saving, action: save)
            .disabled(!canSave).accessibilityIdentifier("task.save")
        }
      #endif
    }
    .formStyle(.grouped)
    #if os(iOS)
      .listSectionSpacing(.custom(8))
    #endif
    .modifier(CountDialog())
    .scrollDismissesKeyboard(.interactively)
    .disabled(saving)
  }

  private var saveTitle: String { L("Save changes", "Salvar alterações") }

  var body: some View {
    HabitEditSheet(title: L("Edit habit", "Editar hábito"), saveTitle: saveTitle,
                   enabled: canSave, saving: saving, id: "task.save", save: save) { content }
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
