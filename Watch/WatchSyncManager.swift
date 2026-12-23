#if os(watchOS)
    import Foundation
    import SharedFlightState
    @preconcurrency import WatchConnectivity

    struct WatchSyncPayload: Sendable, Equatable {
        var snapshot: ActiveFlightSnapshot?
        var flights: Int
        var minutes: Int
        var stamps: Int
        var homeBase: String

        static let empty = WatchSyncPayload(
            snapshot: nil,
            flights: 0,
            minutes: 0,
            stamps: 0,
            homeBase: "LHR"
        )

        init(snapshot: ActiveFlightSnapshot?, flights: Int, minutes: Int, stamps: Int, homeBase: String) {
            self.snapshot = snapshot
            self.flights = flights
            self.minutes = minutes
            self.stamps = stamps
            self.homeBase = homeBase
        }

        init(context: [String: Any]) {
            let decoded: ActiveFlightSnapshot?
            if let data = context["snapshot"] as? Data {
                decoded = try? JSONDecoder().decode(ActiveFlightSnapshot.self, from: data)
            } else {
                decoded = nil
            }
            self.init(
                snapshot: decoded,
                flights: context["flights"] as? Int ?? 0,
                minutes: context["minutes"] as? Int ?? 0,
                stamps: context["stamps"] as? Int ?? 0,
                homeBase: context["homeBase"] as? String ?? "LHR"
            )
        }
    }

    final class WatchSyncManager: NSObject, ObservableObject, @unchecked Sendable {
        static let shared = WatchSyncManager()

        var onPayload: (@MainActor (WatchSyncPayload) -> Void)?

        private override init() {
            super.init()
            activate()
        }

        func activate() {
            guard WCSession.isSupported() else { return }
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }

        fileprivate static func forward(_ context: [String: Any]) {
            let payload = WatchSyncPayload(context: context)
            Task { @MainActor in
                WatchSyncManager.shared.onPayload?(payload)
            }
        }
    }

    extension WatchSyncManager: WCSessionDelegate {
        nonisolated func session(
            _ session: WCSession,
            activationDidCompleteWith activationState: WCSessionActivationState,
            error: Error?
        ) {
            WatchSyncManager.forward(session.receivedApplicationContext)
        }

        nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
            WatchSyncManager.forward(applicationContext)
        }

        nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
            WatchSyncManager.forward(message)
        }
    }
#endif
