import Charts
import CloudPersistence
import CockpitDesign
import SwiftUI

struct LogbookScreen: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var sessions: [FlightSessionDTO] { environment.sessions }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    WorldLogbookMapView(
                        routes: environment.worldRoutes,
                        palette: environment.palette,
                        useDeterministicRenderer: environment.deviceProfile.isLegacyDevice
                            || !environment.deviceProfile.allowsWorldLogbookOverlay
                            || environment.accessibilityProfile.reduceMotion,
                        emptyStateText: L10n.string(L10n.logbookEmpty)
                    )
                    .frame(height: environment.accessibilityProfile.isAccessibilitySize ? 150 : 200)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .accessibilityIdentifier(AccessibilityIdentifier.logbookRoot)
                }

                if sessions.isEmpty {
                    Text(key: L10n.logbookEmpty)
                        .foregroundColor(environment.palette.secondaryText.color)
                } else {
                    Section {
                        ForEach(sessions, id: \.startedAt) { session in
                            LogbookRow(
                                session: session,
                                stamped: environment.stamps.contains {
                                    $0.originIATA == session.originIATA
                                        && $0.destinationIATA == session.destinationIATA
                                },
                                palette: environment.palette
                            )
                            .accessibilityIdentifier(AccessibilityIdentifier.logbookRow)
                        }
                    } header: {
                        Text(key: L10n.logbookTitle)
                    } footer: {
                        Text(environment.storeStatus)
                            .font(.footnote)
                            .foregroundColor(environment.palette.secondaryText.color)
                    }
                }
            }
            .navigationTitle(Text(key: L10n.logbookTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { environment.goToPlanner() } label: { Text(key: L10n.logbookNewFlight) }
                        Button { environment.goToStatistics() } label: { Text(key: L10n.statisticsTitle) }
                        Button { environment.goToCustomization() } label: { Text(key: L10n.customizationTitle) }
                        Button { environment.goToSettings() } label: { Text(key: L10n.settingsTitle) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }
}

private struct LogbookRow: View {
    let session: FlightSessionDTO
    let stamped: Bool
    let palette: ThemePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(session.originIATA) → \(session.destinationIATA)")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundColor(palette.primaryText.color)
                Spacer()
                if stamped {
                    Label {
                        Text(key: L10n.logbookStamped)
                    } icon: {
                        Image(systemName: "seal.fill")
                    }
                    .font(.caption)
                    .foregroundColor(palette.accent.color)
                }
            }
            Text(L10n.formatted(L10n.logbookSummary, session.plannedMinutes, session.elapsedSeconds / 60))
                .font(.caption)
                .foregroundColor(palette.secondaryText.color)
            Text((session.landedAt ?? session.startedAt).formatted(date: .abbreviated, time: .shortened))
                .font(.caption2)
                .foregroundColor(palette.secondaryText.color)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

struct StatisticsScreen: View {
    @EnvironmentObject private var environment: AppEnvironment

    private struct WeekdayBucket: Identifiable {
        let id: Int
        let label: String
        let minutes: Int

        static let symbols = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

        init(id: Int, minutes: Int) {
            self.id = id
            self.label = WeekdayBucket.symbols[max(0, min(6, id - 1))]
            self.minutes = minutes
        }
    }

    private var totalMinutes: Int {
        environment.sessions.reduce(0) { $0 + $1.elapsedSeconds / 60 }
    }

    private var buckets: [WeekdayBucket] {
        var totals: [Int: Int] = [:]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        for session in environment.sessions {
            let weekday = calendar.component(.weekday, from: session.landedAt ?? session.startedAt)
            totals[weekday, default: 0] += session.elapsedSeconds / 60
        }
        guard !totals.isEmpty else { return [] }
        return (1...7).map { WeekdayBucket(id: $0, minutes: totals[$0] ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            tiles
                        }
                        VStack(spacing: 10) {
                            tiles
                        }
                    }

                    if buckets.isEmpty {
                        Text(key: L10n.statisticsEmpty)
                            .foregroundColor(environment.palette.secondaryText.color)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(key: L10n.statisticsByWeekday)
                                .font(.headline)
                                .foregroundColor(environment.palette.primaryText.color)
                            Chart(buckets) { bucket in
                                BarMark(
                                    x: .value("Weekday", bucket.label),
                                    y: .value("Minutes", bucket.minutes)
                                )
                                .foregroundStyle(environment.palette.accent.color)
                                .cornerRadius(4)
                            }
                            .frame(height: 200)
                            .chartYAxis {
                                AxisMarks(position: .leading)
                            }
                            .accessibilityLabel(Text(key: L10n.statisticsByWeekday))
                        }
                        .padding(12)
                        .background(
                            environment.palette.surfaceOpaque.color,
                            in: RoundedRectangle(cornerRadius: 14)
                        )
                    }
                }
                .padding(16)
            }
            .navigationTitle(Text(key: L10n.statisticsTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { environment.goToPlanner() } label: { Text(key: L10n.logbookNewFlight) }
                        Button { environment.goToLogbook() } label: { Text(key: L10n.logbookTitle) }
                        Button { environment.goToSettings() } label: { Text(key: L10n.settingsTitle) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifier.statisticsRoot)
    }
    @ViewBuilder
    private var tiles: some View {
        StatisticTile(
            value: "\(environment.sessions.count)",
            captionKey: L10n.statisticsFlights,
            palette: environment.palette
        )
        StatisticTile(
            value: "\(totalMinutes)",
            captionKey: L10n.statisticsMinutes,
            palette: environment.palette
        )
        StatisticTile(
            value: "\(environment.stamps.count)",
            captionKey: L10n.statisticsStamps,
            palette: environment.palette
        )
    }
}

private struct StatisticTile: View {
    let value: String
    let captionKey: String
    let palette: ThemePalette

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundColor(palette.primaryText.color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(key: captionKey)
                .font(.caption)
                .foregroundColor(palette.secondaryText.color)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(.vertical, 10)
        .background(palette.surfaceOpaque.color, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

struct CustomizationScreen: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var selection: CustomizationSelection { environment.customization }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(CockpitTheme.allCases) { theme in
                        Button {
                            var next = selection
                            next.theme = theme
                            environment.updateSelection(next)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(CockpitTheme.palette(for: theme).accent.color)
                                    .frame(width: 20, height: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(key: theme.titleKey)
                                        .foregroundColor(environment.palette.primaryText.color)
                                    Text(key: theme.detailKey)
                                        .font(.caption)
                                        .foregroundColor(environment.palette.secondaryText.color)
                                }
                                Spacer()
                                SelectionMark(
                                    isSelected: selection.theme == theme,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityAddTraits(selection.theme == theme ? [.isSelected] : [])
                    }
                } header: {
                    Text(key: L10n.customizationTheme)
                }

                Section {
                    ForEach(PassportCover.allCases) { cover in
                        Button {
                            var next = selection
                            next.cover = cover
                            environment.updateSelection(next)
                        } label: {
                            HStack(spacing: 12) {
                                PassportCoverView(
                                    cover: cover,
                                    callsign: cover.rawValue,
                                    title: L10n.string(L10n.appTitle),
                                    subtitle: L10n.string(L10n.appSubtitle)
                                )
                                .frame(width: 54, height: 40)
                                Text(key: cover.titleKey)
                                    .foregroundColor(environment.palette.primaryText.color)
                                Spacer()
                                SelectionMark(
                                    isSelected: selection.cover == cover,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityAddTraits(selection.cover == cover ? [.isSelected] : [])
                    }
                } header: {
                    Text(key: L10n.customizationCover)
                }

                Section {
                    ForEach(StampInk.allCases) { ink in
                        Button {
                            var next = selection
                            next.ink = ink
                            environment.updateSelection(next)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(ink.color.color)
                                    .frame(width: 20, height: 20)
                                Text(key: ink.titleKey)
                                    .foregroundColor(environment.palette.primaryText.color)
                                Spacer()
                                SelectionMark(
                                    isSelected: selection.ink == ink,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityAddTraits(selection.ink == ink ? [.isSelected] : [])
                    }
                } header: {
                    Text(key: L10n.customizationInk)
                }

                Section {
                    ForEach(AircraftSilhouette.allCases) { silhouette in
                        Button {
                            var next = selection
                            next.aircraft = silhouette
                            environment.updateSelection(next)
                        } label: {
                            HStack(spacing: 12) {
                                AircraftGlyph(silhouette: silhouette, palette: environment.palette)
                                    .frame(width: 44, height: 28)
                                Text(key: silhouette.titleKey)
                                    .foregroundColor(environment.palette.primaryText.color)
                                Spacer()
                                SelectionMark(
                                    isSelected: selection.aircraft == silhouette,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityAddTraits(selection.aircraft == silhouette ? [.isSelected] : [])
                    }
                } header: {
                    Text(key: L10n.customizationAircraft)
                }

                Section {
                    ForEach(AppIconVariant.allCases) { variant in
                        Button {
                            environment.applyIcon(variant)
                        } label: {
                            HStack(spacing: 12) {
                                Text(key: variant.titleKey)
                                    .foregroundColor(environment.palette.primaryText.color)
                                Spacer()
                                SelectionMark(
                                    isSelected: selection.iconVariant == variant,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityAddTraits(selection.iconVariant == variant ? [.isSelected] : [])
                    }
                } header: {
                    Text(key: L10n.customizationIcon)
                } footer: {
                    Text(key: L10n.customizationIconUnavailable)
                        .font(.footnote)
                        .foregroundColor(environment.palette.secondaryText.color)
                }
            }
            .navigationTitle(Text(key: L10n.customizationTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { environment.goToPlanner() } label: { Text(key: L10n.logbookNewFlight) }
                        Button { environment.goToLogbook() } label: { Text(key: L10n.logbookTitle) }
                        Button { environment.goToSettings() } label: { Text(key: L10n.settingsTitle) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifier.customizationRoot)
    }
}

private struct SelectionMark: View {
    let isSelected: Bool
    let palette: ThemePalette

    var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .foregroundColor(
                isSelected
                    ? palette.accent.color
                    : palette.secondaryText.color
            )
            .accessibilityHidden(true)
    }
}

struct SettingsScreen: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var confirmingDelete = false

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent {
                        Text(environment.storeStatus)
                            .foregroundColor(environment.palette.secondaryText.color)
                    } label: {
                        Text(key: L10n.logbookStore)
                    }
                    .frame(minHeight: 44)
                    LabeledContent {
                        Text(environment.countSummary)
                            .foregroundColor(environment.palette.secondaryText.color)
                    } label: {
                        Text(key: L10n.statisticsTitle)
                    }
                    .frame(minHeight: 44)
                }

                Section {
                    TextField(L10n.string(L10n.onboardingCallsignLabel), text: $environment.callsignDraft)
                        .textFieldStyle(.roundedBorder)
                        .frame(minHeight: 44)

                    Picker(selection: $environment.homeBaseDraft) {
                        ForEach(environment.featuredHomeBaseGroups()) { group in
                            Section {
                                ForEach(group.airports) { airport in
                                    Text("\(airport.iata) · \(airport.city)").tag(airport.iata)
                                }
                            } header: {
                                Text(key: group.region.titleKey)
                            }
                        }
                    } label: {
                        Text(key: L10n.onboardingHomeBaseLabel)
                    }
                    .frame(minHeight: 44)

                    Button {
                        Task { await environment.saveProfileEdits() }
                    } label: {
                        Text(key: L10n.settingsSave)
                            .frame(minHeight: 44)
                    }
                } header: {
                    Text(key: L10n.settingsProfile)
                }

                Section {
                    Button { environment.goToCustomization() } label: {
                        Text(key: L10n.settingsCustomization)
                            .frame(minHeight: 44)
                    }
                    Button { environment.goToStatistics() } label: {
                        Text(key: L10n.settingsStatistics)
                            .frame(minHeight: 44)
                    }
                    Button { environment.goToLogbook() } label: {
                        Text(key: L10n.logbookTitle)
                            .frame(minHeight: 44)
                    }
                }

                Section {
                    ForEach(LegalDocument.allCases) { document in
                        Button {
                            environment.goToLegal(document)
                        } label: {
                            HStack {
                                Text(key: document.titleKey)
                                    .foregroundColor(environment.palette.primaryText.color)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(environment.palette.secondaryText.color)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier(document.accessibilityIdentifier)
                    }
                } header: {
                    Text(key: L10n.settingsLegal)
                }

                Section {
                    Button {
                        environment.exportData(asJSON: true)
                    } label: {
                        Text(key: L10n.legalExportJson)
                            .frame(minHeight: 44)
                    }
                    Button {
                        environment.exportData(asJSON: false)
                    } label: {
                        Text(key: L10n.legalExportCsv)
                            .frame(minHeight: 44)
                    }
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Text(key: L10n.legalDeleteAll)
                            .frame(minHeight: 44)
                    }
                } footer: {
                    Text(key: L10n.legalDeleteAllWarning)
                        .font(.footnote)
                        .foregroundColor(environment.palette.secondaryText.color)
                }

                Section {
                    Button {
                        environment.copyDiagnostics()
                    } label: {
                        Text(key: L10n.diagnosticsCopy)
                            .frame(minHeight: 44)
                    }
                    if environment.diagnosticsCopied {
                        Text(key: L10n.diagnosticsCopied)
                            .font(.footnote)
                            .foregroundColor(environment.palette.secondaryText.color)
                    }
                    LabeledContent {
                        Text(versionText)
                            .foregroundColor(environment.palette.secondaryText.color)
                            .monospacedDigit()
                    } label: {
                        Text(key: L10n.settingsAbout)
                    }
                    .frame(minHeight: 44)
                }
            }
            .navigationTitle(Text(key: L10n.settingsTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { environment.goToPlanner() } label: { Text(key: L10n.logbookNewFlight) }
                        Button { environment.goToLogbook() } label: { Text(key: L10n.logbookTitle) }
                        Button { environment.goToStatistics() } label: { Text(key: L10n.statisticsTitle) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog(
                Text(key: L10n.legalDeleteAllWarning),
                isPresented: $confirmingDelete,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    Task { await environment.deleteAllData() }
                } label: {
                    Text(key: L10n.legalDeleteAllConfirm)
                }
                Button(role: .cancel) {} label: {
                    Text(key: L10n.legalCancel)
                }
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifier.settingsRoot)
    }
}

struct LegalScreen: View {
    let document: LegalDocument
    @EnvironmentObject private var environment: AppEnvironment
    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(LegalContentLoader.plainText(for: document))
                        .font(.callout)
                        .foregroundColor(environment.palette.primaryText.color)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)

                    Text(key: L10n.legalAviationSafety)
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(environment.palette.warning.color)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            environment.palette.surfaceOpaque.color,
                            in: RoundedRectangle(cornerRadius: 12)
                        )

                    if document == .dataTransparency {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(environment.countSummary)
                                .font(.footnote)
                                .foregroundColor(environment.palette.secondaryText.color)
                            Button {
                                environment.exportData(asJSON: true)
                            } label: {
                                Text(key: L10n.legalExportJson)
                                    .frame(minHeight: 44)
                            }
                            Button {
                                environment.exportData(asJSON: false)
                            } label: {
                                Text(key: L10n.legalExportCsv)
                                    .frame(minHeight: 44)
                            }
                            Button(role: .destructive) {
                                confirmingDelete = true
                            } label: {
                                Text(key: L10n.legalDeleteAll)
                                    .frame(minHeight: 44)
                            }
                            Text(key: L10n.legalDeleteAllWarning)
                                .font(.footnote)
                                .foregroundColor(environment.palette.secondaryText.color)
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle(Text(key: document.titleKey))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { environment.goToSettings() } label: {
                        Text(key: L10n.boardingPassBack)
                    }
                    .frame(minHeight: 44)
                }
            }
            .confirmationDialog(
                Text(key: L10n.legalDeleteAllWarning),
                isPresented: $confirmingDelete,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    Task { await environment.deleteAllData() }
                } label: {
                    Text(key: L10n.legalDeleteAllConfirm)
                }
                Button(role: .cancel) {} label: {
                    Text(key: L10n.legalCancel)
                }
            }
        }
        .accessibilityIdentifier(document.accessibilityIdentifier)
    }
}
