import SwiftUI

public enum PassportCover: String, Codable, Sendable, CaseIterable, Identifiable {
    case paperNavy
    case leatherOxblood
    case linenSand
    case canvasOlive
    case boardSlate

    public var id: String { rawValue }
    public var titleKey: String { "cover.\(rawValue).title" }

    public var fill: RGBAColor {
        switch self {
        case .paperNavy: return RGBAColor(hex: 0x14213D)
        case .leatherOxblood: return RGBAColor(hex: 0x5A1B1B)
        case .linenSand: return RGBAColor(hex: 0xCFBFA3)
        case .canvasOlive: return RGBAColor(hex: 0x4A5232)
        case .boardSlate: return RGBAColor(hex: 0x36404D)
        }
    }

    public var foil: RGBAColor {
        switch self {
        case .linenSand: return RGBAColor(hex: 0x5C4B2A)
        case .canvasOlive: return RGBAColor(hex: 0xE4D9B4)
        default: return RGBAColor(hex: 0xD8B96A)
        }
    }
}

public enum StampInk: String, Codable, Sendable, CaseIterable, Identifiable {
    case midnight
    case arterial
    case emerald
    case amber

    public var id: String { rawValue }
    public var titleKey: String { "ink.\(rawValue).title" }

    public var color: RGBAColor {
        switch self {
        case .midnight: return RGBAColor(hex: 0x14213D)
        case .arterial: return RGBAColor(hex: 0xA33B2B)
        case .emerald: return RGBAColor(hex: 0x1F6F4A)
        case .amber: return RGBAColor(hex: 0xB07A1E)
        }
    }
}

public enum AircraftSilhouette: String, Codable, Sendable, CaseIterable, Identifiable {
    case narrowbody
    case widebody
    case supersonic
    case turboprop

    public var id: String { rawValue }
    public var titleKey: String { "aircraft.\(rawValue).title" }

    public var normalizedOutline: [SIMD2<Double>] {
        switch self {
        case .narrowbody:
            return [
                SIMD2(0.50, 0.05), SIMD2(0.545, 0.33), SIMD2(0.545, 0.82), SIMD2(0.50, 0.95),
                SIMD2(0.455, 0.82), SIMD2(0.455, 0.33),
                SIMD2(0.06, 0.62), SIMD2(0.07, 0.68), SIMD2(0.455, 0.50),
                SIMD2(0.545, 0.50), SIMD2(0.93, 0.68), SIMD2(0.94, 0.62),
            ]
        case .widebody:
            return [
                SIMD2(0.50, 0.04), SIMD2(0.56, 0.30), SIMD2(0.56, 0.84), SIMD2(0.50, 0.96),
                SIMD2(0.44, 0.84), SIMD2(0.44, 0.30),
                SIMD2(0.02, 0.58), SIMD2(0.03, 0.66), SIMD2(0.44, 0.46),
                SIMD2(0.56, 0.46), SIMD2(0.97, 0.66), SIMD2(0.98, 0.58),
            ]
        case .supersonic:
            return [
                SIMD2(0.50, 0.03), SIMD2(0.52, 0.36), SIMD2(0.52, 0.86), SIMD2(0.50, 0.97),
                SIMD2(0.48, 0.86), SIMD2(0.48, 0.36),
                SIMD2(0.05, 0.70), SIMD2(0.06, 0.74), SIMD2(0.48, 0.52),
                SIMD2(0.52, 0.52), SIMD2(0.94, 0.74), SIMD2(0.95, 0.70),
            ]
        case .turboprop:
            return [
                SIMD2(0.50, 0.08), SIMD2(0.56, 0.30), SIMD2(0.56, 0.80), SIMD2(0.50, 0.92),
                SIMD2(0.44, 0.80), SIMD2(0.44, 0.30),
                SIMD2(0.14, 0.60), SIMD2(0.15, 0.64), SIMD2(0.44, 0.48),
                SIMD2(0.56, 0.48), SIMD2(0.85, 0.64), SIMD2(0.86, 0.60),
                SIMD2(0.30, 0.86), SIMD2(0.30, 0.90), SIMD2(0.70, 0.90), SIMD2(0.70, 0.86),
            ]
        }
    }

    public var boundingBox: (minX: Double, maxX: Double, minY: Double, maxY: Double) {
        let xs = normalizedOutline.map { $0.x }
        let ys = normalizedOutline.map { $0.y }
        return (xs.min() ?? 0, xs.max() ?? 1, ys.min() ?? 0, ys.max() ?? 1)
    }
}

public enum AppIconVariant: String, Codable, Sendable, CaseIterable, Identifiable {
    case terminalPaper
    case oledCockpit
    case radarEmerald
    case concordeSlate

    public var id: String { rawValue }
    public var titleKey: String { "appIcon.\(rawValue).title" }

    public var bundleName: String {
        switch self {
        case .terminalPaper: return "TerminalPaper"
        case .oledCockpit: return "OLEDCockpit"
        case .radarEmerald: return "RadarEmerald"
        case .concordeSlate: return "ConcordeSlate"
        }
    }

    public var alternateName: String? {
        self == .terminalPaper ? nil : "AppIcon-\(bundleName)"
    }

    public var assetFileName: String {
        "AppIcon-\(bundleName)-1024.png"
    }
}

public struct CustomizationSelection: Codable, Sendable, Equatable {
    public var theme: CockpitTheme
    public var cover: PassportCover
    public var ink: StampInk
    public var aircraft: AircraftSilhouette
    public var iconVariant: AppIconVariant

    public init(
        theme: CockpitTheme = .systemAuto,
        cover: PassportCover = .paperNavy,
        ink: StampInk = .midnight,
        aircraft: AircraftSilhouette = .narrowbody,
        iconVariant: AppIconVariant = .terminalPaper
    ) {
        self.theme = theme
        self.cover = cover
        self.ink = ink
        self.aircraft = aircraft
        self.iconVariant = iconVariant
    }

    public static let `default` = CustomizationSelection()

    public var themeIndex: Int {
        CockpitTheme.allCases.firstIndex(of: theme) ?? 0
    }

    public var coverIndex: Int {
        PassportCover.allCases.firstIndex(of: cover) ?? 0
    }

    public var inkIndex: Int {
        StampInk.allCases.firstIndex(of: ink) ?? 0
    }

    public var aircraftIndex: Int {
        AircraftSilhouette.allCases.firstIndex(of: aircraft) ?? 0
    }

    public static func fromIndices(
        themeIndex: Int,
        coverIndex: Int,
        inkIndex: Int,
        aircraftIndex: Int
    ) -> CustomizationSelection {
        let themes = CockpitTheme.allCases
        let covers = PassportCover.allCases
        let inks = StampInk.allCases
        let aircraft = AircraftSilhouette.allCases
        return CustomizationSelection(
            theme: themes[min(max(themeIndex, 0), themes.count - 1)],
            cover: covers[min(max(coverIndex, 0), covers.count - 1)],
            ink: inks[min(max(inkIndex, 0), inks.count - 1)],
            aircraft: aircraft[min(max(aircraftIndex, 0), aircraft.count - 1)]
        )
    }
}
