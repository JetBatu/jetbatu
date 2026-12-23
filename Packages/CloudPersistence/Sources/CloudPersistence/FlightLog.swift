import CoreData
import Foundation

public enum FlightLogError: Error, Equatable, Sendable {
    case profileMissing
    case sessionMissing(Date)
    case storeUnavailable
}

public actor FlightLog {
    public let mode: StoreMode
    private let container: NSPersistentContainer

    public init(stack: PersistenceStack) {
        self.container = stack.container
        self.mode = stack.mode
    }

    public func entityCounts() async throws -> EntityCounts {
        try await perform { context in
            EntityCounts(
                pilotProfile: try context.count(for: FlightLog.countRequest(EntityName.pilotProfile)),
                studySubject: try context.count(for: FlightLog.countRequest(EntityName.studySubject)),
                flightSession: try context.count(for: FlightLog.countRequest(EntityName.flightSession)),
                passportStamp: try context.count(for: FlightLog.countRequest(EntityName.passportStamp))
            )
        }
    }

    public func loadProfile() async throws -> PilotProfileDTO? {
        try await perform { context in
            try FlightLog.fetchProfile(in: context).map(FlightLog.profileDTO(from:))
        }
    }

    @discardableResult
    public func saveProfile(_ profile: PilotProfileDTO) async throws -> PilotProfileDTO {
        try await perform { context in
            let object = try FlightLog.fetchProfile(in: context) ?? NSEntityDescription.insertNewObject(
                forEntityName: EntityName.pilotProfile,
                into: context
            )
            object.setValue(profile.callsign, forKey: PilotProfileAttribute.callsign)
            object.setValue(profile.homeBaseIATA, forKey: PilotProfileAttribute.homeBaseIATA)
            object.setValue(profile.themeName, forKey: PilotProfileAttribute.themeName)
            object.setValue(Int32(profile.coverIndex), forKey: PilotProfileAttribute.coverIndex)
            object.setValue(Int32(profile.stampInkIndex), forKey: PilotProfileAttribute.stampInkIndex)
            object.setValue(Int32(profile.aircraftIndex), forKey: PilotProfileAttribute.aircraftIndex)
            object.setValue(profile.createdAt, forKey: PilotProfileAttribute.createdAt)
            object.setValue(profile.updatedAt, forKey: PilotProfileAttribute.updatedAt)
            return FlightLog.profileDTO(from: object)
        }
    }

    public func studySubjects() async throws -> [StudySubjectDTO] {
        try await perform { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.studySubject)
            request.sortDescriptors = [
                NSSortDescriptor(key: StudySubjectAttribute.sortIndex, ascending: true),
                NSSortDescriptor(key: StudySubjectAttribute.name, ascending: true),
            ]
            return try context.fetch(request).map { object in
                StudySubjectDTO(
                    name: FlightLog.string(object, StudySubjectAttribute.name),
                    sortIndex: Int(FlightLog.int32(object, StudySubjectAttribute.sortIndex)),
                    createdAt: FlightLog.date(object, StudySubjectAttribute.createdAt)
                )
            }
        }
    }

    @discardableResult
    public func replaceStudySubjects(_ names: [String], now: Date = Date()) async throws -> [StudySubjectDTO] {
        try await perform { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.studySubject)
            for object in try context.fetch(request) {
                context.delete(object)
            }
            let profile = try FlightLog.fetchProfile(in: context)
            var index: Int32 = 0
            var inserted: [StudySubjectDTO] = []
            for name in names where !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let object = NSEntityDescription.insertNewObject(forEntityName: EntityName.studySubject, into: context)
                object.setValue(name, forKey: StudySubjectAttribute.name)
                object.setValue(index, forKey: StudySubjectAttribute.sortIndex)
                object.setValue(now, forKey: StudySubjectAttribute.createdAt)
                object.setValue(profile, forKey: StudySubjectAttribute.pilotProfile)
                inserted.append(StudySubjectDTO(name: name, sortIndex: Int(index), createdAt: now))
                index += 1
            }
            return inserted
        }
    }

    @discardableResult
    public func recordSession(_ session: FlightSessionDTO) async throws -> FlightSessionDTO {
        try await perform { context in
            let object = NSEntityDescription.insertNewObject(forEntityName: EntityName.flightSession, into: context)
            object.setValue(session.originIATA, forKey: FlightSessionAttribute.originIATA)
            object.setValue(session.destinationIATA, forKey: FlightSessionAttribute.destinationIATA)
            object.setValue(Int32(session.plannedMinutes), forKey: FlightSessionAttribute.plannedMinutes)
            object.setValue(Int32(session.elapsedSeconds), forKey: FlightSessionAttribute.elapsedSeconds)
            object.setValue(session.startedAt, forKey: FlightSessionAttribute.startedAt)
            object.setValue(session.landedAt, forKey: FlightSessionAttribute.landedAt)
            object.setValue(session.targetEndDate, forKey: FlightSessionAttribute.targetEndDate)
            object.setValue(session.speedMode, forKey: FlightSessionAttribute.speedMode)
            object.setValue(session.wasStrict, forKey: FlightSessionAttribute.wasStrict)
            object.setValue(Int32(session.diversionCount), forKey: FlightSessionAttribute.diversionCount)
            object.setValue(session.createdAt, forKey: FlightSessionAttribute.createdAt)
            object.setValue(try FlightLog.fetchProfile(in: context), forKey: FlightSessionAttribute.pilotProfile)
            return FlightLog.sessionDTO(from: object)
        }
    }

    @discardableResult
    public func completeSession(startedAt: Date, landedAt: Date, elapsedSeconds: Int) async throws -> FlightSessionDTO {
        try await perform { context in
            guard let object = try FlightLog.fetchSession(startedAt: startedAt, in: context) else {
                throw FlightLogError.sessionMissing(startedAt)
            }
            object.setValue(landedAt, forKey: FlightSessionAttribute.landedAt)
            object.setValue(Int32(elapsedSeconds), forKey: FlightSessionAttribute.elapsedSeconds)
            return FlightLog.sessionDTO(from: object)
        }
    }

    public func sessions() async throws -> [FlightSessionDTO] {
        try await perform { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.flightSession)
            request.sortDescriptors = [NSSortDescriptor(key: FlightSessionAttribute.startedAt, ascending: false)]
            return try context.fetch(request).map(FlightLog.sessionDTO(from:))
        }
    }

    public func openSession() async throws -> FlightSessionDTO? {
        try await perform { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.flightSession)
            request.predicate = NSPredicate(format: "%K == nil", FlightSessionAttribute.landedAt)
            request.sortDescriptors = [NSSortDescriptor(key: FlightSessionAttribute.startedAt, ascending: false)]
            request.fetchLimit = 1
            return try context.fetch(request).first.map(FlightLog.sessionDTO(from:))
        }
    }

    @discardableResult
    public func saveStamp(_ stamp: PassportStampDTO, startedAt: Date) async throws -> PassportStampDTO {
        try await perform { context in
            guard let session = try FlightLog.fetchSession(startedAt: startedAt, in: context) else {
                throw FlightLogError.sessionMissing(startedAt)
            }
            let existing = session.value(forKey: FlightSessionAttribute.passportStamp) as? NSManagedObject
            let object = existing
                ?? NSEntityDescription.insertNewObject(forEntityName: EntityName.passportStamp, into: context)
            object.setValue(stamp.stampSeed, forKey: PassportStampAttribute.stampSeed)
            object.setValue(stamp.inkedAt, forKey: PassportStampAttribute.inkedAt)
            object.setValue(stamp.originIATA, forKey: PassportStampAttribute.originIATA)
            object.setValue(stamp.destinationIATA, forKey: PassportStampAttribute.destinationIATA)
            object.setValue(session, forKey: PassportStampAttribute.flightSession)
            session.setValue(object, forKey: FlightSessionAttribute.passportStamp)
            return PassportStampDTO(
                stampSeed: FlightLog.int64(object, PassportStampAttribute.stampSeed),
                inkedAt: FlightLog.date(object, PassportStampAttribute.inkedAt),
                originIATA: FlightLog.string(object, PassportStampAttribute.originIATA),
                destinationIATA: FlightLog.string(object, PassportStampAttribute.destinationIATA)
            )
        }
    }

    public func stamps() async throws -> [PassportStampDTO] {
        try await perform { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.passportStamp)
            request.sortDescriptors = [NSSortDescriptor(key: PassportStampAttribute.inkedAt, ascending: false)]
            return try context.fetch(request).map { object in
                PassportStampDTO(
                    stampSeed: FlightLog.int64(object, PassportStampAttribute.stampSeed),
                    inkedAt: FlightLog.date(object, PassportStampAttribute.inkedAt),
                    originIATA: FlightLog.string(object, PassportStampAttribute.originIATA),
                    destinationIATA: FlightLog.string(object, PassportStampAttribute.destinationIATA)
                )
            }
        }
    }

    public func exportPayload(now: Date = Date()) async throws -> ExportPayload {
        let profile = try await loadProfile()
        let subjects = try await studySubjects()
        let sessions = try await sessions()
        let stamps = try await stamps()
        let counts = try await entityCounts()
        return ExportPayload(
            exportedAt: now,
            storeMode: mode,
            counts: counts,
            profile: profile,
            studySubjects: subjects,
            flightSessions: sessions,
            passportStamps: stamps
        )
    }

    public func exportJSON(now: Date = Date()) async throws -> Data {
        let payload = try await exportPayload(now: now)
        return try ExportCoding.encoder().encode(payload)
    }

    public func exportCSV(now: Date = Date()) async throws -> [String: String] {
        let payload = try await exportPayload(now: now)
        var files: [String: String] = [:]

        if let profile = payload.profile {
            var lines = ["callsign,homeBaseIATA,themeName,coverIndex,stampInkIndex,aircraftIndex,createdAt,updatedAt"]
            lines.append(
                [
                    ExportCoding.csvEscape(profile.callsign),
                    ExportCoding.csvEscape(profile.homeBaseIATA),
                    ExportCoding.csvEscape(profile.themeName),
                    String(profile.coverIndex),
                    String(profile.stampInkIndex),
                    String(profile.aircraftIndex),
                    ExportCoding.iso8601(profile.createdAt),
                    ExportCoding.iso8601(profile.updatedAt),
                ].joined(separator: ",")
            )
            files["pilot-profile.csv"] = lines.joined(separator: "\n") + "\n"
        }

        var subjectLines = ["name,sortIndex,createdAt"]
        for subject in payload.studySubjects {
            subjectLines.append(
                [
                    ExportCoding.csvEscape(subject.name),
                    String(subject.sortIndex),
                    ExportCoding.iso8601(subject.createdAt),
                ].joined(separator: ",")
            )
        }
        files["study-subjects.csv"] = subjectLines.joined(separator: "\n") + "\n"

        var sessionLines = ["originIATA,destinationIATA,plannedMinutes,elapsedSeconds,startedAt,landedAt,targetEndDate,speedMode,wasStrict,diversionCount,createdAt"]
        for session in payload.flightSessions {
            sessionLines.append(
                [
                    ExportCoding.csvEscape(session.originIATA),
                    ExportCoding.csvEscape(session.destinationIATA),
                    String(session.plannedMinutes),
                    String(session.elapsedSeconds),
                    ExportCoding.iso8601(session.startedAt),
                    session.landedAt.map(ExportCoding.iso8601) ?? "",
                    ExportCoding.iso8601(session.targetEndDate),
                    ExportCoding.csvEscape(session.speedMode),
                    session.wasStrict ? "true" : "false",
                    String(session.diversionCount),
                    ExportCoding.iso8601(session.createdAt),
                ].joined(separator: ",")
            )
        }
        files["flight-sessions.csv"] = sessionLines.joined(separator: "\n") + "\n"

        var stampLines = ["stampSeed,inkedAt,originIATA,destinationIATA"]
        for stamp in payload.passportStamps {
            stampLines.append(
                [
                    String(stamp.stampSeed),
                    ExportCoding.iso8601(stamp.inkedAt),
                    ExportCoding.csvEscape(stamp.originIATA),
                    ExportCoding.csvEscape(stamp.destinationIATA),
                ].joined(separator: ",")
            )
        }
        files["passport-stamps.csv"] = stampLines.joined(separator: "\n") + "\n"

        return files
    }

    @discardableResult
    public func deleteAll() async throws -> EntityCounts {
        try await perform { context in
            var removed = EntityCounts()
            for entity in EntityName.deletionOrder {
                let request = NSFetchRequest<NSManagedObject>(entityName: entity)
                request.includesPropertyValues = false
                let objects = try context.fetch(request)
                if entity == EntityName.pilotProfile {
                    removed.pilotProfile = objects.count
                } else if entity == EntityName.studySubject {
                    removed.studySubject = objects.count
                } else if entity == EntityName.flightSession {
                    removed.flightSession = objects.count
                } else if entity == EntityName.passportStamp {
                    removed.passportStamp = objects.count
                }
                for object in objects {
                    context.delete(object)
                }
            }
            return removed
        }
    }

    public func historyTransactionCount(after date: Date) async throws -> Int {
        try await perform { context in
            let request = NSPersistentHistoryChangeRequest.fetchHistory(after: date)
            guard let result = try context.execute(request) as? NSPersistentHistoryResult,
                let transactions = result.result as? [NSPersistentHistoryTransaction]
            else {
                return 0
            }
            return transactions.count
        }
    }

    private func perform<T: Sendable>(
        _ body: @escaping @Sendable (NSManagedObjectContext) throws -> T
    ) async throws -> T {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergePolicy(merge: .mergeByPropertyObjectTrumpMergePolicyType)
        context.undoManager = nil
        return try await context.perform {
            let value = try body(context)
            if context.hasChanges {
                try context.save()
            }
            return value
        }
    }

    static func countRequest(_ entity: String) -> NSFetchRequest<NSFetchRequestResult> {
        NSFetchRequest<NSFetchRequestResult>(entityName: entity)
    }

    static func fetchProfile(in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.pilotProfile)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    static func fetchSession(startedAt: Date, in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: EntityName.flightSession)
        request.predicate = NSPredicate(format: "%K == %@", FlightSessionAttribute.startedAt, startedAt as NSDate)
        request.sortDescriptors = [NSSortDescriptor(key: FlightSessionAttribute.createdAt, ascending: false)]
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    static func profileDTO(from object: NSManagedObject) -> PilotProfileDTO {
        PilotProfileDTO(
            callsign: string(object, PilotProfileAttribute.callsign),
            homeBaseIATA: string(object, PilotProfileAttribute.homeBaseIATA),
            themeName: string(object, PilotProfileAttribute.themeName),
            coverIndex: Int(int32(object, PilotProfileAttribute.coverIndex)),
            stampInkIndex: Int(int32(object, PilotProfileAttribute.stampInkIndex)),
            aircraftIndex: Int(int32(object, PilotProfileAttribute.aircraftIndex)),
            createdAt: date(object, PilotProfileAttribute.createdAt),
            updatedAt: date(object, PilotProfileAttribute.updatedAt)
        )
    }

    static func sessionDTO(from object: NSManagedObject) -> FlightSessionDTO {
        FlightSessionDTO(
            originIATA: string(object, FlightSessionAttribute.originIATA),
            destinationIATA: string(object, FlightSessionAttribute.destinationIATA),
            plannedMinutes: Int(int32(object, FlightSessionAttribute.plannedMinutes)),
            elapsedSeconds: Int(int32(object, FlightSessionAttribute.elapsedSeconds)),
            startedAt: date(object, FlightSessionAttribute.startedAt),
            landedAt: optionalDate(object, FlightSessionAttribute.landedAt),
            targetEndDate: date(object, FlightSessionAttribute.targetEndDate),
            speedMode: string(object, FlightSessionAttribute.speedMode),
            wasStrict: boolean(object, FlightSessionAttribute.wasStrict),
            diversionCount: Int(int32(object, FlightSessionAttribute.diversionCount)),
            createdAt: date(object, FlightSessionAttribute.createdAt)
        )
    }

    static func string(_ object: NSManagedObject, _ key: String) -> String {
        (object.value(forKey: key) as? String) ?? ""
    }

    static func int32(_ object: NSManagedObject, _ key: String) -> Int32 {
        (object.value(forKey: key) as? NSNumber)?.int32Value ?? 0
    }

    static func int64(_ object: NSManagedObject, _ key: String) -> Int64 {
        (object.value(forKey: key) as? NSNumber)?.int64Value ?? 0
    }

    static func boolean(_ object: NSManagedObject, _ key: String) -> Bool {
        (object.value(forKey: key) as? NSNumber)?.boolValue ?? false
    }

    static func date(_ object: NSManagedObject, _ key: String) -> Date {
        (object.value(forKey: key) as? Date) ?? Date(timeIntervalSince1970: 0)
    }

    static func optionalDate(_ object: NSManagedObject, _ key: String) -> Date? {
        object.value(forKey: key) as? Date
    }
}
