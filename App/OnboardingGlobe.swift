import CockpitDesign
import SwiftUI

struct OnboardingGlobe: View {
    let palette: ThemePalette
    let animates: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animates)) { context in
            let angle = animates ? context.date.timeIntervalSinceReferenceDate : 0
            Canvas { canvas, size in
                let radius = min(size.width, size.height) / 2 - 2
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let sphere = Path(
                    ellipseIn: CGRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                )
                canvas.stroke(sphere, with: .color(palette.accent.color), lineWidth: 2)

                for index in 0..<6 {
                    let phase = angle * 0.7 + Double(index) * Double.pi / 6
                    let squash = abs(cos(phase))
                    let meridian = Path(
                        ellipseIn: CGRect(
                            x: center.x - radius * squash,
                            y: center.y - radius,
                            width: radius * 2 * squash,
                            height: radius * 2
                        )
                    )
                    canvas.stroke(
                        meridian,
                        with: .color(palette.secondaryText.color.opacity(0.25 + 0.45 * squash)),
                        lineWidth: 1
                    )
                }

                for latitude in [-0.7, -0.35, 0.0, 0.35, 0.7] {
                    let y = center.y + radius * latitude
                    let halfWidth = radius * (1 - latitude * latitude).squareRoot()
                    var parallel = Path()
                    parallel.move(to: CGPoint(x: center.x - halfWidth, y: y))
                    parallel.addLine(to: CGPoint(x: center.x + halfWidth, y: y))
                    canvas.stroke(
                        parallel,
                        with: .color(palette.secondaryText.color.opacity(0.3)),
                        lineWidth: 1
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}
