import ActivityKit
import SwiftUI
import WidgetKit

@main
struct TicketTimer: Widget {
    private let gold = Color(red: 1, green: 0.773, blue: 0.318)
    private let ink = Color(red: 0.082, green: 0.082, blue: 0.149)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TicketActivity.self) { context in
            HStack(spacing: 14) {
                Image(systemName: "ticket.fill")
                    .font(.largeTitle)
                    .foregroundStyle(gold)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Doom Ticket").font(.headline)
                    Text(caption(context)).font(.subheadline).foregroundStyle(.white.opacity(0.74))
                }
                Spacer()
                countdown(context).font(.title.bold()).foregroundStyle(gold)
            }
            .padding(18)
            .foregroundStyle(.white)
            .activityBackgroundTint(ink)
            .activitySystemActionForegroundColor(gold)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Doom Ticket", systemImage: "ticket.fill")
                        .font(.headline).foregroundStyle(gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(caption(context)).font(.caption)
                        ProgressView(timerInterval: context.attributes.start...context.state.deadline,
                                     countsDown: true)
                            .labelsHidden().tint(gold)
                    }
                }
            } compactLeading: {
                Image(systemName: "ticket.fill").foregroundStyle(gold)
            } compactTrailing: {
                countdown(context).font(.caption.bold()).foregroundStyle(gold)
                    .frame(width: 43)
            } minimal: {
                ProgressView(timerInterval: context.attributes.start...context.state.deadline, countsDown: true)
                    .labelsHidden().progressViewStyle(.circular).tint(gold)
            }
            .keylineTint(gold)
        }
    }

    private func countdown(_ context: ActivityViewContext<TicketActivity>) -> some View {
        Text(timerInterval: context.attributes.start...context.state.deadline, countsDown: true, showsHours: false)
            .monospacedDigit().multilineTextAlignment(.trailing).fixedSize()
    }

    private func caption(_ context: ActivityViewContext<TicketActivity>) -> String {
        let pt = context.attributes.isPortuguese
        if context.isStale { return pt ? "Tempo esgotado" : "Time’s up" }
        return pt ? "Tempo restante" : "Time left"
    }
}
