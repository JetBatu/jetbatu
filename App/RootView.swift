import AviationCore
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        ZStack(alignment: .top) {
            content
            if let message = environment.message {
                MessageBanner(text: message) { environment.dismissMessage() }
                    .padding()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch environment.stage {
        case .loading:
            ProgressView("Preparing cockpit")
        case .onboarding:
            OnboardingView()
        case .planner:
            PlannerView()
        case .boardingPass:
            BoardingPassView()
        case .cockpit:
            CockpitView()
        case .landing:
            LandingView()
        case .stamp:
            StampView()
        case .logbook:
            LogbookView()
        case .failure(let text):
            FailureView(text: text)
        }
    }
}

struct MessageBanner: View {
    let text: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(text)
                .font(.callout)
                .accessibilityAddTraits(.isStaticText)
            Spacer(minLength: 0)
            Button("Dismiss", action: dismiss)
                .font(.callout.weight(.semibold))
        }
        .padding(12)
        .frame(minHeight: 44)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        NavigationStack {
            Form {
                Section("Pilot") {
                    TextField("Callsign", text: $environment.callsignDraft)
                }
                Section("Home base") {
                    Picker("Home base", selection: $environment.homeBaseDraft) {
                        ForEach(AppEnvironment.featuredHomeBases, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                }
                Section {
                    Button {
                        Task { await environment.completeOnboarding() }
                    } label: {
                        Label("Check in", systemImage: "airplane.departure")
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(minHeight: 44)
                } footer: {
                    Text(environment.storeStatus)
                }
            }
            .navigationTitle("Pre-flight")
        }
    }
}

struct FailureView: View {
    let text: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("JetBatu could not open your logbook")
                .font(.headline)
            Text(text)
                .font(.callout)
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }
}
