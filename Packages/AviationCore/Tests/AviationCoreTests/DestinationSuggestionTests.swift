import XCTest

@testable import AviationCore

final class DestinationSuggestionTests: XCTestCase {
    func testSuggestionsExcludeTheOriginAndRespectTheLimit() throws {
        let store = try AirportStore.bundled()
        let suggestions = try store.suggestions(originIATA: "LHR", targetMinutes: 90, speedMode: .standard)
        XCTAssertFalse(suggestions.airports.contains { $0.iata == "LHR" })
        XCTAssertEqual(suggestions.airports.count, 6)
        XCTAssertEqual(suggestions.minutesByIATA.count, 6)
    }

    func testSuggestionsAreWithinTheReportedTolerance() throws {
        let store = try AirportStore.bundled()
        let target = 120
        let suggestions = try store.suggestions(originIATA: "LHR", targetMinutes: target, speedMode: .standard)
        XCTAssertFalse(suggestions.isFallbackNearest)
        for airport in suggestions.airports {
            let minutes = try XCTUnwrap(suggestions.minutesByIATA[airport.iata])
            XCTAssertLessThanOrEqual(abs(minutes - target), suggestions.toleranceMinutes, airport.iata)
        }
    }

    func testToleranceStartsAtTenMinutesWhenEnoughCandidatesExist() throws {
        let store = try AirportStore.bundled()
        let suggestions = try store.suggestions(originIATA: "LHR", targetMinutes: 90, speedMode: .standard)
        XCTAssertEqual(suggestions.toleranceMinutes, 10)
        XCTAssertFalse(suggestions.isFallbackNearest)
    }

    func testToleranceExpandsInFiveMinuteSteps() throws {
        let store = try AirportStore.bundled()
        var observed: Set<Int> = []
        for target in stride(from: 30, through: 900, by: 5) {
            let suggestions = try store.suggestions(originIATA: "LHR", targetMinutes: target, speedMode: .standard)
            observed.insert(suggestions.toleranceMinutes)
        }
        let expanded = observed.subtracting([10])
        XCTAssertFalse(expanded.isEmpty, "expected at least one expanded tolerance, saw \(observed.sorted())")
        for tolerance in observed {
            if tolerance == AirportStore.maximumToleranceMinutes && observed.contains(10) { continue }
            XCTAssertEqual((tolerance - 10) % 5, 0, "tolerance \(tolerance) must be a 10 + 5k step")
            XCTAssertLessThanOrEqual(tolerance, AirportStore.maximumToleranceMinutes)
        }
    }

    func testSparseNetworkFallsBackToNearestRoutes() throws {
        let origin = Airport(
            iata: "ORG", icao: "", name: "Origin Field", city: "Origin",
            countryCode: "GB", region: .europe,
            latitude: 51.4706, longitude: -0.461941, elevationFt: 83
        )
        let near = Airport(
            iata: "NEA", icao: "", name: "Near Field", city: "Near",
            countryCode: "IE", region: .europe,
            latitude: 53.4213, longitude: -6.2701, elevationFt: 242
        )
        let middle = Airport(
            iata: "MID", icao: "", name: "Middle Field", city: "Middle",
            countryCode: "IS", region: .europe,
            latitude: 63.985, longitude: -22.6056, elevationFt: 171
        )
        let far = Airport(
            iata: "FAR", icao: "", name: "Far Field", city: "Far",
            countryCode: "US", region: .northAmerica,
            latitude: 40.6398, longitude: -73.7789, elevationFt: 13
        )
        let store = AirportStore(airports: [origin, near, middle, far])
        let suggestions = store.suggestions(origin: origin, targetMinutes: 600, speedMode: .standard)

        XCTAssertEqual(suggestions.airports.count, 3)
        XCTAssertTrue(suggestions.isFallbackNearest)
        XCTAssertEqual(suggestions.toleranceMinutes, AirportStore.maximumToleranceMinutes)
        XCTAssertEqual(suggestions.nearestRouteLabelKey, "planner.nearestAvailableRoutes")
        XCTAssertEqual(suggestions.airports.map(\.iata), ["NEA", "MID", "FAR"])

        for airport in suggestions.airports {
            let plan = FlightDurationCalculator.plan(
                from: origin.coordinate,
                to: airport.coordinate,
                speedMode: .standard
            )
            XCTAssertEqual(suggestions.minutesByIATA[airport.iata], plan.minutes)
        }
    }

    func testEasterIslandStillProducesSixRoutes() throws {
        let store = try AirportStore.bundled()
        let easterIsland = try XCTUnwrap(store.airport(withIATA: "IPC"))
        let suggestions = try store.suggestions(origin: easterIsland, targetMinutes: 600, speedMode: .standard)
        XCTAssertEqual(suggestions.airports.count, 6)
        XCTAssertFalse(suggestions.airports.contains { $0.iata == "IPC" })
        for airport in suggestions.airports {
            XCTAssertNotNil(suggestions.minutesByIATA[airport.iata])
        }
    }

    func testSvalbardIsAlsoIsolatedEnoughToFallBackOrExpand() throws {
        let store = try AirportStore.bundled()
        let svalbard = try XCTUnwrap(store.airport(withIATA: "LYR"))
        let suggestions = try store.suggestions(origin: svalbard, targetMinutes: 240, speedMode: .standard)
        XCTAssertEqual(suggestions.airports.count, 6)
        XCTAssertFalse(suggestions.airports.contains { $0.iata == "LYR" })
    }

    func testSupersonicSuggestionsAreShorterForTheSameTarget() throws {
        let store = try AirportStore.bundled()
        let standard = try store.suggestions(originIATA: "LHR", targetMinutes: 240, speedMode: .standard)
        let supersonic = try store.suggestions(originIATA: "LHR", targetMinutes: 240, speedMode: .supersonic)
        let standardDistance = standard.airports.map {
            Geodesy.distance(from: GeoCoordinate(latitude: 51.4706, longitude: -0.461941), to: $0.coordinate).kilometers
        }.reduce(0, +)
        let supersonicDistance = supersonic.airports.map {
            Geodesy.distance(from: GeoCoordinate(latitude: 51.4706, longitude: -0.461941), to: $0.coordinate).kilometers
        }.reduce(0, +)
        XCTAssertLessThan(standardDistance, supersonicDistance)
    }

    func testUnknownOriginThrows() throws {
        let store = try AirportStore.bundled()
        XCTAssertThrowsError(try store.suggestions(originIATA: "ZZZ", targetMinutes: 90, speedMode: .standard))
    }

    func testSuggestionOrderingIsDeterministic() throws {
        let store = try AirportStore.bundled()
        let first = try store.suggestions(originIATA: "DXB", targetMinutes: 300, speedMode: .standard)
        let second = try store.suggestions(originIATA: "DXB", targetMinutes: 300, speedMode: .standard)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.airports.map(\.iata), second.airports.map(\.iata))
    }
}
