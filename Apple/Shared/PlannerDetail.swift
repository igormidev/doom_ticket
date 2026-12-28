import SwiftUI

extension Account {
  func plannerMutation<T: Decodable & Sendable>(
    _ action: String, _ fields: [String: Any], requestID: String
  ) async throws -> T {
    var body = fields
    body["requestId"] = requestID
    let owner = token
    do {
      return try await request(action, body)
    } catch let error as URLError where [.timedOut, .networkConnectionLost].contains(error.code) {
      guard token == owner else { throw CancellationError() }
      return try await request(action, body)
    }
  }
}

struct PlannerDetail: View {
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @State private var item: PlannerItem
  @State private var busy = false
  @State private var failure: String?
  @State private var stop = false
  @State private var retryID = UUID().uuidString
  @State private var lastOperation: String?
  let calendar: PlannerCalendar
  let changed: () -> Void

  init(item: PlannerItem, calendar: PlannerCalendar, changed: @escaping () -> Void) {
    _item = State(initialValue: item)
    self.calendar = calendar
    self.changed = changed
  }

  private var schedule: String {
    let rule = item.schedule
    switch rule.mode {
    case "daily": return L("Every day", "Todos os dias")
    case "weekly":
      return (rule.weekdays ?? []).sorted().map {
        calendar.calendar.shortWeekdaySymbols[$0 % 7]
      }.joined(separator: ", ")
    case "monthly":
      return L("Days ", "Dias ")
        + (rule.monthDays ?? []).sorted().map(String.init).joined(separator: ", ")
    default:
      if let dates = rule.dates, dates.count > 1 {
        return L("\(dates.count) dates", "\(dates.count) datas")
      }
      return L("Once", "Uma vez")
    }
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          Label(item.statusLabel, systemImage: item.symbol)
            .font(.subheadline.bold()).foregroundStyle(item.color)
          Text(item.title).font(.system(.title, design: .rounded, weight: .bold))
            .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
          if !item.description.isEmpty {
            Text(item.description).fixedSize(horizontal: false, vertical: true)
              .foregroundStyle(.secondary).textSelection(.enabled)
          }
          TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = account.now
            VStack(spacing: 16) {
              if item.pending { clock(now) }
              if let failure { Text(failure).foregroundStyle(Color.berry) }
              actions(now)
            }
          }
          VStack(alignment: .leading, spacing: 14) {
            info(L("Created", "Criada"), calendar.label(item.createdAt, time: true))
            info(L("Scheduled for", "Agendada para"), calendar.label(item.start, time: true))
            info(L("Schedule", "Frequência"), schedule)
            if let deadline = item.deadline {
              info(
                L("Deadline", "Prazo"),
                item.dueTime == nil
                  ? calendar.label(deadline.addingTimeInterval(-1))
                    + L(" · end of day", " · fim do dia")
                  : calendar.label(deadline, time: true))
            } else {
              info(L("Deadline", "Prazo"), L("None", "Sem prazo"))
            }
            if let expiresAt = item.expiresAt, expiresAt != item.deadline {
              info(L("Expires", "Vence"), calendar.label(expiresAt, time: true))
            }
            if let end = item.end {
              info(L("Ended", "Encerrada"), calendar.label(end, time: true))
            }
          }.panel()
          if item.schedule.recurring {
            if item.stopped {
              Label(L("Recurrence stopped", "Repetição encerrada"), systemImage: "repeat")
                .foregroundStyle(.secondary)
            } else {
              Button(role: .destructive) {
                stop = true
              } label: {
                Label(L("Stop repeating", "Encerrar repetição"), systemImage: "repeat")
                  .frame(maxWidth: .infinity, minHeight: 44)
              }.buttonStyle(.borderless).accessibilityIdentifier("planner.stop")
            }
          }
          Text(calendar.calendar.timeZone.identifier.replacingOccurrences(of: "_", with: " "))
            .font(.caption).foregroundStyle(.secondary)
        }.padding(22).disabled(busy)
      }
      .background(Color.ink)
      .navigationTitle(L("Task", "Tarefa"))
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button(L("Done", "OK")) { dismiss() }.disabled(busy)
        }
      }
      .confirmationDialog(
        L("Stop future occurrences?", "Encerrar as próximas ocorrências?"),
        isPresented: $stop, titleVisibility: .visible
      ) {
        Button(L("Stop repeating", "Encerrar repetição"), role: .destructive) { perform("stop") }
        Button(L("Cancel", "Cancelar"), role: .cancel) {}
      } message: {
        Text(
          L(
            "Past and active tasks stay in your timeline.",
            "Tarefas anteriores e em andamento ficam no histórico."))
      }
    }
    .interactiveDismissDisabled(busy)
    .task(id: item.id) {
      while !Task.isCancelled {
        let generation = retryID
        if !busy {
          do {
            let result: PlannerResult = try await account.request("plannerGet", ["id": item.id])
            if !busy && retryID == generation && !Task.isCancelled {
              item = result.item
              failure = nil
            }
          } catch is CancellationError {
            return
          } catch let error as ServerError where error.error == "unknown_item" {
            changed()
            dismiss()
            return
          } catch {
            if !Task.isCancelled && !busy && retryID == generation {
              failure = error.localizedDescription
            }
          }
        }
        do { try await Task.sleep(for: .seconds(35)) } catch { return }
      }
    }
    #if os(macOS)
      .frame(width: 500, height: 620)
    #endif
  }

  private func info(_ name: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 16) {
      Text(name).foregroundStyle(.secondary)
      Spacer(minLength: 0)
      Text(value).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
    }
    .font(.subheadline)
  }

  private func clock(_ now: Date) -> some View {
    let waiting = now < item.start
    let target = waiting ? item.start : item.expiresAt ?? item.deadline
    let remaining = target?.timeIntervalSince(now) ?? now.timeIntervalSince(item.start)
    let seconds = max(0, Int(ceil(remaining)))
    let days = seconds / 86400
    let clock =
      days == 0
      ? clockText(Double(seconds))
      : String(
        format: "%dd %02d:%02d:%02d", days, seconds / 3600 % 24, seconds / 60 % 60, seconds % 60)
    let label =
      waiting
      ? L("Starts in", "Começa em")
      : target == nil ? L("Elapsed", "Tempo decorrido") : L("Time remaining", "Tempo restante")
    return VStack(spacing: 6) {
      Text(label).font(.headline).foregroundStyle(.secondary)
      Text(clock)
        .font(.system(size: 62, weight: .bold, design: .rounded)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.4)
        .foregroundStyle(!waiting && target != nil && remaining < 3600 ? Color.berry : Color.gold)
        .accessibilityIdentifier("planner.clock")
    }
    .frame(maxWidth: .infinity).panel()
  }

  @ViewBuilder private func actions(_ now: Date) -> some View {
    let expired = item.expiresAt.map { $0 <= now } ?? false
    if busy {
      ProgressView()
    } else if item.pending && !expired {
      if item.start <= now {
        Button {
          perform("completed")
        } label: {
          Label(L("Mark complete", "Marcar como concluída"), systemImage: "checkmark")
        }.buttonStyle(Primary(color: .sea)).accessibilityIdentifier("planner.complete")
      }
      Button {
        perform("dismissed")
      } label: {
        Label(L("Remove this occurrence", "Remover esta ocorrência"), systemImage: "minus.circle")
          .frame(maxWidth: .infinity, minHeight: 44)
      }.buttonStyle(.borderless).accessibilityIdentifier("planner.dismiss")
    } else if !item.pending && !expired {
      Button {
        perform("open")
      } label: {
        Label(L("Undo", "Desfazer"), systemImage: "arrow.uturn.backward")
      }.buttonStyle(Primary()).accessibilityIdentifier("planner.undo")
    } else if item.pending {
      Text(L("The deadline has passed.", "O prazo terminou.")).foregroundStyle(Color.berry)
    }
  }

  private func perform(_ operation: String) {
    guard !busy else { return }
    if operation != lastOperation { retryID = UUID().uuidString }
    lastOperation = operation
    busy = true
    failure = nil
    Task {
      defer { busy = false }
      do {
        if operation == "stop" {
          let _: Empty = try await account.plannerMutation(
            "plannerStop", ["id": item.id],
            requestID: retryID)
          dismiss()
        } else {
          let result: PlannerResult = try await account.plannerMutation(
            "plannerSet",
            ["id": item.id, "status": operation], requestID: retryID)
          item = result.item
        }
        retryID = UUID().uuidString
        changed()
      } catch is CancellationError {
        dismiss()
      } catch {
        if error is ServerError { retryID = UUID().uuidString }
        failure = error.localizedDescription
      }
    }
  }
}
