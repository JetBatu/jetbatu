import Foundation
import SwiftUI

enum L10n {
    static let appLoading = "app.loading"
    static let appSubtitle = "app.subtitle"
    static let appTitle = "app.title"
    static let cockpitLongHaulBanner = "cockpit.longHaul.banner"
    static let cockpitSpeedStandard = "cockpit.speed.standard"
    static let cockpitSpeedSupersonic = "cockpit.speed.supersonic"
    static let liveActivityLongHaul = "liveActivity.longHaul"
    static let liveActivityRemaining = "liveActivity.remaining"
    static let menubarIdle = "menubar.idle"
    static let menubarLand = "menubar.land"
    static let menubarOpen = "menubar.open"
    static let menubarPause = "menubar.pause"
    static let menubarResume = "menubar.resume"
    static let plannerMinutes = "planner.minutes"
    static let widgetFlightSummaryDepart = "widget.flightSummary.depart"
    static let widgetFlightSummaryDescription = "widget.flightSummary.description"
    static let widgetFlightSummaryIdle = "widget.flightSummary.idle"
    static let widgetFlightSummaryTitle = "widget.flightSummary.title"
    static let widgetLongHaulRefresh = "widget.longHaul.refresh"
    static let widgetPaused = "widget.paused"
    static let widgetQuickBoardingAction = "widget.quickBoarding.action"
    static let widgetQuickBoardingDescription = "widget.quickBoarding.description"
    static let widgetQuickBoardingTitle = "widget.quickBoarding.title"
    static let widgetTapToBoard = "widget.tapToBoard"

    static let allKeys: [String] = [
        "app.loading",
        "app.subtitle",
        "app.title",
        "cockpit.longHaul.banner",
        "cockpit.speed.standard",
        "cockpit.speed.supersonic",
        "liveActivity.longHaul",
        "liveActivity.remaining",
        "menubar.idle",
        "menubar.land",
        "menubar.open",
        "menubar.pause",
        "menubar.resume",
        "planner.minutes",
        "widget.flightSummary.depart",
        "widget.flightSummary.description",
        "widget.flightSummary.idle",
        "widget.flightSummary.title",
        "widget.longHaul.refresh",
        "widget.paused",
        "widget.quickBoarding.action",
        "widget.quickBoarding.description",
        "widget.quickBoarding.title",
        "widget.tapToBoard"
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
