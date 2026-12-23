import XCTest

@testable import AviationCore

final class FlightDurationTests: XCTestCase {
    private let heathrow = GeoCoordinate(latitude: 51.4706, longitude: -0.461941)
    private let kennedy = GeoCoordinate(latitude: 40.6398, longitude: -73.7789)
    private let sydney = GeoCoordinate(latitude: -33.9461, longitude: 151.1772)
    private let losAngeles = GeoCoordinate(latitude: 33.9425, longitude: -118.408)

    func testRoutingFactorIsAppliedBeforeDuration() {
        let greatCircle = Geodesy.distance(from: heathrow, to: kennedy).kilometers
        let routed = FlightDurationCalculator.routedKilometers(greatCircleKilometers: greatCircle)
        XCTAssertEqual(routed, greatCircle * 1.04, accuracy: 1e-9)
        XCTAssertEqual(FlightDurationCalculator.airwayRoutingFactor, 1.04, accuracy: 1e-12)
    }

    func testRawMinutesUseTheTwoLegSpeedModel() {
        XCTAssertEqual(FlightDurationCalculator.rawMinutes(routedKilometers: 0), 20, accuracy: 1e-12)
        XCTAssertEqual(FlightDurationCalculator.rawMinutes(routedKilometers: 550), 70.5844155844, accuracy: 1e-6)
        XCTAssertEqual(FlightDurationCalculator.rawMinutes(routedKilometers: 300), 52.727272727, accuracy: 1e-6)
        XCTAssertEqual(FlightDurationCalculator.rawMinutes(routedKilometers: 1_000), 102.727272727, accuracy: 1e-6)
    }

    func testRawMinutesIgnoreNegativeDistance() {
        XCTAssertEqual(FlightDurationCalculator.rawMinutes(routedKilometers: -50), 20, accuracy: 1e-12)
        XCTAssertEqual(FlightDurationCalculator.routedKilometers(greatCircleKilometers: -10), 0, accuracy: 1e-12)
    }

    func testRoundingToFiveMinuteSteps() {
        XCTAssertEqual(FlightDurationCalculator.baseRoundedMinutes(rawMinutes: 71.2), 70)
        XCTAssertEqual(FlightDurationCalculator.baseRoundedMinutes(rawMinutes: 72.6), 75)
        XCTAssertEqual(FlightDurationCalculator.baseRoundedMinutes(rawMinutes: 20), 20)
        XCTAssertEqual(FlightDurationCalculator.baseRoundedMinutes(rawMinutes: 0), 0)
    }

    func testStandardClampIs25Minutes() {
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 5, speedMode: .standard), 25)
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 10, speedMode: .standard), 25)
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 30, speedMode: .standard), 30)
    }

    func testSupersonicHalvesAndClampsAt15() {
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 30, speedMode: .supersonic), 15)
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 60, speedMode: .supersonic), 30)
        XCTAssertEqual(FlightDurationCalculator.finalMinutes(baseRoundedMinutes: 605, speedMode: .supersonic), 305)
    }

    func testSupersonicNeverChangesTheClockRateOnlyThePlan() {
        let standard = FlightDurationCalculator.plan(from: heathrow, to: kennedy, speedMode: .standard)
        let supersonic = FlightDurationCalculator.plan(from: heathrow, to: kennedy, speedMode: .supersonic)
        XCTAssertEqual(standard.greatCircleKilometers, supersonic.greatCircleKilometers, accuracy: 1e-9)
        XCTAssertEqual(standard.baseRoundedMinutes, supersonic.baseRoundedMinutes)
        XCTAssertLessThan(supersonic.minutes, standard.minutes)
        XCTAssertEqual(supersonic.duration, .seconds(supersonic.minutes * 60))
    }

    func testPlanExposesEveryPipelineStageForATransatlanticRoute() {
        let plan = FlightDurationCalculator.plan(from: heathrow, to: kennedy, speedMode: .standard)
        XCTAssertEqual(plan.geodesicMethod, .vincenty)
        XCTAssertEqual(plan.routedKilometers, plan.greatCircleKilometers * 1.04, accuracy: 1e-9)
        XCTAssertEqual(
            plan.rawMinutes,
            20 + min(plan.routedKilometers, 300) / 550 * 60
                + max(0, plan.routedKilometers - 300) / 840 * 60,
            accuracy: 1e-9
        )
        XCTAssertEqual(plan.baseRoundedMinutes % 5, 0)
        XCTAssertEqual(plan.minutes, plan.baseRoundedMinutes)
        XCTAssertGreaterThan(plan.minutes, 420)
        XCTAssertLessThan(plan.minutes, 470)
    }

    func testLongHaulUsesTheFasterCruiseLeg() {
        let firstLeg = FlightDurationCalculator.rawMinutes(routedKilometers: 300)
            - FlightDurationCalculator.rawMinutes(routedKilometers: 0)
        let secondLeg = FlightDurationCalculator.rawMinutes(routedKilometers: 600)
            - FlightDurationCalculator.rawMinutes(routedKilometers: 300)
        XCTAssertEqual(firstLeg, 300 / 550 * 60, accuracy: 1e-9)
        XCTAssertEqual(secondLeg, 300 / 840 * 60, accuracy: 1e-9)
        XCTAssertLessThan(secondLeg, firstLeg)
    }

    func testEveryPlanEndsOnAFiveMinuteBoundary() {
        for latitude in stride(from: -60.0, through: 60.0, by: 15.0) {
            for longitude in stride(from: -170.0, through: 170.0, by: 35.0) {
                let destination = GeoCoordinate(latitude: latitude, longitude: longitude)
                let plan = FlightDurationCalculator.plan(from: heathrow, to: destination, speedMode: .standard)
                XCTAssertEqual(plan.minutes % 5, 0, "\(latitude),\(longitude)")
                XCTAssertGreaterThanOrEqual(plan.minutes, 25)
            }
        }
    }

    func testSpeedModeIdentity() {
        XCTAssertEqual(SpeedMode.standard.durationMultiplier, 1.0, accuracy: 1e-12)
        XCTAssertEqual(SpeedMode.supersonic.durationMultiplier, 0.5, accuracy: 1e-12)
        XCTAssertEqual(SpeedMode.standard.minimumMinutes, 25)
        XCTAssertEqual(SpeedMode.supersonic.minimumMinutes, 15)
        XCTAssertEqual(SpeedMode.allCases.count, 2)
    }
}
