#if targetEnvironment(simulator)
  import SwiftUI

  // Synthetic dates keep the 30-day view reproducible without backdating a
  // user's data or depending on how long a test account has existed.
  struct HistoryFixture: View {
    private func photo(title: String, new: Bool) -> Goal {
      let dates = [1, 2, 0, 4, 1, 0, 3, 2, 1, 0, 5, 1, 1, 0, 3,
                   2, 1, 4, 0, 0, 1, 3, 5, 0, 0, 1, 2, 4, 2, 1]
      let activity: [HabitDay] = dates.enumerated().compactMap { offset, n in
        guard n > 0 else { return nil }
        return HabitDay(day: String(format: "2026-11-%02d", offset + 1),
                        completions: n, done: n, progressSeconds: 0, started: false)
      }
      return Goal(id: title, title: title, description: "", kind: "photo",
                  question: "Mostre o livro que você está lendo.", rewardSeconds: 180,
                  unitSeconds: 0, dailyLimit: 5, goalSeconds: 0, done: new ? 0 : 1,
                  progressSeconds: nil, createdDay: new ? "2026-11-30" : "2026-11-01",
                  historyDay: "2026-11-30", hasHistory: !new, history: new ? [] : activity,
                  latitude: nil, longitude: nil, radius: nil, apps: [:], pending: nil, startedAt: nil)
    }

    var body: some View {
      let state = Snapshot(userId: "local", apiId: "", timezone: "UTC", email: "",
                           now: .now, desktopAt: .now,
                           tasks: [photo(title: "Leitura", new: false), photo(title: "Novo", new: true)],
                           tickets: [], reviews: [], events: [])
      GoalList(state: state, adding: .constant(false)).padding()
    }
  }
#endif
