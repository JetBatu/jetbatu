import XCTest

@testable import AviationCore

final class GeodesyTests: XCTestCase {
    private let heathrow = GeoCoordinate(latitude: 51.4706, longitude: -0.461941)
    private let kennedy = GeoCoordinate(latitude: 40.6398, longitude: -73.7789)
    private let sydney = GeoCoordinate(latitude: -33.9461, longitude: 151.1772)
    private let losAngeles = GeoCoordinate(latitude: 33.9425, longitude: -118.408)
    private let zurich = GeoCoordinate(latitude: 47.4647, longitude: 8.54917)

    func testVincentyMatchesTransatlanticReference() {
        let distance = Geodesy.distance(from: heathrow, to: kennedy)
        XCTAssertEqual(distance.method, .vincenty)
        XCTAssertGreaterThan(distance.kilometers, 5_540)
        XCTAssertLessThan(distance.kilometers, 5_575)
    }

    func testVincentyMatchesTranspacificReference() {
        let distance = Geodesy.distance(from: sydney, to: losAngeles)
        XCTAssertEqual(distance.method, .vincenty)
        XCTAssertGreaterThan(distance.kilometers, 12_030)
        XCTAssertLessThan(distance.kilometers, 12_080)
    }

    func testDistanceIsSymmetric() {
        let forward = Geodesy.distance(from: heathrow, to: losAngeles).kilometers
        let backward = Geodesy.distance(from: losAngeles, to: heathrow).kilometers
        XCTAssertEqual(forward, backward, accuracy: 1e-9)
    }

    func testIdenticalCoordinatesAreZero() {
        XCTAssertEqual(Geodesy.distance(from: zurich, to: zurich).kilometers, 0, accuracy: 1e-12)
    }

    func testShortDistanceIsAccurate() {
        let terminalOne = GeoCoordinate(latitude: 47.4581, longitude: 8.5555)
        let distance = Geodesy.distance(from: zurich, to: terminalOne).kilometers
        XCTAssertGreaterThan(distance, 0.5)
        XCTAssertLessThan(distance, 2.0)
    }

    func testAntipodalPairFallsBackToHaversine() {
        let origin = GeoCoordinate(latitude: 12.34, longitude: 56.78)
        let antipode = GeoCoordinate(latitude: -12.34, longitude: 56.78 - 180)
        XCTAssertNil(Geodesy.vincentyKilometers(from: origin, to: antipode))
        let distance = Geodesy.distance(from: origin, to: antipode)
        XCTAssertEqual(distance.method, .haversine)
        XCTAssertGreaterThan(distance.kilometers, 19_000)
        XCTAssertLessThan(distance.kilometers, 20_100)
    }

    func testHaversineIsWithinOnePercentOfVincenty() {
        let vincenty = Geodesy.distance(from: heathrow, to: kennedy).kilometers
        let haversine = Geodesy.haversineKilometers(from: heathrow, to: kennedy)
        XCTAssertEqual(haversine, vincenty, accuracy: vincenty * 0.01)
    }

    func testInitialBearingIsCardinal() {
        let west = GeoCoordinate(latitude: 0, longitude: 0)
        let east = GeoCoordinate(latitude: 0, longitude: 10)
        XCTAssertEqual(Geodesy.bearingDegrees(from: west, to: east), 90, accuracy: 0.01)
        XCTAssertEqual(Geodesy.bearingDegrees(from: east, to: west), 270, accuracy: 0.01)
    }

    func testInvalidCoordinatesAreRejected() {
        XCTAssertFalse(GeoCoordinate(latitude: 91, longitude: 0).isValid)
        XCTAssertFalse(GeoCoordinate(latitude: 0, longitude: 181).isValid)
        XCTAssertTrue(GeoCoordinate(latitude: 0, longitude: 180).isValid)
        let distance = Geodesy.distance(from: GeoCoordinate(latitude: 200, longitude: 0), to: zurich)
        XCTAssertEqual(distance.kilometers, 0)
    }

    func testLongitudeNormalisation() {
        XCTAssertEqual(GeoCoordinate.normalize(longitude: 190), -170, accuracy: 1e-12)
        XCTAssertEqual(GeoCoordinate.normalize(longitude: -190), 170, accuracy: 1e-12)
        XCTAssertEqual(GeoCoordinate.normalize(longitude: 180), 180, accuracy: 1e-12)
        XCTAssertEqual(GeoCoordinate(latitude: 10, longitude: 540).normalizedLongitude, 180, accuracy: 1e-9)
    }

    func testAntimeridianDetection() {
        let nearEast = GeoCoordinate(latitude: 0, longitude: 179.9)
        let nearWest = GeoCoordinate(latitude: 0, longitude: -179.9)
        XCTAssertTrue(GeoCoordinate.crossesAntimeridian(nearEast, nearWest))
        XCTAssertFalse(GeoCoordinate.crossesAntimeridian(nearEast, GeoCoordinate(latitude: 0, longitude: 170)))
    }

    func testWGS84ConstantsMatchThePublishedEllipsoid() {
        XCTAssertEqual(Geodesy.wgs84Flattening, 1 / 298.257223563, accuracy: 1e-15)
        XCTAssertEqual(Geodesy.wgs84SemiMinorAxisMeters, 6_356_752.314245, accuracy: 1e-6)
    }
}
