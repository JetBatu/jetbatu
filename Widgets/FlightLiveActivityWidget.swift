#if os(iOS)
    @preconcurrency import ActivityKit
    import SharedFlightState
    import SwiftUI
    import WidgetKit

    @available(iOS 16.1, *)
    struct FlightLiveActivityWidget: Widget {
        var body: some WidgetConfiguration {
            ActivityConfiguration(for: FocusFlightAttributes.self) { context in
                FlightActivityLockScreenView(
                    attributes: context.attributes,
                    state: context.state
                )
            } dynamicIsland: { context in
                DynamicIsland {
                    DynamicIslandExpandedRegion(.leading) {
                        Label {
                            Text(context.attributes.originIATA)
                                .font(.caption.weight(.semibold))
                        } icon: {
                            Image(systemName: "airplane.departure")
                        }
                    }
                    DynamicIslandExpandedRegion(.trailing) {
                        Text(context.attributes.destinationIATA)
                            .font(.caption.weight(.semibold))
                    }
                    DynamicIslandExpandedRegion(.center) {
                        FlightActivityTimer(state: context.state, size: .title2)
                    }
                    DynamicIslandExpandedRegion(.bottom) {
                        VStack(spacing: 4) {
                            FlightActivityProgress(state: context.state)
                            if context.state.requiresLongHaulBanner {
                                Text(key: L10n.liveActivityLongHaul)
                                    .font(.caption2)
                                    .lineLimit(2)
                            }
                        }
                    }
                } compactLeading: {
                    Image(systemName: "airplane")
                } compactTrailing: {
                    FlightActivityTimer(state: context.state, size: .caption)
                        .monospacedDigit()
                } minimal: {
                    Image(systemName: "airplane")
                }
            }
        }
    }

    @available(iOS 16.1, *)
    struct FlightActivityLockScreenView: View {
        let attributes: FocusFlightAttributes
        let state: FocusFlightAttributes.ContentState

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(attributes.routeLabel)
                        .font(.footnote.weight(.semibold))
                    Spacer()
                    Text(key: L10n.liveActivityRemaining)
                        .font(.caption2)
                }
                FlightActivityTimer(state: state, size: .title)
                FlightActivityProgress(state: state)
                if state.requiresLongHaulBanner {
                    Text(key: L10n.liveActivityLongHaul)
                        .font(.caption2)
                        .lineLimit(2)
                }
            }
            .padding(12)
        }
    }

    @available(iOS 16.1, *)
    struct FlightActivityTimer: View {
        let state: FocusFlightAttributes.ContentState
        let size: Font

        var body: some View {
            if state.isPaused {
                Text(L10n.formatted(L10n.plannerMinutes, max(0, (state.pausedRemainingSeconds + 59) / 60)))
                    .font(size.monospacedDigit())
            } else {
                Text(timerInterval: state.startedAt...state.targetEndDate, countsDown: true)
                    .font(size.monospacedDigit())
            }
        }
    }

    @available(iOS 16.1, *)
    struct FlightActivityProgress: View {
        let state: FocusFlightAttributes.ContentState

        var body: some View {
            if state.isPaused {
                ProgressView(value: pausedProgress)
            } else {
                ProgressView(
                    timerInterval: state.startedAt...state.targetEndDate,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .tint(.orange)
            }
        }

        private var pausedProgress: Double {
            guard state.plannedSeconds > 0 else { return 1 }
            let elapsed = state.plannedSeconds - state.pausedRemainingSeconds
            return min(1, max(0, Double(elapsed) / Double(state.plannedSeconds)))
        }
    }
#endif
