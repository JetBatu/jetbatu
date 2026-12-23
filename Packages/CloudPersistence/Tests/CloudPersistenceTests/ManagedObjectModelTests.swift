import CoreData
import XCTest

@testable import CloudPersistence

final class ManagedObjectModelTests: XCTestCase {
    private let model = ManagedObjectModelFactory.makeModel()

    func testEntitySetIsExactlyTheFourPersistenceRecords() {
        XCTAssertEqual(Set(model.entities.compactMap(\.name)), Set(EntityName.all))
        XCTAssertEqual(model.entities.count, 4)
    }

    func testModelCarriesTheVersionIdentifier() {
        XCTAssertEqual(model.versionIdentifiers, ["1.0.0"])
        XCTAssertEqual(ManagedObjectModelFactory.versionIdentifier, "1.0.0")
    }

    func testEveryAttributeIsOptionalOrDefaulted() {
        for entity in model.entities {
            for attribute in entity.attributesByName.values {
                let hasDefault = attribute.defaultValue != nil
                XCTAssertTrue(
                    attribute.isOptional || hasDefault,
                    "\(entity.name ?? "?").\(attribute.name) must be optional or defaulted for CloudKit"
                )
            }
        }
    }

    func testEveryRelationshipIsOptionalWithAnInverse() {
        for entity in model.entities {
            for relationship in entity.relationshipsByName.values {
                XCTAssertTrue(relationship.isOptional, "\(entity.name ?? "?").\(relationship.name) must be optional")
                XCTAssertFalse(relationship.isOrdered, "ordered relationships are banned; \(relationship.name) must be unordered")
                XCTAssertNotNil(relationship.inverseRelationship, "\(relationship.name) needs an inverse")
                if let inverse = relationship.inverseRelationship {
                    XCTAssertEqual(inverse.inverseRelationship, relationship, "inverse must be mutual")
                }
            }
        }
    }

    func testNoUniquenessConstraints() {
        for entity in model.entities {
            XCTAssertTrue(entity.uniquenessConstraints.isEmpty, "\(entity.name ?? "?") must not declare uniqueness")
        }
    }

    func testSessionsStoreOnlyAirportCodes() {
        let session = try? XCTUnwrap(model.entitiesByName[EntityName.flightSession])
        let attributeNames = Set(session?.attributesByName.keys.map { $0 } ?? [])
        XCTAssertTrue(attributeNames.contains(FlightSessionAttribute.originIATA))
        XCTAssertTrue(attributeNames.contains(FlightSessionAttribute.destinationIATA))
        for name in attributeNames {
            XCTAssertFalse(name.lowercased().contains("latitude"), "\(name) denormalises airport data")
            XCTAssertFalse(name.lowercased().contains("longitude"), "\(name) denormalises airport data")
            XCTAssertFalse(name.lowercased().contains("airportname"), "\(name) denormalises airport data")
        }
    }

    func testOrderingUsesAnExplicitSortIndex() {
        let subject = model.entitiesByName[EntityName.studySubject]
        let sortIndex = subject?.attributesByName[StudySubjectAttribute.sortIndex]
        XCTAssertNotNil(sortIndex)
        XCTAssertEqual(sortIndex?.attributeType, .integer32AttributeType)
    }

    func testSessionsUseMonomorphicTimestamps() {
        let session = model.entitiesByName[EntityName.flightSession]
        XCTAssertEqual(session?.attributesByName[FlightSessionAttribute.startedAt]?.attributeType, .dateAttributeType)
        XCTAssertEqual(session?.attributesByName[FlightSessionAttribute.targetEndDate]?.attributeType, .dateAttributeType)
        XCTAssertEqual(session?.attributesByName[FlightSessionAttribute.landedAt]?.attributeType, .dateAttributeType)
        XCTAssertEqual(session?.attributesByName[FlightSessionAttribute.landedAt]?.isOptional, true)
    }

    func testStampsCarryADeterministicSeed() {
        let stamp = model.entitiesByName[EntityName.passportStamp]
        XCTAssertEqual(stamp?.attributesByName[PassportStampAttribute.stampSeed]?.attributeType, .integer64AttributeType)
    }

    func testCloudKitFieldNamesArePrefixed() {
        XCTAssertEqual(CloudKitField.fieldName(for: "callsign"), "CD_callsign")
        XCTAssertEqual(CloudKitField.modelName(forFieldName: "CD_callsign"), "callsign")
        XCTAssertNil(CloudKitField.modelName(forFieldName: "callsign"))
        XCTAssertNil(CloudKitField.modelName(forFieldName: "CD_"))
    }
}
