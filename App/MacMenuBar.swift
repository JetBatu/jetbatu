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
                Button {
                    environment.startNewFlight()
                } label: {
                    Text(key: L10n.shortcutNewFlight)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button {
                    environment.toggleFocusPause()
                } label: {
                    Text(key: L10n.shortcutToggle)
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(environment.activeSession == nil)
            }
            CommandMenu(Text(key: L10n.cockpitTitle)) {
                Button {
                    environment.pauseFocus()
                } label: {
                    Text(key: L10n.menubarPause)
                }
                .disabled(environment.activeSession == nil || environment.isFocusPaused)

                Button {
                    environment.resumeFocus()
                } label: {
                    Text(key: L10n.menubarResume)
                }
                .disabled(environment.activeSession == nil || !environment.isFocusPaused)

                Button {
                    environment.landNow()
                } label: {
                    Text(key: L10n.menubarLand)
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
                    Button {
                        environment.resumeFocus()
                    } label: {
                        Text(key: L10n.menubarResume)
                    }
                } else {
                    Button {
                        environment.pauseFocus()
                    } label: {
                        Text(key: L10n.menubarPause)
                    }
                }
                Button {
                    environment.landNow()
                } label: {
                    Text(key: L10n.menubarLand)
                }
            } else {
                Text(key: L10n.menubarIdle)
                Button {
                    environment.startNewFlight()
                } label: {
                    Text(key: L10n.shortcutNewFlight)
                }
            }
            Divider()
            Button {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            } label: {
                Text(key: L10n.menubarOpen)
            }
        }

        func menuBarCountdown(for session: FlightSessionDTO) -> String {
            let remaining = max(0, Int(session.targetEndDate.timeIntervalSince(clock.now)))
            return String(format: "%ld:%02ld", remaining / 60, remaining % 60)
        }
    }
#endif
