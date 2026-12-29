import ActivityKit
import SwiftUI
import WidgetKit

@main
struct TicketTimer: Widget {
    private let ink = Color(red: 0.082, green: 0.082, blue: 0.149)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TicketActivity.self) { context in
            let metal = metal(for: context)
            HStack(spacing: 14) {
                TicketMark(metal: metal).frame(width: 38, height: 38).foregroundStyle(metal.color)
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
            .activitySystemActionForegroundColor(metal.color)
        } dynamicIsland: { context in
            let metal = metal(for: context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        TicketMark(metal: metal).frame(width: 20, height: 20)
                        Text("Doom Ticket").font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    }.foregroundStyle(metal.color)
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
                            .labelsHidden().tint(metal.color)
                    }
                }
            } compactLeading: {
                if context.isStale {
                    Image(systemName: "lock.fill").foregroundStyle(metal.color)
                } else {
                    TicketMark(metal: metal).frame(width: 19, height: 19).foregroundStyle(metal.color)
                }
            } compactTrailing: {
                countdown(context).font(.caption.bold()).frame(width: 43)
            } minimal: {
                ProgressView(timerInterval: context.attributes.start...context.state.deadline, countsDown: true)
                    .labelsHidden().progressViewStyle(.circular).tint(metal.color)
            }
            .keylineTint(metal.color)
        }
    }

    private func metal(for context: ActivityViewContext<TicketActivity>) -> TicketMetal {
        if context.attributes.isAmethyst == true { return .amethyst }
        let interval = context.state.deadline.timeIntervalSince(context.attributes.start)
        return .nearest(context.attributes.ticketSeconds ?? Int(interval.rounded()))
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
        .monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(metal(for: context).color)
        .lineLimit(1).minimumScaleFactor(0.75)
    }

    private func caption(_ context: ActivityViewContext<TicketActivity>) -> String {
        let pt = context.attributes.isPortuguese
        if context.isStale { return pt ? "Tempo esgotado" : "Time’s up" }
        return pt ? "Tempo restante" : "Time left"
    }
}
