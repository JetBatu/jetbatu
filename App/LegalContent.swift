import CockpitDesign
import Foundation

enum LegalDocument: String, CaseIterable, Identifiable {
    case privacy
    case terms
    case dataTransparency = "data-transparency"
    case licenses
    case about

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .privacy: return L10n.legalPrivacyTitle
        case .terms: return L10n.legalTermsTitle
        case .dataTransparency: return L10n.legalDataTransparencyTitle
        case .licenses: return L10n.legalLicensesTitle
        case .about: return L10n.legalAboutTitle
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .privacy: return AccessibilityIdentifier.legalPrivacy
        case .terms: return AccessibilityIdentifier.legalTerms
        case .dataTransparency: return AccessibilityIdentifier.legalDataTransparency
        case .licenses: return AccessibilityIdentifier.legalLicenses
        case .about: return AccessibilityIdentifier.legalAbout
        }
    }

    var resourceName: String { rawValue }
}

enum LegalContentLoader {
    static func htmlURL(for document: LegalDocument, bundle: Bundle = L10n.bundle) -> URL? {
        bundle.url(forResource: document.resourceName, withExtension: "html")
    }

    static func html(for document: LegalDocument, bundle: Bundle = L10n.bundle) -> String? {
        guard let url = htmlURL(for: document, bundle: bundle) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    static func plainText(for document: LegalDocument, bundle: Bundle = L10n.bundle) -> String {
        guard let html = html(for: document, bundle: bundle) else {
            return L10n.string(document.titleKey)
        }
        return plainText(fromHTML: html)
    }

    static func plainText(fromHTML html: String) -> String {
        var text = html
        if let styleStart = text.range(of: "<style"),
            let styleEnd = text.range(of: "</style>", range: styleStart.lowerBound..<text.endIndex)
        {
            text.removeSubrange(styleStart.lowerBound..<styleEnd.upperBound)
        }
        for block in ["<script", "</script>"] where text.contains(block) {
            while let start = text.range(of: "<script"),
                let end = text.range(of: "</script>", range: start.lowerBound..<text.endIndex)
            {
                text.removeSubrange(start.lowerBound..<end.upperBound)
            }
        }
        text = text.replacingOccurrences(of: "</p>", with: "\n\n")
        text = text.replacingOccurrences(of: "</li>", with: "\n")
        text = text.replacingOccurrences(of: "<br>", with: "\n")
        text = text.replacingOccurrences(of: "</h1>", with: "\n\n")
        text = text.replacingOccurrences(of: "</h2>", with: "\n\n")
        text = text.replacingOccurrences(of: "<li>", with: "• ")
        text = stripTags(text)
        text = decodeEntities(text)
        let lines = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let joined = lines.joined(separator: "\n")
        while joined.contains("\n\n\n") {
            return joined.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return joined.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripTags(_ input: String) -> String {
        var output = ""
        var insideTag = false
        for character in input {
            if character == "<" {
                insideTag = true
                continue
            }
            if character == ">" {
                insideTag = false
                continue
            }
            if !insideTag { output.append(character) }
        }
        return output
    }

    private static func decodeEntities(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&ndash;", with: "–")
    }
}
