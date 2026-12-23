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
        let code: [UInt8]
        let icao: [UInt8]
        let name: [UInt8]
        let city: [UInt8]
        let nameSpaced: [UInt8]
        let citySpaced: [UInt8]
        let haystack: [UInt8]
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
            let code = Array(TextFolding.fold(airport.iata).utf8)
            let icao = Array(TextFolding.fold(airport.icao).utf8)
            let name = Array(TextFolding.fold(airport.name).utf8)
            let city = Array(TextFolding.fold(airport.city).utf8)
            entries.append(
                SearchEntry(
                    airport: airport,
                    code: code,
                    icao: icao,
                    name: name,
                    city: city,
                    nameSpaced: [UInt8(32)] + name + [UInt8(32)],
                    citySpaced: [UInt8(32)] + city + [UInt8(32)],
                    haystack: name + [UInt8(1)] + city + [UInt8(1)] + code + [UInt8(1)] + icao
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
        let needle = Array(folded.utf8)
        let wordPrefixNeedle: [UInt8] = [UInt8(32)] + needle
        for entry in searchEntries {
            guard Self.containsBytes(entry.haystack, needle) else { continue }
            guard let rank = rank(entry: entry, needle: needle, wordPrefixNeedle: wordPrefixNeedle) else { continue }
            matches.append(AirportSearchMatch(airport: entry.airport, rank: rank))
        }
        matches.sort { first, second in
            if first.rank != second.rank { return first.rank < second.rank }
            return first.airport.iata < second.airport.iata
        }
        return Array(matches.prefix(limit))
    }

    static func hasPrefixBytes(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        guard haystack.count >= needle.count else { return false }
        var index = 0
        while index < needle.count {
            if haystack[index] != needle[index] { return false }
            index += 1
        }
        return true
    }

    static func containsBytes(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        let length = needle.count
        guard length > 0 else { return true }
        guard haystack.count >= length else { return false }
        let limit = haystack.count - length
        var start = 0
        while start <= limit {
            if haystack[start] == needle[0] {
                var offset = 1
                while offset < length, haystack[start + offset] == needle[offset] {
                    offset += 1
                }
                if offset == length { return true }
            }
            start += 1
        }
        return false
    }

    private func rank(entry: SearchEntry, needle: [UInt8], wordPrefixNeedle: [UInt8]) -> Int? {
        if entry.code == needle { return 0 }
        if entry.icao == needle { return 1 }
        if Self.hasPrefixBytes(entry.code, needle) { return 2 }
        if Self.hasPrefixBytes(entry.city, needle) { return 3 }
        if Self.hasPrefixBytes(entry.name, needle) { return 4 }
        if Self.containsBytes(entry.citySpaced, wordPrefixNeedle) { return 5 }
        if Self.containsBytes(entry.nameSpaced, wordPrefixNeedle) { return 6 }
        if Self.containsBytes(entry.name, needle) { return 7 }
        if Self.containsBytes(entry.city, needle) { return 8 }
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
