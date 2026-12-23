import Foundation

public enum EntityName {
    public static let pilotProfile = "CDPilotProfile"
    public static let studySubject = "CDStudySubject"
    public static let flightSession = "CDFlightSession"
    public static let passportStamp = "CDPassportStamp"

    public static let all = [pilotProfile, studySubject, flightSession, passportStamp]
    public static let deletionOrder = [passportStamp, flightSession, studySubject, pilotProfile]
}

public enum PilotProfileAttribute {
    public static let callsign = "callsign"
    public static let homeBaseIATA = "homeBaseIATA"
    public static let themeName = "themeName"
    public static let coverIndex = "coverIndex"
    public static let stampInkIndex = "stampInkIndex"
    public static let aircraftIndex = "aircraftIndex"
    public static let createdAt = "createdAt"
    public static let updatedAt = "updatedAt"
    public static let studySubjects = "studySubjects"
    public static let flightSessions = "flightSessions"
}

public enum StudySubjectAttribute {
    public static let name = "name"
    public static let sortIndex = "sortIndex"
    public static let createdAt = "createdAt"
    public static let pilotProfile = "pilotProfile"
    public static let flightSessions = "flightSessions"
}

public enum FlightSessionAttribute {
    public static let originIATA = "originIATA"
    public static let destinationIATA = "destinationIATA"
    public static let plannedMinutes = "plannedMinutes"
    public static let elapsedSeconds = "elapsedSeconds"
    public static let startedAt = "startedAt"
    public static let landedAt = "landedAt"
    public static let targetEndDate = "targetEndDate"
    public static let speedMode = "speedMode"
    public static let wasStrict = "wasStrict"
    public static let diversionCount = "diversionCount"
    public static let createdAt = "createdAt"
    public static let pilotProfile = "pilotProfile"
    public static let studySubject = "studySubject"
    public static let passportStamp = "passportStamp"
}

public enum PassportStampAttribute {
    public static let stampSeed = "stampSeed"
    public static let inkedAt = "inkedAt"
    public static let originIATA = "originIATA"
    public static let destinationIATA = "destinationIATA"
    public static let flightSession = "flightSession"
}

public enum CloudKitField {
    public static let prefix = "CD_"

    public static func fieldName(for modelName: String) -> String {
        prefix + modelName
    }

    public static func modelName(forFieldName field: String) -> String? {
        guard field.hasPrefix(prefix) else { return nil }
        let trimmed = String(field.dropFirst(prefix.count))
        return trimmed.isEmpty ? nil : trimmed
    }
}
