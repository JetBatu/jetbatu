#if os(iOS)
    import AppIntents
    import Foundation
    import SharedFlightState
    import WidgetKit

    @available(iOS 17.0, macOS 14.0, *)
    struct PauseFocusIntent: AppIntent {
        static var title: LocalizedStringResource {
            LocalizedStringResource(stringLiteral: L10n.string(L10n.menubarPause))
        }

        func perform() async throws -> some IntentResult {
            let store = ActiveFlightAppGroupStore()
            guard let snapshot = store.load() else { return .result() }
            store.save(snapshot.paused(now: Date()))
            WidgetCenter.shared.reloadAllTimelines()
            return .result()
        }
    }

    @available(iOS 17.0, macOS 14.0, *)
    struct ResumeFocusIntent: AppIntent {
        static var title: LocalizedStringResource {
            LocalizedStringResource(stringLiteral: L10n.string(L10n.menubarResume))
        }

        func perform() async throws -> some IntentResult {
            let store = ActiveFlightAppGroupStore()
            guard let snapshot = store.load(), snapshot.isPaused else { return .result() }
            store.save(snapshot.resumed(now: Date()))
            WidgetCenter.shared.reloadAllTimelines()
            return .result()
        }
    }
#endif
