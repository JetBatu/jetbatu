import SwiftUI

public struct RGBAColor: Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red.clampedUnit
        self.green = green.clampedUnit
        self.blue = blue.clampedUnit
        self.alpha = alpha.clampedUnit
    }

    public init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    public var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    public func withAlpha(_ alpha: Double) -> RGBAColor {
        RGBAColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    public func blended(onto other: RGBAColor, ratio: Double) -> RGBAColor {
        let clamped = ratio.clampedUnit
        return RGBAColor(
            red: red * clamped + other.red * (1 - clamped),
            green: green * clamped + other.green * (1 - clamped),
            blue: blue * clamped + other.blue * (1 - clamped),
            alpha: alpha * clamped + other.alpha * (1 - clamped)
        )
    }

    static func linearized(_ channel: Double) -> Double {
        channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }

    public var relativeLuminance: Double {
        0.2126 * RGBAColor.linearized(red)
            + 0.7152 * RGBAColor.linearized(green)
            + 0.0722 * RGBAColor.linearized(blue)
    }

    public func contrastRatio(against other: RGBAColor) -> Double {
        let first = relativeLuminance + 0.05
        let second = other.relativeLuminance + 0.05
        return Swift.max(first, second) / Swift.min(first, second)
    }
}

extension Double {
    var clampedUnit: Double {
        Swift.min(Swift.max(self, 0), 1)
    }
}

public struct ThemePalette: Hashable, Sendable {
    public let background: RGBAColor
    public let surface: RGBAColor
    public let surfaceOpaque: RGBAColor
    public let primaryText: RGBAColor
    public let secondaryText: RGBAColor
    public let accent: RGBAColor
    public let warning: RGBAColor
    public let mapLand: RGBAColor
    public let mapWater: RGBAColor
    public let routeInk: RGBAColor

    public init(
        background: RGBAColor,
        surface: RGBAColor,
        surfaceOpaque: RGBAColor,
        primaryText: RGBAColor,
        secondaryText: RGBAColor,
        accent: RGBAColor,
        warning: RGBAColor,
        mapLand: RGBAColor,
        mapWater: RGBAColor,
        routeInk: RGBAColor
    ) {
        self.background = background
        self.surface = surface
        self.surfaceOpaque = surfaceOpaque
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.accent = accent
        self.warning = warning
        self.mapLand = mapLand
        self.mapWater = mapWater
        self.routeInk = routeInk
    }

    public var minimumTextContrast: Double {
        Swift.min(
            primaryText.contrastRatio(against: background),
            secondaryText.contrastRatio(against: background)
        )
    }

    public func surface(reduceTransparency: Bool) -> RGBAColor {
        reduceTransparency ? surfaceOpaque : surface
    }

    public func increasedContrast() -> ThemePalette {
        ThemePalette(
            background: background,
            surface: surfaceOpaque,
            surfaceOpaque: surfaceOpaque,
            primaryText: primaryText.relativeLuminance > 0.5 ? RGBAColor(hex: 0xFFFFFF) : RGBAColor(hex: 0x000000),
            secondaryText: primaryText.relativeLuminance > 0.5
                ? RGBAColor(hex: 0xE6E6E6)
                : RGBAColor(hex: 0x1A1A1A),
            accent: accent,
            warning: warning,
            mapLand: mapLand,
            mapWater: mapWater,
            routeInk: routeInk
        )
    }
}

public enum CockpitTheme: String, Codable, Sendable, CaseIterable, Identifiable {
    case terminalPaper
    case oledCockpit
    case radarEmerald
    case concordeSlate
    case sunsetApproach
    case systemAuto

    public var id: String { rawValue }

    public var titleKey: String { "theme.\(rawValue).title" }
    public var detailKey: String { "theme.\(rawValue).detail" }

    public static let selectableCases = CockpitTheme.allCases

    public func resolved(for scheme: ColorScheme) -> CockpitTheme {
        self == .systemAuto ? (scheme == .dark ? .oledCockpit : .terminalPaper) : self
    }

    public func palette(
        for scheme: ColorScheme,
        contrast: ColorSchemeContrast = .standard
    ) -> ThemePalette {
        let base = CockpitTheme.palette(for: resolved(for: scheme))
        return contrast == .increased ? base.increasedContrast() : base
    }

    public static func palette(for theme: CockpitTheme) -> ThemePalette {
        switch theme {
        case .terminalPaper:
            return ThemePalette(
                background: RGBAColor(hex: 0xF4EFE6),
                surface: RGBAColor(hex: 0xFFFFFF, alpha: 0.72),
                surfaceOpaque: RGBAColor(hex: 0xFBF8F2),
                primaryText: RGBAColor(hex: 0x14213D),
                secondaryText: RGBAColor(hex: 0x4A5568),
                accent: RGBAColor(hex: 0xC69E60),
                warning: RGBAColor(hex: 0xA33B2B),
                mapLand: RGBAColor(hex: 0xE6DFD2),
                mapWater: RGBAColor(hex: 0xF7F3EA),
                routeInk: RGBAColor(hex: 0x14213D)
            )
        case .oledCockpit:
            return ThemePalette(
                background: RGBAColor(hex: 0x05060A),
                surface: RGBAColor(hex: 0x12141C, alpha: 0.78),
                surfaceOpaque: RGBAColor(hex: 0x11131A),
                primaryText: RGBAColor(hex: 0xE8F1FF),
                secondaryText: RGBAColor(hex: 0x9AA7BD),
                accent: RGBAColor(hex: 0xF2A93B),
                warning: RGBAColor(hex: 0xFF7A5C),
                mapLand: RGBAColor(hex: 0x1B1E27),
                mapWater: RGBAColor(hex: 0x05060A),
                routeInk: RGBAColor(hex: 0xF2A93B)
            )
        case .radarEmerald:
            return ThemePalette(
                background: RGBAColor(hex: 0x04110C),
                surface: RGBAColor(hex: 0x0B231A, alpha: 0.76),
                surfaceOpaque: RGBAColor(hex: 0x0A2018),
                primaryText: RGBAColor(hex: 0x22E58A),
                secondaryText: RGBAColor(hex: 0x5FA98A),
                accent: RGBAColor(hex: 0x22E58A),
                warning: RGBAColor(hex: 0xFFD166),
                mapLand: RGBAColor(hex: 0x0C2A1E),
                mapWater: RGBAColor(hex: 0x04110C),
                routeInk: RGBAColor(hex: 0x22E58A)
            )
        case .concordeSlate:
            return ThemePalette(
                background: RGBAColor(hex: 0x2C3440),
                surface: RGBAColor(hex: 0x3A4553, alpha: 0.74),
                surfaceOpaque: RGBAColor(hex: 0x36404D),
                primaryText: RGBAColor(hex: 0xE9EFF7),
                secondaryText: RGBAColor(hex: 0xA9B6C6),
                accent: RGBAColor(hex: 0x70C7D6),
                warning: RGBAColor(hex: 0xF08C6B),
                mapLand: RGBAColor(hex: 0x3C4756),
                mapWater: RGBAColor(hex: 0x2C3440),
                routeInk: RGBAColor(hex: 0x70C7D6)
            )
        case .sunsetApproach:
            return ThemePalette(
                background: RGBAColor(hex: 0x2A1533),
                surface: RGBAColor(hex: 0x43203F, alpha: 0.76),
                surfaceOpaque: RGBAColor(hex: 0x3A1C33),
                primaryText: RGBAColor(hex: 0xFFE8D6),
                secondaryText: RGBAColor(hex: 0xD3A9B8),
                accent: RGBAColor(hex: 0xFF8A5B),
                warning: RGBAColor(hex: 0xFFD166),
                mapLand: RGBAColor(hex: 0x46243F),
                mapWater: RGBAColor(hex: 0x2A1533),
                routeInk: RGBAColor(hex: 0xFF8A5B)
            )
        case .systemAuto:
            return palette(for: .terminalPaper)
        }
    }
}
