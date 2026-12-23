#if os(iOS)
    #if canImport(ActivityKit)
        import ActivityKit
        import Foundation

        public struct FocusFlightAttributes: ActivityAttributes {
            public struct ContentState: Codable, Hashable, Sendable {
                public var startedAt: Date
                public var targetEndDate: Date
                public var plannedSeconds: Int
                public var isPaused: Bool
                public var pausedRemainingSeconds: Int

                public init(
                    startedAt: Date,
                    targetEndDate: Date,
                    plannedSeconds: Int,
                    isPaused: Bool = false,
                    pausedRemainingSeconds: Int = 0
                ) {
                    self.startedAt = startedAt
                    self.targetEndDate = targetEndDate
                    self.plannedSeconds = max(0, plannedSeconds)
                    self.isPaused = isPaused
                    self.pausedRemainingSeconds = max(0, pausedRemainingSeconds)
                }

                public init(snapshot: ActiveFlightSnapshot) {
                    self.init(
                        startedAt: snapshot.startedAt,
                        targetEndDate: snapshot.targetEndDate,
                        plannedSeconds: snapshot.plannedSeconds,
                        isPaused: snapshot.isPaused,
                        pausedRemainingSeconds: snapshot.pausedRemainingSeconds
                    )
                }

                public var requiresLongHaulBanner: Bool {
                    ActiveFlightWindow.exceedsLiveActivityCap(plannedSeconds: TimeInterval(plannedSeconds))
                }
            }

            public var originIATA: String
            public var destinationIATA: String
            public var speedMode: String

            public init(originIATA: String, destinationIATA: String, speedMode: String = "standard") {
                self.originIATA = originIATA.uppercased()
                self.destinationIATA = destinationIATA.uppercased()
                self.speedMode = speedMode
            }

            public init(snapshot: ActiveFlightSnapshot) {
                self.init(
                    originIATA: snapshot.originIATA,
                    destinationIATA: snapshot.destinationIATA,
                    speedMode: snapshot.speedMode
                )
            }

            public var routeLabel: String {
                "\(originIATA) ✈ \(destinationIATA)"
            }
        }
    #endif
#endif
