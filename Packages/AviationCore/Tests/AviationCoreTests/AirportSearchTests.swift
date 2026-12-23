import XCTest

@testable import AviationCore

final class AirportSearchTests: XCTestCase {
    func testIATALookupIsCaseInsensitive() throws {
        let store = try AirportStore.bundled()
        let upper = try XCTUnwrap(store.airport(withIATA: "LHR"))
        let lower = try XCTUnwrap(store.airport(withIATA: "lhr"))
        XCTAssertEqual(upper, lower)
    }

    func testExactIATARanksFirst() throws {
        let store = try AirportStore.bundled()
        let matches = store.searchMatches("lhr", limit: 5)
        XCTAssertEqual(matches.first?.airport.iata, "LHR")
        XCTAssertEqual(matches.first?.rank, 0)
    }

    func testDiacriticInsensitiveCitySearch() throws {
        let store = try AirportStore.bundled()
        let plain = store.search("zurich", limit: 10).map(\.iata)
        XCTAssertTrue(plain.contains("ZRH"), "search for 'zurich' returned \(plain)")
        let native = store.search("zürich", limit: 10).map(\.iata)
        XCTAssertEqual(Set(plain).intersection(Set(native)).contains("ZRH"), true)
    }

    func testDiacriticInsensitiveAirportNameSearch() throws {
        let store = try AirportStore.bundled()
        XCTAssertTrue(store.search("sao paulo", limit: 10).map(\.iata).contains("GRU"))
    }

    func testCityPrefixSearchFindsCopenhagen() throws {
        let store = try AirportStore.bundled()
        let results = store.search("copenhagen", limit: 10).map(\.iata)
        XCTAssertTrue(results.contains("CPH"), "\(results)")
    }

    func testNameContainsSearchFindsAirportByName() throws {
        let store = try AirportStore.bundled()
        let results = store.search("heathrow", limit: 10).map(\.iata)
        XCTAssertTrue(results.contains("LHR"), "\(results)")
    }

    func testICAOLookup() throws {
        let store = try AirportStore.bundled()
        let matches = store.searchMatches("egll", limit: 5)
        XCTAssertEqual(matches.first?.airport.iata, "LHR")
        XCTAssertEqual(matches.first?.rank, 1)
    }

    func testEmptyAndWhitespaceQueriesReturnNothing() throws {
        let store = try AirportStore.bundled()
        XCTAssertTrue(store.search("").isEmpty)
        XCTAssertTrue(store.search("   ").isEmpty)
        XCTAssertTrue(store.search("lhr", limit: 0).isEmpty)
    }

    func testSearchResultsAreDeterministicAndRespectLimit() throws {
        let store = try AirportStore.bundled()
        let first = store.search("international", limit: 25).map(\.iata)
        let second = store.search("international", limit: 25).map(\.iata)
        XCTAssertEqual(first, second)
        XCTAssertLessThanOrEqual(first.count, 25)
        XCTAssertGreaterThan(first.count, 1)
    }

    func testRankOrderingIsNonDecreasing() throws {
        let store = try AirportStore.bundled()
        let matches = store.searchMatches("san", limit: 30)
        XCTAssertGreaterThan(matches.count, 1)
        for pair in zip(matches, matches.dropFirst()) {
            XCTAssertLessThanOrEqual(pair.0.rank, pair.1.rank)
        }
    }

    func testUnknownQueryReturnsNoMatches() throws {
        let store = try AirportStore.bundled()
        XCTAssertTrue(store.search("qqqqzzz").isEmpty)
    }

    func testSearchPerformanceBudget() throws {
        let store = try AirportStore.bundled()
        let queries = ["l", "lo", "lon", "lond", "london", "zur", "zurich", "tokyo", "sao", "new york", "je"]
        var durations: [Double] = []
        let clock = ContinuousClock()
        for _ in 0..<20 {
            for query in queries {
                let start = clock.now
                _ = store.search(query, limit: 20)
                let elapsed = start.duration(to: clock.now)
                durations.append(
                    Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
                )
            }
        }
        durations.sort()
        let index = Int(Double(durations.count - 1) * 0.95)
        let p95 = durations[index]
        #if DEBUG
        let budget = 0.020
        #else
        let budget = 0.001
        #endif
        print(
            String(
                format: "search p95 %.4f ms (budget %.1f ms, %d samples)",
                p95 * 1000,
                budget * 1000,
                durations.count
            )
        )
        XCTAssertLessThan(p95, budget, "search p95 was \(p95 * 1000) ms")
    }
}
