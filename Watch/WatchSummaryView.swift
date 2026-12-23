#if os(watchOS)
    import SwiftUI

    struct WatchSummaryView: View {
        @EnvironmentObject private var model: WatchFlightModel
        @Environment(\.isLuminanceReduced) private var isLuminanceReduced

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    row(
                        value: L10n.formatted(L10n.watchSummaryMinutes, model.minutes),
                        symbol: "timer"
                    )
                    row(
                        value: L10n.formatted(L10n.watchSummaryFlights, model.flights),
                        symbol: "airplane"
                    )
                    row(
                        value: L10n.formatted(L10n.watchSummaryStamps, model.stamps),
                        symbol: "seal"
                    )
                }
            }
            .navigationTitle(Text(key: L10n.watchSummaryTitle))
            .accessibilityIdentifier("watch.summary")
        }

        private func row(value: String, symbol: String) -> some View {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.footnote)
                    .foregroundColor(isLuminanceReduced ? .secondary : .teal)
                    .accessibilityHidden(true)
                Text(value)
                    .font(.footnote.monospacedDigit())
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .combine)
        }
    }
#endif
