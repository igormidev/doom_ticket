import Foundation
import Combine

/// Owned by the signed-in account. Switching to Tasks while its first window
/// is in flight shares that request. Only publish a *complete* paginated window.
@MainActor final class PlannerStore: ObservableObject {
  @Published private(set) var today: PlannerWindow?
  @Published private(set) var failure: String?
  private var pending: Task<PlannerWindow, Error>?
  private var generation = 0

  func reset() {
    generation &+= 1
    pending?.cancel()
    pending = nil
    today = nil
    failure = nil
  }

  func preload(_ account: Account) async {
    guard let owner = account.state?.userId else { return }
    if let pending {
      _ = await pending.result
      return
    }
    let request = generation
    let task = Task { try await window(nil, account: account) }
    pending = task
    let result = await task.result
    guard generation == request, account.state?.userId == owner else { return }
    pending = nil
    switch result {
    case .success(let snapshot):
      today = snapshot
      failure = nil
    case .failure(let error):
      if !isCancelledRequest(error) { failure = error.localizedDescription }
    }
  }

  func window(_ day: String?, account: Account) async throws -> PlannerWindow {
    var fields = [String: Any]()
    if let day { fields["day"] = day }
    let first: PlannerWindow = try await account.request("plannerWindow", fields)
    guard first.nextCursor != nil else { return first }
    var response = first
    var items = first.items
    var cursors = Set<String>()
    fields["day"] = day ?? first.today
    while let cursor = response.nextCursor {
      try Task.checkCancellation()
      guard cursors.insert(cursor).inserted else {
        throw Problem(L("Sync interrupted", "Sincronização interrompida"))
      }
      fields["cursor"] = cursor
      response = try await account.request("plannerWindow", fields)
      items.append(contentsOf: response.items)
    }
    return PlannerWindow(timezone: first.timezone, today: first.today, now: first.now,
                         items: items, nextCursor: nil)
  }
}
