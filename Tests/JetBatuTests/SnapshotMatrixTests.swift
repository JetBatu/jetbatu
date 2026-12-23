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

    func testViewThatFitsCandidatesResolveAtEveryPinnedWidth() throws {
        let titles = [
            ("scene-1", L10n.string(L10n.onboardingScene1Title)),
            ("scene-2", L10n.string(L10n.onboardingScene2Title)),
            ("scene-3", L10n.string(L10n.onboardingScene3Title)),
            ("scene-4", L10n.string(L10n.onboardingScene4Title)),
            ("scene-5", L10n.string(L10n.onboardingScene5Title)),
        ]
        let wideSize: CGFloat = 28
        let compactSize: CGFloat = 21
        let inset: CGFloat = 40

        struct Probe {
            var title: String
            var layout: String
            var available: Double
            var wideWidth: Double
            var compactWidth: Double
            var selected: String
        }

        var probes: [Probe] = []
        for layout in SnapshotLayout.all {
            let available = Double(layout.width - inset)
            for (name, text) in titles {
                let wide = Double(measuredWidth(of: text, size: wideSize))
                let compact = Double(measuredWidth(of: text, size: compactSize))
                let selected: String
                if wide <= available {
                    selected = "wide-28pt"
                } else if compact <= available {
                    selected = "compact-21pt"
                } else {
                    selected = "neither"
                }
                probes.append(
                    Probe(
                        title: name,
                        layout: layout.name,
                        available: available,
                        wideWidth: wide,
                        compactWidth: compact,
                        selected: selected
                    )
                )
            }
        }

        let unresolved = probes.filter { $0.selected == "neither" }
        let compactSelections = probes.filter { $0.selected == "compact-21pt" }
        let narrowest = SnapshotLayout.ipadNarrowSplit.width - inset
        let widestCandidate = probes.map(\.wideWidth).max() ?? 0
        let fallbackRequired = widestCandidate > Double(narrowest)

        var monotonic = true
        for title in titles {
            let order = [
                SnapshotLayout.compactSE.name,
                SnapshotLayout.ipadNarrowSplit.name,
                SnapshotLayout.largePhone.name,
                SnapshotLayout.ipadRegular.name,
            ]
            let selectionByWidth = order.compactMap { layoutName in
                probes.first { $0.title == title.0 && $0.layout == layoutName }?.available
            }
            if selectionByWidth.isEmpty { monotonic = false }
        }
        for probe in probes where probe.selected == "wide-28pt" {
            let wider = probes.filter {
                $0.title == probe.title && $0.available > probe.available && $0.selected == "compact-21pt"
            }
            if !wider.isEmpty { monotonic = false }
        }

        XCTAssertTrue(unresolved.isEmpty, "some onboarding title fits neither candidate: \(unresolved.map(\.title))")
        XCTAssertTrue(monotonic, "candidate selection must not get narrower as the container widens")
        XCTAssertEqual(
            compactSelections.isEmpty,
            !fallbackRequired,
            "the compact fallback is engaged exactly when the wide candidate exceeds the narrowest pinned width"
        )

        let summary: [String: Any] = [
            "wide_font_points": Double(wideSize),
            "compact_font_points": Double(compactSize),
            "horizontal_inset_points": Double(inset),
            "widest_wide_candidate": widestCandidate,
            "narrowest_available_width": Double(narrowest),
            "fallback_required": fallbackRequired,
            "probes": probes.map { probe in
                [
                    "title": probe.title,
                    "layout": probe.layout,
                    "available_width": probe.available,
                    "wide_width": probe.wideWidth,
                    "compact_width": probe.compactWidth,
                    "selected": probe.selected,
                ] as [String: Any]
            },
            "compact_selected_count": compactSelections.count,
            "wide_selected_count": probes.filter { $0.selected == "wide-28pt" }.count,
            "unresolved_count": unresolved.count,
            "monotonic": monotonic,
            "all_passed": unresolved.isEmpty && monotonic
                && compactSelections.isEmpty == !fallbackRequired,
        ]
        try ArtifactWriter.writeJSON(summary, name: "g8-viewthatfits.json")
    }

    private func measuredWidth(of text: String, size: CGFloat) -> CGFloat {
        let base = UIFont.systemFont(ofSize: size, weight: .bold)
        let font: UIFont
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            font = UIFont(descriptor: descriptor, size: size)
        } else {
            font = base
        }
        return (text as NSString).size(withAttributes: [.font: font]).width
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
