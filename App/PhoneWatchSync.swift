#if os(iOS)
    import Foundation
    import SharedFlightState
    @preconcurrency import WatchConnectivity

    final class PhoneWatchSync: NSObject, @unchecked Sendable {
        static let shared = PhoneWatchSync()

        private var session: WCSession?

        private override init() {
            super.init()
            guard WCSession.isSupported() else { return }
            let session = WCSession.default
            session.delegate = self
            session.activate()
            self.session = session
        }

        func publish(
            snapshot: ActiveFlightSnapshot?,
            flights: Int,
            minutes: Int,
            stamps: Int,
            homeBase: String
        ) {
            guard let session, session.activationState == .activated else { return }
            var context: [String: Any] = [
                "flights": flights,
                "minutes": minutes,
                "stamps": stamps,
                "homeBase": homeBase,
            ]
            if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
                context["snapshot"] = data
            }
            try? session.updateApplicationContext(context)
        }
    }

    extension PhoneWatchSync: WCSessionDelegate {
        nonisolated func session(
            _ session: WCSession,
            activationDidCompleteWith activationState: WCSessionActivationState,
            error: Error?
        ) {}

        nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

        nonisolated func sessionDidDeactivate(_ session: WCSession) {
            session.activate()
        }
    }
#endif
