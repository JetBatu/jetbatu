import XCTest

@testable import AviationCore

final class GreatCircleRouteTests: XCTestCase {
    private let tokyo = GeoCoordinate(latitude: 35.5523, longitude: 139.7798)
    private let losAngeles = GeoCoordinate(latitude: 33.9425, longitude: -118.408)
    private let sydney = GeoCoordinate(latitude: -33.9461, longitude: 151.1772)
    private let santiago = GeoCoordinate(latitude: -33.393, longitude: -70.7858)

    func testRouteProducesOneHundredAndTwentySteps() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        XCTAssertEqual(GreatCircleRoute.stepCount, 120)
        XCTAssertEqual(route.samples.count, GreatCircleRoute.stepCount + 1)
        XCTAssertEqual(route.samples.first?.fraction, 0)
        XCTAssertEqual(route.samples.last?.fraction, 1)
    }

    func testRouteStartsAndEndsOnTheRealCoordinates() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        XCTAssertEqual(route.coordinate(at: 0).latitude, tokyo.latitude, accuracy: 1e-6)
        XCTAssertEqual(route.coordinate(at: 0).longitude, tokyo.longitude, accuracy: 1e-6)
        XCTAssertEqual(route.coordinate(at: 1).latitude, losAngeles.latitude, accuracy: 1e-6)
        XCTAssertEqual(route.coordinate(at: 1).longitude, losAngeles.longitude, accuracy: 1e-6)
    }

    func testHanedaToLosAngelesSplitsAtTheAntimeridian() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        XCTAssertTrue(route.crossesAntimeridian)
        XCTAssertGreaterThanOrEqual(route.segments.count, 2)
        for pair in zip(route.segments, route.segments.dropFirst()) {
            let boundary = pair.0.samples.last?.coordinate.longitude ?? 0
            let nextStart = pair.1.samples.first?.coordinate.longitude ?? 0
            XCTAssertGreaterThan(abs(boundary), 170, "segment should end near the antimeridian")
            XCTAssertGreaterThan(abs(nextStart), 170, "next segment should start near the antimeridian")
        }
        let total = route.segments.reduce(0) { $0 + $1.samples.count }
        XCTAssertGreaterThanOrEqual(total, route.samples.count)
    }

    func testSydneyToSantiagoSplitsAtTheAntimeridian() {
        let route = GreatCircleRoute(origin: sydney, destination: santiago)
        XCTAssertTrue(route.crossesAntimeridian)
        XCTAssertGreaterThanOrEqual(route.segments.count, 2)
    }

    func testEuropeanPairDoesNotSplit() {
        let route = GreatCircleRoute(
            origin: GeoCoordinate(latitude: 51.4706, longitude: -0.461941),
            destination: GeoCoordinate(latitude: 48.3538, longitude: 11.7861)
        )
        XCTAssertFalse(route.crossesAntimeridian)
        XCTAssertEqual(route.segments.count, 1)
    }

    func testAltitudeFollowsThreePhaseCurve() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles, cruiseFeet: 38_000)
        XCTAssertEqual(route.altitudeFeet(at: 0), 0)
        XCTAssertEqual(route.altitudeFeet(at: GreatCircleRoute.climbFraction), 38_000)
        XCTAssertEqual(route.altitudeFeet(at: 0.5), 38_000)
        XCTAssertEqual(route.altitudeFeet(at: GreatCircleRoute.descentStartFraction), 38_000)
        XCTAssertEqual(route.altitudeFeet(at: 1), 0)
        XCTAssertLessThan(route.altitudeFeet(at: 0.06), 38_000)
        XCTAssertGreaterThan(route.altitudeFeet(at: 0.06), 0)
        XCTAssertLessThan(route.altitudeFeet(at: 0.92), 38_000)
        XCTAssertGreaterThan(route.altitudeFeet(at: 0.92), 0)
    }

    func testAltitudeIsMonotonicClimbThenCruiseThenDescent() {
        var previous = 0
        for step in 0...100 {
            let altitude = GreatCircleRoute.altitudeFeet(
                at: Double(step) / 100.0,
                cruiseFeet: 36_000
            )
            if Double(step) / 100.0 <= GreatCircleRoute.climbFraction {
                XCTAssertGreaterThanOrEqual(altitude, previous)
            }
            if Double(step) / 100.0 >= GreatCircleRoute.descentStartFraction {
                XCTAssertLessThanOrEqual(altitude, previous)
            }
            previous = altitude
        }
    }

    func testBearingPointsAlongThePath() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        let initial = route.bearing(at: 0)
        XCTAssertGreaterThan(initial, 0)
        XCTAssertLessThan(initial, 360)
        let midpoint = route.bearing(at: 0.5)
        XCTAssertGreaterThan(midpoint, 0)
        XCTAssertLessThan(midpoint, 360)
    }

    func testRouteLengthMatchesGeodesicDistance() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        let geodesic = Geodesy.distance(from: tokyo, to: losAngeles).kilometers
        XCTAssertEqual(route.totalKilometers, geodesic, accuracy: 1e-9)
        XCTAssertGreaterThan(route.totalKilometers, 8_000)
    }

    func testDegenerateRouteWithIdenticalEndpoints() {
        let route = GreatCircleRoute(origin: tokyo, destination: tokyo)
        XCTAssertEqual(route.samples.count, GreatCircleRoute.stepCount + 1)
        XCTAssertEqual(route.totalKilometers, 0, accuracy: 1e-9)
        XCTAssertFalse(route.crossesAntimeridian)
        for sample in route.samples {
            XCTAssertEqual(sample.coordinate.latitude, tokyo.latitude, accuracy: 1e-6)
        }
    }

    func testFractionIsClamped() {
        let route = GreatCircleRoute(origin: tokyo, destination: losAngeles)
        XCTAssertEqual(route.coordinate(at: -3).latitude, route.coordinate(at: 0).latitude, accuracy: 1e-9)
        XCTAssertEqual(route.coordinate(at: 9).latitude, route.coordinate(at: 1).latitude, accuracy: 1e-9)
    }
}
