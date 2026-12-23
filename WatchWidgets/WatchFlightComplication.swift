#if os(watchOS)
    import SharedFlightState
    import SwiftUI
    import WidgetKit

    struct WatchFlightEntry: TimelineEntry {
        let date: Date
        let snapshot: ActiveFlightSnapshot?
    }

    struct WatchFlightProvider: TimelineProvider {
        func placeholder(in context: Context) -> WatchFlightEntry {
            WatchFlightEntry(date: Date(), snapshot: ActiveFlightSnapshot.sample())
        }

        func getSnapshot(in context: Context, completion: @escaping (WatchFlightEntry) -> Void) {
            completion(currentEntry(at: Date()))
        }

        func getTimeline(in context: Context, completion: @escaping (Timeline<WatchFlightEntry>) -> Void) {
            let now = Date()
            let entry = currentEntry(at: now)
            let refresh = entry.snapshot == nil ? now.addingTimeInterval(1_800) : now.addingTimeInterval(120)
            completion(Timeline(entries: [entry], policy: .after(refresh)))
        }

        private func currentEntry(at date: Date) -> WatchFlightEntry {
            guard let snapshot = ActiveFlightAppGroupStore().load(),
                snapshot.remainingSeconds(now: date) > 0
            else {
                return WatchFlightEntry(date: date, snapshot: nil)
            }
            return WatchFlightEntry(date: date, snapshot: snapshot)
        }
    }

    struct WatchFlightComplication: Widget {
        var body: some WidgetConfiguration {
            StaticConfiguration(kind: "WatchFlightComplication", provider: WatchFlightProvider()) { entry in
                WatchComplicationView(entry: entry)
                    .widgetURL(JetBatuDeepLink.flight)
                    .widgetLabel {
                        Text(entry.snapshot?.routeLabel ?? L10n.string(L10n.watchIdle))
                    }
            }
            .configurationDisplayName(Text(key: L10n.watchWidgetCockpitTitle))
            .description(Text(key: L10n.watchWidgetCockpitAccessibility))
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
        }
    }

    struct WatchComplicationView: View {
        let entry: WatchFlightEntry
        @Environment(\.widgetFamily) private var family

        var body: some View {
            switch family {
            case .accessoryCircular:
                Gauge(value: entry.snapshot?.progress(now: entry.date) ?? 0) {
                    Image(systemName: "airplane")
                }
                .gaugeStyle(.accessoryCircularCapacity)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.snapshot?.routeLabel ?? L10n.string(L10n.watchIdle))
                        .font(.headline)
                        .lineLimit(1)
                    if let snapshot = entry.snapshot {
                        Text(snapshot.remainingMinutes(now: entry.date), format: .number)
                            .font(.caption.monospacedDigit())
                    }
                }
            case .accessoryCorner:
                Image(systemName: "airplane")
                    .font(.title3)
            default:
                Text(entry.snapshot?.routeLabel ?? L10n.string(L10n.watchIdle))
                    .font(.caption)
                    .lineLimit(1)
            }
        }
    }
#endif
