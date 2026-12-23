import Foundation

public enum GeodesicMethod: String, Codable, Sendable, CaseIterable {
    case vincenty
    case haversine
}

public struct GeodesicDistance: Equatable, Sendable {
    public let kilometers: Double
    public let method: GeodesicMethod

    public init(kilometers: Double, method: GeodesicMethod) {
        self.kilometers = kilometers
        self.method = method
    }
}

public enum Geodesy {
    public static let wgs84SemiMajorAxisMeters = 6_378_137.0
    public static let wgs84Flattening = 1.0 / 298.257223563
    public static let wgs84SemiMinorAxisMeters = wgs84SemiMajorAxisMeters * (1.0 - wgs84Flattening)
    public static let meanEarthRadiusKilometers = 6_371.0088
    public static let maximumIterations = 200
    public static let convergenceTolerance = 1e-12

    public static func distance(from origin: GeoCoordinate, to destination: GeoCoordinate) -> GeodesicDistance {
        guard origin.isValid, destination.isValid else {
            return GeodesicDistance(kilometers: 0, method: .haversine)
        }
        if origin == destination {
            return GeodesicDistance(kilometers: 0, method: .vincenty)
        }
        if let kilometers = vincentyKilometers(from: origin, to: destination), kilometers.isFinite {
            return GeodesicDistance(kilometers: kilometers, method: .vincenty)
        }
        return GeodesicDistance(
            kilometers: haversineKilometers(from: origin, to: destination),
            method: .haversine
        )
    }

    public static func vincentyKilometers(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double? {
        let semiMajor = wgs84SemiMajorAxisMeters
        let semiMinor = wgs84SemiMinorAxisMeters
        let flattening = wgs84Flattening

        let longitudeDelta = (destination.longitude - origin.longitude).inRadians
        let originReducedLatitude = atan((1.0 - flattening) * tan(origin.latitude.inRadians))
        let destinationReducedLatitude = atan((1.0 - flattening) * tan(destination.latitude.inRadians))

        let sinOrigin = sin(originReducedLatitude)
        let cosOrigin = cos(originReducedLatitude)
        let sinDestination = sin(destinationReducedLatitude)
        let cosDestination = cos(destinationReducedLatitude)

        var lambda = longitudeDelta
        var iterations = 0
        var sinSigma = 0.0
        var cosSigma = 0.0
        var sigma = 0.0
        var cosSquaredAlpha = 0.0
        var cosTwoSigmaM = 0.0

        while true {
            let sinLambda = sin(lambda)
            let cosLambda = cos(lambda)
            let first = cosDestination * sinLambda
            let second = cosOrigin * sinDestination - sinOrigin * cosDestination * cosLambda
            sinSigma = (first * first + second * second).squareRoot()
            if sinSigma == 0 { return 0 }
            cosSigma = sinOrigin * sinDestination + cosOrigin * cosDestination * cosLambda
            sigma = atan2(sinSigma, cosSigma)
            let sinAlpha = cosOrigin * cosDestination * sinLambda / sinSigma
            cosSquaredAlpha = 1.0 - sinAlpha * sinAlpha
            cosTwoSigmaM = cosSquaredAlpha == 0
                ? 0
                : cosSigma - 2.0 * sinOrigin * sinDestination / cosSquaredAlpha
            let coefficient = flattening / 16.0 * cosSquaredAlpha * (4.0 + flattening * (4.0 - 3.0 * cosSquaredAlpha))
            let previous = lambda
            lambda = longitudeDelta
                + (1.0 - coefficient) * flattening * sinAlpha
                * (sigma + coefficient * sinSigma
                    * (cosTwoSigmaM + coefficient * cosSigma
                        * (-1.0 + 2.0 * cosTwoSigmaM * cosTwoSigmaM)))
            guard lambda.isFinite else { return nil }
            iterations += 1
            if abs(lambda - previous) <= convergenceTolerance { break }
            if iterations >= maximumIterations { return nil }
        }

        let uSquared = cosSquaredAlpha * (semiMajor * semiMajor - semiMinor * semiMinor) / (semiMinor * semiMinor)
        let coefficientA = 1.0
            + uSquared / 16_384.0
            * (4_096.0 + uSquared * (-768.0 + uSquared * (320.0 - 175.0 * uSquared)))
        let coefficientB = uSquared / 1_024.0
            * (256.0 + uSquared * (-128.0 + uSquared * (74.0 - 47.0 * uSquared)))
        let deltaSigma = coefficientB * sinSigma
            * (cosTwoSigmaM + coefficientB / 4.0
                * (cosSigma * (-1.0 + 2.0 * cosTwoSigmaM * cosTwoSigmaM)
                    - coefficientB / 6.0 * cosTwoSigmaM
                    * (-3.0 + 4.0 * sinSigma * sinSigma)
                    * (-3.0 + 4.0 * cosTwoSigmaM * cosTwoSigmaM)))
        let meters = semiMinor * coefficientA * (sigma - deltaSigma)
        guard meters.isFinite else { return nil }
        return meters / 1_000.0
    }

    public static func haversineKilometers(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double {
        let latitudeDelta = (destination.latitude - origin.latitude).inRadians
        let longitudeDelta = (destination.longitude - origin.longitude).inRadians
        let originLatitude = origin.latitude.inRadians
        let destinationLatitude = destination.latitude.inRadians
        let sinLatitude = sin(latitudeDelta / 2.0)
        let sinLongitude = sin(longitudeDelta / 2.0)
        let haversine = sinLatitude * sinLatitude
            + cos(originLatitude) * cos(destinationLatitude) * sinLongitude * sinLongitude
        let centralAngle = 2.0 * atan2(haversine.squareRoot(), max(0, 1.0 - haversine).squareRoot())
        return meanEarthRadiusKilometers * centralAngle
    }

    public static func bearingDegrees(from origin: GeoCoordinate, to destination: GeoCoordinate) -> Double {
        let originLatitude = origin.latitude.inRadians
        let destinationLatitude = destination.latitude.inRadians
        let longitudeDelta = (destination.longitude - origin.longitude).inRadians
        let y = sin(longitudeDelta) * cos(destinationLatitude)
        let x = cos(originLatitude) * sin(destinationLatitude)
            - sin(originLatitude) * cos(destinationLatitude) * cos(longitudeDelta)
        let degrees = atan2(y, x).inDegrees
        return degrees < 0 ? degrees + 360 : degrees
    }
}
