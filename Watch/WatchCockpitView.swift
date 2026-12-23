#if os(watchOS)
    import SharedFlightState
    import SwiftUI

    struct WatchCockpitView: View {
        @EnvironmentObject private var model: WatchFlightModel
        @Environment(\.isLuminanceReduced) private var isLuminanceReduced

        var body: some View {
            ScrollView {
                if let snapshot = model.snapshot {
                    VStack(spacing: 6) {
                        Text(snapshot.routeLabel)
                            .font(.headline)
                            .minimumScaleFactor(0.7)
                            .lineLimit(2)

                        if isLuminanceReduced {
                            Text(
                                L10n.formatted(
                                    L10n.plannerMinutes,
                                    snapshot.remainingMinutes(now: Date())
                                )
                            )
                            .font(.title3.monospacedDigit())
                        } else {
                            if snapshot.isPaused {
                                Text(
                                    L10n.formatted(
                                        L10n.plannerMinutes,
                                        snapshot.remainingMinutes(now: Date())
                                    )
                                )
                                .font(.title3.monospacedDigit())
                            } else {
                                Text(
                                    timerInterval: snapshot.startedAt...snapshot.targetEndDate,
                                    countsDown: true
                                )
                                .font(.title3.monospacedDigit())
                            }
                            ProgressView(value: snapshot.progress(now: Date()))
                                .tint(.teal)
                        }

                        if snapshot.requiresLongHaulBanner, !isLuminanceReduced {
                            Text(key: L10n.cockpitLongHaulBanner)
                                .font(.system(size: 10))
                                .lineLimit(2)
                        }

                        if snapshot.isPaused {
                            Button {
                                model.resume()
                            } label: {
                                Text(key: L10n.watchResume)
                            }
                            .tint(.teal)
                        } else {
                            Button {
                                model.pause()
                            } label: {
                                Text(key: L10n.watchPause)
                            }
                        }

                        Button(role: .destructive) {
                            model.land()
                        } label: {
                            Text(key: L10n.watchLand)
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "airplane.circle")
                        Text(key: L10n.watchIdle)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .navigationTitle(Text(key: L10n.watchCockpitTitle))
            .accessibilityIdentifier("watch.cockpit")
        }
    }
#endif
