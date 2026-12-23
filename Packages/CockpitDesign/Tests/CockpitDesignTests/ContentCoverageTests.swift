import Foundation
import XCTest

final class ContentCoverageTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private static let legalDocuments: [(name: String, phrases: [String])] = [
        ("privacy", ["CloudKit", "tracking"]),
        ("terms", ["navigation", "counsel"]),
        ("data-transparency", ["CloudKit", "JSON"]),
        ("licenses", ["OurAirports"]),
        ("about", ["JetBatu"]),
    ]

    private static let alternateVariants = ["TerminalPaper", "OLEDCockpit", "RadarEmerald", "ConcordeSlate"]

    private var appDirectory: URL { Self.repoRoot.appendingPathComponent("App") }
    private var catalogURL: URL { appDirectory.appendingPathComponent("Resources/Localizable.xcstrings") }
    private var l10nURL: URL { appDirectory.appendingPathComponent("L10n.swift") }

    private func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    private func requireRepository() throws {
        try XCTSkipIf(
            !FileManager.default.fileExists(atPath: appDirectory.path),
            "App sources are not next to the package"
        )
    }

    private func catalogStrings() throws -> [String: Any] {
        let data = try Data(contentsOf: catalogURL)
        let object = try JSONSerialization.jsonObject(with: data)
        let document = try XCTUnwrap(object as? [String: Any], "catalog is not a JSON object")
        XCTAssertEqual(document["sourceLanguage"] as? String, "en")
        return try XCTUnwrap(document["strings"] as? [String: Any], "catalog has no strings table")
    }

    private func declaredKeys() throws -> [String: String] {
        let source = try read(l10nURL)
        let regex = try NSRegularExpression(pattern: #"static let ([A-Za-z_][A-Za-z0-9_]*) = "([^"]+)""#)
        let range = NSRange(source.startIndex..<source.endIndex, in: source)
        var keys: [String: String] = [:]
        for match in regex.matches(in: source, range: range) {
            guard let nameRange = Range(match.range(at: 1), in: source),
                let valueRange = Range(match.range(at: 2), in: source)
            else { continue }
            keys[String(source[nameRange])] = String(source[valueRange])
        }
        return keys
    }

    func testCatalogIsSingleEnglishLocaleWithNamespaceKeys() throws {
        try requireRepository()
        let strings = try catalogStrings()
        XCTAssertGreaterThanOrEqual(strings.count, 150)
        let pattern = try NSRegularExpression(pattern: #"^[a-z][A-Za-z0-9]*(\.[A-Za-z0-9]+)+$"#)
        for (key, entry) in strings {
            let range = NSRange(key.startIndex..<key.endIndex, in: key)
            XCTAssertNotNil(pattern.firstMatch(in: key, range: range), "key is not namespaced: \(key)")
            guard let entry = entry as? [String: Any] else { continue }
            let locales = Set((entry["localizations"] as? [String: Any] ?? [:]).keys)
            XCTAssertTrue(locales.isSubset(of: ["en"]), "unexpected locale \(locales) on \(key)")
        }
    }

    func testEveryDeclaredKeyExistsInTheCatalog() throws {
        try requireRepository()
        let strings = try catalogStrings()
        let declared = try declaredKeys()
        XCTAssertGreaterThanOrEqual(declared.count, 150)
        let missing = declared.values.filter { strings[$0] == nil }.sorted()
        XCTAssertEqual(missing, [], "declared keys missing from the catalog")
        XCTAssertEqual(Set(declared.values).count, declared.count, "two constants share one catalog key")
    }

    func testScreensReferenceOnlyDeclaredConstants() throws {
        try requireRepository()
        let declared = Set(try declaredKeys().keys)
        let sources = try FileManager.default
            .contentsOfDirectory(at: appDirectory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && $0.lastPathComponent != "L10n.swift" }
        XCTAssertGreaterThanOrEqual(sources.count, 5)
        let pattern = try NSRegularExpression(pattern: #"L10n\.([A-Za-z_][A-Za-z0-9_]*)"#)
        let reserved: Set<String> = ["string", "formatted", "bundle", "allKeys"]
        var unknown: [String] = []
        for source in sources {
            let text = try read(source)
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            for match in pattern.matches(in: text, range: range) {
                guard let nameRange = Range(match.range(at: 1), in: text) else { continue }
                let name = String(text[nameRange])
                if reserved.contains(name) || declared.contains(name) { continue }
                unknown.append("\(source.lastPathComponent): L10n.\(name)")
            }
        }
        XCTAssertEqual(Set(unknown).sorted(), [], "screens reference undeclared localisation constants")
    }

    func testWidgetIntentTitlesUseCatalogKeys() throws {
        try requireRepository()
        let strings = try catalogStrings()
        let intents = try String(
            contentsOf: Self.repoRoot.appendingPathComponent("Widgets/FlightIntents.swift"),
            encoding: .utf8
        )
        let regex = try NSRegularExpression(
            pattern: #"LocalizedStringResource\(stringLiteral: "([^"]+)"\)"#
        )
        let range = NSRange(intents.startIndex..<intents.endIndex, in: intents)
        let keys = regex.matches(in: intents, range: range).compactMap { match -> String? in
            guard let keyRange = Range(match.range(at: 1), in: intents) else { return nil }
            return String(intents[keyRange])
        }
        XCTAssertFalse(keys.isEmpty, "expected the widget intents to declare their titles")
        for key in keys {
            XCTAssertNotNil(strings[key], "intent title \(key) is not a catalog key")
        }
    }

    func testLegalDocumentsExistWithRequiredCopy() throws {
        try requireRepository()
        XCTAssertEqual(Self.legalDocuments.count, 5)
        let directory = Self.repoRoot.appendingPathComponent("Docs/legal")
        for document in Self.legalDocuments {
            let url = directory.appendingPathComponent("\(document.name).html")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: url.path),
                "missing Docs/legal/\(document.name).html"
            )
            let html = try read(url)
            XCTAssertGreaterThan(html.count, 600, "\(document.name).html looks empty")
            XCTAssertTrue(html.contains("</html>"), "\(document.name).html is not a complete document")
            for phrase in document.phrases {
                XCTAssertNotNil(
                    html.range(of: phrase, options: .caseInsensitive),
                    "\(document.name).html must mention \(phrase)"
                )
            }
        }
    }

    func testInfoPlistDeclaresEncryptionSceneLifecycleAndAudio() throws {
        try requireRepository()
        let plist = try read(appDirectory.appendingPathComponent("Info.plist"))
        XCTAssertTrue(plist.contains("ITSAppUsesNonExemptEncryption"))
        XCTAssertTrue(plist.contains("UIApplicationSceneManifest"))
        XCTAssertTrue(plist.contains("<string>audio</string>"))
        XCTAssertFalse(plist.contains("35F9.1"))
    }

    func testAlternateIconSetsMatchTheVariantNames() throws {
        try requireRepository()
        let catalogRoot = appDirectory.appendingPathComponent("Assets.xcassets")
        for name in Self.alternateVariants where name != "TerminalPaper" {
            let set = catalogRoot.appendingPathComponent("AppIcon-\(name).appiconset")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: set.path),
                "missing AppIcon-\(name).appiconset"
            )
            XCTAssertTrue(FileManager.default.fileExists(atPath: set.appendingPathComponent("Contents.json").path))
            let images = try FileManager.default.contentsOfDirectory(atPath: set.path)
                .filter { $0.hasSuffix(".png") }
            XCTAssertGreaterThanOrEqual(images.count, 13, "\(name) icon set is incomplete")
            XCTAssertTrue(images.contains("icon-1024.png"), "\(name) lacks the marketing icon")
        }

        let alternateDirectory = appDirectory.appendingPathComponent("Resources/AltIcons")
        let alternates = try FileManager.default.contentsOfDirectory(atPath: alternateDirectory.path)
        var variants: Set<String> = []
        for file in alternates where file.hasSuffix(".png") {
            let parts = file.split(separator: "-")
            guard parts.count == 3 else { continue }
            variants.insert(String(parts[1]))
        }
        XCTAssertEqual(variants, Set(Self.alternateVariants))
    }
}
