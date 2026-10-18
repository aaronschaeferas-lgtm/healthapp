import SwiftUI
import UserNotifications

@main
struct HealthMetricsAppApp: App {
    init() {
        // Früh setzen, damit auch ein Antippen beim Kaltstart (Trainings-Erinnerung) ankommt.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        // Teil 18: Hintergrund-Prüfung anmelden (nur, wenn die Info.plist sie erlaubt) und die Ortsüberwachung
        // früh aufnehmen – ein Ortsereignis kann die App im Hintergrund starten.
        LiveTrainingDetection.registerBackgroundTask()
        LiveTrainingDetection.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            // Vela ist nur dunkel: das Systemschema bleibt in der ganzen App fest auf Dunkel.
            DashboardView()
                .preferredColorScheme(.dark)
        }
    }
}
