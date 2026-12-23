import AviationCore
import CockpitDesign
import SwiftUI

private struct AccessibilityCollector: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var environment: AppEnvironment

    func body(content: Content) -> some View {
        content
            .onAppear(perform: apply)
            .onChange(of: reduceMotion) { _ in apply() }
            .onChange(of: reduceTransparency) { _ in apply() }
            .onChange(of: contrast) { _ in apply() }
            .onChange(of: differentiate) { _ in apply() }
            .onChange(of: typeSize) { _ in apply() }
    }

    private func apply() {
        environment.updateAccessibility(
            AccessibilityProfile(
                reduceMotion: reduceMotion,
                reduceTransparency: reduceTransparency,
                increasedContrast: contrast == .increased,
                differentiateWithoutColor: differentiate,
                boldText: false,
                isAccessibilitySize: typeSize.isAccessibilitySize,
                isCompactWidth: sizeClass == .compact
            )
        )
    }
}

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        ZStack(alignment: .top) {
            environment.palette.background.color.ignoresSafeArea()
            content
            if let message = environment.message {
                MessageBanner(text: message, palette: environment.palette) {
                    environment.dismissMessage()
                }
                .padding()
            }
        }
        .modifier(AccessibilityCollector())
        .preferredColorScheme(nil)
    }

    @ViewBuilder
    private var content: some View {
        switch environment.stage {
        case .loading:
            ProgressView { Text(key: L10n.appLoading) }
                .accessibilityIdentifier(AccessibilityIdentifier.onboardingRoot)
        case .onboarding:
            OnboardingFlow()
        case .planner:
            PlannerScreen()
        case .boardingPass:
            BoardingPassScreen()
        case .cockpit:
            CockpitScreen()
        case .landing:
            LandingScreen()
        case .stamp:
            StampScreen()
        case .logbook:
            LogbookScreen()
        case .statistics:
            StatisticsScreen()
        case .customization:
            CustomizationScreen()
        case .settings:
            SettingsScreen()
        case .legal(let document):
            LegalScreen(document: document)
        case .failure(let text):
            FailureScreen(text: text)
        }
    }
}

struct MessageBanner: View {
    let text: String
    let palette: ThemePalette
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(text)
                .font(.callout)
                .foregroundColor(palette.primaryText.color)
            Spacer(minLength: 0)
            Button(action: dismiss) { Text(key: L10n.legalCancel) }
                .font(.callout.weight(.semibold))
                .tint(palette.accent.color)
                .frame(minHeight: 44)
        }
        .padding(12)
        .background(palette.surfaceOpaque.color, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct FailureScreen: View {
    let text: String
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(environment.palette.warning.color)
                .accessibilityHidden(true)
            Text(key: L10n.storeFailure)
                .font(.headline)
                .foregroundColor(environment.palette.primaryText.color)
            Text(text)
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundColor(environment.palette.secondaryText.color)
        }
        .padding(24)
    }
}

struct OnboardingFlow: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        let palette = environment.palette
        VStack(spacing: 0) {
            HStack {
                Text(key: L10n.appTitle)
                    .font(.headline)
                    .foregroundColor(palette.primaryText.color)
                Spacer()
                Button {
                    environment.skipOnboarding()
                } label: {
                    Text(key: L10n.onboardingSkip)
                }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("onboarding.skip")
            }
            .padding(20)

            TabView(selection: $environment.onboardingStep) {
                OnboardingWelcome().tag(0)
                OnboardingCallsign().tag(1)
                OnboardingHomeBase().tag(2)
                OnboardingTheme().tag(3)
                OnboardingNotifications().tag(4)
            }
            .accessibilityIdentifier(AccessibilityIdentifier.onboardingRoot)

            HStack {
                Text(String(format: L10n.string(L10n.onboardingStep), environment.onboardingStep + 1))
                    .font(.footnote)
                    .foregroundColor(palette.secondaryText.color)
                Spacer()
                Button {
                    environment.advanceOnboarding()
                } label: {
                    Text(key: environment.onboardingStep == 4 ? L10n.onboardingFinish : L10n.onboardingContinue)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.accent.color)
                .frame(minHeight: 44)
                .accessibilityIdentifier(AccessibilityIdentifier.onboardingContinue)
            }
            .padding(20)
        }
    }
}

private extension View {
    @ViewBuilder
    func onboardingWheelStyle() -> some View {
        #if os(iOS)
        pickerStyle(.wheel)
        #else
        self
        #endif
    }
}

private struct OnboardingScene<Content: View>: View {
    let titleKey: String
    let bodyKey: String
    let content: Content
    @EnvironmentObject private var environment: AppEnvironment

    init(titleKey: String, bodyKey: String, @ViewBuilder content: () -> Content) {
        self.titleKey = titleKey
        self.bodyKey = bodyKey
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(key: titleKey)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(environment.palette.primaryText.color)
                Text(key: bodyKey)
                    .font(.callout)
                    .foregroundColor(environment.palette.secondaryText.color)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }
}

private struct OnboardingWelcome: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        OnboardingScene(titleKey: L10n.onboardingScene1Title, bodyKey: L10n.onboardingScene1Body) {
            SplitFlapText(
                text: "JETBATU",
                palette: environment.palette,
                animate: environment.accessibilityProfile.allowsSplitFlapMotion
            )
            AircraftGlyph(silhouette: environment.customization.aircraft, palette: environment.palette, lineWidth: 2)
                .frame(width: 120, height: 120)
            Text(key: L10n.appSubtitle)
                .font(.footnote)
                .foregroundColor(environment.palette.secondaryText.color)
        }
    }
}

private struct OnboardingCallsign: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        OnboardingScene(titleKey: L10n.onboardingScene2Title, bodyKey: L10n.onboardingScene2Body) {
            TextField(L10n.string(L10n.onboardingCallsignLabel), text: $environment.callsignDraft)
                .textFieldStyle(.roundedBorder)
                .frame(minHeight: 44)
                .accessibilityIdentifier(AccessibilityIdentifier.onboardingCallsignField)
        }
    }
}

private struct OnboardingHomeBase: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        OnboardingScene(titleKey: L10n.onboardingScene3Title, bodyKey: L10n.onboardingScene3Body) {
            Picker(selection: $environment.homeBaseDraft) {
                ForEach(AppEnvironment.featuredHomeBases, id: \.self) { code in
                    Text(code).tag(code)
                }
            } label: {
                Text(key: L10n.onboardingHomeBaseLabel)
            }
            .onboardingWheelStyle()
            .frame(height: 140)
            .accessibilityIdentifier(AccessibilityIdentifier.onboardingHomeBasePicker)
        }
    }
}

private struct OnboardingTheme: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        OnboardingScene(titleKey: L10n.onboardingScene4Title, bodyKey: L10n.onboardingScene4Body) {
            VStack(spacing: 8) {
                ForEach(CockpitTheme.allCases) { theme in
                    Button {
                        var selection = environment.customization
                        selection.theme = theme
                        environment.updateSelection(selection)
                    } label: {
                        HStack {
                            Circle()
                                .fill(CockpitTheme.palette(for: theme.resolved(for: .light)).accent.color)
                                .frame(width: 18, height: 18)
                            Text(key: theme.titleKey)
                                .foregroundColor(environment.palette.primaryText.color)
                            Spacer()
                            if environment.customization.theme == theme {
                                Image(systemName: "checkmark")
                                    .foregroundColor(environment.palette.accent.color)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }
}

private struct OnboardingNotifications: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        OnboardingScene(titleKey: L10n.onboardingScene5Title, bodyKey: L10n.onboardingScene5Body) {
            BoardingPassView(
                copy: BoardingPassCopy(
                    header: L10n.string(L10n.boardingPassHeader),
                    route: environment.homeBaseDraft,
                    destinationName: L10n.string(L10n.appSubtitle),
                    durationText: L10n.formatted(L10n.plannerMinutes, environment.targetMinutes),
                    speedText: L10n.string(L10n.plannerSpeedStandard),
                    tearHint: L10n.string(L10n.boardingPassTearHint),
                    boardAction: L10n.string(L10n.onboardingStart),
                    accessibilityLabel: L10n.formatted(
                        L10n.boardingPassAccessibility,
                        environment.homeBaseDraft,
                        environment.homeBaseDraft
                    )
                ),
                palette: environment.palette,
                aircraft: environment.customization.aircraft,
                allowsMotion: environment.accessibilityProfile.allowsSplitFlapMotion
            ) {
                Task { await environment.completeOnboarding() }
            }
        }
    }
}
