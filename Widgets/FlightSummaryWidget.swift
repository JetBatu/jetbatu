#if os(iOS)
    import AppIntents
#endif
import SharedFlightState
import SwiftUI
import WidgetKit

struct FlightSummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlightSummaryWidget", provider: FlightWidgetProvider()) { entry in
            FlightSummaryView(entry: entry)
                .padding(10)
        }
        .configurationDisplayName(Text(key: L10n.widgetFlightSummaryTitle))
        .description(Text(key: L10n.widgetFlightSummaryDescription))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
        .widgetURL(JetBatuDeepLink.flight)
    }
}

struct FlightSummaryView: View {
    let entry: FlightWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snapshot = entry.snapshot {
            active(snapshot: snapshot)
        } else {
            idle
        }
    }

    @ViewBuilder
    private func active(snapshot: ActiveFlightSnapshot) -> some View {
        switch family {
        case .accessoryInline:
            Text("\(snapshot.routeLabel) \(snapshot.isPaused ? L10n.string(L10n.widgetPaused) : "")")
                .accessibilityLabel(
                    Text(L10n.formatted(L10n.watchWidgetCockpitAccessibility, snapshot.routeLabel))
                )
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.routeLabel)
                    .font(.headline)
                FlightTimerRow(snapshot: snapshot)
                FlightProgressRow(snapshot: snapshot)
            }
        case .accessoryCircular:
            Gauge(value: snapshot.progress(now: entry.date)) {
                Text(snapshot.destinationIATA)
            } currentValueLabel: {
                Text(snapshot.remainingMinutes(now: entry.date), format: .number)
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryCircular)
        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "airplane")
                    Text(snapshot.routeLabel)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if snapshot.isPaused {
                        Text(key: L10n.widgetPaused)
                            .font(.caption2)
                    }
                }
                Spacer(minLength: 0)
                FlightTimerRow(snapshot: snapshot)
                FlightProgressRow(snapshot: snapshot)
                if snapshot.requiresLongHaulBanner {
                    Text(key: L10n.widgetLongHaulRefresh)
                        .font(.caption2)
                        .lineLimit(2)
                }
                Text(key: L10n.widgetTapToBoard)
                    .font(.caption2)
                controls(snapshot: snapshot)
            }
        }
    }

    @ViewBuilder
    private func controls(snapshot: ActiveFlightSnapshot) -> some View {
        #if os(iOS)
            if #available(iOS 17.0, macOS 14.0, *) {
                if snapshot.isPaused {
                    Button(intent: ResumeFocusIntent()) {
                        Text(key: L10n.menubarResume)
                            .font(.caption2.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button(intent: PauseFocusIntent()) {
                        Text(key: L10n.menubarPause)
                            .font(.caption2.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.bordered)
                }
            }
        #endif
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "airplane.circle")
                .font(.title3)
            Text(key: L10n.widgetFlightSummaryIdle)
                .font(.caption)
                .lineLimit(2)
            Spacer(minLength: 0)
            Text(key: L10n.widgetFlightSummaryDepart)
                .font(.caption2)
        }
    }
}
