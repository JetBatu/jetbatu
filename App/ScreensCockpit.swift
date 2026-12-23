import AudioHaptics
import AviationCore
import CloudPersistence
import CockpitDesign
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
        return String(format: "%ld:%02ld", seconds / 60, seconds % 60)
    }

    func progress() -> Double {
        engine.progress(at: clock.now)
    }

    func setPaused(_ paused: Bool) {
        if paused {
            engine.pause(at: clock.now)
        } else {
            engine.resume(at: clock.now)
        }
    }
}

struct CockpitScreen: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var model: CockpitModel?
    @State private var isLanding = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var leftAt: Date?

    private var session: FlightSessionDTO? { environment.activeSession }

    private var content: some View {
        VStack(spacing: 16) {
            if let session, let model {
                header(session: session)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    timerBlock(model: model)
                }
                mapBlock(session: session)
                if FocusPolicy.exceedsLiveActivityCap(plannedSeconds: TimeInterval(session.plannedSeconds)) {
                    Text(key: L10n.cockpitLongHaulBanner)
                        .font(.footnote)
                        .foregroundColor(environment.palette.warning.color)
                }
                strictModeBlock()
                landButton(model: model)
                Button { environment.goToLogbook() } label: { Text(key: L10n.plannerLogbook) }
                    .frame(minHeight: 44)
            } else {
                Text(key: L10n.cockpitNoActiveFlight)
                    .foregroundColor(environment.palette.secondaryText.color)
                Button { environment.goToPlanner() } label: { Text(key: L10n.cockpitOpenPlanner) }
                    .frame(minHeight: 44)
            }
        }
        .padding(20)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView {
                content
            }
        }
        .onAppear {
            if model == nil, let session = environment.activeSession {
                model = CockpitModel(session: session)
            }
            environment.audio.setLevel(0.4, for: .cabinHum)
        }
        .onChange(of: scenePhase) { phase in
            handleScenePhase(phase)
        }
        .onChange(of: environment.isFocusPaused) { paused in
            model?.setPaused(paused)
        }
        .accessibilityIdentifier(AccessibilityIdentifier.cockpitRoot)
    }

    private func header(session: FlightSessionDTO) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                routeTitle(session: session)
                speedLabel(session: session)
            }
            VStack(spacing: 4) {
                routeTitle(session: session)
                speedLabel(session: session)
            }
        }
    }

    private func routeTitle(session: FlightSessionDTO) -> some View {
        Text("\(session.originIATA) → \(session.destinationIATA)")
            .font(.title2.weight(.semibold))
            .monospacedDigit()
            .foregroundColor(environment.palette.primaryText.color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private func speedLabel(session: FlightSessionDTO) -> some View {
        Text(key: session.speedMode == SpeedMode.supersonic.rawValue
            ? L10n.cockpitSpeedSupersonic
            : L10n.cockpitSpeedStandard)
            .font(.footnote)
            .foregroundColor(environment.palette.secondaryText.color)
            .lineLimit(2)
    }

    private func timerBlock(model: CockpitModel) -> some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                clockText(model: model, size: 52)
                clockText(model: model, size: 40)
                clockText(model: model, size: 30)
            }
            ProgressView(value: model.progress())
                .tint(environment.palette.accent.color)
        }
    }

    private func clockText(model: CockpitModel, size: CGFloat) -> some View {
        Text(model.remainingClock())
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(environment.palette.primaryText.color)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityLabel(Text(L10n.formatted(L10n.cockpitRemaining, model.remainingClock())))
            .accessibilityIdentifier(AccessibilityIdentifier.cockpitRemainingTimer)
    }

    private func mapBlock(session: FlightSessionDTO) -> some View {
        VStack(spacing: 8) {
            Picker(selection: Binding(
                get: { environment.mapMode },
                set: { environment.mapMode = $0 }
            )) {
                Text(key: L10n.cockpitMapModeFullRoute).tag(CockpitMapMode.fullRoute)
                Text(key: L10n.cockpitMapModeFollowAircraft).tag(CockpitMapMode.followAircraft)
            } label: {
                Text(key: L10n.cockpitMapMode)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(AccessibilityIdentifier.cockpitMapModePicker)

            if let route = environment.sessionRoute(session) {
                Group {
                    if environment.deviceProfile.isLegacyDevice {
                        DeterministicMapView(route: route, palette: environment.palette)
                    } else {
                        InteractiveRouteMap(
                            route: route,
                            palette: environment.palette,
                            allowsRealisticElevation: environment.deviceProfile.allowsRealisticElevation,
                            followsAircraft: environment.mapMode == .followAircraft,
                            allowsCameraMotion: environment.accessibilityProfile.allowsMapFlyoverMotion
                                && environment.deviceProfile.allowsMapFlyover
                        )
                    }
                }
                .frame(height: environment.accessibilityProfile.isAccessibilitySize ? 160 : 220)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func strictModeBlock() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { environment.strictModeEnabled },
                set: { environment.strictModeEnabled = $0 }
            )) {
                Text(key: L10n.cockpitStrictMode)
                    .foregroundColor(environment.palette.primaryText.color)
            }
            .tint(environment.palette.accent.color)
            .frame(minHeight: 44)
            .accessibilityIdentifier(AccessibilityIdentifier.cockpitStrictModeToggle)

            Text(key: L10n.cockpitStrictModeExplainer)
                .font(.caption)
                .foregroundColor(environment.palette.secondaryText.color)

            Toggle(isOn: Binding(
                get: { environment.keepScreenAwake },
                set: { environment.applyKeepAwake($0) }
            )) {
                Text(key: L10n.cockpitKeepAwake)
                    .foregroundColor(environment.palette.primaryText.color)
            }
            .tint(environment.palette.accent.color)
            .frame(minHeight: 44)

            Picker(selection: Binding(
                get: { environment.graceSeconds },
                set: { environment.graceSeconds = $0 }
            )) {
                ForEach(FocusPolicy.strictGraceOptions, id: \.self) { grace in
                    Text(L10n.formatted(L10n.cockpitGraceSeconds, Int(grace))).tag(grace)
                }
            } label: {
                Text(key: L10n.cockpitGracePeriod)
            }
        }
        .padding(12)
        .background(environment.palette.surfaceOpaque.color, in: RoundedRectangle(cornerRadius: 12))
    }

    private func landButton(model: CockpitModel) -> some View {
        Button {
            guard !isLanding else { return }
            isLanding = true
            let elapsed = model.elapsedSeconds()
            Task { await environment.land(elapsedSeconds: elapsed) }
        } label: {
            Label {
                Text(key: L10n.cockpitLand)
            } icon: {
                Image(systemName: "airplane.arrival")
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(environment.palette.accent.color)
        .frame(minHeight: 44)
        .accessibilityIdentifier(AccessibilityIdentifier.cockpitLandButton)
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background, .inactive:
            leftAt = Date()
        case .active:
            environment.reconcileSharedFlightState()
            model?.setPaused(environment.isFocusPaused)
            if let leftAt, environment.strictModeEnabled {
                let away = Date().timeIntervalSince(leftAt)
                if FocusPolicy.isDiversion(backgroundedSeconds: away, grace: environment.graceSeconds) {
                    environment.registerDiversion()
                }
            }
            leftAt = nil
        @unknown default:
            leftAt = nil
        }
    }
}

struct LandingScreen: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var session: FlightSessionDTO? { environment.landedSession }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal")
                .font(.largeTitle)
                .foregroundColor(environment.palette.accent.color)
                .accessibilityHidden(true)
            Text(key: L10n.landingTitle)
                .font(.title.weight(.semibold))
                .foregroundColor(environment.palette.primaryText.color)
            if let session {
                Text("\(session.originIATA) → \(session.destinationIATA)")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundColor(environment.palette.primaryText.color)
                Text(
                    L10n.formatted(
                        L10n.landingSummary,
                        session.plannedMinutes,
                        session.elapsedSeconds / 60
                    )
                )
                .font(.callout)
                .foregroundColor(environment.palette.secondaryText.color)
            }
            Button {
                environment.beginStamping()
            } label: {
                Label {
                    Text(key: L10n.landingCollectStamp)
                } icon: {
                    Image(systemName: "seal")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(environment.palette.accent.color)
            .frame(minHeight: 44)
            .accessibilityIdentifier(AccessibilityIdentifier.landingStampButton)

            Button { environment.skipStamp() } label: { Text(key: L10n.landingSkipStamp) }
                .frame(minHeight: 44)
        }
        .padding(24)
        .accessibilityIdentifier(AccessibilityIdentifier.landingRoot)
    }
}

struct StampScreen: View {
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
            Text(key: L10n.stampTitle)
                .font(.title2.weight(.semibold))
                .foregroundColor(environment.palette.primaryText.color)

            PassportStampView(
                origin: session?.originIATA ?? "---",
                destination: session?.destinationIATA ?? "---",
                seed: seed,
                ink: environment.customization.ink,
                dateText: (session?.landedAt ?? Date()).formatted(date: .abbreviated, time: .omitted)
            )
            .frame(width: 220, height: 220)

            PassportCoverView(
                cover: environment.customization.cover,
                callsign: environment.profile?.callsign ?? "Pilot",
                title: L10n.string(L10n.appTitle),
                subtitle: L10n.string(L10n.appSubtitle)
            )
            .frame(height: 110)

            Button {
                Task { await environment.stamp() }
            } label: {
                Label {
                    Text(key: L10n.stampSave)
                } icon: {
                    Image(systemName: "tray.and.arrow.down")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(environment.palette.accent.color)
            .frame(minHeight: 44)

            Button { environment.skipStamp() } label: { Text(key: L10n.stampSkip) }
                .frame(minHeight: 44)
        }
        .padding(24)
    }
}
