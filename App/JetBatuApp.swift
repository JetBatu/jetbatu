import AviationCore
import CloudPersistence
import SwiftUI

@main
struct JetBatuApp: App {
    @StateObject private var environment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(environment)
                .task { await environment.start() }
        }
    }
}
