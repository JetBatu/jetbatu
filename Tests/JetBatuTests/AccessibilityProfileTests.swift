import CockpitDesign
import Foundation
import SwiftUI
import XCTest
@testable import JetBatu

final class AccessibilityProfileTests: XCTestCase {
    private static let reportName = "g7-accessibility.json"

    private func expect(_ name: String, _ condition: Bool, _ detail: String, file: StaticString = #filePath, line: UInt = #line) {
        _ = try? ArtifactWriter.appendRecords(
            [["name": name, "passed": condition, "detail": detail]],
            key: "checks",
            identity: "name",
            name: Self.reportName
        )
        XCTAssertTrue(condition, "\(name): \(detail)", file: file, line: line)
    }

    func testLegacyAndCompactDeviceProfiles() throws {
        let legacy = DevicePerformanceProfile.make(totalMemoryBytes: 3_400_000_000)
        let constrained = DevicePerformanceProfile.make(totalMemoryBytes: 4_000_000_000)
        let modern = DevicePerformanceProfile.make(totalMemoryBytes: 8_000_000_000)

        expect("legacy-tier-under-3.5gb", legacy.tier == .legacy, "3.4 GB resolves to legacy")
        expect("legacy-disables-elevation", !legacy.allowsRealisticElevation, "legacy profile keeps flat maps")
        expect("legacy-disables-flyover", !legacy.allowsMapFlyover, "legacy profile drops flyover")
        expect(
            "legacy-reduced-samples",
            legacy.routeSampleCount < modern.routeSampleCount,
            "legacy samples fewer route points"
        )
        expect("constrained-tier", constrained.tier == .constrained, "4 GB resolves to constrained")
        expect("modern-tier", modern.tier == .full, "8 GB resolves to full tier")
        expect(
            "legacy-threshold-constant",
            DevicePerformanceProfile.legacyMemoryThresholdBytes == 3_500_000_000,
            "threshold"
        )
        expect("legacy-identifier", legacy.isLegacyDevice, "isLegacyDevice true under 3.5 GB")
        expect("modern-identifier", !modern.isLegacyDevice, "isLegacyDevice false above 5 GB")
    }

    func testEveryThemeMeetsContrastAndOpaqueFallbacks() throws {
        for theme in CockpitTheme.allCases {
            let palette = CockpitTheme.palette(for: theme)
            let primary = palette.primaryText.contrastRatio(against: palette.background)
            let secondary = palette.secondaryText.contrastRatio(against: palette.background)
            let accent = palette.accent.contrastRatio(against: palette.background)
            expect("contrast-primary-\(theme.rawValue)", primary >= 4.5, "primary text contrast \(primary)")
            expect("contrast-secondary-\(theme.rawValue)", secondary >= 3.0, "secondary text contrast \(secondary)")
            expect("contrast-accent-\(theme.rawValue)", accent >= 1.4, "accent contrast \(accent)")

            let opaque = palette.surface(reduceTransparency: true)
            expect(
                "reduce-transparency-\(theme.rawValue)",
                opaque.alpha == 1.0,
                "opaque fallback alpha \(opaque.alpha)"
            )

            let increased = palette.increasedContrast()
            let increasedPrimary = increased.primaryText.contrastRatio(against: increased.background)
            expect(
                "increased-contrast-\(theme.rawValue)",
                increasedPrimary >= primary - 0.01,
                "increased contrast \(increasedPrimary) vs base \(primary)"
            )
        }
    }

    func testReduceMotionDisablesEveryAnimation() throws {
        let reduced = AccessibilityProfile(reduceMotion: true)
        let standard = AccessibilityProfile(reduceMotion: false)
        expect("reduce-motion-globe", !reduced.allowsAnimatedGlobe, "globe rotation off")
        expect("reduce-motion-splitflap", !reduced.allowsSplitFlapMotion, "split-flap off")
        expect("reduce-motion-map", !reduced.allowsMapFlyoverMotion, "map flyover off")
        expect("standard-motion-globe", standard.allowsAnimatedGlobe, "globe rotation on by default")
        expect("standard-motion-map", standard.allowsMapFlyoverMotion, "flyover on by default")
        expect(
            "reduce-transparency-falls-back",
            AccessibilityProfile(reduceTransparency: true)
                .allowsTranslucency(device: .make(totalMemoryBytes: 8_000_000_000)) == false,
            "translucency disabled when Reduce Transparency is on"
        )
        expect(
            "standard-transparency-on-capable-device",
            standard.allowsTranslucency(device: .make(totalMemoryBytes: 8_000_000_000)),
            "translucency kept when the user has not asked for opaque surfaces"
        )
    }

    func testDifferentiateWithoutColorAndHitTargets() throws {
        let profile = AccessibilityProfile(differentiateWithoutColor: true)
        expect(
            "non-colour-cue-selected",
            profile.requiresNonColorCue(isSelected: true),
            "selected state needs a cue"
        )
        expect(
            "non-colour-cue-unselected",
            !profile.requiresNonColorCue(isSelected: false),
            "unselected needs no cue"
        )
        expect("hit-target-44", AccessibilityProfile.standard.minimumHitTargetPoints == 44, "44 pt minimum")
        expect(
            "scrolling-fallback",
            AccessibilityProfile(isAccessibilitySize: true).requiresScrollingFallback(contentWidth: 340),
            "accessibility sizes fall back to scrolling"
        )
        let identifiers = AccessibilityIdentifier.all
        expect("identifier-count", identifiers.count >= 25, "identifier registry holds \(identifiers.count) ids")
        expect("identifier-unique", Set(identifiers).count == identifiers.count, "identifiers are unique")
        expect(
            "identifier-boarding-pass",
            identifiers.contains(AccessibilityIdentifier.boardingPassTearAction),
            "tear action id"
        )
        expect("identifier-cockpit", identifiers.contains(AccessibilityIdentifier.cockpitRoot), "cockpit id")
    }

    func testAccessibilityWiringIsPresentInSource() throws {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let boardingPass = repository.appendingPathComponent(
            "Packages/CockpitDesign/Sources/CockpitDesign/BoardingPassView.swift"
        )
        let source = try String(contentsOf: boardingPass, encoding: .utf8)
        expect(
            "boarding-pass-accessibility-action",
            source.contains(".accessibilityAction(named:") && source.contains("copy.boardAction"),
            "the pass exposes a named accessibility action using the board copy"
        )
        expect(
            "boarding-pass-accessibility-label",
            source.contains(".accessibilityLabel(Text(copy.accessibilityLabel))"),
            "label wired"
        )

        let cockpit = try String(
            contentsOf: repository.appendingPathComponent("App/ScreensCockpit.swift"),
            encoding: .utf8
        )
        expect(
            "cockpit-reduce-motion-gating",
            cockpit.contains("allowsCameraMotion") && cockpit.contains("allowsMapFlyoverMotion"),
            "map camera motion gated on Reduce Motion"
        )

        let root = try String(
            contentsOf: repository.appendingPathComponent("App/RootView.swift"),
            encoding: .utf8
        )
        expect("root-view-viewthatfits", root.contains("ViewThatFits"), "onboarding uses ViewThatFits")
        let hitTargets = root.components(separatedBy: ".frame(minHeight: 44)").count - 1
        expect("hit-target-count", hitTargets >= 2, "root view declares \(hitTargets) 44 pt targets")
    }
}
