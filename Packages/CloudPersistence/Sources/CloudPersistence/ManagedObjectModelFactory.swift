import CoreData
import Foundation

public enum ManagedObjectModelFactory {
    public static let versionIdentifier = "1.0.0"
    public static let modelName = "JetBatu"

    public static func makeModel(versionIdentifier: String = versionIdentifier) -> NSManagedObjectModel {
        let profile = makeEntity(EntityName.pilotProfile)
        let subject = makeEntity(EntityName.studySubject)
        let session = makeEntity(EntityName.flightSession)
        let stamp = makeEntity(EntityName.passportStamp)

        let epoch = Date(timeIntervalSince1970: 0)

        profile.properties = [
            attribute(PilotProfileAttribute.callsign, .stringAttributeType, default: ""),
            attribute(PilotProfileAttribute.homeBaseIATA, .stringAttributeType, default: ""),
            attribute(PilotProfileAttribute.themeName, .stringAttributeType, default: "systemAuto"),
            attribute(PilotProfileAttribute.coverIndex, .integer32AttributeType, default: Int32(0)),
            attribute(PilotProfileAttribute.stampInkIndex, .integer32AttributeType, default: Int32(0)),
            attribute(PilotProfileAttribute.aircraftIndex, .integer32AttributeType, default: Int32(0)),
            attribute(PilotProfileAttribute.createdAt, .dateAttributeType, default: epoch),
            attribute(PilotProfileAttribute.updatedAt, .dateAttributeType, default: epoch),
        ]

        subject.properties = [
            attribute(StudySubjectAttribute.name, .stringAttributeType, default: ""),
            attribute(StudySubjectAttribute.sortIndex, .integer32AttributeType, default: Int32(0)),
            attribute(StudySubjectAttribute.createdAt, .dateAttributeType, default: epoch),
        ]

        session.properties = [
            attribute(FlightSessionAttribute.originIATA, .stringAttributeType, default: ""),
            attribute(FlightSessionAttribute.destinationIATA, .stringAttributeType, default: ""),
            attribute(FlightSessionAttribute.plannedMinutes, .integer32AttributeType, default: Int32(0)),
            attribute(FlightSessionAttribute.elapsedSeconds, .integer32AttributeType, default: Int32(0)),
            attribute(FlightSessionAttribute.startedAt, .dateAttributeType, default: epoch),
            attribute(FlightSessionAttribute.landedAt, .dateAttributeType, default: nil),
            attribute(FlightSessionAttribute.targetEndDate, .dateAttributeType, default: epoch),
            attribute(FlightSessionAttribute.speedMode, .stringAttributeType, default: "standard"),
            attribute(FlightSessionAttribute.wasStrict, .booleanAttributeType, default: false),
            attribute(FlightSessionAttribute.diversionCount, .integer32AttributeType, default: Int32(0)),
            attribute(FlightSessionAttribute.createdAt, .dateAttributeType, default: epoch),
        ]

        stamp.properties = [
            attribute(PassportStampAttribute.stampSeed, .integer64AttributeType, default: Int64(0)),
            attribute(PassportStampAttribute.inkedAt, .dateAttributeType, default: epoch),
            attribute(PassportStampAttribute.originIATA, .stringAttributeType, default: ""),
            attribute(PassportStampAttribute.destinationIATA, .stringAttributeType, default: ""),
        ]

        let profileSubjects = relationship(
            PilotProfileAttribute.studySubjects,
            destination: subject,
            toMany: true,
            deleteRule: .cascadeDeleteRule
        )
        let subjectProfile = relationship(
            StudySubjectAttribute.pilotProfile,
            destination: profile,
            toMany: false,
            deleteRule: .nullifyDeleteRule
        )
        profileSubjects.inverseRelationship = subjectProfile
        subjectProfile.inverseRelationship = profileSubjects
        profile.properties.append(profileSubjects)
        subject.properties.append(subjectProfile)

        let profileSessions = relationship(
            PilotProfileAttribute.flightSessions,
            destination: session,
            toMany: true,
            deleteRule: .cascadeDeleteRule
        )
        let sessionProfile = relationship(
            FlightSessionAttribute.pilotProfile,
            destination: profile,
            toMany: false,
            deleteRule: .nullifyDeleteRule
        )
        profileSessions.inverseRelationship = sessionProfile
        sessionProfile.inverseRelationship = profileSessions
        profile.properties.append(profileSessions)
        session.properties.append(sessionProfile)

        let subjectSessions = relationship(
            StudySubjectAttribute.flightSessions,
            destination: session,
            toMany: true,
            deleteRule: .nullifyDeleteRule
        )
        let sessionSubject = relationship(
            FlightSessionAttribute.studySubject,
            destination: subject,
            toMany: false,
            deleteRule: .nullifyDeleteRule
        )
        subjectSessions.inverseRelationship = sessionSubject
        sessionSubject.inverseRelationship = subjectSessions
        subject.properties.append(subjectSessions)
        session.properties.append(sessionSubject)

        let sessionStamp = relationship(
            FlightSessionAttribute.passportStamp,
            destination: stamp,
            toMany: false,
            deleteRule: .cascadeDeleteRule
        )
        let stampSession = relationship(
            PassportStampAttribute.flightSession,
            destination: session,
            toMany: false,
            deleteRule: .nullifyDeleteRule
        )
        sessionStamp.inverseRelationship = stampSession
        stampSession.inverseRelationship = sessionStamp
        session.properties.append(sessionStamp)
        stamp.properties.append(stampSession)

        let model = NSManagedObjectModel()
        model.entities = [profile, subject, session, stamp]
        model.versionIdentifiers = [versionIdentifier]
        return model
    }

    static func makeEntity(_ name: String) -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = name
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        return entity
    }

    static func attribute(
        _ name: String,
        _ type: NSAttributeType,
        default defaultValue: Any?
    ) -> NSAttributeDescription {
        let description = NSAttributeDescription()
        description.name = name
        description.attributeType = type
        if let defaultValue {
            description.isOptional = false
            description.defaultValue = defaultValue
        } else {
            description.isOptional = true
            description.defaultValue = nil
        }
        description.isIndexed = false
        return description
    }

    static func relationship(
        _ name: String,
        destination: NSEntityDescription,
        toMany: Bool,
        deleteRule: NSDeleteRule
    ) -> NSRelationshipDescription {
        let description = NSRelationshipDescription()
        description.name = name
        description.destinationEntity = destination
        description.isOptional = true
        description.isOrdered = false
        description.deleteRule = deleteRule
        description.minCount = 0
        description.maxCount = toMany ? 0 : 1
        return description
    }
}
