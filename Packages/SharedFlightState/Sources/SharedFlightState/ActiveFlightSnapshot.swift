import Foundation

public struct ActiveFlightSnapshot: Codable, Equatable, Sendable, Identifiable {
    public var originIATA: String
    public var destinationIATA: String
    public var plannedMinutes: Int
    public var startedAt: Date
    public var targetEndDate: Date
    public var speedMode: String
    public var isPaused: Bool
    public var pausedRemainingSeconds: Int

    public init(
        originIATA: String,
        destinationIATA: String,
        plannedMinutes: Int,
        startedAt: Date,
        targetEndDate: Date,
        speedMode: String = "standard",
        isPaused: Bool = false,
        pausedRemainingSeconds: Int = 0
    ) {
        self.originIATA = originIATA.uppercased()
        self.destinationIATA = destinationIATA.uppercased()
        self.plannedMinutes = max(0, plannedMinutes)
        self.startedAt = startedAt
        self.targetEndDate = targetEndDate
        self.speedMode = speedMode
        self.isPaused = isPaused
        self.pausedRemainingSeconds = max(0, pausedRemainingSeconds)
    }

    public var id: String {
        "\(originIATA)-\(destinationIATA)-\(Int(startedAt.timeIntervalSince1970))"
    }

    public var plannedSeconds: Int {
        max(0, plannedMinutes) * 60
    }

    public var routeLabel: String {
        "\(originIATA) ✈ \(destinationIATA)"
    }

    public var requiresLongHaulBanner: Bool {
        ActiveFlightWindow.exceedsLiveActivityCap(plannedSeconds: TimeInterval(plannedSeconds))
    }

    public var liveActivityWindowSeconds: TimeInterval {
        ActiveFlightWindow.liveActivityWindow(plannedSeconds: TimeInterval(plannedSeconds))
    }

    public func remainingSeconds(now: Date) -> Int {
        if isPaused {
            return pausedRemainingSeconds
        }
        return max(0, Int(targetEndDate.timeIntervalSince(now).rounded()))
    }

    public func elapsedSeconds(now: Date) -> Int {
        max(0, plannedSeconds - remainingSeconds(now: now))
    }

    public func remainingMinutes(now: Date) -> Int {
        max(0, (remainingSeconds(now: now) + 59) / 60)
    }

    public func progress(now: Date) -> Double {
        guard plannedSeconds > 0 else { return 1 }
        let elapsed = Double(elapsedSeconds(now: now))
        return min(1, max(0, elapsed / Double(plannedSeconds)))
    }

    public func paused(now: Date) -> ActiveFlightSnapshot {
        var copy = self
        copy.isPaused = true
        copy.pausedRemainingSeconds = remainingSeconds(now: now)
        return copy
    }

    public func resumed(now: Date) -> ActiveFlightSnapshot {
        var copy = self
        copy.isPaused = false
        copy.targetEndDate = now.addingTimeInterval(TimeInterval(pausedRemainingSeconds))
        copy.pausedRemainingSeconds = 0
        return copy
    }

    public func transitioning(toPaused paused: Bool, now: Date) -> ActiveFlightSnapshot {
        if paused, !isPaused {
            return self.paused(now: now)
        }
        if !paused, isPaused {
            return resumed(now: now)
        }
        return self
    }

    public static func sample(now: Date = Date()) -> ActiveFlightSnapshot {
        ActiveFlightSnapshot(
            originIATA: "IST",
            destinationIATA: "VIE",
            plannedMinutes: 90,
            startedAt: now.addingTimeInterval(-600),
            targetEndDate: now.addingTimeInterval(4_800)
        )
    }
}

public enum ActiveFlightWindow {
    public static let liveActivityMaximumSeconds: TimeInterval = 8 * 60 * 60

    public static func liveActivityWindow(plannedSeconds: TimeInterval) -> TimeInterval {
        min(max(0, plannedSeconds), liveActivityMaximumSeconds)
    }

    public static func exceedsLiveActivityCap(plannedSeconds: TimeInterval) -> Bool {
        plannedSeconds > liveActivityMaximumSeconds
    }

    public static func showsLongHaulRefreshBanner(plannedSeconds: TimeInterval) -> Bool {
        exceedsLiveActivityCap(plannedSeconds: plannedSeconds)
    }

    public static func refreshDate(startedAt: Date) -> Date {
        startedAt.addingTimeInterval(liveActivityMaximumSeconds)
    }
}
