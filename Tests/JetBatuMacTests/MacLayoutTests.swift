#if os(macOS)
import AppKit
import CloudPersistence
import CockpitDesign
import SwiftUI
import XCTest
@testable import JetBatu

@MainActor
final class MacLayoutTests: XCTestCase {
    private static let reportName = "g8-macos-layout.json"

    private func expect(
        _ name: String,
        _ condition: Bool,
        _ detail: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = try? ArtifactWriter.appendRecords(
            [["name": name, "passed": condition, "detail": detail]],
            key: "checks",
            identity: "name",
            name: Self.reportName
        )
        XCTAssertTrue(condition, "\(name): \(detail)", file: file, line: line)
    }

    private func environment() async throws -> AppEnvironment {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("JetBatuMacTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let configuration = PersistenceConfiguration.sqlite(
            at: directory.appendingPathComponent("JetBatu.sqlite"),
            mode: .localOnly
        )
        let stack = try await PersistenceStack.make(configuration: configuration)
        let environment = AppEnvironment()
        try await environment.install(stack: stack)
        environment.applyDeviceProfile(DevicePerformanceProfile.make(totalMemoryBytes: 8_000_000_000))
        return environment
    }

    func testMacShellSectionsAndShortcuts() throws {
        expect("section-count", MacSection.allCases.count == 4, "four sidebar sections")
        expect(
            "section-shortcuts",
            MacSection.allCases.map(\.shortcut.character) == ["1", "2", "3", "4"],
            "Cmd+1…4 map to the four sections"
        )
        expect(
            "section-titles",
            MacSection.allCases.allSatisfy { !L10n.string($0.titleKey).isEmpty },
            "every section resolves English copy"
        )
    }

    func testMacRootViewRendersAtBaselineAndAccessibilityXXXL() async throws {
        let env = try await environment()
        for type in [DynamicTypeSize.large, .accessibility3] {
            let size = fittingSize(MacRootView().environmentObject(env), width: 900, type: type)
            expect(
                "mac-root-\(type)-non-zero",
                size.width > 0 && size.height > 0,
                "fitting size \(size) at \(type)"
            )
        }
        let hosting = NSHostingView(
            rootView: MacRootView().environmentObject(env).frame(width: 900, height: 700)
        )
        hosting.layoutSubtreeIfNeeded()
        expect(
            "mac-root-viewthatfits-free-layout",
            hosting.fittingSize.height.isFinite && hosting.fittingSize.height > 0,
            "laid out \(hosting.fittingSize)"
        )
    }

    func testMenuBarTitleUsesRouteAndCountdown() throws {
        let session = FlightSessionDTO(
            originIATA: "IST",
            destinationIATA: "VIE",
            plannedMinutes: 90,
            elapsedSeconds: 600,
            startedAt: Date(),
            landedAt: nil,
            targetEndDate: Date().addingTimeInterval(1_720),
            speedMode: "standard",
            wasStrict: true,
            diversionCount: 0,
            createdAt: Date()
        )
        let clock = MenuBarClock()
        let menu = MenuBarFlightMenu(environment: AppEnvironment(), clock: clock)
        let title = menu.menuBarCountdown(for: session)
        expect("menubar-countdown-format", title.contains(":"), "countdown reads \(title)")
        let parts = title.split(separator: ":")
        expect("menubar-countdown-parts", parts.count == 2, "mm:ss shape")
        if parts.count == 2, let minutes = Int(parts[0]) {
            expect(
                "menubar-countdown-minutes",
                minutes >= 27 && minutes <= 28,
                "≈28 minutes remaining, got \(minutes)"
            )
        }
    }

    private func fittingSize<V: View>(_ view: V, width: CGFloat, type: DynamicTypeSize) -> CGSize {
        let host = NSHostingView(
            rootView: view
                .environment(\.dynamicTypeSize, type)
                .frame(width: width)
        )
        host.layoutSubtreeIfNeeded()
        return host.fittingSize
    }
}
#endif
