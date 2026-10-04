import SwiftUI
import UserNotifications

@main
struct HealthMetricsAppApp: App {
    init() {
        // Früh setzen, damit auch ein Antippen beim Kaltstart (Trainings-Erinnerung) ankommt.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        // Teil 18: Ortsüberwachung früh aufnehmen – ein Ortsereignis kann die App im Hintergrund starten.
        LiveTrainingDetection.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            DashboardView()
        }
        // Teil 18: gelegentliche Prüfung auf ein laufendes Training im Hintergrund.
        .backgroundTask(.appRefresh(LiveTrainingDetection.refreshTaskID)) {
            await LiveTrainingDetection.shared.backgroundRefresh()
        }
    }
}
