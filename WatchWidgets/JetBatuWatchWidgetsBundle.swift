#if os(watchOS)
    import SwiftUI
    import WidgetKit

    @main
    struct JetBatuWatchWidgetsBundle: WidgetBundle {
        @WidgetBundleBuilder
        var body: some Widget {
            WatchFlightComplication()
        }
    }
#endif
