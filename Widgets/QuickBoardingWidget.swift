import SharedFlightState
import SwiftUI
import WidgetKit

struct QuickBoardingWidget: Widget {
    private let quickMinutes = 25

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickBoardingWidget", provider: FlightWidgetProvider()) { entry in
            QuickBoardingView(entry: entry, minutes: quickMinutes)
                .padding(10)
                .widgetURL(JetBatuDeepLink.quickDepart(minutes: quickMinutes))
        }
        .configurationDisplayName(Text(key: L10n.widgetQuickBoardingTitle))
        .description(Text(key: L10n.widgetQuickBoardingDescription))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct QuickBoardingView: View {
    let entry: FlightWidgetEntry
    let minutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "airplane.departure")
                Text(key: L10n.widgetQuickBoardingTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if let snapshot = entry.snapshot {
                Text(snapshot.routeLabel)
                    .font(.footnote)
                    .lineLimit(1)
                FlightTimerRow(snapshot: snapshot)
                Spacer(minLength: 0)
                Text(key: L10n.widgetTapToBoard)
                    .font(.caption2)
            } else {
                Spacer(minLength: 0)
                Link(destination: JetBatuDeepLink.quickDepart(minutes: minutes)) {
                    Text(L10n.formatted(L10n.widgetQuickBoardingAction, minutes))
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                Text(key: L10n.widgetTapToBoard)
                    .font(.caption2)
            }
        }
    }
}
