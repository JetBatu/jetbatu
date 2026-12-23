import CoreData
import XCTest

@testable import CloudPersistence

final class ExportAndWipeTests: XCTestCase {
    private func seededLog() async throws -> (stack: PersistenceStack, log: FlightLog) {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        try await log.saveProfile(
            PilotProfileDTO(
                callsign: "Vector, \"One\"",
                homeBaseIATA: "LHR",
                themeName: "radarEmerald",
                coverIndex: 2,
                stampInkIndex: 1,
                aircraftIndex: 3,
                createdAt: Date(timeIntervalSince1970: 1_700_000_000),
                updatedAt: Date(timeIntervalSince1970: 1_700_000_100)
            )
        )
        try await log.replaceStudySubjects(["Swift", "Systems"])
        let startedAt = Date(timeIntervalSince1970: 1_700_000_500)
        try await log.recordSession(
            FlightSessionDTO(
                originIATA: "LHR",
                destinationIATA: "JFK",
                plannedMinutes: 445,
                elapsedSeconds: 2_400,
                startedAt: startedAt,
                landedAt: startedAt.addingTimeInterval(2_400),
                targetEndDate: startedAt.addingTimeInterval(26_700),
                speedMode: "standard",
                wasStrict: true,
                diversionCount: 1,
                createdAt: startedAt
            )
        )
        try await log.saveStamp(
            PassportStampDTO(
                stampSeed: 42,
                inkedAt: startedAt.addingTimeInterval(2_500),
                originIATA: "LHR",
                destinationIATA: "JFK"
            ),
            startedAt: startedAt
        )
        return (stack, log)
    }

    func testJSONExportRoundTrips() async throws {
        let (stack, log) = try await seededLog()
        let data = try await log.exportJSON(now: Date(timeIntervalSince1970: 1_800_000_000))
        let payload = try ExportCoding.decoder().decode(ExportPayload.self, from: data)

        XCTAssertEqual(payload.schemaVersion, 1)
        XCTAssertEqual(payload.storeMode, stack.mode)
        XCTAssertEqual(payload.counts.pilotProfile, 1)
        XCTAssertEqual(payload.counts.studySubject, 2)
        XCTAssertEqual(payload.counts.flightSession, 1)
        XCTAssertEqual(payload.counts.passportStamp, 1)
        XCTAssertEqual(payload.profile?.callsign, "Vector, \"One\"")
        XCTAssertEqual(payload.studySubjects.map(\.name), ["Swift", "Systems"])
        XCTAssertEqual(payload.flightSessions.first?.wasStrict, true)
        XCTAssertEqual(payload.passportStamps.first?.stampSeed, 42)
        XCTAssertEqual(payload.exportedAt.timeIntervalSince1970, 1_800_000_000, accuracy: 0.001)
    }

    func testJSONExportUsesSortedKeysAndISODates() async throws {
        let (_, log) = try await seededLog()
        let data = try await log.exportJSON()
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("\"counts\" :"), "pretty printed output expected")
        XCTAssertTrue(text.contains("2023-11-14T"), "dates must be ISO 8601")
        XCTAssertTrue(text.contains("\"flightSessions\""))
        XCTAssertTrue(text.contains("\"passportStamps\""))
        XCTAssertTrue(text.contains("\"schemaVersion\""))
        let countsIndex = try XCTUnwrap(text.range(of: "\"counts\""))
        let exportedIndex = try XCTUnwrap(text.range(of: "\"exportedAt\""))
        XCTAssertLessThan(countsIndex.lowerBound, exportedIndex.lowerBound, "keys must be sorted")
    }

    func testCSVExportHasOneFilePerEntity() async throws {
        let (_, log) = try await seededLog()
        let files = try await log.exportCSV()
        XCTAssertEqual(
            Set(files.keys),
            ["pilot-profile.csv", "study-subjects.csv", "flight-sessions.csv", "passport-stamps.csv"]
        )
        let profile = try XCTUnwrap(files["pilot-profile.csv"])
        XCTAssertTrue(profile.hasPrefix("callsign,homeBaseIATA,themeName,coverIndex,stampInkIndex,aircraftIndex,createdAt,updatedAt\n"))
        XCTAssertTrue(profile.contains("\"Vector, \"\"One\"\"\""), "commas and quotes must be escaped")
        XCTAssertEqual(profile.split(separator: "\n").count, 2)

        let sessions = try XCTUnwrap(files["flight-sessions.csv"])
        XCTAssertTrue(sessions.contains("LHR,JFK,445,2400,"))
        XCTAssertTrue(sessions.contains(",true,1,"))

        let stamps = try XCTUnwrap(files["passport-stamps.csv"])
        XCTAssertTrue(stamps.contains("42,"))
        XCTAssertTrue(stamps.contains("LHR,JFK"))

        for (name, content) in files {
            XCTAssertTrue(content.hasSuffix("\n"), "\(name) must end with a newline")
        }
    }

    func testCSVExportOfAnEmptyStoreStillWritesHeaders() async throws {
        let stack = try await PersistenceStack.make(configuration: .inMemory())
        let log = FlightLog(stack: stack)
        let files = try await log.exportCSV()
        XCTAssertEqual(files.count, 3, "no profile means no profile CSV")
        for content in files.values {
            XCTAssertEqual(content.split(separator: "\n").count, 1, "header row only")
        }
    }

    func testDeleteAllEmptiesEveryEntity() async throws {
        let (stack, log) = try await seededLog()
        let beforeWipe = try await log.entityCounts()
        XCTAssertEqual(beforeWipe.total, 5)

        let removed = try await log.deleteAll()
        XCTAssertEqual(removed.total, 5)
        let counts = try await log.entityCounts()
        XCTAssertTrue(counts.isEmpty)
        let profileAfterWipe = try await log.loadProfile()
        let stampsAfterWipe = try await log.stamps()
        let sessionsAfterWipe = try await log.sessions()
        XCTAssertNil(profileAfterWipe)
        XCTAssertTrue(stampsAfterWipe.isEmpty)
        XCTAssertTrue(sessionsAfterWipe.isEmpty)
        XCTAssertEqual(stack.mode, .localOnly)
    }

    func testDeleteAllIsIdempotent() async throws {
        let (_, log) = try await seededLog()
        _ = try await log.deleteAll()
        let second = try await log.deleteAll()
        XCTAssertEqual(second.total, 0)
    }

    func testDeleteAllOnSQLiteIsDurable() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("JetBatuTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("JetBatu.sqlite")

        func seedThenWipe() async throws {
            let stack = try await PersistenceStack.make(configuration: .sqlite(at: url))
            let log = FlightLog(stack: stack)
            try await log.saveProfile(.initial(callsign: "Wipe Pilot", homeBaseIATA: "HND"))
            let removed = try await log.deleteAll()
            XCTAssertEqual(removed.pilotProfile, 1)
        }
        try await seedThenWipe()

        let reopened = try await PersistenceStack.make(configuration: .sqlite(at: url))
        let log = FlightLog(stack: reopened)
        let profileAfterDurableWipe = try await log.loadProfile()
        let countsAfterDurableWipe = try await log.entityCounts()
        XCTAssertNil(profileAfterDurableWipe)
        XCTAssertTrue(countsAfterDurableWipe.isEmpty)
    }

    func testExportPayloadEquality() async throws {
        let (_, log) = try await seededLog()
        let first = try await log.exportPayload(now: Date(timeIntervalSince1970: 1_800_000_000))
        let second = try await log.exportPayload(now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(first, second)
    }

    func testStampSeedIsDeterministic() {
        let landedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let first = PassportStampDTO.seed(from: "LHR-JFK", landedAt: landedAt)
        let second = PassportStampDTO.seed(from: "LHR-JFK", landedAt: landedAt)
        XCTAssertEqual(first, second)
        XCTAssertNotEqual(first, PassportStampDTO.seed(from: "LHR-HND", landedAt: landedAt))
        XCTAssertNotEqual(first, PassportStampDTO.seed(from: "LHR-JFK", landedAt: landedAt.addingTimeInterval(60)))
    }
}
