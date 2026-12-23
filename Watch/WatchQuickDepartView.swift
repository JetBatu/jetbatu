#if os(watchOS)
    import SharedFlightState
    import SwiftUI

    struct WatchQuickDepartView: View {
        @EnvironmentObject private var model: WatchFlightModel
        @Environment(\.isLuminanceReduced) private var isLuminanceReduced

        var body: some View {
            ScrollView {
                VStack(spacing: 8) {
                    Text(L10n.formatted(L10n.watchDepart, Int(model.draftMinutes)))
                        .font(.title3.monospacedDigit())
                        .focusable()
                        .digitalCrownRotation(
                            $model.draftMinutes,
                            from: 15,
                            through: 240,
                            by: 5,
                            sensitivity: .low,
                            isContinuous: false,
                            isHapticFeedbackEnabled: true
                        )

                    Text(model.homeBase)
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    Button {
                        model.departQuickFlight()
                    } label: {
                        Text(key: L10n.watchQuickDepartTitle)
                    }
                    .tint(.teal)
                    .disabled(model.snapshot != nil)
                }
            }
            .navigationTitle(Text(key: L10n.watchQuickDepartTitle))
            .accessibilityIdentifier("watch.quickDepart")
        }
    }
#endif
