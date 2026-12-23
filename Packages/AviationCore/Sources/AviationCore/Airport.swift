import Foundation

public struct Airport: Codable, Hashable, Sendable, Identifiable {
    public let iata: String
    public let icao: String
    public let name: String
    public let city: String
    public let countryCode: String
    public let region: AirportRegion
    public let latitude: Double
    public let longitude: Double
    public let elevationFt: Int

    public init(
        iata: String,
        icao: String,
        name: String,
        city: String,
        countryCode: String,
        region: AirportRegion,
        latitude: Double,
        longitude: Double,
        elevationFt: Int
    ) {
        self.iata = iata
        self.icao = icao
        self.name = name
        self.city = city
        self.countryCode = countryCode
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
        self.elevationFt = elevationFt
    }

    public var id: String { iata }

    public var coordinate: GeoCoordinate {
        GeoCoordinate(latitude: latitude, longitude: longitude)
    }

    public var countryName: String {
        CountryCatalog.name(for: countryCode) ?? countryCode
    }

    public var continent: AirportRegion {
        CountryCatalog.continent(for: countryCode) ?? region
    }

    public var flagEmoji: String {
        Airport.flagEmoji(for: countryCode)
    }

    public var displayName: String {
        city.isEmpty ? name : "\(city) — \(name)"
    }

    public static func flagEmoji(for countryCode: String) -> String {
        let letters = countryCode.uppercased().unicodeScalars
        guard letters.count == 2 else { return "" }
        var scalars: [Unicode.Scalar] = []
        for letter in letters {
            guard (65...90).contains(letter.value),
                let flagScalar = Unicode.Scalar(0x1F1E6 + letter.value - 65)
            else {
                return ""
            }
            scalars.append(flagScalar)
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }
}

public struct AirportDataset: Codable, Sendable {
    public let schemaVersion: Int
    public let source: String
    public let attribution: String
    public let generatedBy: String
    public let count: Int
    public let regionCounts: [String: Int]
    public let airports: [Airport]

    public init(
        schemaVersion: Int,
        source: String,
        attribution: String,
        generatedBy: String,
        count: Int,
        regionCounts: [String: Int],
        airports: [Airport]
    ) {
        self.schemaVersion = schemaVersion
        self.source = source
        self.attribution = attribution
        self.generatedBy = generatedBy
        self.count = count
        self.regionCounts = regionCounts
        self.airports = airports
    }

    public var regionSummary: [AirportRegion: Int] {
        Dictionary(grouping: airports, by: \.region).mapValues(\.count)
    }
}
