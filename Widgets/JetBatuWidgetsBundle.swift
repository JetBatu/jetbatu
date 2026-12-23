import SwiftUI
import WidgetKit

@main
struct JetBatuWidgetsBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        FlightSummaryWidget()
        QuickBoardingWidget()
        #if os(iOS)
            if #available(iOS 16.1, *) {
                FlightLiveActivityWidget()
            }
        #endif
    }
}
