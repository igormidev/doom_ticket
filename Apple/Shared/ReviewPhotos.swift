import SwiftUI

struct ReviewPage: Decodable {
  let reviews: [Review]
  let total: Int
}

extension Review {
  func name(in state: Snapshot) -> String {
    title ?? state.goal(taskId)?.title ?? L("Task", "Tarefa")
  }

  var symbol: String {
    switch kind {
    case "planner": "checklist"
    case "photo": "camera"
    default: "video"
    }
  }
}

/// One memory-only set per signed-in session. The settings card and the first
/// history page often appear together. Share both in-flight and decoded previews.
@MainActor final class ReviewPhotos {
  private var previews: [String: Task<CGImage, Error>] = [:]
  private var order: [String] = []

  func synchronize(with snapshot: Snapshot?) {
    // A compact snapshot omits completed photos. Drop every omitted entry
    // from memory, but let a visible row on a later page finish loading.
    let active = Set((snapshot?.reviews ?? []).filter(\.hasPhoto).map(\.id))
    for id in order where !active.contains(id) {
      remove(id, cancel: snapshot?.pendingCount == nil)
    }
  }

  func discardResolved(in page: [Review]) {
    for row in page where !row.hasPhoto { remove(row.id) }
  }

  private func remove(_ id: String, cancel: Bool = true) {
    let task = previews.removeValue(forKey: id)
    if cancel { task?.cancel() }
    order.removeAll { $0 == id }
  }

  func thumbnail(for id: String, account: Account, grid: Bool = false) async throws -> CGImage {
    if let task = previews[id] { return try await task.value }
    // Bound larger Mac thumbnails to one page.
    while order.count >= (grid ? 12 : 25), let first = order.first { remove(first, cancel: false) }
    let task = Task {
      // The Mac grid uses the compressed source, downsampled off the main
      // thread. The small server preview remains sufficient on the phone.
      try await Self.load(id: id, thumbnail: !grid, account: account, grid: grid)
    }
    previews[id] = task
    order.append(id)
    do {
      return try await task.value
    } catch {
      if previews[id] == task { remove(id) }
      throw error
    }
  }

  private struct Photo: Decodable { let image: Data }

  static func load(id: String, thumbnail: Bool, account: Account, grid: Bool = false) async throws -> CGImage {
    try Task.checkCancellation()
    let photo: Photo = try await account.request(
      "reviewPhoto", ["reviewId": id, "thumbnail": thumbnail])
    try Task.checkCancellation()
    guard let image = await EvidenceImage.decode(photo.image, maxEdge: thumbnail ? 192 : grid ? 720 : 1440)
    else { throw Problem(L("Photo unavailable.", "Foto indisponível.")) }
    try Task.checkCancellation()
    return image
  }
}

struct ReviewThumbnail: View {
  let review: Review
  let title: String
  let size: CGFloat
  var grid = false
  @EnvironmentObject private var account: Account
  @Environment(\.scenePhase) private var phase
  @State private var image: CGImage?
  @State private var failed = false
  @State private var expanded = false
  @State private var retry = 0

  var body: some View {
    Button {
      if failed { retry += 1 } else { expanded = true }
    } label: {
      Color.primary.opacity(0.08)
        .frame(width: size, height: size)
        .overlay {
          if let image {
            Image(decorative: image, scale: 1).resizable().scaledToFill()
              .privacySensitive().opacity(phase == .background ? 0 : 1)
          } else if failed {
            Image(systemName: "arrow.clockwise").foregroundStyle(Color.gold)
          } else {
            ProgressView().controlSize(.small)
          }
        }
        .clipShape(RoundedRectangle(cornerRadius: grid ? 0 : size * 0.21, style: .continuous))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(image == nil && !failed)
    .accessibilityLabel(
      failed ? L("Reload photo", "Recarregar foto") : L("Enlarge photo", "Ampliar foto"))
    .accessibilityValue(title)
    .accessibilityIdentifier("reviews.thumbnail")
    .task(id: retry) {
      guard image == nil else { return }
      failed = false
      do {
        let thumbnail = try await account.reviewPhotos.thumbnail(for: review.id, account: account, grid: grid)
        try Task.checkCancellation()
        image = thumbnail
      } catch {
        if !Task.isCancelled { failed = true }
      }
    }
    #if os(iOS)
      .fullScreenCover(isPresented: $expanded) { viewer }
    #else
      .sheet(isPresented: $expanded) { viewer }
    #endif
  }

  private var viewer: some View {
    ReviewPhotoViewer(review: review, title: title)
  }
}

private struct ReviewPhotoViewer: View {
  let review: Review
  let title: String
  @EnvironmentObject private var account: Account
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var image: CGImage?
  @State private var failure: String?
  @State private var retry = 0

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text(title).font(.headline).lineLimit(2)
        Spacer()
        Button(role: .cancel) { dismiss() } label: {
          Image(systemName: "xmark").font(.body.bold())
            .frame(width: 44, height: 44).background(.white.opacity(0.15), in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(L("Close photo", "Fechar foto"))
          .accessibilityIdentifier("reviews.photo.close")
      }.padding(16)
      ZStack {
        if let image {
          Image(decorative: image, scale: 1).resizable().scaledToFit()
            .privacySensitive()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Submitted photo", "Foto enviada"))
            .accessibilityIdentifier("reviews.photo.full")
        } else if let failure {
          VStack(spacing: 12) {
            Text(failure).multilineTextAlignment(.center)
            Button(L("Try again", "Tentar de novo")) { retry += 1 }
          }.padding()
        } else {
          ProgressView().tint(.white)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .foregroundStyle(.white)
    .background(Color.black.ignoresSafeArea())
    #if os(macOS)
      .frame(width: 720, height: 600)
    #endif
    .task(id: retry) {
      failure = nil
      do {
        let photo = try await ReviewPhotos.load(id: review.id, thumbnail: false, account: account)
        try Task.checkCancellation()
        image = photo
      } catch let error as ServerError where error.error == "missing_photo" {
        dismiss()
        await account.refresh()
      } catch {
        if !Task.isCancelled { failure = error.localizedDescription }
      }
    }
    .onChange(of: phase) {
      if phase == .background { image = nil; dismiss() }
    }
    .onChange(of: account.state?.now) {
      guard let state = account.state, review.kind == "planner" || state.goal(review.taskId) != nil else {
        image = nil
        dismiss()
        return
      }
      let known = state.reviews.first { $0.id == review.id }
      if known?.hasPhoto == false || (known == nil && state.pendingCount == nil) {
        image = nil
        dismiss()
      }
    }
    .task {
      // Only while enlarged. A Mac can finish the review on another device.
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(5)) } catch { return }
        if phase == .active && !account.reviewing { await account.refresh(ifOlderThan: 4) }
      }
    }
  }
}
