import Foundation

public struct PilotProfileDTO: Codable, Equatable, Sendable {
    public var callsign: String
    public var homeBaseIATA: String
    public var themeName: String
    public var coverIndex: Int
    public var stampInkIndex: Int
    public var aircraftIndex: Int
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        callsign: String,
        homeBaseIATA: String,
        themeName: String,
        coverIndex: Int,
        stampInkIndex: Int,
        aircraftIndex: Int,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.callsign = callsign
        self.homeBaseIATA = homeBaseIATA
        self.themeName = themeName
        self.coverIndex = coverIndex
        self.stampInkIndex = stampInkIndex
        self.aircraftIndex = aircraftIndex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func initial(callsign: String, homeBaseIATA: String, now: Date = Date()) -> PilotProfileDTO {
        PilotProfileDTO(
            callsign: callsign,
            homeBaseIATA: homeBaseIATA,
            themeName: "systemAuto",
            coverIndex: 0,
            stampInkIndex: 0,
            aircraftIndex: 0,
            createdAt: now,
            updatedAt: now
        )
    }
}

public struct StudySubjectDTO: Codable, Equatable, Sendable {
    public var name: String
    public var sortIndex: Int
    public var createdAt: Date

    public init(name: String, sortIndex: Int, createdAt: Date) {
        self.name = name
        self.sortIndex = sortIndex
        self.createdAt = createdAt
    }
}

public struct FlightSessionDTO: Codable, Equatable, Sendable {
    public var originIATA: String
    public var destinationIATA: String
    public var plannedMinutes: Int
    public var elapsedSeconds: Int
    public var startedAt: Date
    public var landedAt: Date?
    public var targetEndDate: Date
    public var speedMode: String
    public var wasStrict: Bool
    public var diversionCount: Int
    public var createdAt: Date

    public init(
        originIATA: String,
        destinationIATA: String,
        plannedMinutes: Int,
        elapsedSeconds: Int,
        startedAt: Date,
        landedAt: Date?,
        targetEndDate: Date,
        speedMode: String,
        wasStrict: Bool,
        diversionCount: Int,
        createdAt: Date
    ) {
        self.originIATA = originIATA
        self.destinationIATA = destinationIATA
        self.plannedMinutes = plannedMinutes
        self.elapsedSeconds = elapsedSeconds
        self.startedAt = startedAt
        self.landedAt = landedAt
        self.targetEndDate = targetEndDate
        self.speedMode = speedMode
        self.wasStrict = wasStrict
        self.diversionCount = diversionCount
        self.createdAt = createdAt
    }

    public var plannedSeconds: Int {
        max(0, plannedMinutes) * 60
    }

    public var isComplete: Bool {
        landedAt != nil
    }
}

public struct PassportStampDTO: Codable, Equatable, Sendable {
    public var stampSeed: Int64
    public var inkedAt: Date
    public var originIATA: String
    public var destinationIATA: String

    public init(stampSeed: Int64, inkedAt: Date, originIATA: String, destinationIATA: String) {
        self.stampSeed = stampSeed
        self.inkedAt = inkedAt
        self.originIATA = originIATA
        self.destinationIATA = destinationIATA
    }

    public static func seed(from route: String, landedAt: Date) -> Int64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in route.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        hash ^= UInt64(bitPattern: Int64(landedAt.timeIntervalSince1970.rounded()))
        hash = hash &* 0x0000_0100_0000_01b3
        return Int64(bitPattern: hash)
    }
}

public struct EntityCounts: Codable, Equatable, Sendable {
    public var pilotProfile: Int
    public var studySubject: Int
    public var flightSession: Int
    public var passportStamp: Int

    public init(pilotProfile: Int = 0, studySubject: Int = 0, flightSession: Int = 0, passportStamp: Int = 0) {
        self.pilotProfile = pilotProfile
        self.studySubject = studySubject
        self.flightSession = flightSession
        self.passportStamp = passportStamp
    }

    public var total: Int {
        pilotProfile + studySubject + flightSession + passportStamp
    }

    public var isEmpty: Bool {
        total == 0
    }
}

public struct ExportPayload: Codable, Equatable, Sendable {
    public static let schemaVersion = 1

    public var schemaVersion: Int
    public var exportedAt: Date
    public var storeMode: StoreMode
    public var counts: EntityCounts
    public var profile: PilotProfileDTO?
    public var studySubjects: [StudySubjectDTO]
    public var flightSessions: [FlightSessionDTO]
    public var passportStamps: [PassportStampDTO]

    public init(
        exportedAt: Date,
        storeMode: StoreMode,
        counts: EntityCounts,
        profile: PilotProfileDTO?,
        studySubjects: [StudySubjectDTO],
        flightSessions: [FlightSessionDTO],
        passportStamps: [PassportStampDTO]
    ) {
        self.schemaVersion = ExportPayload.schemaVersion
        self.exportedAt = exportedAt
        self.storeMode = storeMode
        self.counts = counts
        self.profile = profile
        self.studySubjects = studySubjects
        self.flightSessions = flightSessions
        self.passportStamps = passportStamps
    }
}

public enum ExportCoding {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public static func csvEscape(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") else { return value }
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    public static func iso8601(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }
}
