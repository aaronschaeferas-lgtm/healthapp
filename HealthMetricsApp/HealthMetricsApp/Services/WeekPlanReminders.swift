import Foundation
import Combine
import UserNotifications

/// Erinnerungen 30 Min. vor jeder geplanten Einheit (Teil 10). Die Mitteilung trägt den Vorlagennamen;
/// Antippen öffnet "Workout hinzufügen" mit vorausgewählter Vorlage (`NotificationRouter`).
enum WeekPlanReminders {
    private static let prefix = "hm.weekplan."
    static let templateKey = "template"

    /// Plant alle Erinnerungen des Plans neu. `false`, wenn Mitteilungen nicht erlaubt sind.
    @discardableResult
    static func schedule(_ plan: WeekPlan) async -> Bool {
        let center = UNUserNotificationCenter.current()
        await removeAll()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        for session in plan.activeSessions {
            let fireDate = session.start.addingTimeInterval(-30 * 60)
            guard fireDate > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "\(session.template) in 30 Min."
            content.body = "\(session.startText) · \(session.durationMin) Min – tippe, um direkt mit der Vorlage zu starten."
            content.sound = .default
            content.userInfo = [templateKey: session.template]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: prefix + session.id.uuidString, content: content, trigger: trigger))
        }
        return true
    }

    static func removeAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}

/// Empfängt Antippen auf Mitteilungen und reicht eine darin enthaltene Vorlage an die Oberfläche weiter.
/// Zeigt Mitteilungen auch, während die App offen ist.
final class NotificationRouter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    /// Vorlagenname aus einer angetippten Trainings-Erinnerung (Dashboard öffnet damit "Workout hinzufügen").
    /// Wird nur auf dem Main Thread gesetzt (`MainActor.run`).
    @Published var pendingTemplate: String?

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let template = response.notification.request.content.userInfo[WeekPlanReminders.templateKey] as? String else { return }
        await MainActor.run { self.pendingTemplate = template }
    }
}
