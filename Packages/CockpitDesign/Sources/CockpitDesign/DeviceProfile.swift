import Foundation

public struct DevicePerformanceProfile: Sendable, Equatable {
    public enum Tier: String, Sendable, CaseIterable {
        case full
        case constrained
        case legacy
    }

    public static let legacyMemoryThresholdBytes: UInt64 = 3_500_000_000
    public static let constrainedMemoryThresholdBytes: UInt64 = 5_000_000_000

    public let tier: Tier
    public let totalMemoryBytes: UInt64

    public init(tier: Tier, totalMemoryBytes: UInt64) {
        self.tier = tier
        self.totalMemoryBytes = totalMemoryBytes
    }

    public static func tier(forMemoryBytes bytes: UInt64) -> Tier {
        if bytes < legacyMemoryThresholdBytes { return .legacy }
        if bytes < constrainedMemoryThresholdBytes { return .constrained }
        return .full
    }

    public static func make(totalMemoryBytes: UInt64) -> DevicePerformanceProfile {
        DevicePerformanceProfile(tier: tier(forMemoryBytes: totalMemoryBytes), totalMemoryBytes: totalMemoryBytes)
    }

    public static func current(processInfo: ProcessInfo = .processInfo) -> DevicePerformanceProfile {
        make(totalMemoryBytes: processInfo.physicalMemory)
    }

    public var allowsMapFlyover: Bool {
        tier == .full
    }

    public var allowsRealisticElevation: Bool {
        tier == .full
    }

    public var allowsTranslucency: Bool {
        tier != .legacy
    }

    public var allowsSplitFlapAnimation: Bool {
        tier != .legacy
    }

    public var allowsWorldLogbookOverlay: Bool {
        tier == .full
    }

    public var routeSampleCount: Int {
        switch tier {
        case .full: return 121
        case .constrained: return 61
        case .legacy: return 31
        }
    }

    public var mapRenderScale: Double {
        switch tier {
        case .full: return 1.0
        case .constrained: return 0.75
        case .legacy: return 0.5
        }
    }

    public var animationDuration: TimeInterval {
        switch tier {
        case .full: return 1.6
        case .constrained: return 1.1
        case .legacy: return 0.0
        }
    }

    public var isLegacyDevice: Bool {
        tier == .legacy
    }
}

public enum FocusPolicy {
    public static let liveActivityMaximumSeconds: TimeInterval = 8 * 60 * 60
    public static let strictGraceOptions: [TimeInterval] = [15, 20, 30]
    public static let defaultStrictGraceSeconds: TimeInterval = 20

    public static func liveActivityWindow(plannedSeconds: TimeInterval) -> TimeInterval {
        min(max(0, plannedSeconds), liveActivityMaximumSeconds)
    }

    public static func exceedsLiveActivityCap(plannedSeconds: TimeInterval) -> Bool {
        plannedSeconds > liveActivityMaximumSeconds
    }

    public static func refreshBannerKey(plannedSeconds: TimeInterval) -> String? {
        exceedsLiveActivityCap(plannedSeconds: plannedSeconds) ? "cockpit.longHaul.banner" : nil
    }

    public static func isDiversion(backgroundedSeconds: TimeInterval, grace: TimeInterval) -> Bool {
        backgroundedSeconds > max(0, grace)
    }

    public static func clampGrace(_ seconds: TimeInterval) -> TimeInterval {
        let options = strictGraceOptions
        return options.min(by: { abs($0 - seconds) < abs($1 - seconds) }) ?? defaultStrictGraceSeconds
    }
}

public struct AccessibilityProfile: Sendable, Equatable {
    public var reduceMotion: Bool
    public var reduceTransparency: Bool
    public var increasedContrast: Bool
    public var differentiateWithoutColor: Bool
    public var boldText: Bool
    public var isAccessibilitySize: Bool
    public var isCompactWidth: Bool

    public init(
        reduceMotion: Bool = false,
        reduceTransparency: Bool = false,
        increasedContrast: Bool = false,
        differentiateWithoutColor: Bool = false,
        boldText: Bool = false,
        isAccessibilitySize: Bool = false,
        isCompactWidth: Bool = false
    ) {
        self.reduceMotion = reduceMotion
        self.reduceTransparency = reduceTransparency
        self.increasedContrast = increasedContrast
        self.differentiateWithoutColor = differentiateWithoutColor
        self.boldText = boldText
        self.isAccessibilitySize = isAccessibilitySize
        self.isCompactWidth = isCompactWidth
    }

    public static let standard = AccessibilityProfile()

    public var allowsAnimatedGlobe: Bool {
        !reduceMotion
    }

    public var allowsSplitFlapMotion: Bool {
        !reduceMotion
    }

    public var allowsMapFlyoverMotion: Bool {
        !reduceMotion
    }

    public func allowsTranslucency(device: DevicePerformanceProfile) -> Bool {
        !reduceTransparency && device.allowsTranslucency
    }

    public func requiresNonColorCue(isSelected: Bool) -> Bool {
        differentiateWithoutColor || increasedContrast ? isSelected : false
    }

    public var minimumHitTargetPoints: Double {
        44.0
    }

    public func requiresScrollingFallback(contentWidth: Double) -> Bool {
        isAccessibilitySize || (isCompactWidth && contentWidth > 320)
    }
}

public enum AccessibilityIdentifier {
    public static let onboardingRoot = "onboarding.root"
    public static let onboardingCallsignField = "onboarding.callsign"
    public static let onboardingHomeBasePicker = "onboarding.homeBase"
    public static let onboardingContinue = "onboarding.continue"
    public static let plannerRoot = "planner.root"
    public static let plannerOriginButton = "planner.origin"
    public static let plannerDurationStepper = "planner.duration"
    public static let plannerSpeedPicker = "planner.speedMode"
    public static let plannerSuggestionList = "planner.suggestions"
    public static let boardingPassCard = "boardingPass.card"
    public static let boardingPassTearAction = "boardingPass.tear"
    public static let cockpitRoot = "cockpit.root"
    public static let cockpitRemainingTimer = "cockpit.remaining"
    public static let cockpitMapModePicker = "cockpit.mapMode"
    public static let cockpitStrictModeToggle = "cockpit.strictMode"
    public static let cockpitLandButton = "cockpit.land"
    public static let landingRoot = "landing.root"
    public static let landingStampButton = "landing.stamp"
    public static let stampCanvas = "stamp.canvas"
    public static let logbookRoot = "logbook.root"
    public static let logbookRow = "logbook.row"
    public static let statisticsRoot = "statistics.root"
    public static let customizationRoot = "customization.root"
    public static let settingsRoot = "settings.root"
    public static let legalPrivacy = "legal.privacy"
    public static let legalTerms = "legal.terms"
    public static let legalDataTransparency = "legal.dataTransparency"
    public static let legalLicenses = "legal.licenses"
    public static let legalAbout = "legal.about"

    public static let all: [String] = [
        onboardingRoot, onboardingCallsignField, onboardingHomeBasePicker, onboardingContinue,
        plannerRoot, plannerOriginButton, plannerDurationStepper, plannerSpeedPicker, plannerSuggestionList,
        boardingPassCard, boardingPassTearAction,
        cockpitRoot, cockpitRemainingTimer, cockpitMapModePicker, cockpitStrictModeToggle, cockpitLandButton,
        landingRoot, landingStampButton, stampCanvas,
        logbookRoot, logbookRow, statisticsRoot, customizationRoot, settingsRoot,
        legalPrivacy, legalTerms, legalDataTransparency, legalLicenses, legalAbout,
    ]
}
