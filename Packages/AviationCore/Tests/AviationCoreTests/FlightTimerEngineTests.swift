import XCTest

@testable import AviationCore

final class FlightTimerEngineTests: XCTestCase {
    private let clock = ContinuousClock()

    func testInitialStateIsIdle() {
        let engine = FlightTimerEngine(plannedMinutes: 60, clock: clock)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.plannedDuration, .seconds(3_600))
        XCTAssertEqual(engine.plannedMinutes, 60)
        XCTAssertEqual(engine.remaining(), engine.plannedDuration)
    }

    func testRunningAdvancesWithTheContinuousClock() {
        var engine = FlightTimerEngine(plannedMinutes: 50, clock: clock)
        let start = clock.now
        engine.start(at: start)
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.elapsed(at: start.advanced(by: .seconds(600))), .seconds(600))
        XCTAssertEqual(engine.remaining(at: start.advanced(by: .seconds(600))), .seconds(2_400))
    }

    func testPauseFreezesRemainingTime() {
        var engine = FlightTimerEngine(plannedMinutes: 50, clock: clock)
        let start = clock.now
        engine.start(at: start)
        let pauseAt = start.advanced(by: .seconds(600))
        engine.pause(at: pauseAt)
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.remaining(at: pauseAt), .seconds(2_400))
        XCTAssertEqual(engine.remaining(at: pauseAt.advanced(by: .seconds(1_200))), .seconds(2_400))
    }

    func testResumeContinuesFromThePausedRemainder() {
        var engine = FlightTimerEngine(plannedMinutes: 50, clock: clock)
        let start = clock.now
        engine.start(at: start)
        engine.pause(at: start.advanced(by: .seconds(600)))
        let resumeAt = start.advanced(by: .seconds(1_800))
        engine.resume(at: resumeAt)
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.elapsed(at: resumeAt), .seconds(600))
        XCTAssertEqual(engine.remaining(at: resumeAt.advanced(by: .seconds(300))), .seconds(2_100))
    }

    func testElapsedIsClampedToThePlan() {
        var engine = FlightTimerEngine(plannedMinutes: 30, clock: clock)
        let start = clock.now
        engine.start(at: start)
        XCTAssertEqual(engine.elapsed(at: start.advanced(by: .seconds(99_999))), .seconds(1_800))
        XCTAssertEqual(engine.remaining(at: start.advanced(by: .seconds(99_999))), .zero)
        XCTAssertEqual(engine.progress(at: start.advanced(by: .seconds(99_999))), 1.0, accuracy: 1e-9)
    }

    func testProgressIsHalfwayAtHalfThePlan() {
        var engine = FlightTimerEngine(plannedMinutes: 40, clock: clock)
        let start = clock.now
        engine.start(at: start)
        XCTAssertEqual(engine.progress(at: start.advanced(by: .seconds(1_200))), 0.5, accuracy: 1e-9)
    }

    func testArrivalIsReportedWhenThePlanIsExhausted() {
        var engine = FlightTimerEngine(plannedMinutes: 25, clock: clock)
        let start = clock.now
        engine.start(at: start)
        XCTAssertFalse(engine.hasArrived(at: start.advanced(by: .seconds(1_499))))
        XCTAssertTrue(engine.hasArrived(at: start.advanced(by: .seconds(1_500))))
    }

    func testLandingSetsTerminalState() {
        var engine = FlightTimerEngine(plannedMinutes: 45, clock: clock)
        let start = clock.now
        engine.start(at: start)
        engine.land(at: start.advanced(by: .seconds(300)))
        XCTAssertEqual(engine.state, .landed)
        XCTAssertEqual(engine.remaining(at: start.advanced(by: .seconds(600))), .zero)
        engine.resume(at: start.advanced(by: .seconds(900)))
        XCTAssertEqual(engine.state, .landed, "a landed flight cannot resume")
    }

    func testStartIsIdempotentWhileRunning() {
        var engine = FlightTimerEngine(plannedMinutes: 30, clock: clock)
        let start = clock.now
        engine.start(at: start)
        engine.start(at: start.advanced(by: .seconds(120)))
        XCTAssertEqual(engine.elapsed(at: start.advanced(by: .seconds(120))), .seconds(120))
    }

    func testReconcileAcceptsAgreeingClocks() {
        var engine = FlightTimerEngine(plannedMinutes: 60, clock: clock)
        let start = clock.now
        engine.start(at: start)
        let wallStart = Date(timeIntervalSince1970: 1_700_000_000)
        let target = FlightTimerEngine.targetEndDate(startedAt: wallStart, plannedMinutes: 60)
        let reconciliation = engine.reconcile(targetEndDate: target, now: wallStart)
        XCTAssertFalse(reconciliation.clockJumped)
        XCTAssertEqual(reconciliation.remaining, .seconds(3_600))
        XCTAssertFalse(reconciliation.hasArrived)
    }

    func testReconcileDetectsAForwardClockJumpAndTrustsWallClock() {
        var engine = FlightTimerEngine(plannedMinutes: 60, clock: clock)
        engine.start()
        let wallStart = Date(timeIntervalSince1970: 1_700_000_000)
        let target = FlightTimerEngine.targetEndDate(startedAt: wallStart, plannedMinutes: 60)
        let reconciliation = engine.reconcile(targetEndDate: target, now: wallStart.addingTimeInterval(3_000))
        XCTAssertTrue(reconciliation.clockJumped)
        XCTAssertEqual(reconciliation.remaining, .seconds(600))
        XCTAssertFalse(reconciliation.hasArrived)
        XCTAssertEqual(engine.state, .running)
    }

    func testReconcileAfterRebootPastTheTargetEndDateLands() {
        var engine = FlightTimerEngine(plannedMinutes: 45, clock: clock)
        engine.start()
        let wallStart = Date(timeIntervalSince1970: 1_700_000_000)
        let target = FlightTimerEngine.targetEndDate(startedAt: wallStart, plannedMinutes: 45)
        let reconciliation = engine.reconcile(targetEndDate: target, now: wallStart.addingTimeInterval(4_000))
        XCTAssertTrue(reconciliation.hasArrived)
        XCTAssertEqual(reconciliation.remaining, .zero)
        XCTAssertEqual(engine.state, .landed)
    }

    func testReconcileWindowMatchesThePlanExactly() {
        let wallStart = Date(timeIntervalSince1970: 1_700_000_000)
        let target = FlightTimerEngine.targetEndDate(startedAt: wallStart, plannedMinutes: 90)
        XCTAssertEqual(target.timeIntervalSince(wallStart), 5_400, accuracy: 1e-9)
    }

    func testTimerDriftStaysBelowOneSecondAcrossAMultiHourRun() {
        var engine = FlightTimerEngine(plannedMinutes: 600, clock: clock)
        let start = clock.now
        engine.start(at: start)
        var elapsedSeconds = 0
        for _ in 0..<600 {
            elapsedSeconds += 36
            let instant = start.advanced(by: .seconds(elapsedSeconds))
            engine.pause(at: instant)
            engine.resume(at: instant)
        }
        let finalInstant = start.advanced(by: .seconds(elapsedSeconds))
        let remainingSeconds = engine.remaining(at: finalInstant).components.seconds
        let expected = 36_000 - Int64(elapsedSeconds)
        XCTAssertLessThanOrEqual(abs(remainingSeconds - expected), 1)
    }
}
