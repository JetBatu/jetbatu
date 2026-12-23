import XCTest

@testable import AviationCore

final class AirportDatasetTests: XCTestCase {
    private static var cachedStore: AirportStore?

    static func store() throws -> AirportStore {
        if let cachedStore { return cachedStore }
        let store = try AirportStore.bundled()
        cachedStore = store
        return store
    }

    func testBundledDatasetLoads() throws {
        let store = try AirportDatasetTests.store()
        XCTAssertGreaterThanOrEqual(store.airports.count, 650)
        XCTAssertEqual(store.dataset.count, store.airports.count)
        XCTAssertEqual(store.dataset.schemaVersion, 1)
        XCTAssertTrue(store.dataset.source.contains("OurAirports"))
        XCTAssertTrue(store.dataset.attribution.contains("public domain"))
    }

    func testEveryAirportDecodesIntoTheClosedRegionEnum() throws {
        let store = try AirportDatasetTests.store()
        for airport in store.airports {
            XCTAssertFalse(airport.iata.isEmpty)
            XCTAssertEqual(airport.iata.count, 3)
            XCTAssertEqual(airport.iata, airport.iata.uppercased())
            XCTAssertFalse(airport.name.isEmpty)
            XCTAssertEqual(airport.countryCode.count, 2)
            XCTAssertTrue(AirportRegion.allCases.contains(airport.region))
            XCTAssertTrue(airport.coordinate.isValid, airport.iata)
            XCTAssertTrue((-2_000...20_000).contains(airport.elevationFt), airport.iata)
        }
    }

    func testNoDuplicateIATACodes() throws {
        let store = try AirportDatasetTests.store()
        let codes = store.airports.map(\.iata)
        XCTAssertEqual(Set(codes).count, codes.count)
    }

    func testRegionalMinimums() throws {
        let store = try AirportDatasetTests.store()
        let counts = store.dataset.regionSummary
        XCTAssertGreaterThanOrEqual(counts[.africa] ?? 0, 90, "AF")
        XCTAssertGreaterThanOrEqual(counts[.asia] ?? 0, 120, "AS")
        XCTAssertGreaterThanOrEqual(counts[.europe] ?? 0, 140, "EU")
        XCTAssertGreaterThanOrEqual(counts[.northAmerica] ?? 0, 115, "NA")
        XCTAssertGreaterThanOrEqual(counts[.southAmerica] ?? 0, 70, "SA")
        XCTAssertGreaterThanOrEqual(counts[.oceania] ?? 0, 50, "OC")
    }

    func testExpeditionOutpostsArePresent() throws {
        let store = try AirportDatasetTests.store()
        let outposts = [
            "LYR", "USH", "GOH", "IPC", "GPS", "PBH", "ZQN",
            "PPT", "NAN", "MRU", "SEZ", "SID", "ANC", "HNL",
        ]
        for outpost in outposts {
            XCTAssertNotNil(store.airport(withIATA: outpost), outpost)
        }
    }

    func testMegahubsArePresentWithRealCoordinates() throws {
        let store = try AirportDatasetTests.store()
        for code in ["LHR", "JFK", "DXB", "HND", "SYD", "GRU", "JNB", "DEL"] {
            let airport = try XCTUnwrap(store.airport(withIATA: code))
            XCTAssertTrue(airport.coordinate.isValid, code)
            XCTAssertFalse(airport.name.isEmpty, code)
        }
        let heathrow = try XCTUnwrap(store.airport(withIATA: "LHR"))
        XCTAssertEqual(heathrow.coordinate.latitude, 51.4706, accuracy: 0.01)
        XCTAssertEqual(heathrow.coordinate.longitude, -0.461941, accuracy: 0.01)
    }

    func testContinentDerivesFromCountryCodeAndMatchesTheStoredBucket() throws {
        let store = try AirportDatasetTests.store()
        for airport in store.airports {
            XCTAssertNotNil(CountryCatalog.continent(for: airport.countryCode), airport.iata)
            XCTAssertEqual(airport.continent, airport.region, airport.iata)
            XCTAssertFalse(airport.countryName.isEmpty, airport.iata)
            XCTAssertNotEqual(airport.countryName, airport.countryCode, "country name must resolve: \(airport.iata)")
        }
    }

    func testFlagEmojiIsDerivedFromCountryCode() throws {
        let store = try AirportDatasetTests.store()
        let japan = try XCTUnwrap(store.airport(withIATA: "HND"))
        XCTAssertEqual(japan.flagEmoji, "🇯🇵")
        let brazil = try XCTUnwrap(store.airport(withIATA: "GRU"))
        XCTAssertEqual(brazil.flagEmoji, "🇧🇷")
        XCTAssertEqual(Airport.flagEmoji(for: "CH"), "🇨🇭")
        XCTAssertEqual(Airport.flagEmoji(for: ""), "")
        XCTAssertEqual(Airport.flagEmoji(for: "CHE"), "")
        XCTAssertEqual(Airport.flagEmoji(for: "12"), "")
    }

    func testDiacriticsArePreservedFromSourceData() throws {
        let store = try AirportDatasetTests.store()
        let zurich = try XCTUnwrap(store.airport(withIATA: "ZRH"))
        XCTAssertTrue(zurich.city == "Zürich" || zurich.name.contains("ü"), zurich.name)
        let saoPaulo = try XCTUnwrap(store.airport(withIATA: "GRU"))
        XCTAssertTrue(saoPaulo.city.contains("ã") || saoPaulo.name.contains("ã"), saoPaulo.name)
    }

    func testUnknownAirportThrows() throws {
        let store = try AirportDatasetTests.store()
        XCTAssertNil(store.airport(withIATA: "ZZZ"))
        XCTAssertThrowsError(try store.requireAirport(withIATA: "ZZZ")) { error in
            XCTAssertEqual(error as? AirportStoreError, .unknownAirport("ZZZ"))
        }
    }

    func testDecodingRejectsGarbage() {
        XCTAssertThrowsError(try AirportStore.decode(Data("not json".utf8))) { error in
            XCTAssertEqual(error as? AirportStoreError, .unreadableDataset)
        }
        XCTAssertThrowsError(try AirportStore.decode(Data("{}".utf8)))
    }

    func testDecodeRejectsEmptyDataset() throws {
        let store = try AirportDatasetTests.store()
        let empty = AirportDataset(
            schemaVersion: store.dataset.schemaVersion,
            source: store.dataset.source,
            attribution: store.dataset.attribution,
            generatedBy: store.dataset.generatedBy,
            count: 0,
            regionCounts: [:],
            airports: []
        )
        let data = try JSONEncoder().encode(empty)
        XCTAssertThrowsError(try AirportStore.decode(data)) { error in
            XCTAssertEqual(error as? AirportStoreError, .emptyDataset)
        }
    }
}
