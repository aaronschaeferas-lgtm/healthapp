import SwiftUI
import UserNotifications

@main
struct HealthMetricsAppApp: App {
    init() {
        // Früh setzen, damit auch ein Antippen beim Kaltstart (Trainings-Erinnerung) ankommt.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
    }

    var body: some Scene {
        WindowGroup {
            DashboardView()
        }
    }
}
