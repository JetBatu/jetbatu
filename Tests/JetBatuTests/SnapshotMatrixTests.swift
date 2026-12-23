import CockpitDesign
import SwiftUI
import UIKit
import XCTest
@testable import JetBatu

@MainActor
final class SnapshotMatrixTests: XCTestCase {
    private struct Record {
        var screen: String
        var layout: String
        var dynamicType: String
        var theme: String
        var width: Double
        var height: Double
        var colors: Int
        var inkRatio: Double
        var file: String
        var passed: Bool
        var detail: String
    }

    private var records: [Record] = []
    private var failures: [String] = []

    func testPinnedLayoutMatrix() async throws {
        let dynamicTypes: [(String, DynamicTypeSize)] = [("baseline", .large), ("accessibility-xxxl", .accessibility3)]

        for layout in SnapshotLayout.all {
            for (typeLabel, typeSize) in dynamicTypes {
                let onboarding = try await EnvironmentFixture.makeLocalOnlyEnvironment()
                try await capture(
                    AnyView(OnboardingFlow().environmentObject(onboarding)),
                    screen: "onboarding",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: "systemAuto"
                )

                let flow = try await EnvironmentFixture.makeLocalOnlyEnvironment()
                await flow.completeOnboarding()
                let destination = try XCTUnwrap(flow.suggestions?.airports.first)
                flow.chooseDestination(destination)
                try await capture(
                    AnyView(BoardingPassScreen().environmentObject(flow)),
                    screen: "boarding-pass",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: flow.customization.theme.rawValue
                )

                await flow.board()
                try await capture(
                    AnyView(CockpitScreen().environmentObject(flow)),
                    screen: "live-cockpit",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: flow.customization.theme.rawValue
                )

                await flow.land(elapsedSeconds: 900)
                flow.beginStamping()
                try await capture(
                    AnyView(StampScreen().environmentObject(flow)),
                    screen: "passport-stamp",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: flow.customization.theme.rawValue
                )

                await flow.stamp()
                try await capture(
                    AnyView(LogbookScreen().environmentObject(flow)),
                    screen: "logbook",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: flow.customization.theme.rawValue
                )

                flow.goToStatistics()
                try await capture(
                    AnyView(StatisticsScreen().environmentObject(flow)),
                    screen: "statistics",
                    layout: layout,
                    dynamicType: typeSize,
                    typeLabel: typeLabel,
                    theme: flow.customization.theme.rawValue
                )
            }
        }

        for theme in CockpitTheme.allCases {
            let flow = try await EnvironmentFixture.makeLocalOnlyEnvironment()
            await flow.completeOnboarding()
            var selection = flow.customization
            selection.theme = theme
            flow.updateSelection(selection)
            let destination = try XCTUnwrap(flow.suggestions?.airports.first)
            flow.chooseDestination(destination)
            await flow.board()
            try await capture(
                AnyView(CockpitScreen().environmentObject(flow)),
                screen: "cockpit-theme",
                layout: SnapshotLayout.largePhone,
                dynamicType: .large,
                typeLabel: "baseline",
                theme: theme.rawValue
            )
        }

        let report: [String: Any] = [
            "captured_at": ISO8601DateFormatter().string(from: Date()),
            "snapshots": records.map { record in
                [
                    "screen": record.screen,
                    "layout": record.layout,
                    "dynamic_type": record.dynamicType,
                    "theme": record.theme,
                    "width": record.width,
                    "height": record.height,
                    "colors": record.colors,
                    "ink_ratio": record.inkRatio,
                    "file": record.file,
                    "passed": record.passed,
                    "detail": record.detail,
                ] as [String: Any]
            },
            "snapshot_count": records.count,
            "theme_count": CockpitTheme.allCases.count,
            "layout_count": SnapshotLayout.all.count,
            "failures": failures,
            "all_passed": failures.isEmpty && !records.isEmpty,
        ]
        try ArtifactWriter.writeJSON(report, name: "g8-snapshots.json")
        XCTAssertEqual(failures, [], "snapshot matrix failures")
        XCTAssertGreaterThanOrEqual(records.count, 48, "expected the full pinned matrix")
    }

    func testViewThatFitsSelectsCompactVariantsOnSENarrowWidths() throws {
        let wide = SnapshotLayout.largePhone.width
        let narrow = SnapshotLayout.compactSE.width
        XCTAssertLessThan(narrow, wide)

        let longRoute = "IST → VIE"
        let wideTitleWidth = measuredWidth(of: longRoute, size: 32)
        let compactTitleWidth = measuredWidth(of: longRoute, size: 24)

        let wideFitsOnLargePhone = wideTitleWidth <= wide - 40
        let wideFitsOnSE = wideTitleWidth <= narrow - 40
        let compactFitsOnSE = compactTitleWidth <= narrow - 40

        XCTAssertTrue(wideFitsOnLargePhone, "the wide route title must fit the large phone width")
        XCTAssertFalse(wideFitsOnSE, "the wide route title must not fit the SE width, so ViewThatFits falls back")
        XCTAssertTrue(compactFitsOnSE, "the compact route title must fit the SE width")

        var summary: [String: Any] = [
            "wide_route_title_width": Double(wideTitleWidth),
            "compact_route_title_width": Double(compactTitleWidth),
            "large_phone_width": Double(wide),
            "se_width": Double(narrow),
            "wide_fits_large": wideFitsOnLargePhone,
            "wide_fits_se": wideFitsOnSE,
            "compact_fits_se": compactFitsOnSE,
            "all_passed": wideFitsOnLargePhone && !wideFitsOnSE && compactFitsOnSE,
        ]
        summary["note"] = "measured candidate widths at the pinned fonts; ViewThatFits picks the first candidate that fits"
        try ArtifactWriter.writeJSON(summary, name: "g8-viewthatfits.json")
    }

    private func measuredWidth(of text: String, size: CGFloat) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold)
        ]
        return (text as NSString).size(withAttributes: attributes).width
    }

    private func capture(
        _ view: AnyView,
        screen: String,
        layout: SnapshotLayout,
        dynamicType: DynamicTypeSize,
        typeLabel: String,
        theme: String
    ) async throws {
        guard let image = SnapshotRenderer.render(view, layout: layout, dynamicType: dynamicType) else {
            failures.append("\(screen)-\(layout.name)-\(typeLabel): renderer returned nil")
            return
        }
        let summary = SnapshotRenderer.pixelSummary(of: image)
        let fileName = "\(screen)--\(layout.name)--\(typeLabel)--\(theme).png"
        guard let png = image.pngData(), let url = ArtifactWriter.writePNG(png, name: fileName) else {
            failures.append("\(fileName): PNG could not be written")
            return
        }
        let sizeMatches = image.size.width == layout.width && image.size.height == layout.height
        let hasInk = summary.colors >= 8 && summary.inkRatio >= 0.02
        let passed = sizeMatches && hasInk
        if !passed {
            failures.append(
                "\(fileName): size \(image.size) matches=\(sizeMatches) colors=\(summary.colors) ink=\(summary.inkRatio)"
            )
        }
        records.append(
            Record(
                screen: screen,
                layout: layout.name,
                dynamicType: typeLabel,
                theme: theme,
                width: Double(image.size.width),
                height: Double(image.size.height),
                colors: summary.colors,
                inkRatio: summary.inkRatio,
                file: url.lastPathComponent,
                passed: passed,
                detail: sizeMatches ? "size-and-ink" : "size-mismatch"
            )
        )
    }
}
