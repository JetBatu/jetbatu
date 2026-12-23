#if os(macOS)
    import AppKit
    import CloudPersistence
    import Combine
    import SharedFlightState
    import SwiftUI

    @MainActor
    final class MenuBarClock: ObservableObject {
        @Published private(set) var now = Date()
        private var timer: AnyCancellable?

        init() {
            timer = Timer.publish(every: 1, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] date in
                    self?.now = date
                }
        }
    }

    struct MacCommands: Commands {
        let environment: AppEnvironment

        var body: some Commands {
            CommandGroup(replacing: .newItem) {
                Button(Text(key: L10n.shortcutNewFlight)) {
                    environment.startNewFlight()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button(Text(key: L10n.shortcutToggle)) {
                    environment.toggleFocusPause()
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(environment.activeSession == nil)
            }
            CommandMenu(Text(key: L10n.cockpitTitle)) {
                Button(Text(key: L10n.menubarPause)) {
                    environment.pauseFocus()
                }
                .disabled(environment.activeSession == nil || environment.isFocusPaused)

                Button(Text(key: L10n.menubarResume)) {
                    environment.resumeFocus()
                }
                .disabled(environment.activeSession == nil || !environment.isFocusPaused)

                Button(Text(key: L10n.menubarLand)) {
                    environment.landNow()
                }
                .disabled(environment.activeSession == nil)
            }
        }
    }

    struct MenuBarFlightMenu: View {
        @ObservedObject var environment: AppEnvironment
        @ObservedObject var clock: MenuBarClock

        var body: some View {
            if let session = environment.activeSession {
                Text(verbatim: "\(session.originIATA) ✈ \(session.destinationIATA) \(menuBarCountdown(for: session))")
                Divider()
                if environment.isFocusPaused {
                    Button(Text(key: L10n.menubarResume)) { environment.resumeFocus() }
                } else {
                    Button(Text(key: L10n.menubarPause)) { environment.pauseFocus() }
                }
                Button(Text(key: L10n.menubarLand)) { environment.landNow() }
            } else {
                Text(key: L10n.menubarIdle)
                Button(Text(key: L10n.shortcutNewFlight)) { environment.startNewFlight() }
            }
            Divider()
            Button(Text(key: L10n.menubarOpen)) {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
        }

        func menuBarCountdown(for session: FlightSessionDTO) -> String {
            let remaining = max(0, Int(session.targetEndDate.timeIntervalSince(clock.now)))
            return String(format: "%ld:%02ld", remaining / 60, remaining % 60)
        }
    }
#endif
