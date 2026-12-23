#if os(watchOS)
    import SwiftUI

    struct WatchRootView: View {
        @EnvironmentObject private var model: WatchFlightModel
        @Environment(\.isLuminanceReduced) private var isLuminanceReduced

        var body: some View {
            if #available(watchOS 10.0, *) {
                pages
                    .tabViewStyle(.verticalPage)
            } else {
                pages
            }
        }

        private var pages: some View {
            TabView {
                WatchCockpitView()
                WatchQuickDepartView()
                WatchSummaryView()
            }
            .animation(isLuminanceReduced ? nil : .default, value: model.snapshot?.id)
        }
    }
#endif
