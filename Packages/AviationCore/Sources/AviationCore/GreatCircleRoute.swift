import Foundation

public struct RouteSample: Equatable, Sendable {
    public let coordinate: GeoCoordinate
    public let bearingDegrees: Double
    public let altitudeFeet: Int
    public let fraction: Double

    public init(coordinate: GeoCoordinate, bearingDegrees: Double, altitudeFeet: Int, fraction: Double) {
        self.coordinate = coordinate
        self.bearingDegrees = bearingDegrees
        self.altitudeFeet = altitudeFeet
        self.fraction = fraction
    }
}

public struct RouteSegment: Equatable, Sendable {
    public let samples: [RouteSample]

    public init(samples: [RouteSample]) {
        self.samples = samples
    }

    public var start: GeoCoordinate? { samples.first?.coordinate }
    public var end: GeoCoordinate? { samples.last?.coordinate }
}

public struct GreatCircleRoute: Equatable, Sendable {
    public static let stepCount = 120
    public static let defaultCruiseFeet = 36_000
    public static let climbFraction = 0.12
    public static let descentStartFraction = 0.85

    public let origin: GeoCoordinate
    public let destination: GeoCoordinate
    public let cruiseFeet: Int
    public let samples: [RouteSample]
    public let segments: [RouteSegment]
    public let totalKilometers: Double
    public let crossesAntimeridian: Bool

    public init(
        origin: GeoCoordinate,
        destination: GeoCoordinate,
        cruiseFeet: Int = GreatCircleRoute.defaultCruiseFeet
    ) {
        self.origin = origin
        self.destination = destination
        self.cruiseFeet = cruiseFeet
        self.totalKilometers = Geodesy.distance(from: origin, to: destination).kilometers

        let start = GreatCircleRoute.unitVector(origin)
        let end = GreatCircleRoute.unitVector(destination)
        let angle = GreatCircleRoute.centralAngle(start, end)

        var points: [GeoCoordinate] = []
        points.reserveCapacity(GreatCircleRoute.stepCount + 1)
        for step in 0...GreatCircleRoute.stepCount {
            let fraction = Double(step) / Double(GreatCircleRoute.stepCount)
            let vector = GreatCircleRoute.interpolate(start, end, angle: angle, fraction: fraction)
            points.append(GreatCircleRoute.coordinate(from: vector))
        }

        var built: [RouteSample] = []
        built.reserveCapacity(points.count)
        for (index, point) in points.enumerated() {
            let fraction = Double(index) / Double(GreatCircleRoute.stepCount)
            let successor = points[min(index + 1, points.count - 1)]
            let predecessor = points[max(index - 1, 0)]
            let bearing = index == points.count - 1
                ? Geodesy.bearingDegrees(from: predecessor, to: point)
                : Geodesy.bearingDegrees(from: point, to: successor)
            built.append(
                RouteSample(
                    coordinate: point,
                    bearingDegrees: bearing,
                    altitudeFeet: GreatCircleRoute.altitudeFeet(
                        at: fraction,
                        cruiseFeet: cruiseFeet
                    ),
                    fraction: fraction
                )
            )
        }
        self.samples = built

        var grouped: [[RouteSample]] = []
        var current: [RouteSample] = []
        for sample in built {
            if let previous = current.last,
                GeoCoordinate.crossesAntimeridian(previous.coordinate, sample.coordinate)
            {
                current.append(sample)
                grouped.append(current)
                current = []
                continue
            }
            current.append(sample)
        }
        if !current.isEmpty {
            grouped.append(current)
        }
        self.segments = grouped.map(RouteSegment.init(samples:))
        self.crossesAntimeridian = grouped.count > 1
    }

    public var totalFlightMinutes: Int {
        FlightDurationCalculator.plan(from: origin, to: destination, speedMode: .standard).minutes
    }

    public func sample(at fraction: Double) -> RouteSample {
        let clamped = fraction.clamped(to: 0...1)
        let index = Int((clamped * Double(GreatCircleRoute.stepCount)).rounded())
        return samples[min(max(index, 0), samples.count - 1)]
    }

    public func coordinate(at fraction: Double) -> GeoCoordinate {
        sample(at: fraction).coordinate
    }

    public func bearing(at fraction: Double) -> Double {
        sample(at: fraction).bearingDegrees
    }

    public func altitudeFeet(at fraction: Double) -> Int {
        GreatCircleRoute.altitudeFeet(at: fraction.clamped(to: 0...1), cruiseFeet: cruiseFeet)
    }

    public static func altitudeFeet(at fraction: Double, cruiseFeet: Int) -> Int {
        let clamped = fraction.clamped(to: 0...1)
        let cruise = Double(cruiseFeet)
        if clamped <= climbFraction {
            return Int((cruise * (clamped / climbFraction)).rounded())
        }
        if clamped <= descentStartFraction {
            return cruiseFeet
        }
        let descentSpan = 1.0 - descentStartFraction
        let remaining = (1.0 - clamped) / descentSpan
        return Int((cruise * remaining.clamped(to: 0...1)).rounded())
    }

    private static func unitVector(_ coordinate: GeoCoordinate) -> (x: Double, y: Double, z: Double) {
        let latitude = coordinate.latitude.inRadians
        let longitude = coordinate.longitude.inRadians
        return (
            x: cos(latitude) * cos(longitude),
            y: cos(latitude) * sin(longitude),
            z: sin(latitude)
        )
    }

    private static func coordinate(from vector: (x: Double, y: Double, z: Double)) -> GeoCoordinate {
        let latitude = atan2(vector.z, (vector.x * vector.x + vector.y * vector.y).squareRoot()).inDegrees
        let longitude = atan2(vector.y, vector.x).inDegrees
        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    private static func centralAngle(
        _ first: (x: Double, y: Double, z: Double),
        _ second: (x: Double, y: Double, z: Double)
    ) -> Double {
        let dot = (first.x * second.x + first.y * second.y + first.z * second.z).clamped(to: -1...1)
        return acos(dot)
    }

    private static func interpolate(
        _ start: (x: Double, y: Double, z: Double),
        _ end: (x: Double, y: Double, z: Double),
        angle: Double,
        fraction: Double
    ) -> (x: Double, y: Double, z: Double) {
        if angle < 1e-9 {
            return start
        }
        if abs(angle - Double.pi) < 1e-6 {
            let axis = perpendicular(to: start)
            let rotated = angle * fraction
            let cosRotated = cos(rotated)
            let sinRotated = sin(rotated)
            let x = start.x * cosRotated + axis.x * sinRotated
            let y = start.y * cosRotated + axis.y * sinRotated
            let z = start.z * cosRotated + axis.z * sinRotated
            let length = (x * x + y * y + z * z).squareRoot()
            return (x: x / length, y: y / length, z: z / length)
        }
        let sinAngle = sin(angle)
        let firstWeight = sin((1.0 - fraction) * angle) / sinAngle
        let secondWeight = sin(fraction * angle) / sinAngle
        let x = firstWeight * start.x + secondWeight * end.x
        let y = firstWeight * start.y + secondWeight * end.y
        let z = firstWeight * start.z + secondWeight * end.z
        let length = (x * x + y * y + z * z).squareRoot()
        guard length > 0 else { return start }
        return (x: x / length, y: y / length, z: z / length)
    }

    private static func perpendicular(
        to vector: (x: Double, y: Double, z: Double)
    ) -> (x: Double, y: Double, z: Double) {
        let reference: (x: Double, y: Double, z: Double) = abs(vector.z) < 0.9
            ? (x: 0, y: 0, z: 1)
            : (x: 1, y: 0, z: 0)
        let crossX = vector.y * reference.z - vector.z * reference.y
        let crossY = vector.z * reference.x - vector.x * reference.z
        let crossZ = vector.x * reference.y - vector.y * reference.x
        let length = (crossX * crossX + crossY * crossY + crossZ * crossZ).squareRoot()
        guard length > 0 else { return (x: 0, y: 1, z: 0) }
        return (x: crossX / length, y: crossY / length, z: crossZ / length)
    }
}
