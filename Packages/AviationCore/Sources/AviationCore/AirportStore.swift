import Foundation

public struct AirportSearchMatch: Equatable, Sendable {
    public let airport: Airport
    public let rank: Int

    public init(airport: Airport, rank: Int) {
        self.airport = airport
        self.rank = rank
    }
}

public struct DestinationSuggestions: Equatable, Sendable {
    public let airports: [Airport]
    public let minutesByIATA: [String: Int]
    public let isFallbackNearest: Bool
    public let toleranceMinutes: Int
    public let targetMinutes: Int

    public init(
        airports: [Airport],
        minutesByIATA: [String: Int],
        isFallbackNearest: Bool,
        toleranceMinutes: Int,
        targetMinutes: Int
    ) {
        self.airports = airports
        self.minutesByIATA = minutesByIATA
        self.isFallbackNearest = isFallbackNearest
        self.toleranceMinutes = toleranceMinutes
        self.targetMinutes = targetMinutes
    }

    public var nearestRouteLabelKey: String {
        isFallbackNearest ? "planner.nearestAvailableRoutes" : "planner.suggestedRoutes"
    }
}

public enum AirportStoreError: Error, Equatable, Sendable {
    case missingResource
    case unreadableDataset
    case emptyDataset
    case unknownAirport(String)
}

public struct AirportStore: Sendable {
    public static let initialToleranceMinutes = 10
    public static let toleranceStepMinutes = 5
    public static let maximumToleranceMinutes = 60
    public static let minimumSuggestionCount = 6
    public static let bundledResourceName = "airports"
    public static let bundledResourceExtension = "json"

    public let airports: [Airport]
    public let dataset: AirportDataset

    private let byIATA: [String: Airport]
    private let searchEntries: [SearchEntry]

    private struct SearchEntry: Sendable {
        let airport: Airport
        let foldedCode: String
        let foldedICAO: String
        let foldedName: String
        let foldedCity: String
        let nameWords: [String]
        let cityWords: [String]
    }

    public init(dataset: AirportDataset) {
        self.dataset = dataset
        self.airports = dataset.airports
        var index: [String: Airport] = [:]
        index.reserveCapacity(dataset.airports.count)
        var entries: [SearchEntry] = []
        entries.reserveCapacity(dataset.airports.count)
        for airport in dataset.airports {
            index[airport.iata.uppercased()] = airport
            let foldedName = TextFolding.fold(airport.name)
            let foldedCity = TextFolding.fold(airport.city)
            entries.append(
                SearchEntry(
                    airport: airport,
                    foldedCode: TextFolding.fold(airport.iata),
                    foldedICAO: TextFolding.fold(airport.icao),
                    foldedName: foldedName,
                    foldedCity: foldedCity,
                    nameWords: TextFolding.words(in: foldedName),
                    cityWords: TextFolding.words(in: foldedCity)
                )
            )
        }
        self.byIATA = index
        self.searchEntries = entries
    }

    public init(airports: [Airport]) {
        self.init(
            dataset: AirportDataset(
                schemaVersion: 1,
                source: "caller-provided",
                attribution: "caller-provided",
                generatedBy: "AirportStore.init(airports:)",
                count: airports.count,
                regionCounts: [:],
                airports: airports
            )
        )
    }

    public static func decode(_ data: Data) throws -> AirportStore {
        do {
            let dataset = try JSONDecoder().decode(AirportDataset.self, from: data)
            guard !dataset.airports.isEmpty else { throw AirportStoreError.emptyDataset }
            return AirportStore(dataset: dataset)
        } catch let error as AirportStoreError {
            throw error
        } catch {
            throw AirportStoreError.unreadableDataset
        }
    }

    public static func bundled() throws -> AirportStore {
        try bundled(from: .module)
    }

    public static func bundled(from bundle: Bundle) throws -> AirportStore {
        guard
            let url = bundle.url(
                forResource: bundledResourceName,
                withExtension: bundledResourceExtension
            )
        else {
            throw AirportStoreError.missingResource
        }
        guard let data = try? Data(contentsOf: url) else {
            throw AirportStoreError.unreadableDataset
        }
        return try decode(data)
    }

    public func airport(withIATA code: String) -> Airport? {
        byIATA[code.uppercased()]
    }

    public func requireAirport(withIATA code: String) throws -> Airport {
        guard let airport = airport(withIATA: code) else {
            throw AirportStoreError.unknownAirport(code)
        }
        return airport
    }

    public func search(_ query: String, limit: Int = 40) -> [Airport] {
        searchMatches(query, limit: limit).map(\.airport)
    }

    public func searchMatches(_ query: String, limit: Int = 40) -> [AirportSearchMatch] {
        let folded = TextFolding.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !folded.isEmpty, limit > 0 else { return [] }
        var matches: [AirportSearchMatch] = []
        for entry in searchEntries {
            guard let rank = rank(entry: entry, query: folded) else { continue }
            matches.append(AirportSearchMatch(airport: entry.airport, rank: rank))
        }
        matches.sort { first, second in
            if first.rank != second.rank { return first.rank < second.rank }
            return first.airport.iata < second.airport.iata
        }
        return Array(matches.prefix(limit))
    }

    private func rank(entry: SearchEntry, query: String) -> Int? {
        if entry.foldedCode == query { return 0 }
        if entry.foldedICAO == query { return 1 }
        if entry.foldedCode.hasPrefix(query) { return 2 }
        if entry.foldedCity.hasPrefix(query) { return 3 }
        if entry.foldedName.hasPrefix(query) { return 4 }
        if entry.cityWords.contains(where: { $0.hasPrefix(query) }) { return 5 }
        if entry.nameWords.contains(where: { $0.hasPrefix(query) }) { return 6 }
        if entry.foldedName.contains(query) { return 7 }
        if entry.foldedCity.contains(query) { return 8 }
        return nil
    }

    public func suggestions(
        originIATA: String,
        targetMinutes: Int,
        speedMode: SpeedMode,
        limit: Int = minimumSuggestionCount
    ) throws -> DestinationSuggestions {
        let origin = try requireAirport(withIATA: originIATA)
        return suggestions(origin: origin, targetMinutes: targetMinutes, speedMode: speedMode, limit: limit)
    }

    public func suggestions(
        origin: Airport,
        targetMinutes: Int,
        speedMode: SpeedMode,
        limit: Int = minimumSuggestionCount
    ) -> DestinationSuggestions {
        let clampedLimit = max(1, limit)
        var candidateMinutes: [(airport: Airport, minutes: Int, delta: Int, kilometers: Double)] = []
        candidateMinutes.reserveCapacity(airports.count)
        for airport in airports where airport.iata != origin.iata {
            let plan = FlightDurationCalculator.plan(
                from: origin.coordinate,
                to: airport.coordinate,
                speedMode: speedMode
            )
            let delta = abs(plan.minutes - targetMinutes)
            candidateMinutes.append(
                (airport: airport, minutes: plan.minutes, delta: delta, kilometers: plan.greatCircleKilometers)
            )
        }

        var tolerance = AirportStore.initialToleranceMinutes
        while tolerance <= AirportStore.maximumToleranceMinutes {
            let matches = candidateMinutes
                .filter { $0.delta <= tolerance }
                .sorted { first, second in
                    if first.delta != second.delta { return first.delta < second.delta }
                    return first.airport.iata < second.airport.iata
                }
            if matches.count >= clampedLimit {
                let selected = Array(matches.prefix(clampedLimit))
                return DestinationSuggestions(
                    airports: selected.map(\.airport),
                    minutesByIATA: Dictionary(uniqueKeysWithValues: selected.map { ($0.airport.iata, $0.minutes) }),
                    isFallbackNearest: false,
                    toleranceMinutes: tolerance,
                    targetMinutes: targetMinutes
                )
            }
            if tolerance == AirportStore.maximumToleranceMinutes { break }
            tolerance = min(tolerance + AirportStore.toleranceStepMinutes, AirportStore.maximumToleranceMinutes)
        }

        let fallback = candidateMinutes
            .sorted { first, second in
                if first.kilometers != second.kilometers { return first.kilometers < second.kilometers }
                return first.airport.iata < second.airport.iata
            }
            .prefix(clampedLimit)
        return DestinationSuggestions(
            airports: fallback.map(\.airport),
            minutesByIATA: Dictionary(uniqueKeysWithValues: fallback.map { ($0.airport.iata, $0.minutes) }),
            isFallbackNearest: true,
            toleranceMinutes: AirportStore.maximumToleranceMinutes,
            targetMinutes: targetMinutes
        )
    }
}
