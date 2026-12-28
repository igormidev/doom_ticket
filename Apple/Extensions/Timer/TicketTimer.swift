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
                countdown(context).font(.title.bold()).frame(width: 90)
            }
            .padding(18)
            .foregroundStyle(.white)
            .activityBackgroundTint(ink)
            .activitySystemActionForegroundColor(gold)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Doom Ticket", systemImage: "ticket.fill")
                        .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context).font(.headline).frame(width: 64)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(caption(context))
                            Spacer()
                            Text(context.state.deadline, style: .time)
                        }.font(.caption).foregroundStyle(.white)
                        ProgressView(timerInterval: context.attributes.start...context.state.deadline,
                                     countsDown: true)
                            .labelsHidden().tint(gold)
                    }
                }
            } compactLeading: {
                Image(systemName: context.isStale ? "lock.fill" : "ticket.fill")
                    .foregroundStyle(gold)
            } compactTrailing: {
                countdown(context).font(.caption.bold()).frame(width: 43)
            } minimal: {
                ProgressView(timerInterval: context.attributes.start...context.state.deadline, countsDown: true)
                    .labelsHidden().progressViewStyle(.circular).tint(gold)
            }
            .keylineTint(gold)
        }
    }

    private func countdown(_ context: ActivityViewContext<TicketActivity>) -> some View {
        // Timer text needs the width proposed by its Live Activity region.
        // Its intrinsic width can be zero when rendered by the system.
        Group {
            if context.isStale {
                Text(verbatim: "0:00")
            } else {
                Text(timerInterval: context.attributes.start...context.state.deadline,
                     countsDown: true, showsHours: false)
            }
        }
        .monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(gold)
        .lineLimit(1).minimumScaleFactor(0.75)
    }

    private func caption(_ context: ActivityViewContext<TicketActivity>) -> String {
        let pt = context.attributes.isPortuguese
        if context.isStale { return pt ? "Tempo esgotado" : "Time’s up" }
        return pt ? "Tempo restante" : "Time left"
    }
}
