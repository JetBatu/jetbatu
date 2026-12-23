import Foundation

public enum DistanceUnit: String, Codable, Sendable, CaseIterable {
    case kilometers
    case miles

    public var kilometersPerUnit: Double {
        switch self {
        case .kilometers: return 1.0
        case .miles: return 1.609344
        }
    }

    public var shortSymbol: String {
        switch self {
        case .kilometers: return "km"
        case .miles: return "mi"
        }
    }

    public func convert(kilometers: Double) -> Double {
        kilometers / kilometersPerUnit
    }
}

public enum Altitude {
    public static let feetPerMeter = 3.280_839_895
    public static let feetSuffix = "ft"

    public static func feet(fromMeters meters: Double) -> Int {
        Int((meters * feetPerMeter).rounded())
    }

    public static func meters(fromFeet feet: Int) -> Double {
        Double(feet) / feetPerMeter
    }

    public static func format(feet: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        let number = formatter.string(from: NSNumber(value: feet)) ?? String(feet)
        return "\(number) \(feetSuffix)"
    }
}

public enum FlightFormatting {
    public static func minutesToClock(_ minutes: Int) -> String {
        let clamped = max(0, minutes)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    public static func durationToClock(_ duration: Duration) -> String {
        let seconds = max(0, duration.components.seconds)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    public static func distanceDescription(kilometers: Double, unit: DistanceUnit) -> String {
        let value = unit.convert(kilometers: kilometers)
        return String(format: "%.0f %@", value, unit.shortSymbol)
    }
}
