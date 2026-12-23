import Foundation
import XCTest

@testable import SharedFlightState

final class ActiveFlightSnapshotTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    func testRemainingProgressAndElapsedFollowTheTargetEndDate() {
        let snapshot = ActiveFlightSnapshot(
            originIATA: "ist",
            destinationIATA: "vie",
            plannedMinutes: 90,
            startedAt: base,
            targetEndDate: base.addingTimeInterval(5_400)
        )
        XCTAssertEqual(snapshot.originIATA, "IST")
        XCTAssertEqual(snapshot.routeLabel, "IST ✈ VIE")
        XCTAssertEqual(snapshot.plannedSeconds, 5_400)
        XCTAssertEqual(snapshot.remainingSeconds(now: base), 5_400)
        XCTAssertEqual(snapshot.remainingSeconds(now: base.addingTimeInterval(3_600)), 1_800)
        XCTAssertEqual(snapshot.elapsedSeconds(now: base.addingTimeInterval(3_600)), 3_600)
        XCTAssertEqual(snapshot.remainingMinutes(now: base.addingTimeInterval(3_600)), 30)
        XCTAssertEqual(snapshot.progress(now: base.addingTimeInterval(2_700)), 0.5, accuracy: 1e-9)
        XCTAssertEqual(snapshot.remainingSeconds(now: base.addingTimeInterval(9_999)), 0)
        XCTAssertEqual(snapshot.progress(now: base.addingTimeInterval(9_999)), 1, accuracy: 1e-9)
    }

    func testPauseFreezesRemainingAndResumeRebuildsTheTargetDate() {
        let snapshot = ActiveFlightSnapshot(
            originIATA: "LHR",
            destinationIATA: "JFK",
            plannedMinutes: 60,
            startedAt: base,
            targetEndDate: base.addingTimeInterval(3_600)
        )
        let paused = snapshot.paused(now: base.addingTimeInterval(600))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.pausedRemainingSeconds, 3_000)
        XCTAssertEqual(paused.remainingSeconds(now: base.addingTimeInterval(9_999)), 3_000)
        XCTAssertFalse(paused.progress(now: base) < 0)

        let resumedAt = base.addingTimeInterval(1_200)
        let resumed = paused.resumed(now: resumedAt)
        XCTAssertFalse(resumed.isPaused)
        XCTAssertEqual(resumed.pausedRemainingSeconds, 0)
        XCTAssertEqual(resumed.remainingSeconds(now: resumedAt), 3_000)
        XCTAssertEqual(resumed.targetEndDate.timeIntervalSince1970, resumedAt.timeIntervalSince1970 + 3_000)
    }

    func testTransitioningOnlyMovesWhenThePauseStateChanges() {
        let snapshot = ActiveFlightSnapshot(
            originIATA: "IST",
            destinationIATA: "VIE",
            plannedMinutes: 30,
            startedAt: base,
            targetEndDate: base.addingTimeInterval(1_800)
        )
        let unchanged = snapshot.transitioning(toPaused: false, now: base.addingTimeInterval(60))
        XCTAssertEqual(unchanged, snapshot)

        let paused = snapshot.transitioning(toPaused: true, now: base.addingTimeInterval(600))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.pausedRemainingSeconds, 1_200)

        let stillPaused = paused.transitioning(toPaused: true, now: base.addingTimeInterval(900))
        XCTAssertEqual(stillPaused, paused)

        let resumedAt = base.addingTimeInterval(1_800)
        let resumed = paused.transitioning(toPaused: false, now: resumedAt)
        XCTAssertFalse(resumed.isPaused)
        XCTAssertEqual(resumed.remainingSeconds(now: resumedAt), 1_200)
    }

    func testLongHaulDetectionMatchesTheEightHourCap() {
        XCTAssertEqual(ActiveFlightWindow.liveActivityMaximumSeconds, 28_800)
        XCTAssertFalse(
            ActiveFlightWindow.exceedsLiveActivityCap(plannedSeconds: 28_800)
        )
        XCTAssertTrue(ActiveFlightWindow.exceedsLiveActivityCap(plannedSeconds: 28_801))
        XCTAssertEqual(ActiveFlightWindow.liveActivityWindow(plannedSeconds: 27_000), 27_000)
        XCTAssertEqual(ActiveFlightWindow.liveActivityWindow(plannedSeconds: 40_000), 28_800)
        XCTAssertEqual(ActiveFlightWindow.liveActivityWindow(plannedSeconds: -1), 0)
        XCTAssertEqual(
            ActiveFlightWindow.refreshDate(startedAt: base).timeIntervalSince1970,
            base.timeIntervalSince1970 + 28_800
        )

        let longHaul = ActiveFlightSnapshot(
            originIATA: "HND",
            destinationIATA: "LAX",
            plannedMinutes: 600,
            startedAt: base,
            targetEndDate: base.addingTimeInterval(36_000)
        )
        XCTAssertTrue(longHaul.requiresLongHaulBanner)
        XCTAssertEqual(longHaul.liveActivityWindowSeconds, 28_800)

        let shortHaul = ActiveFlightSnapshot(
            originIATA: "LHR",
            destinationIATA: "CDG",
            plannedMinutes: 90,
            startedAt: base,
            targetEndDate: base.addingTimeInterval(5_400)
        )
        XCTAssertFalse(shortHaul.requiresLongHaulBanner)
    }

    func testSnapshotRoundTripsThroughCodable() throws {
        let snapshot = ActiveFlightSnapshot.sample(now: base)
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(ActiveFlightSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.id, snapshot.id)
    }
}

final class ActiveFlightAppGroupStoreTests: XCTestCase {
    private let suiteName = "jetbatu.tests.sharedflightstate"

    private var store: ActiveFlightAppGroupStore {
        ActiveFlightAppGroupStore(suiteName: suiteName)
    }

    override func tearDown() {
        store.clear()
        super.tearDown()
    }

    func testSaveLoadAndClearRoundTrip() {
        XCTAssertNil(store.load())
        let snapshot = ActiveFlightSnapshot.sample()
        store.save(snapshot)
        XCTAssertEqual(store.load(), snapshot)
        store.clear()
        XCTAssertNil(store.load())
    }

    func testLatestWriteWins() {
        var snapshot = ActiveFlightSnapshot.sample()
        store.save(snapshot)
        snapshot.isPaused = true
        snapshot.pausedRemainingSeconds = 120
        store.save(snapshot)
        XCTAssertEqual(store.load()?.isPaused, true)
        XCTAssertEqual(store.load()?.pausedRemainingSeconds, 120)
    }

    func testStoreReportsWhetherTheSuiteResolved() {
        let resolved = store.resolvesSharedSuite
        XCTAssertEqual(resolved, store.resolvesSharedSuite)
        store.save(ActiveFlightSnapshot.sample())
        XCTAssertNotNil(store.load())
    }
}
