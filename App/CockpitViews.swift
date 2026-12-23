import AviationCore
import CloudPersistence
import Foundation
import SwiftUI

@MainActor
final class CockpitModel {
    let plannedMinutes: Int
    private var engine: FlightTimerEngine
    private let clock = ContinuousClock()

    init(plannedMinutes: Int, wallElapsedSeconds: Int) {
        self.plannedMinutes = max(0, plannedMinutes)
        var engine = FlightTimerEngine(plannedMinutes: self.plannedMinutes)
        engine.start(at: ContinuousClock().now.advanced(by: .seconds(-Double(max(0, wallElapsedSeconds)))))
        self.engine = engine
    }

    convenience init(session: FlightSessionDTO) {
        self.init(
            plannedMinutes: session.plannedMinutes,
            wallElapsedSeconds: Int(Date().timeIntervalSince(session.startedAt))
        )
    }

    func remainingSeconds() -> Int {
        max(0, Int(engine.remaining(at: clock.now).components.seconds))
    }

    func elapsedSeconds() -> Int {
        max(0, Int(engine.elapsed(at: clock.now).components.seconds))
    }

    func remainingClock() -> String {
        let seconds = remainingSeconds()
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func progress() -> Double {
        engine.progress(at: clock.now)
    }
}

struct CockpitView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var model: CockpitModel?
    @State private var isLanding = false

    var body: some View {
        VStack(spacing: 20) {
            if let session = environment.activeSession {
                Text("\(session.originIATA) → \(session.destinationIATA)")
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()

                if let model {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        VStack(spacing: 12) {
                            Text(model.remainingClock())
                                .font(.system(size: 56, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .accessibilityLabel("Time remaining \(model.remainingClock())")
                            ProgressView(value: model.progress())
                                .padding(.horizontal, 24)
                            Text(session.speedMode == "supersonic" ? "Supersonic focus" : "Standard focus")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    ProgressView()
                }

                Button {
                    guard !isLanding, let model else { return }
                    isLanding = true
                    let elapsed = model.elapsedSeconds()
                    Task { await environment.land(elapsedSeconds: elapsed) }
                } label: {
                    Label("Land", systemImage: "airplane.arrival")
                }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)

                Button("Logbook") { environment.goToLogbook() }
                    .frame(minHeight: 44)
            } else {
                Text("No active flight")
                    .foregroundStyle(.secondary)
                Button("Open planner") { environment.goToPlanner() }
                    .frame(minHeight: 44)
            }
        }
        .padding(24)
        .onAppear {
            if model == nil, let session = environment.activeSession {
                model = CockpitModel(session: session)
            }
        }
    }
}

struct LandingView: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var session: FlightSessionDTO? { environment.landedSession }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("Touchdown")
                .font(.title.weight(.semibold))
            if let session {
                Text("\(session.originIATA) → \(session.destinationIATA)")
                    .font(.headline)
                    .monospacedDigit()
                Text("Planned \(session.plannedMinutes) min · flew \(session.elapsedSeconds / 60) min")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button {
                Task { await environment.stamp() }
            } label: {
                Label("Collect stamp", systemImage: "seal")
            }
            .buttonStyle(.borderedProminent)
            .frame(minHeight: 44)

            Button("Skip stamp") { environment.skipStamp() }
                .frame(minHeight: 44)
        }
        .padding(24)
    }
}

struct StampView: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var session: FlightSessionDTO? { environment.landedSession }

    private var seed: Int64 {
        guard let session else { return 0 }
        return PassportStampDTO.seed(
            from: "\(session.originIATA)-\(session.destinationIATA)",
            landedAt: session.startedAt
        )
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Passport stamp")
                .font(.title2.weight(.semibold))
            ProceduralStamp(
                origin: session?.originIATA ?? "---",
                destination: session?.destinationIATA ?? "---",
                seed: seed
            )
            .frame(width: 220, height: 220)
            .accessibilityLabel("Passport stamp for \(session?.originIATA ?? "") to \(session?.destinationIATA ?? "")")

            Button {
                Task { await environment.stamp() }
            } label: {
                Label("Save stamp", systemImage: "tray.and.arrow.down")
            }
            .buttonStyle(.borderedProminent)
            .frame(minHeight: 44)

            Button("Skip") { environment.skipStamp() }
                .frame(minHeight: 44)
        }
        .padding(24)
    }
}

struct ProceduralStamp: View {
    let origin: String
    let destination: String
    let seed: Int64

    private var rotationDegrees: Double {
        Double(abs(seed) % 40) - 20
    }

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let ink = GraphicsContext.Shading.color(Color.primary)

            var outer = Path()
            outer.addEllipse(in: rect)
            context.stroke(outer, with: ink, lineWidth: 4)

            var inner = Path()
            inner.addEllipse(in: rect.insetBy(dx: rect.width * 0.14, dy: rect.height * 0.14))
            context.stroke(inner, with: ink, lineWidth: 1.5)

            var routeLine = Path()
            routeLine.move(to: CGPoint(x: rect.minX + 18, y: center.y))
            routeLine.addLine(to: CGPoint(x: rect.maxX - 18, y: center.y))
            context.stroke(routeLine, with: ink, lineWidth: 1)

            context.draw(Text(origin).font(.headline), at: CGPoint(x: center.x, y: center.y - 28))
            context.draw(Text("↓").font(.body), at: center)
            context.draw(Text(destination).font(.headline), at: CGPoint(x: center.x, y: center.y + 28))
        }
        .rotationEffect(.degrees(rotationDegrees))
    }
}

struct LogbookView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        NavigationStack {
            List {
                if environment.sessions.isEmpty {
                    Section {
                        Text("No flights logged yet. Plan your first focus flight.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("Flights · \(environment.countSummary)") {
                        ForEach(environment.sessions, id: \.startedAt) { session in
                            LogbookRow(
                                session: session,
                                hasStamp: environment.stamps.contains {
                                    $0.originIATA == session.originIATA
                                        && $0.destinationIATA == session.destinationIATA
                                }
                            )
                        }
                    }
                }
                Section("Store") {
                    Text(environment.storeStatus)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if !environment.lastStampedRoute.isEmpty {
                        Text("Latest stamp: \(environment.lastStampedRoute)")
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("Logbook")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New flight") { environment.goToPlanner() }
                }
            }
        }
    }
}

struct LogbookRow: View {
    let session: FlightSessionDTO
    let hasStamp: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(session.originIATA) → \(session.destinationIATA)")
                    .monospacedDigit()
                Text("\(session.plannedMinutes) min planned · \(session.elapsedSeconds / 60) min flown")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if hasStamp {
                Image(systemName: "seal.fill")
                    .accessibilityLabel("Stamped")
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
