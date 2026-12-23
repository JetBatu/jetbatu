import SwiftUI
import XCTest

@testable import CockpitDesign

final class ThemeTests: XCTestCase {
    func testSixThemesExist() {
        XCTAssertEqual(CockpitTheme.allCases.count, 6)
        XCTAssertEqual(CockpitTheme.selectableCases.count, 6)
        XCTAssertEqual(
            Set(CockpitTheme.allCases.map(\.rawValue)),
            ["terminalPaper", "oledCockpit", "radarEmerald", "concordeSlate", "sunsetApproach", "systemAuto"]
        )
        for theme in CockpitTheme.allCases {
            XCTAssertEqual(theme.titleKey, "theme.\(theme.rawValue).title")
            XCTAssertEqual(theme.detailKey, "theme.\(theme.rawValue).detail")
        }
    }

    func testSystemAutoResolvesPerScheme() {
        XCTAssertEqual(CockpitTheme.systemAuto.resolved(for: .dark), .oledCockpit)
        XCTAssertEqual(CockpitTheme.systemAuto.resolved(for: .light), .terminalPaper)
        XCTAssertEqual(CockpitTheme.radarEmerald.resolved(for: .light), .radarEmerald)
    }

    func testEveryPaletteMeetsTextContrastGuidance() {
        for theme in CockpitTheme.allCases where theme != .systemAuto {
            let palette = CockpitTheme.palette(for: theme)
            XCTAssertGreaterThanOrEqual(
                palette.minimumTextContrast,
                4.5,
                "\(theme.rawValue) secondary text falls below the 4.5:1 contrast floor"
            )
        }
    }

    func testIncreasedContrastPushesTextToTheExtremes() {
        for theme in CockpitTheme.allCases where theme != .systemAuto {
            let standard = CockpitTheme.palette(for: theme)
            let increased = standard.increasedContrast()
            let isLightBackground = standard.background.relativeLuminance > 0.5
            let expected = isLightBackground ? 0.0 : 1.0
            XCTAssertEqual(increased.primaryText.relativeLuminance, expected, accuracy: 1e-9, theme.rawValue)
            XCTAssertGreaterThanOrEqual(increased.minimumTextContrast, standard.minimumTextContrast)
        }
    }

    func testContrastRequestRoutesToTheIncreasedVariant() {
        let standard = CockpitTheme.terminalPaper.palette(for: .light, contrast: .standard)
        let increased = CockpitTheme.terminalPaper.palette(for: .light, contrast: .increased)
        XCTAssertNotEqual(standard.primaryText, increased.primaryText)
        XCTAssertEqual(increased.surface, increased.surfaceOpaque)
    }

    func testReduceTransparencySubstitutesTheOpaqueSurface() {
        let palette = CockpitTheme.palette(for: .oledCockpit)
        XCTAssertEqual(palette.surface(reduceTransparency: true), palette.surfaceOpaque)
        XCTAssertEqual(palette.surface(reduceTransparency: false), palette.surface)
        XCTAssertLessThan(palette.surface.alpha, 1.0)
        XCTAssertEqual(palette.surfaceOpaque.alpha, 1.0)
    }

    func testColourMathIsBoundedAndBlends() {
        let red = RGBAColor(hex: 0xFF0000)
        XCTAssertEqual(red.red, 1.0, accuracy: 1e-9)
        XCTAssertEqual(red.green, 0.0, accuracy: 1e-9)
        let clamped = RGBAColor(red: 5, green: -3, blue: 0.5, alpha: 9)
        XCTAssertEqual(clamped.red, 1.0)
        XCTAssertEqual(clamped.green, 0.0)
        XCTAssertEqual(clamped.alpha, 1.0)
        let grey = RGBAColor(hex: 0x808080)
        XCTAssertEqual(grey.withAlpha(0.5).alpha, 0.5, accuracy: 1e-9)
        let blended = red.blended(onto: grey, ratio: 0.5)
        XCTAssertEqual(blended.red, (1.0 + grey.red) / 2, accuracy: 1e-9)
        XCTAssertGreaterThan(
            RGBAColor(hex: 0xFFFFFF).contrastRatio(against: RGBAColor(hex: 0x000000)),
            20
        )
    }

    func testCustomizationEnumerationsHaveTheRequiredCounts() {
        XCTAssertEqual(PassportCover.allCases.count, 5)
        XCTAssertEqual(StampInk.allCases.count, 4)
        XCTAssertEqual(AircraftSilhouette.allCases.count, 4)
        XCTAssertEqual(AppIconVariant.allCases.count, 4)
        for cover in PassportCover.allCases {
            XCTAssertEqual(cover.titleKey, "cover.\(cover.rawValue).title")
        }
        for ink in StampInk.allCases {
            XCTAssertEqual(ink.titleKey, "ink.\(ink.rawValue).title")
        }
        for aircraft in AircraftSilhouette.allCases {
            XCTAssertEqual(aircraft.titleKey, "aircraft.\(aircraft.rawValue).title")
        }
    }

    func testAppIconVariantsMapToTheGeneratedFiles() {
        XCTAssertNil(AppIconVariant.terminalPaper.alternateName)
        XCTAssertEqual(AppIconVariant.oledCockpit.alternateName, "AppIcon-OLEDCockpit")
        XCTAssertEqual(AppIconVariant.radarEmerald.assetFileName, "AppIcon-RadarEmerald-1024.png")
        XCTAssertEqual(AppIconVariant.concordeSlate.bundleName, "ConcordeSlate")
        for variant in AppIconVariant.allCases {
            XCTAssertTrue(variant.assetFileName.hasPrefix("AppIcon-"))
            XCTAssertTrue(variant.assetFileName.hasSuffix("-1024.png"))
        }
    }

    func testCustomizationSelectionRoundTripsThroughIndices() {
        let selection = CustomizationSelection.fromIndices(themeIndex: 2, coverIndex: 3, inkIndex: 1, aircraftIndex: 2)
        XCTAssertEqual(selection.theme, CockpitTheme.allCases[2])
        XCTAssertEqual(selection.coverIndex, 3)
        XCTAssertEqual(selection.inkIndex, 1)
        XCTAssertEqual(selection.aircraftIndex, 2)
        let clamped = CustomizationSelection.fromIndices(themeIndex: 99, coverIndex: -5, inkIndex: 99, aircraftIndex: -1)
        XCTAssertEqual(clamped.theme, CockpitTheme.allCases[CockpitTheme.allCases.count - 1])
        XCTAssertEqual(clamped.cover, PassportCover.allCases[0])
        XCTAssertEqual(CustomizationSelection.default.theme, .systemAuto)
    }

    func testAircraftOutlinesStayInsideTheUnitSquare() {
        for silhouette in AircraftSilhouette.allCases {
            let box = silhouette.boundingBox
            XCTAssertGreaterThanOrEqual(box.minX, 0, silhouette.rawValue)
            XCTAssertLessThanOrEqual(box.maxX, 1, silhouette.rawValue)
            XCTAssertGreaterThanOrEqual(box.minY, 0, silhouette.rawValue)
            XCTAssertLessThanOrEqual(box.maxY, 1, silhouette.rawValue)
            XCTAssertGreaterThanOrEqual(silhouette.normalizedOutline.count, 6)
        }
    }
}

final class DeviceAndPolicyTests: XCTestCase {
    func testLegacyTierBoundaryIsThreePointFiveGigabytes() {
        XCTAssertEqual(DevicePerformanceProfile.legacyMemoryThresholdBytes, 3_500_000_000)
        XCTAssertEqual(DevicePerformanceProfile.tier(forMemoryBytes: 2_000_000_000), .legacy)
        XCTAssertEqual(DevicePerformanceProfile.tier(forMemoryBytes: 3_499_999_999), .legacy)
        XCTAssertEqual(DevicePerformanceProfile.tier(forMemoryBytes: 3_500_000_000), .constrained)
        XCTAssertEqual(DevicePerformanceProfile.tier(forMemoryBytes: 4_999_999_999), .constrained)
        XCTAssertEqual(DevicePerformanceProfile.tier(forMemoryBytes: 6_000_000_000), .full)
    }

    func testLegacyDevicesDropExpensiveRendering() {
        let legacy = DevicePerformanceProfile.make(totalMemoryBytes: 2_000_000_000)
        XCTAssertTrue(legacy.isLegacyDevice)
        XCTAssertFalse(legacy.allowsMapFlyover)
        XCTAssertFalse(legacy.allowsRealisticElevation)
        XCTAssertFalse(legacy.allowsTranslucency)
        XCTAssertFalse(legacy.allowsSplitFlapAnimation)
        XCTAssertEqual(legacy.routeSampleCount, 31)
        XCTAssertEqual(legacy.animationDuration, 0)
        let full = DevicePerformanceProfile.make(totalMemoryBytes: 8_000_000_000)
        XCTAssertTrue(full.allowsMapFlyover)
        XCTAssertEqual(full.routeSampleCount, 121)
        XCTAssertEqual(DevicePerformanceProfile.make(totalMemoryBytes: 8_000_000_000).mapRenderScale, 1.0)
        XCTAssertLessThan(
            DevicePerformanceProfile.make(totalMemoryBytes: 2_000_000_000).mapRenderScale,
            DevicePerformanceProfile.make(totalMemoryBytes: 4_000_000_000).mapRenderScale
        )
    }

    func testCurrentProfileReportsPhysicalMemory() {
        let profile = DevicePerformanceProfile.current()
        XCTAssertGreaterThan(profile.totalMemoryBytes, 0)
        XCTAssertTrue(DevicePerformanceProfile.Tier.allCases.contains(profile.tier))
    }

    func testLiveActivityIsCappedAtEightHours() {
        XCTAssertEqual(FocusPolicy.liveActivityMaximumSeconds, 8 * 60 * 60)
        XCTAssertEqual(FocusPolicy.liveActivityWindow(plannedSeconds: 27_000), 27_000)
        XCTAssertEqual(FocusPolicy.liveActivityWindow(plannedSeconds: 30_000), 28_800)
        XCTAssertFalse(FocusPolicy.exceedsLiveActivityCap(plannedSeconds: 28_800))
        XCTAssertTrue(FocusPolicy.exceedsLiveActivityCap(plannedSeconds: 28_801))
        XCTAssertNil(FocusPolicy.refreshBannerKey(plannedSeconds: 3_600))
        XCTAssertEqual(FocusPolicy.refreshBannerKey(plannedSeconds: 30_000), "cockpit.longHaul.banner")
        XCTAssertEqual(FocusPolicy.liveActivityWindow(plannedSeconds: -100), 0)
    }

    func testStrictModeGraceOptionsAndDiversionRule() {
        XCTAssertEqual(FocusPolicy.strictGraceOptions, [15, 20, 30])
        XCTAssertEqual(FocusPolicy.defaultStrictGraceSeconds, 20)
        XCTAssertEqual(FocusPolicy.clampGrace(14), 15)
        XCTAssertEqual(FocusPolicy.clampGrace(23), 20)
        XCTAssertEqual(FocusPolicy.clampGrace(100), 30)
        XCTAssertFalse(FocusPolicy.isDiversion(backgroundedSeconds: 20, grace: 20))
        XCTAssertTrue(FocusPolicy.isDiversion(backgroundedSeconds: 21, grace: 20))
    }

    func testAccessibilityProfileHonoursEveryPreference() {
        let standard = AccessibilityProfile.standard
        XCTAssertTrue(standard.allowsAnimatedGlobe)
        XCTAssertTrue(standard.allowsSplitFlapMotion)
        XCTAssertTrue(standard.allowsMapFlyoverMotion)
        XCTAssertEqual(standard.minimumHitTargetPoints, 44)

        let reduced = AccessibilityProfile(reduceMotion: true, reduceTransparency: true)
        XCTAssertFalse(reduced.allowsAnimatedGlobe)
        XCTAssertFalse(reduced.allowsSplitFlapMotion)
        XCTAssertFalse(reduced.allowsMapFlyoverMotion)
        XCTAssertFalse(reduced.allowsTranslucency(device: .make(totalMemoryBytes: 8_000_000_000)))

        let differentiate = AccessibilityProfile(differentiateWithoutColor: true)
        XCTAssertTrue(differentiate.requiresNonColorCue(isSelected: true))
        XCTAssertFalse(differentiate.requiresNonColorCue(isSelected: false))
        XCTAssertFalse(standard.requiresNonColorCue(isSelected: true))

        XCTAssertTrue(AccessibilityProfile(isAccessibilitySize: true).requiresScrollingFallback(contentWidth: 100))
        XCTAssertTrue(
            AccessibilityProfile(isCompactWidth: true).requiresScrollingFallback(contentWidth: 400)
        )
        XCTAssertFalse(standard.requiresScrollingFallback(contentWidth: 200))
    }

    func testAccessibilityIdentifiersAreUniqueAndComprehensive() {
        XCTAssertEqual(Set(AccessibilityIdentifier.all).count, AccessibilityIdentifier.all.count)
        for identifier in AccessibilityIdentifier.all {
            XCTAssertFalse(identifier.isEmpty)
            XCTAssertTrue(identifier.contains("."), identifier)
        }
        XCTAssertEqual(AccessibilityIdentifier.legalPrivacy, "legal.privacy")
        XCTAssertEqual(AccessibilityIdentifier.cockpitStrictModeToggle, "cockpit.strictMode")
        XCTAssertEqual(AccessibilityIdentifier.boardingPassTearAction, "boardingPass.tear")
    }
}

final class RenderingModelTests: XCTestCase {
    func testSplitFlapSequencesStepThroughTheAlphabet() {
        let steps = SplitFlapChar.sequence(from: "A", to: "C")
        XCTAssertEqual(steps, ["B", "C"])
        XCTAssertEqual(SplitFlapChar.sequence(from: "X", to: "X"), ["X"])
        XCTAssertEqual(SplitFlapChar.sequence(from: "Z", to: "1").first, "0")
        XCTAssertEqual(SplitFlapChar.alphabet.count, 38)
    }

    func testSplitFlapMapsUnknownCharactersToSpace() {
        let characters = SplitFlapChar.targetCharacters(for: "jet✈batu")
        XCTAssertEqual(characters.count, 8)
        XCTAssertEqual(characters[3], " ")
        XCTAssertEqual(String(characters).uppercased(), "JET BATU")
    }

    func testStampGeometryIsDeterministicAndBounded() {
        let first = StampGeometry(seed: 42)
        let second = StampGeometry(seed: 42)
        XCTAssertEqual(first, second)
        XCTAssertTrue((-20...20).contains(first.rotationDegrees))
        XCTAssertTrue((0.1...0.3).contains(first.innerInsetRatio))
        XCTAssertTrue((2...3).contains(first.ringCount))
        XCTAssertNotEqual(StampGeometry(seed: 42), StampGeometry(seed: 43))
    }

    func testMapProjectionUnwrapsAcrossTheAntimeridian() {
        let unwrapped = MapProjection.unwrapLongitudes([139.78, 179.0, -179.0, -118.41])
        XCTAssertEqual(unwrapped[0], 139.78, accuracy: 1e-9)
        XCTAssertEqual(unwrapped[2], 181.0, accuracy: 1e-9)
        XCTAssertEqual(unwrapped[3], 241.59, accuracy: 1e-6)
        for pair in zip(unwrapped, unwrapped.dropFirst()) {
            XCTAssertLessThanOrEqual(abs(pair.0 - pair.1), 180.0001)
        }
    }

    func testProjectionPlacesPointsInsideTheCanvas() {
        let route = RouteOverlayModel(
            points: [
                MapPoint(latitude: 51.4706, longitude: -0.461941),
                MapPoint(latitude: 40.6398, longitude: -73.7789),
            ],
            originLabel: "LHR",
            destinationLabel: "JFK"
        )
        let projection = route.projection
        let size = CGSize(width: 400, height: 300)
        let origin = projection.point(for: route.points[0], at: 0, in: size)
        let destination = projection.point(for: route.points[1], at: 1, in: size)
        XCTAssertGreaterThanOrEqual(origin.x, 0)
        XCTAssertLessThanOrEqual(origin.x, size.width)
        XCTAssertGreaterThanOrEqual(destination.y, 0)
        XCTAssertLessThanOrEqual(destination.y, size.height)
        XCTAssertGreaterThan(origin.x, destination.x, "LHR sits east of JFK")
        XCTAssertLessThan(origin.y, destination.y, "LHR sits north of JFK")
        XCTAssertGreaterThan(projection.longitudeSpan, 0)
        XCTAssertGreaterThan(projection.latitudeSpan, 0)
    }

    func testProjectionHandlesSingleCoordinate() {
        let projection = MapProjection(coordinates: [MapPoint(latitude: 0, longitude: 0)])
        XCTAssertGreaterThan(projection.longitudeSpan, 0)
        XCTAssertGreaterThan(projection.latitudeSpan, 0)
        XCTAssertTrue(projection.graticuleLatitudes.count > 0 || projection.graticuleLongitudes.count > 0)
    }

    func testBoardingPassCopyCarriesEveryDisplayedString() {
        let copy = BoardingPassCopy(
            header: "BOARDING PASS",
            route: "LHR → JFK",
            destinationName: "New York",
            durationText: "445 min",
            speedText: "Standard",
            tearHint: "Tear upward to board",
            boardAction: "Board Flight",
            accessibilityLabel: "Boarding pass for LHR to JFK"
        )
        XCTAssertFalse(copy.header.isEmpty)
        XCTAssertEqual(copy.boardAction, "Board Flight")
        XCTAssertTrue(copy.accessibilityLabel.contains("LHR"))
        let identical = copy
        XCTAssertEqual(copy, identical)
    }
}
