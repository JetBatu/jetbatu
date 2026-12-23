import CoreData
import Foundation

public enum CloudKitFieldType: String, Sendable, CaseIterable {
    case string = "STRING"
    case timestamp = "TIMESTAMP"
    case int64 = "INT64"
    case double = "DOUBLE"
    case reference = "REFERENCE"
}

public struct CloudKitRecordType: Equatable, Sendable {
    public let name: String
    public let fields: [String: CloudKitFieldType]

    public init(name: String, fields: [String: CloudKitFieldType]) {
        self.name = name
        self.fields = fields
    }

    public var fieldNames: Set<String> {
        Set(fields.keys)
    }
}

public struct CloudKitSchema: Equatable, Sendable {
    public let recordTypes: [String: CloudKitRecordType]

    public init(recordTypes: [String: CloudKitRecordType]) {
        self.recordTypes = recordTypes
    }

    public enum ParseError: Error, Equatable, Sendable {
        case emptySchema
        case malformedRecordType(String)
        case malformedField(String)
        case duplicateRecordType(String)
    }

    public static func parse(_ text: String) throws -> CloudKitSchema {
        let recordPattern = try NSRegularExpression(
            pattern: #"RECORD\s+TYPE\s+([A-Za-z0-9_]+)\s*\(([^)]*)\)"#,
            options: [.dotMatchesLineSeparators]
        )
        let fieldPattern = try NSRegularExpression(pattern: #""([^"]+)"\s+([A-Za-z0-9_]+)"#, options: [])
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = recordPattern.matches(in: text, options: [], range: range)
        guard !matches.isEmpty else { throw ParseError.emptySchema }

        var recordTypes: [String: CloudKitRecordType] = [:]
        for match in matches {
            guard let nameRange = Range(match.range(at: 1), in: text),
                let bodyRange = Range(match.range(at: 2), in: text)
            else {
                throw ParseError.malformedRecordType(text)
            }
            let name = String(text[nameRange])
            let body = String(text[bodyRange])
            guard recordTypes[name] == nil else { throw ParseError.duplicateRecordType(name) }

            var fields: [String: CloudKitFieldType] = [:]
            let bodyNSRange = NSRange(body.startIndex..<body.endIndex, in: body)
            for fieldMatch in fieldPattern.matches(in: body, options: [], range: bodyNSRange) {
                guard let fieldNameRange = Range(fieldMatch.range(at: 1), in: body),
                    let typeRange = Range(fieldMatch.range(at: 2), in: body)
                else {
                    throw ParseError.malformedField(body)
                }
                let fieldName = String(body[fieldNameRange])
                let typeToken = String(body[typeRange])
                guard let type = CloudKitFieldType(rawValue: typeToken) else {
                    throw ParseError.malformedField("\(fieldName) \(typeToken)")
                }
                fields[fieldName] = type
            }
            guard !fields.isEmpty else { throw ParseError.malformedRecordType(name) }
            recordTypes[name] = CloudKitRecordType(name: name, fields: fields)
        }
        return CloudKitSchema(recordTypes: recordTypes)
    }

    public static func load(from url: URL) throws -> CloudKitSchema {
        try parse(String(contentsOf: url, encoding: .utf8))
    }

    public static func expectedSchema(for model: NSManagedObjectModel) -> CloudKitSchema {
        var recordTypes: [String: CloudKitRecordType] = [:]
        for entity in model.entities {
            guard let name = entity.name else { continue }
            var fields: [String: CloudKitFieldType] = [:]
            for property in entity.properties {
                if let attribute = property as? NSAttributeDescription {
                    fields[CloudKitField.fieldName(for: attribute.name)] = fieldType(for: attribute.attributeType)
                } else if let relationship = property as? NSRelationshipDescription {
                    fields[CloudKitField.fieldName(for: relationship.name)] = .reference
                }
            }
            recordTypes[name] = CloudKitRecordType(name: name, fields: fields)
        }
        return CloudKitSchema(recordTypes: recordTypes)
    }

    public static func fieldType(for attributeType: NSAttributeType) -> CloudKitFieldType {
        switch attributeType {
        case .stringAttributeType, .UUIDAttributeType, .URIAttributeType:
            return .string
        case .dateAttributeType:
            return .timestamp
        case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType, .booleanAttributeType:
            return .int64
        case .doubleAttributeType, .floatAttributeType, .decimalAttributeType:
            return .double
        case .binaryDataAttributeType, .transformableAttributeType, .objectIDAttributeType:
            return .string
        @unknown default:
            return .string
        }
    }
}

public struct SchemaParityIssue: Equatable, Sendable, CustomStringConvertible {
    public let recordType: String
    public let detail: String

    public init(recordType: String, detail: String) {
        self.recordType = recordType
        self.detail = detail
    }

    public var description: String {
        "\(recordType): \(detail)"
    }
}

public enum SchemaParity {
    public static func compare(model: NSManagedObjectModel, schema: CloudKitSchema) -> [SchemaParityIssue] {
        let expected = CloudKitSchema.expectedSchema(for: model)
        var issues: [SchemaParityIssue] = []

        for (name, expectedType) in expected.recordTypes.sorted(by: { $0.key < $1.key }) {
            guard let actual = schema.recordTypes[name] else {
                issues.append(SchemaParityIssue(recordType: name, detail: "record type missing from schema.ckdb"))
                continue
            }
            for (field, type) in expectedType.fields.sorted(by: { $0.key < $1.key }) {
                guard let actualType = actual.fields[field] else {
                    issues.append(SchemaParityIssue(recordType: name, detail: "field \(field) missing from schema.ckdb"))
                    continue
                }
                if actualType != type {
                    issues.append(
                        SchemaParityIssue(
                            recordType: name,
                            detail: "field \(field) is \(actualType.rawValue) in schema.ckdb but \(type.rawValue) in the model"
                        )
                    )
                }
            }
            for field in actual.fieldNames.subtracting(expectedType.fieldNames).sorted() {
                issues.append(
                    SchemaParityIssue(recordType: name, detail: "field \(field) exists only in schema.ckdb")
                )
            }
        }

        for name in schema.recordTypes.keys.sorted() where expected.recordTypes[name] == nil {
            issues.append(SchemaParityIssue(recordType: name, detail: "record type exists only in schema.ckdb"))
        }

        return issues
    }

    public static func isParity(model: NSManagedObjectModel, schema: CloudKitSchema) -> Bool {
        compare(model: model, schema: schema).isEmpty
    }
}
