import Foundation
import SwiftUI

enum L10n {
    static let appLoading = "app.loading"
    static let appSubtitle = "app.subtitle"
    static let appTitle = "app.title"
    static let watchIdle = "watch.idle"
    static let watchWidgetCockpitAccessibility = "watchWidget.cockpit.accessibility"
    static let watchWidgetCockpitTitle = "watchWidget.cockpit.title"

    static let allKeys: [String] = [
        "app.loading",
        "app.subtitle",
        "app.title",
        "watch.idle",
        "watchWidget.cockpit.accessibility",
        "watchWidget.cockpit.title"
    ]

    private final class BundleToken {}

    static var bundle: Bundle {
        Bundle(for: BundleToken.self)
    }

    static func string(_ key: String) -> String {
        NSLocalizedString(key, bundle: bundle, comment: "")
    }

    static func formatted(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), arguments: arguments)
    }
}

extension Text {
    init(key: String) {
        self.init(LocalizedStringKey(key))
    }
}
