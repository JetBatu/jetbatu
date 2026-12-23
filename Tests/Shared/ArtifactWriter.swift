import CoreGraphics
import Foundation

enum ArtifactWriter {
    static var directory: URL {
        if let override = ProcessInfo.processInfo.environment["JETBATU_ARTIFACTS_DIR"] {
            let url = URL(fileURLWithPath: override, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }
        let fallback = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("JetBatuArtifacts", isDirectory: true)
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }

    static var snapshotDirectory: URL {
        let url = directory.appendingPathComponent("g8-snapshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    static func writePNG(_ data: Data, name: String) -> URL? {
        let url = snapshotDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    @discardableResult
    static func mergeJSON(_ fragment: [String: Any], name: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        var merged: [String: Any] = [:]
        if let data = try? Data(contentsOf: url),
            let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        {
            merged = existing
        }
        merged.merge(fragment) { _, new in new }
        try write(merged, to: url)
        return url
    }

    @discardableResult
    static func writeJSON(_ object: [String: Any], name: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try write(object, to: url)
        return url
    }

    @discardableResult
    static func appendRecords(
        _ records: [[String: Any]],
        key: String,
        identity: String,
        name: String,
        extra: [String: Any] = [:]
    ) throws -> URL {
        let url = directory.appendingPathComponent(name)
        var root: [String: Any] = [:]
        if let data = try? Data(contentsOf: url),
            let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        {
            root = existing
        }
        var merged = (root[key] as? [[String: Any]]) ?? []
        for record in records {
            if let identifier = record[identity] as? String {
                merged.removeAll { ($0[identity] as? String) == identifier }
            }
            merged.append(record)
        }
        root[key] = merged
        root["\(key)_count"] = merged.count
        root["all_passed"] = !merged.isEmpty && merged.allSatisfy { ($0["passed"] as? Bool) == true }
        root["written_at"] = ISO8601DateFormatter().string(from: Date())
        for (extraKey, value) in extra {
            root[extraKey] = value
        }
        try write(root, to: url)
        return url
    }

    private static func write(_ object: [String: Any], to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
    }
}

struct SnapshotLayout: Equatable {
    let name: String
    let width: CGFloat
    let height: CGFloat

    static let compactSE = SnapshotLayout(name: "iphone-se-375x667", width: 375, height: 667)
    static let largePhone = SnapshotLayout(name: "iphone-large-430x932", width: 430, height: 932)
    static let ipadRegular = SnapshotLayout(name: "ipad-regular-1024x1366", width: 1024, height: 1366)
    static let ipadNarrowSplit = SnapshotLayout(name: "ipad-narrow-split-320x1024", width: 320, height: 1024)

    static let all: [SnapshotLayout] = [compactSE, largePhone, ipadRegular, ipadNarrowSplit]

    static let referenceIPhone = compactSE
}
