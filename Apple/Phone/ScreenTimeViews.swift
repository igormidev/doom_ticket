import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI

private extension FamilyActivitySelection {
    var selectedItemCount: Int {
        applicationTokens.count + categoryTokens.count + webDomainTokens.count
    }
}

struct PhoneBlockPicker: View {
    @EnvironmentObject private var account: Account
    var label: String?
    var onOpen: () -> Void = {}
    var onApplied: () -> Void = {}
    @State private var selection = TicketGroup.blockedSelection ?? FamilyActivitySelection()

    static var hasSavedSelection: Bool {
        (TicketGroup.blockedSelection?.selectedItemCount ?? 0) > 0
    }

    static var blockedAppsCount: Int { TicketGroup.blockedSelection?.applicationTokens.count ?? 0 }

    var body: some View {
        let editing = label == nil && selection.selectedItemCount > 0
        let title = label ?? (editing ? L("Edit blocked apps", "Editar apps bloqueados")
                                      : L("Choose apps to block", "Escolher apps para bloquear"))
        AppSelectionButton(title: title, symbol: editing ? "pencil" : "lock.shield.fill",
                           selection: $selection, onOpen: onOpen, blocking: label == nil) { value in
            guard value.applicationTokens.count <= 50, value.webDomainTokens.count <= 50,
                  value.categoryTokens.count <= 50 else {
                throw Problem(L("Choose up to 50 apps, sites or categories per group.",
                                "Escolha até 50 apps, sites ou categorias por grupo."))
            }
            try PhoneControls.shared.setBlocked(value)
            account.trackBlocked(value.applicationTokens.count)
            onApplied()
        }
    }
}

struct PhoneUsagePicker: View {
    let taskID: String?
    let save: ([String]) async throws -> Void
    @State private var selection = FamilyActivitySelection()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppSelectionButton(title: L("Choose iPhone apps", "Escolher apps do iPhone"),
                               symbol: "iphone", selection: $selection) { value in
                guard value.categoryTokens.isEmpty, value.webDomainTokens.isEmpty,
                      value.applicationTokens.count <= 50 else {
                    throw Problem(L("Expand a category and select up to 50 individual apps.",
                                    "Expanda uma categoria e escolha até 50 apps individuais."))
                }
                let aliases = (0..<value.applicationTokens.count).map { "iPhone #\($0 + 1)" }
                let controls = PhoneControls.shared
                if let taskID {
                    let session = controls.session
                    try controls.setUsage(taskID: taskID, selection: value)
                    do { try await save(aliases) }
                    catch {
                        guard controls.session == session, !Task.isCancelled, !(error is CancellationError)
                        else { throw CancellationError() }
                        try controls.setUsage(taskID: taskID, selection: selection)
                        throw error
                    }
                } else {
                    controls.stageUsage(value)
                    try await save(aliases)
                }
            }
            Text(L("Select individual apps. Their names stay here. Your Mac sees only numbered labels.",
                   "Selecione apps individuais. Os nomes ficam aqui. O Mac vê apenas rótulos numerados."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear {
            if let taskID {
                selection = TicketGroup.profile.flatMap { TicketGroup.selection(key: $0.activity(taskID).rawValue) }
                    ?? FamilyActivitySelection()
            } else if let draft = PhoneControls.shared.draft {
                selection = draft
            }
        }
    }
}

private struct AppSelectionButton: View {
    let title: String
    let symbol: String
    @Binding var selection: FamilyActivitySelection
    var onOpen: () -> Void = {}
    var blocking = false
    let save: (FamilyActivitySelection) async throws -> Void
    @State private var candidate = FamilyActivitySelection()
    @State private var showing = false
    @State private var saving = false
    @State private var failure: String?
    @State private var session: UUID?
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if #available(iOS 26.2, *) {
                trigger.familyActivityPicker(
                    title: blocking ? L("Blocked apps", "Apps bloqueados") : L("Choose Activities", "Escolha atividades"),
                    isPresented: $showing, selection: $candidate)
            } else {
                trigger.familyActivityPicker(isPresented: $showing, selection: $candidate)
            }
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let count = selection.selectedItemCount
            if blocking && count > 0 {
                BlockedPreview(selection: selection, expanded: $expanded)
            } else if count > 3 {
                DisclosureGroup(isExpanded: $expanded) {
                    if expanded { selectedItems }
                } label: {
                    Text(L("\(count) items selected", "\(count) itens selecionados"))
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .tint(Color.gold)
            } else if count > 0 {
                selectedItems
            }
        }
        .onChange(of: candidate) { _, value in
            guard !saving, value != selection else { return }
            saving = true
            Task {
                defer { saving = false }
                guard session == PhoneControls.shared.session else { return }
                do {
                    try await save(value)
                    guard session == PhoneControls.shared.session else { return }
                    selection = value
                    expanded = false
                    failure = nil
                } catch is CancellationError {
                    return
                } catch {
                    candidate = selection
                    failure = error.localizedDescription
                }
            }
        }
    }

    private var selectedItems: some View {
        // Screen Time renders these labels out of process. An unbounded
        // horizontal scroll view can clip the name to its first letter.
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(selection.applicationTokens), id: \.self) { token in Label(token) }
            ForEach(Array(selection.categoryTokens), id: \.self) { token in Label(token) }
            ForEach(Array(selection.webDomainTokens), id: \.self) { token in Label(token) }
        }
        .font(.subheadline).labelStyle(.titleAndIcon)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trigger: some View {
        Button {
            session = PhoneControls.shared.session
            onOpen()
            candidate = selection
            showing = true
        } label: {
            if saving {
                ProgressView()
            } else {
                Label(title, systemImage: symbol)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
        }
        .disabled(saving)
        .accessibilityIdentifier(blocking ? "settings.blocked.edit" : "activity.choose")
    }
}

/// Keep the opaque tokens local. The system supplies the icon in both layouts,
/// and renders the name only in the expanded list where it has a bounded width.
private struct BlockedPreview: View {
    let selection: FamilyActivitySelection
    @Binding var expanded: Bool
    @Namespace private var icons
    @Environment(\.accessibilityReduceMotion) private var reduced

    private enum Item: Hashable {
        case app(ApplicationToken)
        case category(ActivityCategoryToken)
        case site(WebDomainToken)

        var label: Label<FamilyActivityTitleView, FamilyActivityIconView> {
            switch self {
            case .app(let token): Label(token)
            case .category(let token): Label(token)
            case .site(let token): Label(token)
            }
        }
    }

    private func icon(_ item: Item) -> some View {
        item.label.labelStyle(.iconOnly).font(.title)
            .frame(width: 36, height: 36)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .matchedGeometryEffect(id: item, in: icons)
            .accessibilityHidden(true)
    }

    var body: some View {
        let items = selection.applicationTokens.map(Item.app)
            + selection.categoryTokens.map(Item.category)
            + selection.webDomainTokens.map(Item.site)
        let count = items.count
        let title = count == 1 ? L("1 item selected", "1 item selecionado")
                               : L("\(count) items selected", "\(count) itens selecionados")
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items, id: \.self) { item in
                    HStack(spacing: 12) {
                        icon(item)
                        item.label.labelStyle(.titleOnly)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }.padding(.top, 8)
        } label: {
            Group {
                if expanded {
                    Text(title).font(.subheadline.weight(.medium))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 36, maximum: 40), spacing: 5)],
                              alignment: .leading, spacing: 6) {
                        ForEach(items, id: \.self) { item in icon(item) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(title)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .transaction { transaction in
            if reduced { transaction.animation = nil }
            else if transaction.animation != nil { transaction.animation = .snappy(duration: 0.34) }
        }
    }
}

struct PhoneUsageReport: View {
    let start: Date
    let end: Date
    @ScaledMetric(relativeTo: .callout) private var reportHeight: CGFloat = 180

    var body: some View {
        if start < min(end, Date()) {
            let interval = DateInterval(start: start, end: min(end, Date()))
            let filter = DeviceActivityFilter(segment: .hourly(during: interval), devices: .init([.iPhone]))
            VStack(alignment: .leading, spacing: 6) {
                Text(L("Screen Time on iPhone", "Tempo de Uso no iPhone")).font(.headline)
                Text(L("iOS may round usage to a full hour. App and website totals can overlap.",
                       "O iOS pode agrupar o uso por hora. Totais de apps e sites podem se sobrepor."))
                    .font(.caption).foregroundStyle(.secondary)
                DeviceActivityReport(.init(L("doom.report.en", "doom.report.pt")), filter: filter)
                    .frame(height: min(330, max(180, reportHeight)))
            }
        }
    }
}
