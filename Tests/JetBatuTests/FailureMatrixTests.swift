import AviationCore
import CloudPersistence
import Foundation
import SharedFlightState
import SwiftUI
import XCTest
@testable import JetBatu

@MainActor
final class FailureMatrixTests: XCTestCase {
    private static let reportName = "g14-failure-matrix.json"

    private func record(
        _ name: String,
        _ passed: Bool,
        _ detail: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = try? ArtifactWriter.appendRecords(
            [["name": name, "passed": passed, "detail": detail]],
            key: "cases",
            identity: "name",
            name: Self.reportName
        )
        XCTAssertTrue(passed, "\(name): \(detail)", file: file, line: line)
    }

    func testSignedOutICloudFallsBackToLocalOnly() async throws {
        let unavailable = CloudEntitlementProbe.isCloudKitAvailable(
            environment: [CloudEntitlementProbe.environmentOverrideKey: "1"]
        )
        record("icloud-unavailable-detected", !unavailable, "JETBATU_LOCAL_ONLY=1 reports CloudKit unavailable")
        record(
            "hosted-test-mode-is-local-only",
            AppEnvironment.resolvedStoreMode(environment: ["XCTestConfigurationFilePath": "/tmp/x.xctestconfiguration"])
                == .localOnly,
            "a hosted test launch never touches an entitlement-less CloudKit container"
        )

        let configuration = try PersistenceConfiguration.applicationDefault(mode: .localOnly)
        let stack = try await PersistenceStack.make(configuration: configuration)
        record("local-only-store-opened", stack.mode == .localOnly, "stack mode \(stack.mode)")
        record(
            "local-only-no-fallback-flag",
            stack.fellBackToLocalOnly == false,
            "explicit local mode is not reported as a fallback"
        )

        let log = FlightLog(stack: stack)
        let now = Date()
        let session = FlightSessionDTO(
            originIATA: "LHR",
            destinationIATA: "JFK",
            plannedMinutes: 45,
            elapsedSeconds: 0,
            startedAt: now,
            landedAt: nil,
            targetEndDate: now.addingTimeInterval(2_700),
            speedMode: "standard",
            wasStrict: false,
            diversionCount: 0,
            createdAt: now
        )
        _ = try await log.recordSession(session)
        let sessions = try await log.sessions()
        record("local-only-writes-work", sessions.count == 1, "signed-out writes land locally")
    }

    func testQuotaAndSyncErrorsSurfaceWithoutCrashing() async throws {
        let quotaError = NSError(
            domain: "CKErrorDomain",
            code: 25,
            userInfo: [NSLocalizedDescriptionKey: "The iCloud storage quota has been exceeded."]
        )
        let described = AppEnvironment.describe(quotaError)
        record("quota-error-describes", !described.isEmpty, "described as: \(described)")
        record(
            "quota-error-not-silent",
            described.contains("quota") || described.contains("iCloud") || described.contains("exceeded"),
            "the message names the cause"
        )

        let environment = try await EnvironmentFixture.makeLocalOnlyEnvironment()
        await environment.completeOnboarding()
        let destination = try XCTUnwrap(environment.suggestions?.airports.first)
        environment.chooseDestination(destination)
        await environment.board()
        await environment.land(elapsedSeconds: 600)
        environment.beginStamping()
        _ = try await environment.flightLog?.deleteAll()

        await environment.stamp()
        record(
            "sync-failure-surfaces-message",
            environment.message != nil,
            "message: \(environment.message ?? "nil")"
        )
        record(
            "sync-failure-keeps-session",
            environment.landedSession != nil,
            "the landed session survives a failed stamp save"
        )
    }

    func testOfflineSearchRoutesAndSynthesisStillWork() async throws {
        let environment = try await EnvironmentFixture.makeLocalOnlyEnvironment()
        await environment.completeOnboarding()

        let results = environment.searchAirports("lon")
        record("offline-search", !results.isEmpty, "\(results.count) airports found with no network")
        record("offline-suggestions", (environment.suggestions?.airports.count ?? 0) >= 6, "six routes suggested")

        let store = try AirportStore.bundled()
        let origin = try XCTUnwrap(store.airport(withIATA: "LHR"))
        let destination = try XCTUnwrap(store.airport(withIATA: "JFK"))
        let route = GreatCircleRoute(origin: origin.coordinate, destination: destination.coordinate)
        record("offline-route-samples", route.samples.count == 121, "\(route.samples.count) samples")
        record("offline-distance", route.totalKilometers > 5_000, "distance \(route.totalKilometers) km")
    }

    func testNotificationDeniedStillCompletesAFlight() async throws {
        let environment = try await EnvironmentFixture.makeLocalOnlyEnvironment()
        await environment.completeOnboarding()
        environment.skipArrivalAlerts()
        record("alerts-disabled", !environment.arrivalAlertsEnabled, "alerts stay off after denial")

        let destination = try XCTUnwrap(environment.suggestions?.airports.first)
        environment.chooseDestination(destination)
        await environment.board()
        record("boarding-without-alerts", environment.activeSession != nil, "session started with no permission")
        await environment.land(elapsedSeconds: 900)
        record("landing-without-alerts", environment.landedSession != nil, "landing completes without permission")
        environment.beginStamping()
        await environment.stamp()
        record("stamp-without-alerts", environment.stage == .logbook, "logbook reached")
    }

    func testMidFlightTerminationRecoversFromPersistedState() async throws {
        let storeURL = EnvironmentFixture.temporaryStoreURL()
        let first = try await EnvironmentFixture.makeLocalOnlyEnvironment(storeURL: storeURL)
        await first.completeOnboarding()
        let destination = try XCTUnwrap(first.suggestions?.airports.first)
        first.chooseDestination(destination)
        await first.board()
        let startedAt = try XCTUnwrap(first.activeSession?.startedAt)
        let targetEnd = try XCTUnwrap(first.activeSession?.targetEndDate)

        let second = try await EnvironmentFixture.makeLocalOnlyEnvironment(storeURL: storeURL)
        let recovered = try XCTUnwrap(second.activeSession, "openSession restores the in-flight session")
        record("recovery-stage", second.stage == .cockpit, "stage restored to cockpit")
        record("recovery-session-identity", recovered.startedAt == startedAt, "same start instant")
        record("recovery-target-date", recovered.targetEndDate == targetEnd, "same target end date")
        let remaining = Int(recovered.targetEndDate.timeIntervalSince(Date()))
        record("recovery-remaining", remaining > 0 && remaining <= 5_400, "remaining \(remaining) s")
    }

    func testClockJumpReconciliation() throws {
        let engine = FlightTimerEngine(plannedMinutes: 30)
        let now = Date()
        var running = engine
        running.start()
        let forwardJump = running.reconcile(targetEndDate: now.addingTimeInterval(-60), now: now)
        record("clock-jump-detected", forwardJump.clockJumped, "a 30 min jump is detected")
        record("clock-jump-arrives", forwardJump.hasArrived, "the flight is considered arrived")
        record("clock-jump-remaining-zero", forwardJump.remaining <= .zero, "remaining is zero after the jump")

        var backward = engine
        backward.start()
        let backwardJump = backward.reconcile(targetEndDate: now.addingTimeInterval(3_600), now: now)
        record("clock-jump-backwards-detected", backwardJump.clockJumped, "a backwards jump is detected")
        record("clock-jump-backwards-running", !backwardJump.hasArrived, "the flight keeps running")

        let snapshot = ActiveFlightSnapshot(
            originIATA: "IST",
            destinationIATA: "VIE",
            plannedMinutes: 30,
            startedAt: now.addingTimeInterval(-3_600),
            targetEndDate: now.addingTimeInterval(-600)
        )
        record("snapshot-wall-clock-floor", snapshot.remainingSeconds(now: now) == 0, "wall clock never goes negative")
    }

    func testLandingSurvivesStampFailureWithLocalRetry() async throws {
        let environment = try await EnvironmentFixture.makeLocalOnlyEnvironment()
        await environment.completeOnboarding()
        let destination = try XCTUnwrap(environment.suggestions?.airports.first)
        environment.chooseDestination(destination)
        await environment.board()
        await environment.land(elapsedSeconds: 900)

        let landed = try XCTUnwrap(environment.landedSession)
        _ = try await environment.flightLog?.deleteAll()
        await environment.stamp()
        record("partial-failure-message", environment.message != nil, "user is told the stamp failed")
        record("partial-failure-session-kept", environment.landedSession == landed, "session retained for retry")
        record("partial-failure-stage", environment.stage == .landing, "still on the landing debrief")

        environment.skipStamp()
        record("retry-path-exits", environment.stage == .logbook, "skipping reaches the logbook without a crash")
    }
}
