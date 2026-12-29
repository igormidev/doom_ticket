import SwiftUI

/// The system timer rounds remaining seconds up. A label with a minimum of
/// 60 therefore disappears at 59 seconds, when the clock goes from 1:00 to 0:59.
struct IslandField: Identifiable {
    let minimum: Int
    let digits: Int
    let size: CGFloat
    var id: Int { minimum }
    var minutes: Bool { minimum >= 60 }

    static let fields = [
        IslandField(minimum: 0, digits: 1, size: 10),
        IslandField(minimum: 10, digits: 2, size: 10),
        IslandField(minimum: 60, digits: 1, size: 9.5),
        IslandField(minimum: 600, digits: 2, size: 8.25),
        IslandField(minimum: 6000, digits: 3, size: 6.5),
        IslandField(minimum: 60000, digits: 4, size: 5.5)
    ]

    static let colorSteps = zip(TicketMetal.presets, TicketMetal.presets.dropFirst())
        .map { ($0.seconds + $1.seconds) / 2 }

    static func boundary(_ minimum: Int, ending deadline: Date) -> Date {
        deadline.addingTimeInterval(-Double(minimum - 1))
    }
}

/// ActivityKit renders a snapshot. Only the system's date-driven views keep
/// ticking after the app sleeps. The expanded clock can use the full m:ss
/// string, but the Island only has room for its minute or second digits.
struct IslandRing: View {
    let interval: ClosedRange<Date>

    private var duration: Int {
        Int(interval.upperBound.timeIntervalSince(interval.lowerBound).rounded(.up))
    }

    var body: some View {
        ZStack {
            Color.red
            ForEach(IslandField.colorSteps, id: \.self) { minimum in
                if duration >= minimum {
                    TicketMetal.nearest(minimum).color
                        .mask { until(minimum) }
                }
            }
        }
        .mask {
            ProgressView(timerInterval: interval, countsDown: true,
                         label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .progressViewStyle(.circular).tint(.white)
        }
        .frame(width: 26, height: 26)
        .overlay {
            ZStack {
                ForEach(IslandField.fields) { field in
                    if field.minimum == 0 {
                        label(field)
                    } else if duration >= field.minimum {
                        label(field).frame(width: 19, height: 13)
                            .background(.black, in: Capsule())
                            .mask { until(field.minimum) }
                    }
                }
            }
            .foregroundStyle(.white)
            .environment(\.layoutDirection, .leftToRight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(timerInterval: interval, countsDown: true, showsHours: false))
    }

    private func label(_ field: IslandField) -> some View {
        let alignment: Alignment = field.minutes ? .leading : .trailing
        return HStack(spacing: 0) {
            // Measure actual monospaced glyphs so neither a colon nor a leading
            // zero slips into the visible window. Give the timer its full width.
            Text(verbatim: String(repeating: "8", count: field.digits)).hidden()
                .overlay(alignment: alignment) {
                    Text(timerInterval: interval, countsDown: true, showsHours: false)
                        .multilineTextAlignment(field.minutes ? .leading : .trailing)
                        .frame(width: 90, alignment: alignment).lineLimit(1)
                }
                .clipped()
            if field.minutes { Text(verbatim: "m") }
        }
        .font(.system(size: field.size, weight: .bold, design: .rounded))
        .monospacedDigit().fixedSize()
    }

    // Sample the center of a system countdown bar as a time gate. The white
    // fill keeps this layer visible until its boundary; black reveals the
    // next layer underneath. No polling, background jobs or per-second pushes.
    private func until(_ minimum: Int) -> some View {
        let end = IslandField.boundary(minimum, ending: interval.upperBound)
        return ProgressView(timerInterval: end.addingTimeInterval(-0.1)...end,
                            countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
            .progressViewStyle(.linear).tint(.white)
            .frame(width: 24, height: 4)
            .background(.black)
            .compositingGroup().scaleEffect(x: 5, y: 48)
            .contrast(10).luminanceToAlpha()
    }
}
