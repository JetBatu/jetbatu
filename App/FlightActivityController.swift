#if os(iOS)
    @preconcurrency import ActivityKit
    import Foundation
    import SharedFlightState

    @MainActor
    enum FlightActivityController {
        static func sync(snapshot: ActiveFlightSnapshot) {
            if #available(iOS 16.1, *) {
                if #available(iOS 16.2, *) {
                    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
                    let state = FocusFlightAttributes.ContentState(snapshot: snapshot)
                    let staleDate =
                        snapshot.requiresLongHaulBanner
                        ? ActiveFlightWindow.refreshDate(startedAt: snapshot.startedAt)
                        : snapshot.targetEndDate
                    let content = ActivityContent(state: state, staleDate: staleDate)

                    if let running = Activity<FocusFlightAttributes>.activities.first {
                        Task { @MainActor in
                            await running.update(content)
                        }
                        return
                    }
                    let attributes = FocusFlightAttributes(snapshot: snapshot)
                    _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
                }
            }
        }

        static func end() {
            if #available(iOS 16.1, *) {
                if #available(iOS 16.2, *) {
                    for activity in Activity<FocusFlightAttributes>.activities {
                        let content = ActivityContent(state: activity.content.state, staleDate: nil)
                        Task { @MainActor in
                            await activity.end(content, dismissalPolicy: .immediate)
                        }
                    }
                }
            }
        }
    }
#endif
