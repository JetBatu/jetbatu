import SwiftUI

public struct BoardingPassCopy: Equatable, Sendable {
    public let header: String
    public let route: String
    public let destinationName: String
    public let durationText: String
    public let speedText: String
    public let tearHint: String
    public let boardAction: String
    public let accessibilityLabel: String

    public init(
        header: String,
        route: String,
        destinationName: String,
        durationText: String,
        speedText: String,
        tearHint: String,
        boardAction: String,
        accessibilityLabel: String
    ) {
        self.header = header
        self.route = route
        self.destinationName = destinationName
        self.durationText = durationText
        self.speedText = speedText
        self.tearHint = tearHint
        self.boardAction = boardAction
        self.accessibilityLabel = accessibilityLabel
    }
}

public struct BoardingPassView: View {
    public let copy: BoardingPassCopy
    public let palette: ThemePalette
    public let aircraft: AircraftSilhouette
    public let allowsMotion: Bool
    public let onBoard: () -> Void

    @State private var tearOffset: CGFloat = 0
    @State private var hasTorn = false

    public init(
        copy: BoardingPassCopy,
        palette: ThemePalette,
        aircraft: AircraftSilhouette,
        allowsMotion: Bool = true,
        onBoard: @escaping () -> Void
    ) {
        self.copy = copy
        self.palette = palette
        self.aircraft = aircraft
        self.allowsMotion = allowsMotion
        self.onBoard = onBoard
    }

    public var body: some View {
        VStack(spacing: 14) {
            card
            Text(copy.tearHint)
                .font(.footnote)
                .foregroundColor(palette.secondaryText.color)
            Button(copy.boardAction) { board() }
                .buttonStyle(.borderedProminent)
                .tint(palette.accent.color)
                .frame(minHeight: 44)
                .accessibilityIdentifier(AccessibilityIdentifier.boardingPassTearAction)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(copy.header)
                    .font(.caption.weight(.bold))
                    .tracking(2)
                    .foregroundColor(palette.secondaryText.color)
                Spacer()
                AircraftGlyph(silhouette: aircraft, palette: palette)
                    .frame(width: 34, height: 34)
            }
            ViewThatFits(in: .horizontal) {
                Text(copy.route)
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText.color)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(copy.route)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText.color)
                    .minimumScaleFactor(0.5)
                    .lineLimit(2)
                Text(copy.route)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText.color)
                    .minimumScaleFactor(0.4)
                    .lineLimit(3)
            }
            .accessibilityElement(children: .combine)
            Text(copy.destinationName)
                .font(.callout)
                .foregroundColor(palette.secondaryText.color)
                .lineLimit(2)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Text(copy.durationText)
                    Text("·")
                    Text(copy.speedText)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.durationText)
                    Text(copy.speedText)
                }
            }
            .font(.callout.monospacedDigit())
            .foregroundColor(palette.secondaryText.color)
            Divider().overlay(palette.secondaryText.color.opacity(0.3))
            perforation
        }
        .padding(20)
        .background(palette.surfaceOpaque.color, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(palette.secondaryText.color.opacity(0.25), lineWidth: 1)
        )
        .offset(y: tearOffset)
        .rotation3DEffect(.degrees(allowsMotion ? Double(tearOffset / 8) : 0), axis: (x: 1, y: 0, z: 0))
        .gesture(
            DragGesture()
                .onChanged { value in
                    tearOffset = min(0, value.translation.height)
                }
                .onEnded { value in
                    if value.translation.height < -110 {
                        board()
                    } else {
                        tearOffset = 0
                    }
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(copy.accessibilityLabel))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(copy.boardAction)) { board() }
        .accessibilityIdentifier(AccessibilityIdentifier.boardingPassCard)
    }

    private var perforation: some View {
        HStack(spacing: 6) {
            ForEach(0..<18, id: \.self) { _ in
                Circle()
                    .fill(palette.secondaryText.color.opacity(0.35))
                    .frame(width: 3, height: 3)
            }
        }
        .accessibilityHidden(true)
    }

    private func board() {
        guard !hasTorn else { return }
        hasTorn = true
        onBoard()
    }
}

public struct PassportCoverView: View {
    public let cover: PassportCover
    public let callsign: String
    public let title: String
    public let subtitle: String

    public init(cover: PassportCover, callsign: String, title: String, subtitle: String) {
        self.cover = cover
        self.callsign = callsign
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(cover.fill.color)
            RoundedRectangle(cornerRadius: 14)
                .stroke(cover.foil.color.opacity(0.85), lineWidth: 2)
                .padding(8)
            VStack(spacing: 8) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .tracking(3)
                    .foregroundColor(cover.foil.color)
                Text(subtitle)
                    .font(.headline)
                    .foregroundColor(cover.foil.color)
                Spacer().frame(height: 8)
                Text(callsign)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(cover.foil.color.opacity(0.9))
            }
            .padding(18)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isImage)
    }
}

public struct StampGeometry: Equatable, Sendable {
    public let rotationDegrees: Double
    public let innerInsetRatio: Double
    public let ringCount: Int

    public init(seed: Int64) {
        let magnitude = UInt64(bitPattern: seed)
        rotationDegrees = Double(magnitude % 41) - 20.0
        innerInsetRatio = 0.12 + Double((magnitude >> 5) % 8) / 100.0
        ringCount = 2 + Int((magnitude >> 9) % 2)
    }
}

public struct PassportStampView: View {
    public let origin: String
    public let destination: String
    public let seed: Int64
    public let ink: StampInk
    public let dateText: String

    public init(origin: String, destination: String, seed: Int64, ink: StampInk, dateText: String) {
        self.origin = origin
        self.destination = destination
        self.seed = seed
        self.ink = ink
        self.dateText = dateText
    }

    private var geometry: StampGeometry {
        StampGeometry(seed: seed)
    }

    public var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let shading = GraphicsContext.Shading.color(ink.color.color)

            var outer = Path()
            outer.addEllipse(in: rect)
            context.stroke(outer, with: shading, lineWidth: 4)

            var inset = rect
            for _ in 0..<geometry.ringCount {
                inset = inset.insetBy(dx: rect.width * geometry.innerInsetRatio * 0.5, dy: rect.height * geometry.innerInsetRatio * 0.5)
                var ring = Path()
                ring.addEllipse(in: inset)
                context.stroke(ring, with: shading, lineWidth: 1.2)
            }

            var routeLine = Path()
            routeLine.move(to: CGPoint(x: rect.minX + 20, y: center.y))
            routeLine.addLine(to: CGPoint(x: rect.maxX - 20, y: center.y))
            context.stroke(routeLine, with: shading, lineWidth: 1)

            context.draw(Text(origin).font(.headline), at: CGPoint(x: center.x, y: center.y - 30))
            context.draw(Text("↓").font(.body), at: center)
            context.draw(Text(destination).font(.headline), at: CGPoint(x: center.x, y: center.y + 30))
            context.draw(Text(dateText).font(.caption2), at: CGPoint(x: center.x, y: rect.maxY - 22))
        }
        .rotationEffect(.degrees(geometry.rotationDegrees))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(origin) \(destination) \(dateText)"))
        .accessibilityIdentifier(AccessibilityIdentifier.stampCanvas)
    }
}
