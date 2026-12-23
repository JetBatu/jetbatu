import CoreData
import XCTest

@testable import CloudPersistence

final class SchemaParityTests: XCTestCase {
    private func repositoryRoot() -> URL? {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<8 {
            url.deleteLastPathComponent()
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("CloudKit/schema.ckdb").path) {
                return url
            }
        }
        return nil
    }

    private func loadSchema() throws -> CloudKitSchema {
        let root = try XCTUnwrap(repositoryRoot(), "repository root with CloudKit/schema.ckdb was not found")
        return try CloudKitSchema.load(from: root.appendingPathComponent("CloudKit/schema.ckdb"))
    }

    func testSchemaFileParses() throws {
        let schema = try loadSchema()
        XCTAssertEqual(Set(schema.recordTypes.keys), Set(EntityName.all))
        for recordType in schema.recordTypes.values {
            XCTAssertFalse(recordType.fields.isEmpty, recordType.name)
        }
    }

    func testModelAndSchemaAreInOneToOneParity() throws {
        let schema = try loadSchema()
        let issues = SchemaParity.compare(model: ManagedObjectModelFactory.makeModel(), schema: schema)
        XCTAssertTrue(issues.isEmpty, issues.map(\.description).joined(separator: "; "))
        XCTAssertTrue(SchemaParity.isParity(model: ManagedObjectModelFactory.makeModel(), schema: schema))
    }

    func testExpectedSchemaMatchesTheModelForEveryEntity() throws {
        let schema = try loadSchema()
        let expected = CloudKitSchema.expectedSchema(for: ManagedObjectModelFactory.makeModel())
        XCTAssertEqual(Set(expected.recordTypes.keys), Set(schema.recordTypes.keys))
        for (name, recordType) in expected.recordTypes {
            XCTAssertEqual(recordType.fieldNames, schema.recordTypes[name]?.fieldNames, name)
        }
    }

    func testFieldTypesAgreeBetweenModelAndSchema() throws {
        let schema = try loadSchema()
        let model = ManagedObjectModelFactory.makeModel()
        for entity in model.entities {
            guard let name = entity.name, let recordType = schema.recordTypes[name] else { continue }
            for attribute in entity.attributesByName.values {
                let field = CloudKitField.fieldName(for: attribute.name)
                XCTAssertEqual(
                    recordType.fields[field],
                    CloudKitSchema.fieldType(for: attribute.attributeType),
                    "\(name).\(attribute.name)"
                )
            }
            for relationship in entity.relationshipsByName.values {
                let field = CloudKitField.fieldName(for: relationship.name)
                XCTAssertEqual(recordType.fields[field], .reference, "\(name).\(relationship.name)")
            }
        }
    }

    func testRelationshipFieldsAreReferences() throws {
        let schema = try loadSchema()
        XCTAssertEqual(schema.recordTypes[EntityName.pilotProfile]?.fields["CD_flightSessions"], .reference)
        XCTAssertEqual(schema.recordTypes[EntityName.flightSession]?.fields["CD_passportStamp"], .reference)
    }

    func testMissingRecordTypeIsDetected() throws {
        var recordTypes = try loadSchema().recordTypes
        recordTypes.removeValue(forKey: EntityName.passportStamp)
        let issues = SchemaParity.compare(
            model: ManagedObjectModelFactory.makeModel(),
            schema: CloudKitSchema(recordTypes: recordTypes)
        )
        XCTAssertTrue(issues.contains { $0.recordType == EntityName.passportStamp })
    }

    func testMissingFieldIsDetected() throws {
        var recordTypes = try loadSchema().recordTypes
        var profile = try XCTUnwrap(recordTypes[EntityName.pilotProfile])
        var fields = profile.fields
        fields.removeValue(forKey: "CD_callsign")
        profile = CloudKitRecordType(name: profile.name, fields: fields)
        recordTypes[EntityName.pilotProfile] = profile
        let issues = SchemaParity.compare(
            model: ManagedObjectModelFactory.makeModel(),
            schema: CloudKitSchema(recordTypes: recordTypes)
        )
        XCTAssertEqual(issues.count, 1)
        XCTAssertTrue(issues[0].detail.contains("CD_callsign"))
    }

    func testWrongFieldTypeIsDetected() throws {
        var recordTypes = try loadSchema().recordTypes
        var profile = try XCTUnwrap(recordTypes[EntityName.pilotProfile])
        var fields = profile.fields
        fields["CD_coverIndex"] = .string
        profile = CloudKitRecordType(name: profile.name, fields: fields)
        recordTypes[EntityName.pilotProfile] = profile
        let issues = SchemaParity.compare(
            model: ManagedObjectModelFactory.makeModel(),
            schema: CloudKitSchema(recordTypes: recordTypes)
        )
        XCTAssertEqual(issues.count, 1)
        XCTAssertTrue(issues[0].detail.contains("CD_coverIndex"))
    }

    func testExtraFieldInSchemaIsDetected() throws {
        var recordTypes = try loadSchema().recordTypes
        var profile = try XCTUnwrap(recordTypes[EntityName.pilotProfile])
        var fields = profile.fields
        fields["CD_ghostField"] = .string
        profile = CloudKitRecordType(name: profile.name, fields: fields)
        recordTypes[EntityName.pilotProfile] = profile
        let issues = SchemaParity.compare(
            model: ManagedObjectModelFactory.makeModel(),
            schema: CloudKitSchema(recordTypes: recordTypes)
        )
        XCTAssertEqual(issues.count, 1)
        XCTAssertTrue(issues[0].detail.contains("CD_ghostField"))
    }

    func testExtraRecordTypeIsDetected() throws {
        var recordTypes = try loadSchema().recordTypes
        recordTypes["CDGhost"] = CloudKitRecordType(name: "CDGhost", fields: ["CD_x": .string])
        let issues = SchemaParity.compare(
            model: ManagedObjectModelFactory.makeModel(),
            schema: CloudKitSchema(recordTypes: recordTypes)
        )
        XCTAssertEqual(issues.count, 1)
        XCTAssertEqual(issues[0].recordType, "CDGhost")
    }

    func testParserRejectsEmptyAndMalformedInput() {
        XCTAssertThrowsError(try CloudKitSchema.parse("DEFINE SCHEMA")) { error in
            XCTAssertEqual(error as? CloudKitSchema.ParseError, .emptySchema)
        }
        XCTAssertThrowsError(try CloudKitSchema.parse("RECORD TYPE Broken ( )")) { error in
            XCTAssertEqual(error as? CloudKitSchema.ParseError, .malformedRecordType("Broken"))
        }
        XCTAssertThrowsError(try CloudKitSchema.parse(#"RECORD TYPE A ("CD_x" STRING)"# + "\n" + #"RECORD TYPE A ("CD_y" STRING)"#))
    }

    func testParserHandlesQueryableSuffixes() throws {
        let schema = try CloudKitSchema.parse(
            String(
                #"""
                DEFINE SCHEMA
                    RECORD TYPE Thing (
                        "CD_name" STRING QUERYABLE SEARCHABLE SORTABLE,
                        "CD_when" TIMESTAMP QUERYABLE SORTABLE,
                        "CD_count" INT64,
                        "CD_parent" REFERENCE QUERYABLE
                    );
                """#
            )
        )
        let thing = try XCTUnwrap(schema.recordTypes["Thing"])
        XCTAssertEqual(thing.fields["CD_name"], .string)
        XCTAssertEqual(thing.fields["CD_when"], .timestamp)
        XCTAssertEqual(thing.fields["CD_count"], .int64)
        XCTAssertEqual(thing.fields["CD_parent"], .reference)
        XCTAssertEqual(thing.fields.count, 4)
    }
}
