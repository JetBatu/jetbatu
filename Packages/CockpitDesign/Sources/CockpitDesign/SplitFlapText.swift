import SwiftUI

public struct SplitFlapChar: Equatable, Sendable {
    public static let alphabet: [Character] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -")

    public let target: Character
    public let current: Character

    public init(target: Character, current: Character) {
        self.target = target
        self.current = current
    }

    public var isSettled: Bool {
        current == target
    }

    public static func sequence(from current: Character, to target: Character) -> [Character] {
        guard let startIndex = alphabet.firstIndex(of: current) ?? alphabet.firstIndex(of: " "),
            let endIndex = alphabet.firstIndex(of: target)
        else {
            return [current, target]
        }
        if startIndex == endIndex { return [target] }
        var steps: [Character] = []
        var index = startIndex
        while index != endIndex {
            index = (index + 1) % alphabet.count
            steps.append(alphabet[index])
        }
        return steps
    }

    public static func targetCharacters(for text: String) -> [Character] {
        text.uppercased().map { character in
            alphabet.contains(character) ? character : " "
        }
    }
}

public struct SplitFlapText: View {
    public let text: String
    public let palette: ThemePalette
    public let animate: Bool
    public let fontSize: CGFloat

    @State private var revealed: Int = 0

    public init(text: String, palette: ThemePalette, animate: Bool = true, fontSize: CGFloat = 34) {
        self.text = text
        self.palette = palette
        self.animate = animate
        self.fontSize = fontSize
    }

    private var characters: [Character] {
        SplitFlapChar.targetCharacters(for: text)
    }

    public var body: some View {
        HStack(spacing: fontSize * 0.08) {
            ForEach(Array(characters.enumerated()), id: \.offset) { index, character in
                let visible = !animate || index < revealed
                Text(visible ? String(character) : " ")
                    .font(.system(size: fontSize, weight: .bold, design: .monospaced))
                    .foregroundColor(palette.primaryText.color)
                    .frame(minWidth: fontSize * 0.72, minHeight: fontSize * 1.1)
                    .background(visible ? palette.surfaceOpaque.color : palette.surfaceOpaque.color.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: fontSize * 0.12))
                    .opacity(visible ? 1 : 0)
                    .animation(
                        animate ? .easeOut(duration: 0.18).delay(Double(index) * 0.035) : nil,
                        value: revealed
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: fontSize * 0.12)
                            .stroke(palette.secondaryText.color.opacity(0.25), lineWidth: 0.5)
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
        .onAppear {
            withAnimation(.linear(duration: 0.01)) { revealed = characters.count }
        }
        .onChange(of: text) { _ in
            revealed = 0
            withAnimation(.linear(duration: 0.01)) { revealed = characters.count }
        }
    }
}

public struct AircraftGlyph: View {
    public let silhouette: AircraftSilhouette
    public let palette: ThemePalette
    public let lineWidth: CGFloat

    public init(silhouette: AircraftSilhouette, palette: ThemePalette, lineWidth: CGFloat = 1.5) {
        self.silhouette = silhouette
        self.palette = palette
        self.lineWidth = lineWidth
    }

    public var body: some View {
        GeometryReader { proxy in
            Path { path in
                let points = silhouette.normalizedOutline
                guard let first = points.first else { return }
                path.move(to: CGPoint(x: first.x * proxy.size.width, y: first.y * proxy.size.height))
                for point in points.dropFirst() {
                    path.addLine(to: CGPoint(x: point.x * proxy.size.width, y: point.y * proxy.size.height))
                }
                path.closeSubpath()
            }
            .stroke(palette.routeInk.color, lineWidth: lineWidth)
        }
        .accessibilityHidden(true)
    }
}
