#if os(watchOS)
    import SwiftUI

    @main
    struct JetBatuWatchApp: App {
        @StateObject private var model = WatchFlightModel()

        var body: some Scene {
            WindowGroup {
                WatchRootView()
                    .environmentObject(model)
            }
        }
    }
#endif
