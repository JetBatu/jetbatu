import AviationCore
import SwiftUI

struct PlannerView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var query = ""
    @State private var showOriginSearch = false

    var body: some View {
        NavigationStack {
            List {
                Section("Flight") {
                    Button {
                        showOriginSearch.toggle()
                    } label: {
                        LabeledContent("From", value: environment.originIATA)
                    }
                    .frame(minHeight: 44)

                    if showOriginSearch {
                        ForEach(environment.searchAirports(query), id: \.iata) { airport in
                            Button {
                                environment.selectOrigin(airport)
                                showOriginSearch = false
                                query = ""
                            } label: {
                                AirportRow(airport: airport)
                            }
                            .frame(minHeight: 44)
                        }
                        TextField("Search airport", text: $query)
                    }

                    Picker("Focus length", selection: Binding(
                        get: { environment.targetMinutes },
                        set: { environment.setTargetMinutes($0) }
                    )) {
                        ForEach(AppEnvironment.minuteChoices, id: \.self) { minutes in
                            Text("\(minutes) min").tag(minutes)
                        }
                    }

                    Picker("Speed mode", selection: Binding(
                        get: { environment.speedMode },
                        set: { environment.setSpeedMode($0) }
                    )) {
                        Text("Standard").tag(SpeedMode.standard)
                        Text("Supersonic").tag(SpeedMode.supersonic)
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    if let suggestions = environment.suggestions {
                        if suggestions.isFallbackNearest {
                            Text("Nearest Available Routes")
                                .font(.footnote.weight(.semibold))
                        }
                        ForEach(suggestions.airports, id: \.iata) { airport in
                            Button {
                                environment.chooseDestination(airport)
                            } label: {
                                SuggestionRow(
                                    airport: airport,
                                    minutes: suggestions.minutesByIATA[airport.iata] ?? environment.targetMinutes
                                )
                            }
                            .frame(minHeight: 44)
                        }
                    } else {
                        Text("Pick an origin to load routes")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Destinations")
                } footer: {
                    Text(environment.storeStatus)
                }
            }
            .navigationTitle("Planner")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Logbook") { environment.goToLogbook() }
                }
            }
        }
    }
}

struct AirportRow: View {
    let airport: Airport

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(airport.iata) · \(airport.city.isEmpty ? airport.name : airport.city)")
            Text(airport.name)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SuggestionRow: View {
    let airport: Airport
    let minutes: Int

    var body: some View {
        LabeledContent {
            Text("\(minutes) min").monospacedDigit()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(airport.iata) \(airport.flagEmoji) \(airport.city)")
                Text(airport.countryName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct BoardingPassView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var tearOffset: CGFloat = 0
    @State private var isBoarding = false

    private var destination: Airport? { environment.landingDestination }

    var body: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("BOARDING PASS")
                    .font(.caption.weight(.bold))
                    .tracking(2)
                Text("\(environment.originIATA) → \(destination?.iata ?? "---")")
                    .font(.largeTitle.weight(.semibold))
                    .monospacedDigit()
                Text(destination?.name ?? "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("\(environment.targetMinutes) min · \(environment.speedMode.rawValue.capitalized)")
                    .font(.callout)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .offset(y: tearOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        tearOffset = min(0, value.translation.height)
                    }
                    .onEnded { value in
                        if value.translation.height < -120, !isBoarding {
                            isBoarding = true
                            Task { await environment.board() }
                        } else {
                            tearOffset = 0
                        }
                    }
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Boarding pass for \(environment.originIATA) to \(destination?.iata ?? "")")
            .accessibilityAction(named: "Board Flight") {
                if !isBoarding {
                    isBoarding = true
                    Task { await environment.board() }
                }
            }

            Text("Tear upward to board")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button {
                if !isBoarding {
                    isBoarding = true
                    Task { await environment.board() }
                }
            } label: {
                Label("Board flight", systemImage: "airplane")
            }
            .buttonStyle(.borderedProminent)
            .frame(minHeight: 44)

            Button("Back to planner") { environment.goToPlanner() }
                .frame(minHeight: 44)
        }
        .padding(24)
    }
}
