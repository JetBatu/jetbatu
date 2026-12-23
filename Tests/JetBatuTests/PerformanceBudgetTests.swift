import AviationCore
import Darwin
import Foundation
import SwiftUI
import XCTest
@testable import JetBatu

@MainActor
final class PerformanceBudgetTests: XCTestCase {
    private static let debugSearchCeilingMilliseconds = 4.0
    private static let releaseSearchBudgetMilliseconds = 1.0
    private static let driftBudgetSeconds = 1.0
    private static let memoryBudgetMegabytes = 150.0

    func testSearchStaysInsideTheDebugCeiling() async throws {
        let store = try AirportStore.bundled()
        let queries = ["l", "lo", "lon", "london", "zur", "zurich", "tokyo", "sao", "new york", "je", "lhr", "jfk"]
        var samples: [Double] = []

        for _ in 0..<40 {
            for query in queries {
                let start = Date()
                _ = store.search(query, limit: 12)
                samples.append(Date().timeIntervalSince(start) * 1_000)
            }
        }

        for query in queries {
            XCTAssertFalse(store.search(query, limit: 12).isEmpty, "\(query) matches at least one real airport")
        }

        let sorted = samples.sorted()
        let p95 = sorted[max(0, Int(Double(sorted.count) * 0.95) - 1)]
        XCTAssertLessThan(
            p95,
            Self.debugSearchCeilingMilliseconds,
            "debug search p95 ceiling; the 1 ms budget is enforced by the release benchmark AirportSearchTests"
        )

        let report: [String: Any] = [
            "search_p95_ms": p95,
            "search_max_ms": sorted.last ?? 0,
            "search_samples": samples.count,
            "search_debug_ceiling_ms": Self.debugSearchCeilingMilliseconds,
            "search_release_budget_ms": Self.releaseSearchBudgetMilliseconds,
            "search_budget_applies_in": "release: AirportSearchTests.testSearchPerformanceBudget",
            "search_queries": queries,
            "search_passed": p95 < Self.debugSearchCeilingMilliseconds,
        ]
        try ArtifactWriter.mergeJSON(report, name: "g13-perf.json")
    }

    func testTimerDriftStaysUnderOneSecond() throws {
        var engine = FlightTimerEngine(plannedMinutes: 60)
        engine.start()
        let started = Date()
        Thread.sleep(forTimeInterval: 0.25)
        let remaining = engine.remaining()
        let expected = 3_600 - Date().timeIntervalSince(started)
        let actual = Double(remaining.components.seconds) + Double(remaining.components.attoseconds) / 1e18
        let drift = abs(actual - expected)
        XCTAssertLessThan(drift, Self.driftBudgetSeconds, "monotonic timer drift")

        let report: [String: Any] = [
            "timer_drift_seconds": drift,
            "timer_remaining_seconds": actual,
            "timer_budget_seconds": Self.driftBudgetSeconds,
            "timer_passed": drift < Self.driftBudgetSeconds,
        ]
        try ArtifactWriter.mergeJSON(report, name: "g13-perf.json")
    }

    func testCockpitMemoryDeltaStaysInsideTheLightweightBudget() async throws {
        let baseline = currentFootprintMegabytes()
        let environment = try await EnvironmentFixture.makeLocalOnlyEnvironment()
        await environment.completeOnboarding()
        let destination = try XCTUnwrap(environment.suggestions?.airports.first)
        environment.chooseDestination(destination)
        await environment.board()

        if let image = SnapshotRenderer.render(
            AnyView(CockpitScreen().environmentObject(environment)),
            layout: SnapshotLayout.largePhone
        ) {
            XCTAssertNotNil(image.pngData())
        }
        let peak = currentFootprintMegabytes()
        let delta = max(0, peak - baseline)
        XCTAssertLessThan(delta, Self.memoryBudgetMegabytes, "cockpit memory delta")

        let report: [String: Any] = [
            "process_footprint_baseline_mb": baseline,
            "process_footprint_cockpit_mb": peak,
            "cockpit_memory_delta_mb": delta,
            "memory_budget_mb": Self.memoryBudgetMegabytes,
            "memory_passed": delta < Self.memoryBudgetMegabytes,
            "cold_start_seconds": "unverified-hardware",
            "cold_start_note": "legacy iPhone 8 cold start < 1.2 s is a real-device check in UNVERIFIED.md",
        ]
        try ArtifactWriter.mergeJSON(report, name: "g13-perf.json")
    }

    private func currentFootprintMegabytes() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        return Double(info.phys_footprint) / 1_048_576
    }
}
