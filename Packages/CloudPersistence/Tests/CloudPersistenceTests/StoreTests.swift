import CoreData
import XCTest

@testable import CloudPersistence

final class StoreTests: XCTestCase {
    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("JetBatuTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testInMemoryLocalOnlyStackLoads() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        XCTAssertEqual(stack.mode, .localOnly)
        XCTAssertFalse(stack.fellBackToLocalOnly)
        XCTAssertEqual(stack.container.persistentStoreCoordinator.persistentStores.count, 1)
        XCTAssertEqual(
            stack.container.persistentStoreCoordinator.persistentStores.first?.type,
            NSPersistentStore.StoreType.inMemory.rawValue
        )
    }

    func testProfileRoundTrips() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        let initiallyEmpty = try await log.loadProfile()
        XCTAssertNil(initiallyEmpty)

        let profile = PilotProfileDTO.initial(callsign: "Vector One", homeBaseIATA: "LHR")
        try await log.saveProfile(profile)
        let loaded = try await log.loadProfile()
        XCTAssertEqual(loaded?.callsign, "Vector One")
        XCTAssertEqual(loaded?.homeBaseIATA, "LHR")
        XCTAssertEqual(loaded?.themeName, "systemAuto")
        XCTAssertEqual(loaded?.coverIndex, 0)
    }

    func testSavingAProfileTwiceUpdatesRatherThanDuplicates() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        var profile = PilotProfileDTO.initial(callsign: "Vector One", homeBaseIATA: "LHR")
        try await log.saveProfile(profile)
        profile.callsign = "Vector Two"
        profile.themeName = "oledCockpit"
        profile.coverIndex = 3
        try await log.saveProfile(profile)
        let counts = try await log.entityCounts()
        XCTAssertEqual(counts.pilotProfile, 1)
        let updated = try await log.loadProfile()
        XCTAssertEqual(updated?.callsign, "Vector Two")
        XCTAssertEqual(updated?.themeName, "oledCockpit")
        XCTAssertEqual(updated?.coverIndex, 3)
    }

    func testStudySubjectsAreReplacedAndOrdered() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        try await log.saveProfile(.initial(callsign: "Vector", homeBaseIATA: "LHR"))
        let inserted = try await log.replaceStudySubjects(["Swift", "Systems", "Writing"])
        XCTAssertEqual(inserted.map(\.sortIndex), [0, 1, 2])
        let loaded = try await log.studySubjects()
        XCTAssertEqual(loaded.map(\.name), ["Swift", "Systems", "Writing"])

        let replaced = try await log.replaceStudySubjects(["Deep Work", "  "])
        XCTAssertEqual(replaced.count, 1, "blank names must be dropped")
        let afterReplace = try await log.studySubjects()
        XCTAssertEqual(afterReplace.count, 1)
    }

    func testSessionLifecycleRecordsAndCompletes() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        try await log.saveProfile(.initial(callsign: "Vector", homeBaseIATA: "LHR"))

        let startedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let session = FlightSessionDTO(
            originIATA: "LHR",
            destinationIATA: "JFK",
            plannedMinutes: 445,
            elapsedSeconds: 0,
            startedAt: startedAt,
            landedAt: nil,
            targetEndDate: startedAt.addingTimeInterval(445 * 60),
            speedMode: "standard",
            wasStrict: false,
            diversionCount: 0,
            createdAt: startedAt
        )
        try await log.recordSession(session)

        let open = try await log.openSession()
        XCTAssertEqual(open?.destinationIATA, "JFK")
        XCTAssertEqual(open?.plannedMinutes, 445)
        XCTAssertFalse(open?.isComplete ?? true)

        let completion = try await log.completeSession(
            startedAt: startedAt,
            landedAt: startedAt.addingTimeInterval(2_400),
            elapsedSeconds: 2_400
        )
        XCTAssertEqual(completion.elapsedSeconds, 2_400)
        XCTAssertTrue(completion.isComplete)
        let stillOpen = try await log.openSession()
        XCTAssertNil(stillOpen)
        let allSessions = try await log.sessions()
        XCTAssertEqual(allSessions.count, 1)
    }

    func testCompletingAnUnknownSessionThrows() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        let when = Date(timeIntervalSince1970: 1_600_000_000)
        do {
            _ = try await log.completeSession(startedAt: when, landedAt: when, elapsedSeconds: 1)
            XCTFail("expected sessionMissing")
        } catch let error as FlightLogError {
            XCTAssertEqual(error, .sessionMissing(when))
        }
    }

    func testStampAttachesToItsSession() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        try await log.saveProfile(.initial(callsign: "Vector", homeBaseIATA: "LHR"))
        let startedAt = Date(timeIntervalSince1970: 1_700_000_500)
        try await log.recordSession(
            FlightSessionDTO(
                originIATA: "LHR",
                destinationIATA: "HND",
                plannedMinutes: 720,
                elapsedSeconds: 0,
                startedAt: startedAt,
                landedAt: nil,
                targetEndDate: startedAt.addingTimeInterval(720 * 60),
                speedMode: "standard",
                wasStrict: false,
                diversionCount: 0,
                createdAt: startedAt
            )
        )
        let seed = PassportStampDTO.seed(from: "LHR-HND", landedAt: startedAt)
        let stamp = PassportStampDTO(
            stampSeed: seed,
            inkedAt: startedAt.addingTimeInterval(3_600),
            originIATA: "LHR",
            destinationIATA: "HND"
        )
        try await log.saveStamp(stamp, startedAt: startedAt)

        let stamps = try await log.stamps()
        XCTAssertEqual(stamps.count, 1)
        XCTAssertEqual(stamps.first?.stampSeed, seed)
        let stampCounts = try await log.entityCounts()
        XCTAssertEqual(stampCounts.passportStamp, 1)

        try await log.saveStamp(stamp, startedAt: startedAt)
        let afterRestamp = try await log.stamps()
        XCTAssertEqual(afterRestamp.count, 1, "re-stamping must not duplicate")
    }

    func testSQLiteStorePersistsAcrossReloads() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu.sqlite")
        do {
            let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
            let log = FlightLog(stack: stack)
            try await log.saveProfile(.initial(callsign: "Persistent Pilot", homeBaseIATA: "ZRH"))
            try await log.recordSession(
                FlightSessionDTO(
                    originIATA: "ZRH",
                    destinationIATA: "LIS",
                    plannedMinutes: 165,
                    elapsedSeconds: 0,
                    startedAt: Date(timeIntervalSince1970: 1_700_100_000),
                    landedAt: nil,
                    targetEndDate: Date(timeIntervalSince1970: 1_700_109_900),
                    speedMode: "standard",
                    wasStrict: false,
                    diversionCount: 0,
                    createdAt: Date(timeIntervalSince1970: 1_700_100_000)
                )
            )
            try stack.destroyStore()
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))

        let reloaded = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let log = FlightLog(stack: reloaded)
        let afterDestroy = try await log.loadProfile()
        XCTAssertNil(afterDestroy)
        let destroyedCounts = try await log.entityCounts()
        XCTAssertEqual(destroyedCounts.flightSession, 0)
    }

    func testSQLiteStoreSurvivesProcessLikeReopen() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu.sqlite")
        func writeOnce() async throws {
            let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
            try await FlightLog(stack: stack).saveProfile(.initial(callsign: "Reopen Pilot", homeBaseIATA: "CPH"))
        }
        try await writeOnce()

        let second = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let profile = try await FlightLog(stack: second).loadProfile()
        XCTAssertEqual(profile?.callsign, "Reopen Pilot")
        XCTAssertEqual(profile?.homeBaseIATA, "CPH")
    }

    func testLocalOnlyModeIgnoresTheEnvironmentOverrideForCloudKit() {
        XCTAssertFalse(
            CloudEntitlementProbe.isCloudKitAvailable(
                environment: [CloudEntitlementProbe.environmentOverrideKey: "1"],
                informationDictionary: [CloudEntitlementProbe.containerInfoKey: PersistenceConfiguration.containerIdentifier]
            )
        )
        XCTAssertEqual(
            CloudEntitlementProbe.resolvedMode(
                environment: [CloudEntitlementProbe.environmentOverrideKey: "1"],
                informationDictionary: [:]
            ),
            .localOnly
        )
    }

    func testCloudKitIsUnavailableWithoutADeclaredContainer() {
        XCTAssertFalse(
            CloudEntitlementProbe.isCloudKitAvailable(environment: [:], informationDictionary: [:])
        )
    }
}
