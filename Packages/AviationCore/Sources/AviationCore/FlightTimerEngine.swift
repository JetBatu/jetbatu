import Foundation

public struct FlightTimerEngine: Sendable {
    public enum State: String, Codable, Equatable, Sendable {
        case idle
        case running
        case paused
        case landed
    }

    public struct Reconciliation: Equatable, Sendable {
        public let remaining: Duration
        public let hasArrived: Bool
        public let clockJumped: Bool
        public let monotonicRemaining: Duration

        public init(
            remaining: Duration,
            hasArrived: Bool,
            clockJumped: Bool,
            monotonicRemaining: Duration
        ) {
            self.remaining = remaining
            self.hasArrived = hasArrived
            self.clockJumped = clockJumped
            self.monotonicRemaining = monotonicRemaining
        }
    }

    public static let clockJumpToleranceSeconds = 1.0

    public let plannedDuration: Duration
    public private(set) var state: State
    public private(set) var elapsedBeforeResume: Duration
    public private(set) var lastResumeInstant: ContinuousClock.Instant?

    private let clock: ContinuousClock

    public init(plannedMinutes: Int, clock: ContinuousClock = ContinuousClock()) {
        self.init(plannedDuration: .seconds(max(0, plannedMinutes) * 60), clock: clock)
    }

    public init(plannedDuration: Duration, clock: ContinuousClock = ContinuousClock()) {
        self.plannedDuration = max(.zero, plannedDuration)
        self.state = .idle
        self.elapsedBeforeResume = .zero
        self.lastResumeInstant = nil
        self.clock = clock
    }

    public var plannedMinutes: Int {
        Int((plannedDuration.components.seconds + 59) / 60)
    }

    public mutating func start(at instant: ContinuousClock.Instant? = nil) {
        guard state == .idle || state == .paused else { return }
        elapsedBeforeResume = .zero
        state = .running
        lastResumeInstant = instant ?? clock.now
    }

    public mutating func pause(at instant: ContinuousClock.Instant? = nil) {
        guard state == .running else { return }
        let reference = instant ?? clock.now
        elapsedBeforeResume = elapsed(at: reference)
        lastResumeInstant = nil
        if elapsedBeforeResume >= plannedDuration {
            state = .landed
        } else {
            state = .paused
        }
    }

    public mutating func resume(at instant: ContinuousClock.Instant? = nil) {
        guard state == .paused else { return }
        state = .running
        lastResumeInstant = instant ?? clock.now
    }

    public mutating func land(at instant: ContinuousClock.Instant? = nil) {
        let reference = instant ?? clock.now
        elapsedBeforeResume = min(plannedDuration, elapsed(at: reference))
        lastResumeInstant = nil
        state = .landed
    }

    public func elapsed(at instant: ContinuousClock.Instant) -> Duration {
        switch state {
        case .idle:
            return .zero
        case .paused:
            return min(plannedDuration, elapsedBeforeResume)
        case .landed:
            return min(plannedDuration, max(elapsedBeforeResume, plannedDuration))
        case .running:
            guard let started = lastResumeInstant else { return elapsedBeforeResume }
            let current = started.duration(to: instant)
            return min(plannedDuration, elapsedBeforeResume + max(.zero, current))
        }
    }

    public func elapsed() -> Duration {
        elapsed(at: clock.now)
    }

    public func remaining(at instant: ContinuousClock.Instant) -> Duration {
        let spent = elapsed(at: instant)
        return max(.zero, plannedDuration - spent)
    }

    public func remaining() -> Duration {
        remaining(at: clock.now)
    }

    public func progress(at instant: ContinuousClock.Instant) -> Double {
        guard plannedDuration > .zero else { return 1 }
        let spent = elapsed(at: instant)
        let ratio = Double(spent.components.seconds) / Double(plannedDuration.components.seconds)
        return ratio.clamped(to: 0...1)
    }

    public func hasArrived(at instant: ContinuousClock.Instant) -> Bool {
        state == .landed || remaining(at: instant) <= .zero
    }

    public mutating func reconcile(targetEndDate: Date, now: Date) -> Reconciliation {
        let wallRemaining = Duration.seconds(max(0, targetEndDate.timeIntervalSince(now)))
        let monotonic = remaining()
        let difference = wallRemaining - monotonic
        let differenceSeconds = Double(difference.components.seconds)
            + Double(difference.components.attoseconds) / 1e18
        let jumped = abs(differenceSeconds) > FlightTimerEngine.clockJumpToleranceSeconds

        if jumped {
            let spent = max(.zero, plannedDuration - wallRemaining)
            elapsedBeforeResume = min(plannedDuration, spent)
            if wallRemaining <= .zero {
                state = .landed
                lastResumeInstant = nil
            } else {
                state = .running
                lastResumeInstant = clock.now
            }
        } else if wallRemaining <= .zero, state == .running {
            state = .landed
            elapsedBeforeResume = plannedDuration
            lastResumeInstant = nil
        }

        return Reconciliation(
            remaining: wallRemaining,
            hasArrived: wallRemaining <= .zero || state == .landed,
            clockJumped: jumped,
            monotonicRemaining: monotonic
        )
    }

    public static func targetEndDate(startedAt: Date, plannedMinutes: Int) -> Date {
        startedAt.addingTimeInterval(TimeInterval(max(0, plannedMinutes) * 60))
    }
}
