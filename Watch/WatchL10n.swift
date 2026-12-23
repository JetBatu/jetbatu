import Foundation
import SwiftUI

enum L10n {
    static let appLoading = "app.loading"
    static let appSubtitle = "app.subtitle"
    static let appTitle = "app.title"
    static let cockpitDiversions = "cockpit.diversions"
    static let cockpitGracePeriod = "cockpit.gracePeriod"
    static let cockpitGraceSeconds = "cockpit.graceSeconds"
    static let cockpitKeepAwake = "cockpit.keepAwake"
    static let cockpitLand = "cockpit.land"
    static let cockpitLongHaulBanner = "cockpit.longHaul.banner"
    static let cockpitMapMode = "cockpit.mapMode"
    static let cockpitMapModeFollowAircraft = "cockpit.mapMode.followAircraft"
    static let cockpitMapModeFullRoute = "cockpit.mapMode.fullRoute"
    static let cockpitNoActiveFlight = "cockpit.noActiveFlight"
    static let cockpitOpenPlanner = "cockpit.openPlanner"
    static let cockpitRemaining = "cockpit.remaining"
    static let cockpitSpeedStandard = "cockpit.speed.standard"
    static let cockpitSpeedSupersonic = "cockpit.speed.supersonic"
    static let cockpitStrictMode = "cockpit.strictMode"
    static let cockpitStrictModeExplainer = "cockpit.strictMode.explainer"
    static let cockpitTitle = "cockpit.title"
    static let landingCollectStamp = "landing.collectStamp"
    static let landingSkipStamp = "landing.skipStamp"
    static let landingSummary = "landing.summary"
    static let landingTitle = "landing.title"
    static let logbookEmpty = "logbook.empty"
    static let logbookNewFlight = "logbook.newFlight"
    static let logbookStamped = "logbook.stamped"
    static let logbookStore = "logbook.store"
    static let logbookSummary = "logbook.summary"
    static let logbookTitle = "logbook.title"
    static let logbookWorldMap = "logbook.worldMap"
    static let plannerCityToDuration = "planner.cityToDuration"
    static let plannerDestinations = "planner.destinations"
    static let plannerDuration = "planner.duration"
    static let plannerDurationToCity = "planner.durationToCity"
    static let plannerLogbook = "planner.logbook"
    static let plannerMinutes = "planner.minutes"
    static let plannerNearestAvailableRoutes = "planner.nearestAvailableRoutes"
    static let plannerOrigin = "planner.origin"
    static let plannerPickOrigin = "planner.pickOrigin"
    static let plannerSearch = "planner.search"
    static let plannerSpeedStandard = "planner.speed.standard"
    static let plannerSpeedSupersonic = "planner.speed.supersonic"
    static let plannerSpeedMode = "planner.speedMode"
    static let plannerSuggestedRoutes = "planner.suggestedRoutes"
    static let plannerTitle = "planner.title"
    static let watchCockpitTitle = "watch.cockpit.title"
    static let watchDepart = "watch.depart"
    static let watchIdle = "watch.idle"
    static let watchLand = "watch.land"
    static let watchPause = "watch.pause"
    static let watchPaused = "watch.paused"
    static let watchQuickDepartTitle = "watch.quickDepart.title"
    static let watchResume = "watch.resume"
    static let watchSummaryFlights = "watch.summary.flights"
    static let watchSummaryMinutes = "watch.summary.minutes"
    static let watchSummaryStamps = "watch.summary.stamps"
    static let watchSummaryTitle = "watch.summary.title"

    static let allKeys: [String] = [
        "app.loading",
        "app.subtitle",
        "app.title",
        "cockpit.diversions",
        "cockpit.gracePeriod",
        "cockpit.graceSeconds",
        "cockpit.keepAwake",
        "cockpit.land",
        "cockpit.longHaul.banner",
        "cockpit.mapMode",
        "cockpit.mapMode.followAircraft",
        "cockpit.mapMode.fullRoute",
        "cockpit.noActiveFlight",
        "cockpit.openPlanner",
        "cockpit.remaining",
        "cockpit.speed.standard",
        "cockpit.speed.supersonic",
        "cockpit.strictMode",
        "cockpit.strictMode.explainer",
        "cockpit.title",
        "landing.collectStamp",
        "landing.skipStamp",
        "landing.summary",
        "landing.title",
        "logbook.empty",
        "logbook.newFlight",
        "logbook.stamped",
        "logbook.store",
        "logbook.summary",
        "logbook.title",
        "logbook.worldMap",
        "planner.cityToDuration",
        "planner.destinations",
        "planner.duration",
        "planner.durationToCity",
        "planner.logbook",
        "planner.minutes",
        "planner.nearestAvailableRoutes",
        "planner.origin",
        "planner.pickOrigin",
        "planner.search",
        "planner.speed.standard",
        "planner.speed.supersonic",
        "planner.speedMode",
        "planner.suggestedRoutes",
        "planner.title",
        "watch.cockpit.title",
        "watch.depart",
        "watch.idle",
        "watch.land",
        "watch.pause",
        "watch.paused",
        "watch.quickDepart.title",
        "watch.resume",
        "watch.summary.flights",
        "watch.summary.minutes",
        "watch.summary.stamps",
        "watch.summary.title"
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
