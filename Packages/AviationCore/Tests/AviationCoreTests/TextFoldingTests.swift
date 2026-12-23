import XCTest

@testable import AviationCore

final class TextFoldingTests: XCTestCase {
    func testLowercasesAndStripsDiacritics() {
        XCTAssertEqual(TextFolding.fold("Zürich"), "zurich")
        XCTAssertEqual(TextFolding.fold("São Paulo"), "sao paulo")
        XCTAssertEqual(TextFolding.fold("Málaga"), "malaga")
        XCTAssertEqual(TextFolding.fold("Reykjavík"), "reykjavik")
        XCTAssertEqual(TextFolding.fold("Gdańsk"), "gdansk")
        XCTAssertEqual(TextFolding.fold("Tromsø"), "tromso")
    }

    func testExpandsLigaturesAndSpecialLetters() {
        XCTAssertEqual(TextFolding.fold("Straße"), "strasse")
        XCTAssertEqual(TextFolding.fold("Ærø"), "aero")
        XCTAssertEqual(TextFolding.fold("Œuvre"), "oeuvre")
    }

    func testPlainASCIIIsUnchanged() {
        XCTAssertEqual(TextFolding.fold("London Heathrow"), "london heathrow")
        XCTAssertEqual(TextFolding.fold("lhr"), "lhr")
        XCTAssertEqual(TextFolding.fold(""), "")
    }

    func testFoldingIsIdempotent() {
        let once = TextFolding.fold("Zürich São Paulo")
        XCTAssertEqual(TextFolding.fold(once), once)
    }

    func testWordSplitting() {
        XCTAssertEqual(TextFolding.words(in: "john f kennedy international"), ["john", "f", "kennedy", "international"])
        XCTAssertEqual(TextFolding.words(in: "  "), [])
        XCTAssertEqual(TextFolding.words(in: "sao-paulo/guarulhos"), ["sao", "paulo", "guarulhos"])
    }

    func testCountryCatalogIsCompleteAndConsistent() {
        XCTAssertGreaterThanOrEqual(CountryCatalog.knownCodes.count, 190)
        for code in CountryCatalog.knownCodes {
            let name = CountryCatalog.name(for: code)
            XCTAssertNotNil(name, code)
            XCTAssertFalse((name ?? "").isEmpty, code)
            XCTAssertNotEqual(name, code, "\(code) must resolve to a human country name")
            XCTAssertNotNil(CountryCatalog.continent(for: code), code)
        }
    }

    func testCountryCatalogLookupIsCaseInsensitive() {
        XCTAssertEqual(CountryCatalog.name(for: "ch"), "Switzerland")
        XCTAssertEqual(CountryCatalog.continent(for: "ch"), .europe)
        XCTAssertEqual(CountryCatalog.continent(for: "BR"), .southAmerica)
        XCTAssertEqual(CountryCatalog.continent(for: "ZZ"), nil)
    }

    func testRegionEnumIsClosedAndStable() {
        XCTAssertEqual(AirportRegion.allCases.count, 6)
        for region in AirportRegion.allCases {
            XCTAssertEqual(AirportRegion(rawValue: region.rawValue), region)
        }
        XCTAssertNil(AirportRegion(rawValue: "atlantis"))
    }

    func testDistanceUnitConversion() {
        XCTAssertEqual(DistanceUnit.kilometers.convert(kilometers: 100), 100, accuracy: 1e-9)
        XCTAssertEqual(DistanceUnit.miles.convert(kilometers: 1.609344), 1, accuracy: 1e-9)
        XCTAssertEqual(DistanceUnit.kilometers.shortSymbol, "km")
        XCTAssertEqual(DistanceUnit.miles.shortSymbol, "mi")
        XCTAssertEqual(DistanceUnit.allCases.count, 2)
    }

    func testAltitudeIsAlwaysFeet() {
        XCTAssertEqual(Altitude.feet(fromMeters: 1_000), 3_281)
        XCTAssertEqual(Altitude.meters(fromFeet: Altitude.feet(fromMeters: 1_000)), 1_000, accuracy: 0.05)
        XCTAssertEqual(Altitude.feetSuffix, "ft")
        XCTAssertTrue(Altitude.format(feet: 36_000).hasSuffix("ft"))
    }

    func testClockFormatting() {
        XCTAssertEqual(FlightFormatting.minutesToClock(90), "1:30")
        XCTAssertEqual(FlightFormatting.minutesToClock(0), "0:00")
        XCTAssertEqual(FlightFormatting.minutesToClock(-5), "0:00")
        XCTAssertEqual(FlightFormatting.durationToClock(.seconds(3_725)), "62:05")
    }
}
