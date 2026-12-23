import AudioHaptics
import AviationCore
import CloudPersistence
import CockpitDesign
import Foundation
import SharedFlightState
import SwiftUI

struct HomeBaseGroup: Identifiable, Equatable {
    let region: AirportRegion
    let airports: [Airport]

    var id: String { region.rawValue }
}

@MainActor
final class AppEnvironment: ObservableObject {
    enum Stage: Equatable {
        case loading
        case onboarding
        case planner
        case boardingPass
        case cockpit
        case landing
        case stamp
        case logbook
        case statistics
        case customization
        case settings
        case legal(LegalDocument)
        case failure(String)
    }

    @Published private(set) var stage: Stage = .loading
    @Published private(set) var profile: PilotProfileDTO?
    @Published private(set) var sessions: [FlightSessionDTO] = []
    @Published private(set) var stamps: [PassportStampDTO] = []
    @Published private(set) var storeStatus = ""
    @Published private(set) var countSummary = ""
    @Published private(set) var customization = CustomizationSelection.default
    @Published private(set) var deviceProfile = DevicePerformanceProfile.current()
    @Published private(set) var accessibilityProfile = AccessibilityProfile.standard
    @Published private(set) var colorScheme: ColorScheme = .light
    @Published private(set) var isFocusPaused = false

    @Published var callsignDraft = "Pilot"
    @Published var homeBaseDraft = "LHR"
    @Published var originIATA = "LHR"
    @Published var targetMinutes = 90
    @Published var speedMode: SpeedMode = .standard
    @Published private(set) var suggestions: DestinationSuggestions?
    @Published private(set) var activeSession: FlightSessionDTO?
    @Published private(set) var landedSession: FlightSessionDTO?
    @Published private(set) var lastStampedRoute = ""
    @Published private(set) var message: String?
    @Published var onboardingStep = 0
    @Published private(set) var studyTags: [String] = []
    @Published private(set) var arrivalAlertsEnabled = false
    @Published var strictModeEnabled = false
    @Published var graceSeconds: TimeInterval = FocusPolicy.defaultStrictGraceSeconds
    @Published var keepScreenAwake = false
    @Published private(set) var exportURLs: [URL] = []
    @Published private(set) var diagnosticsCopied = false
    @Published var mapMode: CockpitMapMode = .fullRoute

    let chime = HapticsEngine()
    let audio = AudioMixer()

    var flightLog: FlightLog? { log }

    private var log: FlightLog?
    private var store: AirportStore?
    private let sharedStore = ActiveFlightAppGroupStore()
    private var sharedSnapshot: ActiveFlightSnapshot?

    static let featuredHomeBases = ["LHR", "JFK", "DXB", "HND", "SYD", "GRU", "JNB", "SIN"]
    static let minuteChoices = [25, 30, 45, 60, 90, 120, 180, 240, 360, 480, 600]
    static let onboardingSceneCount = 5
    static let maximumStudyTags = 5
    static let starterStudyTagChoices = [
        "Deep Work", "Reading", "Writing", "Coding", "Language", "Exam Prep", "Design", "Research",
    ]

    var palette: ThemePalette {
        customization.theme.palette(
            for: colorScheme,
            contrast: accessibilityProfile.increasedContrast ? .increased : .standard
        )
    }

    func start() async {
        guard stage == .loading else { return }
        deviceProfile = DevicePerformanceProfile.current()
        do {
            let configuration = try PersistenceConfiguration.applicationDefault(
                mode: Self.resolvedStoreMode()
            )
            let stack = try await PersistenceStack.make(configuration: configuration)
            try await install(stack: stack)
        } catch {
            self.stage = .failure(Self.describe(error))
        }
    }

    static func resolvedStoreMode(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> StoreMode {
        if environment["XCTestConfigurationFilePath"] != nil {
            return .localOnly
        }
        return CloudEntitlementProbe.resolvedMode(environment: environment)
    }

    func install(stack: PersistenceStack) async throws {
        let log = FlightLog(stack: stack)
        self.log = log
        self.store = try AirportStore.bundled()
        self.storeStatus = Self.describe(stack: stack)

        let loadedProfile = try await log.loadProfile()
        self.profile = loadedProfile
        if let loadedProfile {
            self.callsignDraft = loadedProfile.callsign
            self.homeBaseDraft = loadedProfile.homeBaseIATA
            self.originIATA = loadedProfile.homeBaseIATA
            self.customization = CustomizationSelection.fromIndices(
                themeIndex: CockpitTheme.allCases.firstIndex { $0.rawValue == loadedProfile.themeName } ?? 5,
                coverIndex: loadedProfile.coverIndex,
                inkIndex: loadedProfile.stampInkIndex,
                aircraftIndex: loadedProfile.aircraftIndex
            )
        }
        await reloadCollections()
        if let open = try await log.openSession() {
            self.activeSession = open
            self.stage = .cockpit
            return
        }
        self.stage = loadedProfile == nil ? .onboarding : .planner
        if stage == .planner { refreshSuggestions() }
    }

    func applyDeviceProfile(_ profile: DevicePerformanceProfile) {
        deviceProfile = profile
    }

    func applyAccessibilityProfile(_ profile: AccessibilityProfile) {
        accessibilityProfile = profile
    }

    static func describe(stack: PersistenceStack) -> String {
        switch stack.mode {
        case .cloudKit:
            return L10n.string(L10n.storeICloudActive)
        case .localOnly:
            return L10n.string(stack.fellBackToLocalOnly ? L10n.storeLocalOnlyFallback : L10n.storeLocalOnly)
        }
    }

    static func describe(_ error: Error) -> String {
        if let error = error as? PersistenceStackError {
            switch error {
            case .cloudKitUnavailable: return L10n.string(L10n.storeFailure)
            case .missingStoreDescription: return L10n.string(L10n.errorOpenStore)
            }
        }
        if let error = error as? AirportStoreError {
            switch error {
            case .missingResource, .unreadableDataset, .emptyDataset: return L10n.string(L10n.errorDatasetMissing)
            case .unknownAirport(let code): return L10n.formatted(L10n.errorUnknownAirport, code)
            }
        }
        return error.localizedDescription
    }

    func reloadCollections() async {
        guard let log else { return }
        do {
            sessions = try await log.sessions()
            stamps = try await log.stamps()
            let counts = try await log.entityCounts()
            countSummary = L10n.formatted(L10n.storeCounts, counts.flightSession, counts.passportStamp)
        } catch {
            message = Self.describe(error)
        }
    }

    func featuredHomeBaseGroups() -> [HomeBaseGroup] {
        guard let store else { return [] }
        let airports = Self.featuredHomeBases.compactMap { store.airport(withIATA: $0) }
        return AirportRegion.allCases.compactMap { region in
            let matches = airports.filter { $0.region == region }
            return matches.isEmpty ? nil : HomeBaseGroup(region: region, airports: matches)
        }
    }

    func isStudyTagSelected(_ tag: String) -> Bool {
        studyTags.contains(tag)
    }

    func toggleStudyTag(_ tag: String) {
        if let index = studyTags.firstIndex(of: tag) {
            studyTags.remove(at: index)
        } else if studyTags.count < Self.maximumStudyTags {
            studyTags.append(tag)
        }
    }

    func requestArrivalAlerts() async {
        guard !arrivalAlertsEnabled else { return }
        arrivalAlertsEnabled = await ArrivalAlerts.requestAuthorization()
        if !arrivalAlertsEnabled {
            message = L10n.string(L10n.onboardingNotificationsDenied)
        }
    }

    func skipArrivalAlerts() {
        arrivalAlertsEnabled = false
    }

    func advanceOnboarding() {
        if onboardingStep + 1 < AppEnvironment.onboardingSceneCount {
            onboardingStep += 1
        } else {
            Task { await completeOnboarding() }
        }
    }

    func skipOnboarding() {
        Task { await completeOnboarding() }
    }

    func completeOnboarding() async {
        guard let log else { return }
        let callsign = callsignDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = callsign.isEmpty ? "Pilot" : callsign
        var draft = PilotProfileDTO.initial(
            callsign: resolved,
            homeBaseIATA: homeBaseDraft.isEmpty ? "LHR" : homeBaseDraft
        )
        draft.themeName = customization.theme.rawValue
        draft.coverIndex = customization.coverIndex
        draft.stampInkIndex = customization.inkIndex
        draft.aircraftIndex = customization.aircraftIndex
        do {
            profile = try await log.saveProfile(draft)
            _ = try await log.replaceStudySubjects(studyTags)
            originIATA = profile?.homeBaseIATA ?? "LHR"
            stage = .planner
            refreshSuggestions()
            audio.start()
        } catch {
            message = Self.describe(error)
        }
    }

    func searchAirports(_ query: String) -> [Airport] {
        guard let store else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return AirportStore.featuredCodes.compactMap { store.airport(withIATA: $0) }
        }
        return Array(store.search(trimmed, limit: 12))
    }

    func selectOrigin(_ airport: Airport) {
        originIATA = airport.iata
        refreshSuggestions()
    }

    func refreshSuggestions() {
        guard let store else { return }
        do {
            suggestions = try store.suggestions(
                originIATA: originIATA,
                targetMinutes: targetMinutes,
                speedMode: speedMode
            )
        } catch {
            suggestions = nil
            message = Self.describe(error)
        }
    }

    func setTargetMinutes(_ minutes: Int) {
        targetMinutes = minutes
        refreshSuggestions()
    }

    func setSpeedMode(_ mode: SpeedMode) {
        speedMode = mode
        refreshSuggestions()
    }

    @Published private(set) var landingDestination: Airport?
    @Published private(set) var diversions = 0

    func beginStamping() {
        guard landedSession != nil else {
            stage = .logbook
            return
        }
        stage = .stamp
    }

    func registerDiversion() {
        diversions += 1
        chime.play(.focusMilestone)
        message = L10n.formatted(L10n.cockpitDiversions, diversions)
    }

    func chooseDestination(_ airport: Airport) {
        landingDestination = airport
        stage = .boardingPass
    }

    func board() async {
        guard activeSession == nil else { return }
        guard let log, let destination = landingDestination else { return }
        let now = Date()
        let session = FlightSessionDTO(
            originIATA: originIATA,
            destinationIATA: destination.iata,
            plannedMinutes: targetMinutes,
            elapsedSeconds: 0,
            startedAt: now,
            landedAt: nil,
            targetEndDate: FlightTimerEngine.targetEndDate(startedAt: now, plannedMinutes: targetMinutes),
            speedMode: speedMode.rawValue,
            wasStrict: strictModeEnabled,
            diversionCount: 0,
            createdAt: now
        )
        do {
            activeSession = try await log.recordSession(session)
            diversions = 0
            isFocusPaused = false
            sharedSnapshot = nil
            publishSharedFlightState()
            if arrivalAlertsEnabled {
                ArrivalAlerts.scheduleArrival(
                    at: session.targetEndDate,
                    title: L10n.string(L10n.notificationArrivalTitle),
                    body: L10n.formatted(
                        L10n.notificationArrivalBody,
                        session.originIATA,
                        session.destinationIATA
                    )
                )
            }
            chime.play(.boardingPassTorn)
            stage = .cockpit
        } catch {
            message = Self.describe(error)
        }
    }

    func land(elapsedSeconds: Int) async {
        guard let log, let session = activeSession else { return }
        do {
            let completed = try await log.completeSession(
                startedAt: session.startedAt,
                landedAt: Date(),
                elapsedSeconds: elapsedSeconds
            )
            landedSession = completed
            activeSession = nil
            isFocusPaused = false
            publishSharedFlightState()
            ArrivalAlerts.cancelArrival()
            applyKeepAwake(false)
            chime.play(.landingTouchdown)
            await reloadCollections()
            stage = .landing
        } catch {
            message = Self.describe(error)
        }
    }

    func stamp() async {
        guard let log, let session = landedSession else { return }
        let route = "\(session.originIATA)-\(session.destinationIATA)"
        do {
            _ = try await log.saveStamp(
                PassportStampDTO(
                    stampSeed: PassportStampDTO.seed(from: route, landedAt: session.startedAt),
                    inkedAt: Date(),
                    originIATA: session.originIATA,
                    destinationIATA: session.destinationIATA
                ),
                startedAt: session.startedAt
            )
            lastStampedRoute = route
            chime.play(.stampPressed)
            await reloadCollections()
            landedSession = nil
            stage = .logbook
        } catch {
            message = "\(L10n.string(L10n.stampSavedFailure)) \(Self.describe(error))"
        }
    }

    func skipStamp() {
        landedSession = nil
        stage = .logbook
    }

    func goToPlanner() {
        stage = .planner
        refreshSuggestions()
        audio.setLevel(0.4, for: .cabinHum)
    }

    func goToLogbook() { stage = .logbook }
    func goToStatistics() { stage = .statistics }
    func goToSettings() { stage = .settings }
    func goToCustomization() { stage = .customization }
    func goToLegal(_ document: LegalDocument) { stage = .legal(document) }

    func dismissMessage() { message = nil }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == JetBatuDeepLink.scheme else { return }
        switch url.host {
        case "flight":
            stage = activeSession == nil ? .planner : .cockpit
        case "planner":
            goToPlanner()
        case "logbook":
            goToLogbook()
        case "settings":
            goToSettings()
        case "quick-depart":
            if let minutes = JetBatuDeepLink.minutes(from: url) {
                setTargetMinutes(minutes)
            }
            goToPlanner()
        default:
            break
        }
    }

    func updateColorScheme(_ scheme: ColorScheme) {
        guard colorScheme != scheme else { return }
        colorScheme = scheme
    }

    func updateAccessibility(_ profile: AccessibilityProfile) {
        guard accessibilityProfile != profile else { return }
        accessibilityProfile = profile
    }

    func applyKeepAwake(_ enabled: Bool) {
        keepScreenAwake = enabled
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = enabled
        #endif
    }

    func updateSelection(_ selection: CustomizationSelection) {
        customization = selection
        Task { await persistCustomization() }
    }

    var activeRemainingSeconds: Int {
        guard let session = activeSession else { return 0 }
        if isFocusPaused, let snapshot = sharedSnapshot {
            return snapshot.remainingSeconds(now: Date())
        }
        return max(0, Int(session.targetEndDate.timeIntervalSince(Date())))
    }

    func pauseFocus() {
        guard activeSession != nil, !isFocusPaused else { return }
        isFocusPaused = true
        publishSharedFlightState()
    }

    func resumeFocus() {
        guard activeSession != nil, isFocusPaused else { return }
        isFocusPaused = false
        publishSharedFlightState()
    }

    func toggleFocusPause() {
        if isFocusPaused {
            resumeFocus()
        } else {
            pauseFocus()
        }
    }

    func startNewFlight() {
        guard activeSession == nil else { return }
        stage = .planner
        refreshSuggestions()
    }

    func landNow() {
        guard activeSession != nil else { return }
        let planned = TimeInterval((activeSession?.plannedMinutes ?? 0) * 60)
        let elapsed = max(0, Int(planned) - activeRemainingSeconds)
        Task { await land(elapsedSeconds: elapsed) }
    }

    func reconcileSharedFlightState() {
        guard activeSession != nil, let stored = sharedStore.load() else { return }
        guard stored.isPaused != isFocusPaused else { return }
        isFocusPaused = stored.isPaused
        sharedSnapshot = stored
    }

    func publishSharedFlightState() {
        guard let session = activeSession else {
            sharedSnapshot = nil
            sharedStore.clear()
            #if os(iOS)
                FlightActivityController.end()
            #endif
            publishWatchState()
            return
        }
        let base =
            sharedSnapshot
            ?? ActiveFlightSnapshot(
                originIATA: session.originIATA,
                destinationIATA: session.destinationIATA,
                plannedMinutes: session.plannedMinutes,
                startedAt: session.startedAt,
                targetEndDate: session.targetEndDate,
                speedMode: session.speedMode
            )
        let snapshot = base.transitioning(toPaused: isFocusPaused, now: Date())
        sharedSnapshot = snapshot
        sharedStore.save(snapshot)
        #if os(iOS)
            FlightActivityController.sync(snapshot: snapshot)
        #endif
        publishWatchState()
    }

    private func publishWatchState() {
        #if os(iOS)
            PhoneWatchSync.shared.publish(
                snapshot: sharedSnapshot,
                flights: sessions.count,
                minutes: sessions.reduce(0) { $0 + $1.elapsedSeconds / 60 },
                stamps: stamps.count,
                homeBase: originIATA
            )
        #endif
    }

    func saveProfileEdits() async {
        guard let log else { return }
        var draft = profile ?? PilotProfileDTO.initial(callsign: "Pilot", homeBaseIATA: "LHR")
        let trimmed = callsignDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.callsign = trimmed.isEmpty ? "Pilot" : String(trimmed.prefix(24))
        draft.homeBaseIATA = homeBaseDraft.isEmpty ? "LHR" : homeBaseDraft
        draft.themeName = customization.theme.rawValue
        draft.coverIndex = customization.coverIndex
        draft.stampInkIndex = customization.inkIndex
        draft.aircraftIndex = customization.aircraftIndex
        draft.updatedAt = Date()
        do {
            profile = try await log.saveProfile(draft)
            callsignDraft = draft.callsign
            originIATA = draft.homeBaseIATA
            refreshSuggestions()
            message = L10n.string(L10n.settingsSaved)
        } catch {
            message = Self.describe(error)
        }
    }

    func persistCustomization() async {
        guard let log, var profile else { return }
        profile.themeName = customization.theme.rawValue
        profile.coverIndex = customization.coverIndex
        profile.stampInkIndex = customization.inkIndex
        profile.aircraftIndex = customization.aircraftIndex
        profile.updatedAt = Date()
        do {
            self.profile = try await log.saveProfile(profile)
        } catch {
            message = Self.describe(error)
        }
    }

    func applyIcon(_ variant: AppIconVariant) {
        guard variant != customization.iconVariant else { return }
        customization.iconVariant = variant
        #if os(iOS)
        guard UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(variant.alternateName) { _ in }
        #endif
    }

    func exportData(asJSON: Bool) {
        guard let log else { return }
        Task {
            do {
                let directory = FileManager.default.temporaryDirectory
                    .appendingPathComponent("JetBatuExport", isDirectory: true)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                var urls: [URL] = []
                if asJSON {
                    let data = try await log.exportJSON()
                    let url = directory.appendingPathComponent("jetbatu-export.json")
                    try data.write(to: url)
                    urls.append(url)
                } else {
                    for (name, content) in try await log.exportCSV() {
                        let url = directory.appendingPathComponent(name)
                        try content.write(to: url, atomically: true, encoding: .utf8)
                        urls.append(url)
                    }
                }
                exportURLs = urls
            } catch {
                message = Self.describe(error)
            }
        }
    }

    func deleteAllData() async {
        guard let log else { return }
        do {
            _ = try await log.deleteAll()
            profile = nil
            sessions = []
            stamps = []
            countSummary = L10n.formatted(L10n.storeCounts, 0, 0)
            stage = .onboarding
            onboardingStep = 0
        } catch {
            message = Self.describe(error)
        }
    }

    func copyDiagnostics() {
        let counts = "\(sessions.count)/\(stamps.count)"
        let text = "JetBatu \(storeStatus) · sessions \(counts) · device \(deviceProfile.tier.rawValue) · mode \(customization.theme.rawValue)"
        #if os(iOS) || os(macOS)
        PasteboardWriter.copy(text)
        #endif
        diagnosticsCopied = true
    }

    func sessionRoute(_ session: FlightSessionDTO) -> RouteOverlayModel? {
        guard let store,
            let origin = store.airport(withIATA: session.originIATA),
            let destination = store.airport(withIATA: session.destinationIATA)
        else { return nil }
        let route = GreatCircleRoute(origin: origin.coordinate, destination: destination.coordinate)
        let points = route.samples.map { MapPoint(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        return RouteOverlayModel(
            points: points,
            originLabel: session.originIATA,
            destinationLabel: session.destinationIATA
        )
    }

    var worldRoutes: [RouteOverlayModel] {
        sessions.compactMap { sessionRoute($0) }
    }
}

#if os(iOS)
import UIKit

enum PasteboardWriter {
    static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}
#elseif os(macOS)
import AppKit

enum PasteboardWriter {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
#endif

extension AirportStore {
    static let featuredCodes = ["LHR", "JFK", "DXB", "HND", "SYD", "GRU", "JNB", "SIN", "LAX", "CDG"]
}
