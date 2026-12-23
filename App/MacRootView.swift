#if os(macOS)
    import SwiftUI

    enum MacSection: String, CaseIterable, Identifiable {
        case planner
        case logbook
        case statistics
        case settings

        var id: String { rawValue }

        var titleKey: String {
            switch self {
            case .planner: return L10n.plannerTitle
            case .logbook: return L10n.logbookTitle
            case .statistics: return L10n.statisticsTitle
            case .settings: return L10n.settingsTitle
            }
        }

        var symbol: String {
            switch self {
            case .planner: return "airplane.departure"
            case .logbook: return "book.closed"
            case .statistics: return "chart.bar"
            case .settings: return "gearshape"
            }
        }

        var shortcut: KeyEquivalent {
            switch self {
            case .planner: return "1"
            case .logbook: return "2"
            case .statistics: return "3"
            case .settings: return "4"
            }
        }
    }

    struct MacRootView: View {
        @EnvironmentObject private var environment: AppEnvironment
        @State private var selection: MacSection? = .planner

        var body: some View {
            NavigationSplitView {
                List(selection: $selection) {
                    ForEach(MacSection.allCases) { section in
                        Button {
                            selection = section
                            apply(section)
                        } label: {
                            Label {
                                Text(key: section.titleKey)
                            } icon: {
                                Image(systemName: section.symbol)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .tag(section)
                        .keyboardShortcut(section.shortcut, modifiers: .command)
                        .accessibilityIdentifier("mac.section.\(section.rawValue)")
                    }
                }
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
                .listStyle(.sidebar)
            } detail: {
                RootView()
                    .frame(minWidth: 420, minHeight: 480)
            }
            .onAppear { apply(selection ?? .planner) }
        }

        private func apply(_ section: MacSection) {
            switch section {
            case .planner:
                if environment.activeSession == nil {
                    environment.goToPlanner()
                }
            case .logbook:
                environment.goToLogbook()
            case .statistics:
                environment.goToStatistics()
            case .settings:
                environment.goToSettings()
            }
        }
    }
#endif
