import CoreLocation
import SwiftUI

typealias PlaceSubmit = (String, String, Double, Double) async throws -> Void

/// Owned by the app, not the presenting sheet. The queue serializes network
/// requests so an automatic exit cannot race the first check-in or a tick.
@MainActor
final class PlaceSession: ObservableObject {
    static let shared = PlaceSession()
    // Reconciling the task list alone should not initialize Core Location.
    private(set) lazy var locator = PlaceLocator()

    @Published private(set) var taskID: String?
    @Published private(set) var sending = false
    @Published private(set) var since: Date?
    @Published private(set) var notice: String?
    @Published private(set) var problem: String?
    private var lastSend: Date?
    private var pendingExit: CLLocation?
    private var generation = UUID()
    private var action = ""

    func start(_ id: String, action: String, center: CLLocation, radius: Double,
               startedAt: Date?, submit: @escaping PlaceSubmit) {
        guard !sending else { return }
        taskID = id
        since = startedAt
        self.action = action
        lastSend = nil
        pendingExit = nil
        notice = nil
        problem = nil
        locator.start(continuous: action == "start" || action == "tick", accuracy: min(radius, 65)) { [weak self] fix in
            guard let self else { return }
            if self.action == "tick" && fix.distance(from: center) > radius {
                self.locator.stop()
                self.pendingExit = fix
                self.action = "stop"
            }
            guard !self.sending else { return }
            if self.action == "tick", let lastSend = self.lastSend, Date().timeIntervalSince(lastSend) < 35 { return }
            self.send(id, fix, submit)
        }
    }

    private func send(_ id: String, _ fix: CLLocation, _ submit: @escaping PlaceSubmit) {
        let operation = action
        let generation = generation
        sending = true
        lastSend = Date()
        if operation == "start" { action = "tick" }
        Task {
            guard generation == self.generation else { return }
            do {
                try await submit(id, operation, fix.coordinate.latitude, fix.coordinate.longitude)
                guard generation == self.generation else { return }
                problem = nil
                if operation == "start" {
                    since = Date()
                } else if operation == "stop" || operation == "check" {
                    notice = operation == "stop"
                        ? L("Visit ended. Only verified time counts.", "Visita encerrada. Só o tempo verificado conta.")
                        : L("Visit verified.", "Visita confirmada.")
                    finish()
                }
            } catch {
                guard generation == self.generation else { return }
                if (error as? ServerError)?.error == "unknown_task" {
                    // A different device can remove a task during a background visit.
                    reset()
                    return
                }
                problem = error.localizedDescription
                if operation != "tick" || (error as? ServerError)?.error == "not_started" {
                    finish()
                }
            }
            sending = false
            if let exit = pendingExit, operation != "stop" {
                pendingExit = nil
                send(id, exit, submit)
            }
        }
    }

    private func finish() {
        locator.stop()
        since = nil
        lastSend = nil
        pendingExit = nil
    }

    func reset() {
        generation = UUID()
        finish()
        taskID = nil
        notice = nil
        problem = nil
        sending = false
    }
}

struct PlaceVerification: View {
    let latitude: Double
    let longitude: Double
    let radius: Double
    let timed: Bool
    let taskID: String
    var startedAt: Date? = nil
    let submit: PlaceSubmit

    @ObservedObject private var session = PlaceSession.shared
    @ObservedObject private var locator = PlaceSession.shared.locator
    private var mine: Bool { session.taskID == taskID }
    private var started: Date? { (mine ? session.since : nil) ?? startedAt }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !mine && (session.since != nil || session.sending || locator.running) {
                Text(L("End your current visit first.", "Encerre a visita atual primeiro."))
            } else {
                if timed {
                    Text(L("During a visit, location checks continue in the background until you leave or stop. The server verifies your position. Long gaps are excluded.",
                           "Durante a visita, a localização é verificada em segundo plano até você sair ou parar. O servidor verifica sua posição. Intervalos longos sem sinal não contam."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let started {
                    Label {
                        Text(started, style: .timer).monospacedDigit()
                    } icon: {
                        Image(systemName: "stopwatch.fill")
                    }
                    if !locator.running {
                        Text(L("Checks paused. Resume or finish this visit.", "Verificação pausada. Retome ou encerre esta visita."))
                            .font(.callout)
                        Button { request("tick") } label: {
                            Text(L("Resume verification", "Retomar verificação"))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.bordered)
                        .disabled(session.sending || locator.waiting)
                    }
                }
                Button {
                    request(started != nil ? "stop" : timed ? "start" : "check")
                } label: {
                    if session.sending || locator.waiting { ProgressView().tint(Color.ink) }
                    else if started != nil { Label(L("Stop visit", "Encerrar visita"), systemImage: "stop.circle.fill") }
                    else if timed { Label(L("Start visit", "Iniciar visita"), systemImage: "play.circle.fill") }
                    else { Label(L("Verify", "Verificar"), systemImage: "location.circle.fill") }
                }
                .buttonStyle(Primary())
                .disabled(session.sending || locator.waiting)
                LocationHelp(locator: locator)
                if mine, let problem = session.problem { Text(problem).foregroundStyle(.orange) }
                if mine, let notice = session.notice {
                    Label(notice, systemImage: "checkmark.circle.fill").foregroundStyle(.mint)
                }
            }
        }
    }

    private func request(_ action: String) {
        let center = CLLocation(latitude: latitude, longitude: longitude)
        session.start(taskID, action: action, center: center, radius: radius, startedAt: started, submit: submit)
    }
}
