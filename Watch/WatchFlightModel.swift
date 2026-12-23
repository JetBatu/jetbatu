#if os(watchOS)
    import Foundation
    import SharedFlightState
    import SwiftUI

    @MainActor
    final class WatchFlightModel: ObservableObject {
        @Published private(set) var snapshot: ActiveFlightSnapshot?
        @Published private(set) var flights = 0
        @Published private(set) var minutes = 0
        @Published private(set) var stamps = 0
        @Published private(set) var homeBase = "LHR"
        @Published var draftMinutes: Double = 25

        private let store = ActiveFlightAppGroupStore()

        init() {
            reload()
            WatchSyncManager.shared.onPayload = { [weak self] payload in
                self?.apply(payload)
            }
        }

        func reload() {
            snapshot = store.load()
        }

        func apply(_ payload: WatchSyncPayload) {
            flights = payload.flights
            minutes = payload.minutes
            stamps = payload.stamps
            if !payload.homeBase.isEmpty {
                homeBase = payload.homeBase
            }
            if let incoming = payload.snapshot {
                snapshot = incoming
            } else {
                reload()
            }
        }

        func departQuickFlight() {
            let now = Date()
            let planned = max(15, Int(draftMinutes.rounded()))
            let snapshot = ActiveFlightSnapshot(
                originIATA: homeBase,
                destinationIATA: "VIE",
                plannedMinutes: planned,
                startedAt: now,
                targetEndDate: now.addingTimeInterval(TimeInterval(planned * 60))
            )
            store.save(snapshot)
            self.snapshot = snapshot
            WatchHaptics.success()
        }

        func pause() {
            guard let snapshot else { return }
            let paused = snapshot.paused(now: Date())
            store.save(paused)
            self.snapshot = paused
            WatchHaptics.click()
        }

        func resume() {
            guard let snapshot, snapshot.isPaused else { return }
            let resumed = snapshot.resumed(now: Date())
            store.save(resumed)
            self.snapshot = resumed
            WatchHaptics.click()
        }

        func land() {
            store.clear()
            snapshot = nil
            WatchHaptics.click()
        }

        func remainingSeconds(now: Date = Date()) -> Int {
            snapshot?.remainingSeconds(now: now) ?? 0
        }

        func progress(now: Date = Date()) -> Double {
            snapshot?.progress(now: now) ?? 0
        }
    }
#endif
