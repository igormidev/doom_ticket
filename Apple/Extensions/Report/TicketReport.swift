import DeviceActivity
import ExtensionKit
import FamilyControls
import ManagedSettings
import SwiftUI

@main
struct TicketReport: DeviceActivityReportExtension {
    var body: some DeviceActivityReportScene {
        Breakdown(context: .init("doom.report.en")) { data in Rows(data: data, portuguese: false) }
        Breakdown(context: .init("doom.report.pt")) { data in Rows(data: data, portuguese: true) }
    }
}

private struct Breakdown: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context
    let content: (BreakdownData) -> Rows

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> BreakdownData {
        var totals = BreakdownData()
        for await device in data {
            for await segment in device.activitySegments {
                for await category in segment.categories {
                    for await entry in category.applications {
                        if let token = entry.application.token, entry.totalActivityDuration > 0 {
                            totals.apps[token, default: 0] += entry.totalActivityDuration
                        }
                    }
                    for await entry in category.webDomains {
                        if let token = entry.webDomain.token, entry.totalActivityDuration > 0 {
                            totals.sites[token, default: 0] += entry.totalActivityDuration
                        }
                    }
                }
            }
        }
        return totals
    }
}

// This model never leaves the report extension's privacy sandbox.
private struct BreakdownData {
    var apps: [ApplicationToken: TimeInterval] = [:]
    var sites: [WebDomainToken: TimeInterval] = [:]
}

private struct Rows: View {
    let data: BreakdownData
    let portuguese: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if data.apps.isEmpty && data.sites.isEmpty {
                    Label(portuguese ? "Sem dados de uso para este período." : "No usage data for this period.",
                          systemImage: "clock.badge.questionmark")
                        .font(.callout).foregroundStyle(.secondary)
                }
                ForEach(data.apps.sorted(by: { $0.value > $1.value }), id: \.key) { token, seconds in
                    row(seconds) { Label(token) }
                }
                if !data.sites.isEmpty {
                    Text(portuguese ? "Sites" : "Websites").font(.headline).padding(.top, 6)
                    ForEach(data.sites.sorted(by: { $0.value > $1.value }), id: \.key) { token, seconds in
                        row(seconds) { Label(token) }
                    }
                }
            }
        }
    }

    private func row(_ seconds: TimeInterval, @ViewBuilder label: () -> some View) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            label().lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            Text(Duration.seconds(Int(seconds)).formatted(.time(pattern: .minuteSecond)))
                .font(.callout.monospacedDigit().bold())
                .lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
        }
    }
}
