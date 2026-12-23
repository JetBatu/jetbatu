import AviationCore
import CockpitDesign
import SwiftUI

struct PlannerScreen: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var query = ""
    @State private var showOriginSearch = false
    @State private var showsDurationMode = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker(selection: $showsDurationMode) {
                        Text(key: L10n.plannerDurationToCity).tag(true)
                        Text(key: L10n.plannerCityToDuration).tag(false)
                    } label: {
                        Text(key: L10n.plannerDuration)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("planner.mode")

                    Button {
                        showOriginSearch.toggle()
                    } label: {
                        HStack {
                            Text(key: L10n.plannerOrigin)
                                .foregroundColor(environment.palette.primaryText.color)
                            Spacer()
                            Text(environment.originIATA).monospacedDigit()
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier(AccessibilityIdentifier.plannerOriginButton)

                    if showOriginSearch {
                        ForEach(environment.searchAirports(query), id: \.iata) { airport in
                            Button {
                                environment.selectOrigin(airport)
                                showOriginSearch = false
                                query = ""
                            } label: {
                                AirportRow(airport: airport, palette: environment.palette)
                            }
                            .frame(minHeight: 44)
                        }
                        TextField(L10n.string(L10n.plannerSearch), text: $query)
                    }

                    Picker(selection: Binding(
                        get: { environment.targetMinutes },
                        set: { environment.setTargetMinutes($0) }
                    )) {
                        ForEach(AppEnvironment.minuteChoices, id: \.self) { minutes in
                            Text(L10n.formatted(L10n.plannerMinutes, minutes)).tag(minutes)
                        }
                    } label: {
                        Text(key: L10n.plannerDuration)
                    }
                    .accessibilityIdentifier(AccessibilityIdentifier.plannerDurationStepper)

                    Picker(selection: Binding(
                        get: { environment.speedMode },
                        set: { environment.setSpeedMode($0) }
                    )) {
                        Text(key: L10n.plannerSpeedStandard).tag(SpeedMode.standard)
                        Text(key: L10n.plannerSpeedSupersonic).tag(SpeedMode.supersonic)
                    } label: {
                        Text(key: L10n.plannerSpeedMode)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier(AccessibilityIdentifier.plannerSpeedPicker)
                }

                Section {
                    if let suggestions = environment.suggestions {
                        if suggestions.isFallbackNearest {
                            Label {
                                Text(key: L10n.plannerNearestAvailableRoutes)
                            } icon: {
                                Image(systemName: "location.north.line")
                            }
                            .foregroundColor(environment.palette.warning.color)
                        }
                        ForEach(suggestions.airports, id: \.iata) { airport in
                            Button {
                                environment.chooseDestination(airport)
                            } label: {
                                SuggestionRow(
                                    airport: airport,
                                    minutes: suggestions.minutesByIATA[airport.iata] ?? environment.targetMinutes,
                                    palette: environment.palette
                                )
                            }
                            .frame(minHeight: 44)
                        }
                    } else {
                        Text(key: L10n.plannerPickOrigin)
                            .foregroundColor(environment.palette.secondaryText.color)
                    }
                } header: {
                    Text(key: L10n.plannerDestinations)
                } footer: {
                    Text(environment.storeStatus)
                        .font(.footnote)
                        .foregroundColor(environment.palette.secondaryText.color)
                }
            }
            .navigationTitle(Text(key: L10n.plannerTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { environment.goToLogbook() } label: { Text(key: L10n.plannerLogbook) }
                        Button { environment.goToStatistics() } label: { Text(key: L10n.statisticsTitle) }
                        Button { environment.goToCustomization() } label: { Text(key: L10n.customizationTitle) }
                        Button { environment.goToSettings() } label: { Text(key: L10n.settingsTitle) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifier.plannerRoot)
    }
}

struct AirportRow: View {
    let airport: Airport
    let palette: ThemePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(airport.iata) · \(airport.city.isEmpty ? airport.name : airport.city)")
                .foregroundColor(palette.primaryText.color)
            Text(airport.name)
                .font(.caption)
                .foregroundColor(palette.secondaryText.color)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SuggestionRow: View {
    let airport: Airport
    let minutes: Int
    let palette: ThemePalette

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(airport.iata) \(airport.flagEmoji) \(airport.city)")
                    .foregroundColor(palette.primaryText.color)
                Text(airport.countryName)
                    .font(.caption)
                    .foregroundColor(palette.secondaryText.color)
            }
            Spacer()
            Text(L10n.formatted(L10n.plannerMinutes, minutes))
                .monospacedDigit()
                .foregroundColor(palette.secondaryText.color)
        }
        .accessibilityElement(children: .combine)
    }
}

struct BoardingPassScreen: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var destination: Airport? { environment.landingDestination }

    var body: some View {
        VStack(spacing: 18) {
            BoardingPassView(
                copy: BoardingPassCopy(
                    header: L10n.string(L10n.boardingPassHeader),
                    route: "\(environment.originIATA) → \(destination?.iata ?? "---")",
                    destinationName: destination?.name ?? "",
                    durationText: L10n.formatted(L10n.plannerMinutes, environment.targetMinutes),
                    speedText: L10n.string(
                        environment.speedMode == .supersonic ? L10n.plannerSpeedSupersonic : L10n.plannerSpeedStandard
                    ),
                    tearHint: L10n.string(L10n.boardingPassTearHint),
                    boardAction: L10n.string(L10n.boardingPassBoard),
                    accessibilityLabel: L10n.formatted(
                        L10n.boardingPassAccessibility,
                        environment.originIATA,
                        destination?.iata ?? ""
                    )
                ),
                palette: environment.palette,
                aircraft: environment.customization.aircraft,
                allowsMotion: environment.accessibilityProfile.allowsSplitFlapMotion
            ) {
                Task { await environment.board() }
            }

            Button {
                environment.goToPlanner()
            } label: {
                Text(key: L10n.boardingPassBack)
            }
            .frame(minHeight: 44)
        }
        .padding(24)
    }
}
