import AviationCore
import CloudPersistence
import SwiftUI

@main
struct JetBatuApp: App {
    @StateObject private var environment = AppEnvironment()
    #if os(macOS)
        @StateObject private var menuBarClock = MenuBarClock()
    #endif

    var body: some Scene {
        #if os(macOS)
            macScenes
        #else
            WindowGroup {
                RootView()
                    .environmentObject(environment)
                    .task { await environment.start() }
            }
        #endif
    }

    #if os(macOS)
        @SceneBuilder
        private var macScenes: some Scene {
            WindowGroup {
                MacRootView()
                    .environmentObject(environment)
                    .task { await environment.start() }
            }
            .commands {
                MacCommands(environment: environment)
            }

            MenuBarExtra {
                MenuBarFlightMenu(environment: environment, clock: menuBarClock)
            } label: {
                Text(verbatim: menuBarTitle)
            }
            .menuBarExtraStyle(.menu)
        }

        private var menuBarTitle: String {
            guard let session = environment.activeSession else {
                return L10n.string(L10n.appTitle)
            }
            let remaining = max(0, Int(session.targetEndDate.timeIntervalSince(menuBarClock.now)))
            let clock = String(format: "%ld:%02ld", remaining / 60, remaining % 60)
            return "\(session.originIATA) ✈ \(session.destinationIATA) \(clock)"
        }
    #endif
}
