import Foundation

public enum SpeedMode: String, Codable, Sendable, CaseIterable {
    case standard
    case supersonic

    public var durationMultiplier: Double {
        switch self {
        case .standard: return 1.0
        case .supersonic: return 0.5
        }
    }

    public var minimumMinutes: Int {
        switch self {
        case .standard: return 25
        case .supersonic: return 15
        }
    }
}

public struct FlightPlan: Equatable, Sendable {
    public let origin: GeoCoordinate
    public let destination: GeoCoordinate
    public let speedMode: SpeedMode
    public let greatCircleKilometers: Double
    public let geodesicMethod: GeodesicMethod
    public let routedKilometers: Double
    public let rawMinutes: Double
    public let baseRoundedMinutes: Int
    public let minutes: Int

    public init(
        origin: GeoCoordinate,
        destination: GeoCoordinate,
        speedMode: SpeedMode,
        greatCircleKilometers: Double,
        geodesicMethod: GeodesicMethod,
        routedKilometers: Double,
        rawMinutes: Double,
        baseRoundedMinutes: Int,
        minutes: Int
    ) {
        self.origin = origin
        self.destination = destination
        self.speedMode = speedMode
        self.greatCircleKilometers = greatCircleKilometers
        self.geodesicMethod = geodesicMethod
        self.routedKilometers = routedKilometers
        self.rawMinutes = rawMinutes
        self.baseRoundedMinutes = baseRoundedMinutes
        self.minutes = minutes
    }

    public var duration: Duration {
        .seconds(minutes * 60)
    }
}

public enum FlightDurationCalculator {
    public static let airwayRoutingFactor = 1.04
    public static let shortHaulSpeedKph = 550.0
    public static let longHaulSpeedKph = 840.0
    public static let shortHaulThresholdKilometers = 300.0
    public static let fixedOverheadMinutes = 20.0
    public static let roundingStepMinutes = 5.0

    public static func plan(
        from origin: GeoCoordinate,
        to destination: GeoCoordinate,
        speedMode: SpeedMode
    ) -> FlightPlan {
        let geodesic = Geodesy.distance(from: origin, to: destination)
        let routed = routedKilometers(greatCircleKilometers: geodesic.kilometers)
        let raw = rawMinutes(routedKilometers: routed)
        let base = baseRoundedMinutes(rawMinutes: raw)
        let final = finalMinutes(baseRoundedMinutes: base, speedMode: speedMode)
        return FlightPlan(
            origin: origin,
            destination: destination,
            speedMode: speedMode,
            greatCircleKilometers: geodesic.kilometers,
            geodesicMethod: geodesic.method,
            routedKilometers: routed,
            rawMinutes: raw,
            baseRoundedMinutes: base,
            minutes: final
        )
    }

    public static func routedKilometers(greatCircleKilometers: Double) -> Double {
        max(0, greatCircleKilometers) * airwayRoutingFactor
    }

    public static func rawMinutes(routedKilometers: Double) -> Double {
        let distance = max(0, routedKilometers)
        let shortLeg = min(distance, shortHaulThresholdKilometers) / shortHaulSpeedKph * 60
        let longLeg = max(0, distance - shortHaulThresholdKilometers) / longHaulSpeedKph * 60
        return fixedOverheadMinutes + shortLeg + longLeg
    }

    public static func baseRoundedMinutes(rawMinutes: Double) -> Int {
        Int((rawMinutes / roundingStepMinutes).rounded()) * Int(roundingStepMinutes)
    }

    public static func finalMinutes(baseRoundedMinutes: Int, speedMode: SpeedMode) -> Int {
        let scaled = Int((Double(baseRoundedMinutes) * speedMode.durationMultiplier / roundingStepMinutes).rounded())
            * Int(roundingStepMinutes)
        return max(scaled, speedMode.minimumMinutes)
    }
}
