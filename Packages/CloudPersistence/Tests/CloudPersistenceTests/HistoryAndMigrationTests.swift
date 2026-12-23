import CoreData
import XCTest

@testable import CloudPersistence

final class HistoryAndMigrationTests: XCTestCase {
    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("JetBatuTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testHistoryTrackingIsEnabledOnSQLiteStores() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu.sqlite")
        let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
        XCTAssertTrue(stack.historyTrackingEnabled, "NSPersistentHistoryTrackingKey must be on for SQLite")
        XCTAssertTrue(stack.remoteChangeNotificationsEnabled)
    }

    func testHistoryTrackingIsNotRequestedForInMemoryStores() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory(enableHistoryTracking: false))
        XCTAssertFalse(stack.historyTrackingEnabled)
    }

    func testPersistentHistoryRecordsEveryTransaction() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu.sqlite")
        let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let log = FlightLog(stack: stack)
        let epoch = Date(timeIntervalSince1970: 0)

        let before = try await log.historyTransactionCount(after: epoch)
        try await log.saveProfile(.initial(callsign: "History Pilot", homeBaseIATA: "OSL"))
        try await log.replaceStudySubjects(["Swift"])
        let after = try await log.historyTransactionCount(after: epoch)

        XCTAssertGreaterThan(after, before, "persistent history must record the writes")
        XCTAssertGreaterThanOrEqual(after, 2)

        let changed = try await log.historyTransactionCount(after: Date())
        XCTAssertEqual(changed, 0, "no transactions exist after now")
    }

    func testPersistentHistorySurvivesACloseAndReopen() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu.sqlite")
        let epoch = Date(timeIntervalSince1970: 0)

        func writeOnce() async throws -> Int {
            let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
            let log = FlightLog(stack: stack)
            try await log.saveProfile(.initial(callsign: "History Pilot", homeBaseIATA: "ARN"))
            return try await log.historyTransactionCount(after: epoch)
        }
        let firstCount = try await writeOnce()
        XCTAssertGreaterThan(firstCount, 0)

        let reopened = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let persisted = try await FlightLog(stack: reopened).historyTransactionCount(after: epoch)
        XCTAssertGreaterThanOrEqual(persisted, firstCount, "history must be durable on disk")
    }

    func testLightweightMigrationFromTheLegacyModelKeepsExistingRows() async throws {
        let directory = try makeTemporaryDirectory()
        let url = directory.appendingPathComponent("JetBatu-legacy.sqlite")

        let legacyModel = HistoryAndMigrationTests.makeLegacyModel()
        let legacyContainer = NSPersistentContainer(name: "JetBatuLegacy", managedObjectModel: legacyModel)
        let description = NSPersistentStoreDescription(url: url)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        legacyContainer.persistentStoreDescriptions = [description]

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            legacyContainer.loadPersistentStores { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }

        let legacyContext = legacyContainer.newBackgroundContext()
        try await legacyContext.perform {
            let profile = NSEntityDescription.insertNewObject(
                forEntityName: EntityName.pilotProfile,
                into: legacyContext
            )
            profile.setValue("Legacy Pilot", forKey: PilotProfileAttribute.callsign)
            let session = NSEntityDescription.insertNewObject(
                forEntityName: EntityName.flightSession,
                into: legacyContext
            )
            session.setValue("LHR", forKey: FlightSessionAttribute.originIATA)
            session.setValue("CDG", forKey: FlightSessionAttribute.destinationIATA)
            session.setValue(Int32(90), forKey: FlightSessionAttribute.plannedMinutes)
            session.setValue(Date(timeIntervalSince1970: 1_600_000_000), forKey: FlightSessionAttribute.startedAt)
            try legacyContext.save()
        }

        for store in legacyContainer.persistentStoreCoordinator.persistentStores {
            try legacyContainer.persistentStoreCoordinator.remove(store)
        }

        let migrated = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let log = FlightLog(stack: migrated)
        let profile = try await log.loadProfile()
        XCTAssertEqual(profile?.callsign, "Legacy Pilot", "lightweight migration must preserve data")
        XCTAssertEqual(profile?.themeName, "systemAuto", "new attributes take their default values")
        let sessions = try await log.sessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.originIATA, "LHR")
        XCTAssertEqual(sessions.first?.diversionCount, 0)
    }

    static func makeLegacyModel() -> NSManagedObjectModel {
        let epoch = Date(timeIntervalSince1970: 0)
        let profile = ManagedObjectModelFactory.makeEntity(EntityName.pilotProfile)
        profile.properties = [
            ManagedObjectModelFactory.attribute(PilotProfileAttribute.callsign, .stringAttributeType, default: "")
        ]
        let subject = ManagedObjectModelFactory.makeEntity(EntityName.studySubject)
        subject.properties = [
            ManagedObjectModelFactory.attribute(StudySubjectAttribute.name, .stringAttributeType, default: "")
        ]
        let session = ManagedObjectModelFactory.makeEntity(EntityName.flightSession)
        session.properties = [
            ManagedObjectModelFactory.attribute(FlightSessionAttribute.originIATA, .stringAttributeType, default: ""),
            ManagedObjectModelFactory.attribute(FlightSessionAttribute.destinationIATA, .stringAttributeType, default: ""),
            ManagedObjectModelFactory.attribute(FlightSessionAttribute.plannedMinutes, .integer32AttributeType, default: Int32(0)),
            ManagedObjectModelFactory.attribute(FlightSessionAttribute.startedAt, .dateAttributeType, default: epoch),
        ]
        let stamp = ManagedObjectModelFactory.makeEntity(EntityName.passportStamp)
        stamp.properties = [
            ManagedObjectModelFactory.attribute(PassportStampAttribute.inkedAt, .dateAttributeType, default: epoch)
        ]
        let model = NSManagedObjectModel()
        model.entities = [profile, subject, session, stamp]
        model.versionIdentifiers = ["0.9.0"]
        return model
    }
}
