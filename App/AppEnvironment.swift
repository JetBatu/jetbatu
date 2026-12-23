import AviationCore
import CloudPersistence
import Foundation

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
        case failure(String)
    }

    @Published private(set) var stage: Stage = .loading
    @Published private(set) var profile: PilotProfileDTO?
    @Published private(set) var sessions: [FlightSessionDTO] = []
    @Published private(set) var stamps: [PassportStampDTO] = []
    @Published private(set) var storeStatus = ""
    @Published private(set) var countSummary = ""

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

    private var log: FlightLog?
    private var store: AirportStore?

    static let featuredHomeBases = ["LHR", "JFK", "DXB", "HND", "SYD", "GRU", "JNB", "SIN"]
    static let minuteChoices = [25, 30, 45, 60, 90, 120, 180, 240, 360, 480, 600]

    func start() async {
        guard stage == .loading else { return }
        do {
            let configuration = try PersistenceConfiguration.applicationDefault(
                mode: CloudEntitlementProbe.resolvedMode()
            )
            let stack = try await PersistenceStack.make(configuration: configuration)
            let log = FlightLog(stack: stack)
            self.log = log
            self.store = try AirportStore.bundled()
            self.storeStatus = Self.describe(stack: stack)

            let loadedProfile = try await log.loadProfile()
            self.profile = loadedProfile
            self.callsignDraft = loadedProfile?.callsign ?? "Pilot"
            self.homeBaseDraft = loadedProfile?.homeBaseIATA ?? "LHR"
            self.originIATA = loadedProfile?.homeBaseIATA ?? "LHR"
            await reloadCollections()
            if let open = try await log.openSession() {
                self.activeSession = open
                self.stage = .cockpit
                return
            }
            self.stage = loadedProfile == nil ? .onboarding : .planner
            if stage == .planner { refreshSuggestions() }
        } catch {
            self.stage = .failure(Self.describe(error))
        }
    }

    private static func describe(stack: PersistenceStack) -> String {
        switch stack.mode {
        case .cloudKit:
            return "iCloud sync active"
        case .localOnly:
            if stack.fellBackToLocalOnly {
                return "Local only — iCloud unavailable, nothing was lost"
            }
            return "Local only — stored on this device"
        }
    }

    private static func describe(_ error: Error) -> String {
        if let error = error as? PersistenceStackError {
            switch error {
            case .cloudKitUnavailable: return "iCloud is unavailable and the local store could not open"
            case .missingStoreDescription: return "The store configuration is incomplete"
            }
        }
        if let error = error as? AirportStoreError {
            switch error {
            case .missingResource: return "The airport dataset is missing from the bundle"
            case .unreadableDataset, .emptyDataset: return "The airport dataset could not be read"
            case .unknownAirport(let code): return "Unknown airport: \(code)"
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
            countSummary = "\(counts.flightSession) flights · \(counts.passportStamp) stamps"
        } catch {
            message = Self.describe(error)
        }
    }

    func completeOnboarding() async {
        guard let log else { return }
        let callsign = callsignDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = callsign.isEmpty ? "Pilot" : callsign
        let draft = PilotProfileDTO.initial(
            callsign: resolved,
            homeBaseIATA: homeBaseDraft.isEmpty ? "LHR" : homeBaseDraft
        )
        do {
            profile = try await log.saveProfile(draft)
            originIATA = profile?.homeBaseIATA ?? "LHR"
            stage = .planner
            refreshSuggestions()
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

    func chooseDestination(_ airport: Airport) {
        landingDestination = airport
        stage = .boardingPass
    }

    @Published private(set) var landingDestination: Airport?

    func board() async {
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
            wasStrict: false,
            diversionCount: 0,
            createdAt: now
        )
        do {
            activeSession = try await log.recordSession(session)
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
            await reloadCollections()
            stage = .landing
        } catch {
            message = Self.describe(error)
        }
    }

    func stamp() async {
        guard let log, let session = landedSession else { return }
        let route = "\(session.originIATA)-\(session.destinationIATA)"
        let now = Date()
        do {
            _ = try await log.saveStamp(
                PassportStampDTO(
                    stampSeed: PassportStampDTO.seed(from: route, landedAt: session.startedAt),
                    inkedAt: now,
                    originIATA: session.originIATA,
                    destinationIATA: session.destinationIATA
                ),
                startedAt: session.startedAt
            )
            lastStampedRoute = route
            await reloadCollections()
            landedSession = nil
            stage = .logbook
        } catch {
            message = "The stamp could not be saved, your flight is safe. \(Self.describe(error))"
        }
    }

    func skipStamp() {
        landedSession = nil
        stage = .logbook
    }

    func goToPlanner() {
        stage = .planner
        refreshSuggestions()
    }

    func goToLogbook() {
        stage = .logbook
    }

    func dismissMessage() {
        message = nil
    }

    func describe(session: FlightSessionDTO) -> String {
        "\(session.originIATA) → \(session.destinationIATA)"
    }
}

extension AirportStore {
    static let featuredCodes = ["LHR", "JFK", "DXB", "HND", "SYD", "GRU", "JNB", "SIN", "LAX", "CDG"]
}
