import Foundation

public struct GeoCoordinate: Codable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public static let validLatitudeRange: ClosedRange<Double> = -90.0...90.0
    public static let validLongitudeRange: ClosedRange<Double> = -180.0...180.0

    public var isValid: Bool {
        latitude.isFinite
            && longitude.isFinite
            && GeoCoordinate.validLatitudeRange.contains(latitude)
            && GeoCoordinate.validLongitudeRange.contains(longitude)
    }

    public var normalizedLongitude: Double {
        GeoCoordinate.normalize(longitude: longitude)
    }

    public var normalized: GeoCoordinate {
        GeoCoordinate(latitude: latitude, longitude: normalizedLongitude)
    }

    public static func normalize(longitude: Double) -> Double {
        guard longitude.isFinite else { return 0 }
        let wrapped = longitude.truncatingRemainder(dividingBy: 360)
        if wrapped > 180 { return wrapped - 360 }
        if wrapped < -180 { return wrapped + 360 }
        return wrapped
    }

    public static func crossesAntimeridian(_ first: GeoCoordinate, _ second: GeoCoordinate) -> Bool {
        abs(first.longitude - second.longitude) > 180
    }
}

extension Double {
    var inRadians: Double {
        self * Double.pi / 180
    }

    var inDegrees: Double {
        self * 180 / Double.pi
    }

    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
