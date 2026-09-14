import SwiftUI

@main
struct HealthMetricsAppApp: App {
    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            DashboardView()
        }
    }
}
