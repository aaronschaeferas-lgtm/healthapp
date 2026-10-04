import Foundation
import Combine
import UserNotifications

/// Erinnerungen 30 Min. vor jeder geplanten Einheit (Teil 10). Die Mitteilung trägt den Vorlagennamen;
/// Antippen startet das Training mit vorausgewählter Vorlage (`NotificationRouter`).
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

    /// Wöchentliche Erinnerung "Nächste Woche planen" (sonntags 18:00, Einstellungen → Mitteilungen).
    /// Ohne `requestPermission` wird nur geplant, wenn Mitteilungen schon erlaubt sind.
    private static let sundayID = "hm.weekprompt.sunday"

    static func scheduleSundayPrompt(enabled: Bool, requestPermission: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [sundayID])
        guard enabled else { return }
        if requestPermission {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
        } else {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        }
        let content = UNMutableNotificationContent()
        content.title = "Nächste Woche planen"
        content.body = "AyriAI hat einen Vorschlag für deine Trainingswoche – in einer Minute geplant."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 18, minute: 0, weekday: 1), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: sundayID, content: content, trigger: trigger))
    }

    static func removeAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}

/// Mitteilungs-Kategorien ergänzen statt ersetzen (`setNotificationCategories` überschreibt sonst alle
/// bisherigen – z. B. "Training noch aktiv?" und die Trainingserkennung, Teil 18).
enum NotificationCategories {
    static func add(_ categories: [UNNotificationCategory], removingPrefix prefix: String? = nil) async {
        let center = UNUserNotificationCenter.current()
        var existing = await center.notificationCategories()
        let ids = Set(categories.map(\.identifier))
        existing = existing.filter { category in
            !ids.contains(category.identifier) && !(prefix.map { category.identifier.hasPrefix($0) } ?? false)
        }
        existing.formUnion(categories)
        center.setNotificationCategories(existing)
    }
}

/// Empfängt Antippen auf Mitteilungen und reicht eine darin enthaltene Vorlage an die Oberfläche weiter.
/// Zeigt Mitteilungen auch, während die App offen ist.
final class NotificationRouter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    /// Vorlagenname aus einer angetippten Trainings-Erinnerung (Dashboard startet damit das Training).
    /// Wird nur auf dem Main Thread gesetzt (`MainActor.run`).
    @Published var pendingTemplate: String?

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let userInfo = response.notification.request.content.userInfo
        // Teil 18: Trainingserkennung (Aufzeichnen ab …, Studio, Verwerfen).
        if response.notification.request.content.categoryIdentifier.hasPrefix(LiveTrainingDetection.categoryPrefix) {
            let category = response.notification.request.content.categoryIdentifier
            let action = response.actionIdentifier
            let payload = userInfo[LiveTrainingDetection.payloadKey] as? String
            let requestID = response.notification.request.identifier
            await MainActor.run {
                LiveTrainingDetection.shared.handle(category: category, action: action, payload: payload, requestID: requestID)
            }
            return
        }
        // Teil 14: "Training noch aktiv?" → beim Antippen öffnen bzw. zur letzten Aktivität beenden.
        if response.notification.request.content.categoryIdentifier == TrainingNotification.forgottenCategory {
            let endAt = (userInfo["endAt"] as? Double).map { Date(timeIntervalSince1970: $0) }
            let endNow = response.actionIdentifier == TrainingNotification.endAtLastActivityAction
            await MainActor.run {
                let controller = ActiveWorkoutController.shared
                if endNow { controller.finish(at: endAt) } else { controller.open() }
            }
            return
        }
        guard let template = userInfo[WeekPlanReminders.templateKey] as? String else { return }
        await MainActor.run { self.pendingTemplate = template }
    }
}
