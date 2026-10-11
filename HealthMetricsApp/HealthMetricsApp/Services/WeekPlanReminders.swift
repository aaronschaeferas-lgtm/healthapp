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
        await schedule([plan])
    }

    /// Mehrere Wochen auf einmal (Teil 19: nach Änderungen an Pausen laufende + kommende Woche neu planen).
    @discardableResult
    static func schedule(_ plans: [WeekPlan]) async -> Bool {
        let center = UNUserNotificationCenter.current()
        await removeAll()
        guard !plans.isEmpty else { return true }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        for session in plans.flatMap(\.activeSessions) {
            let fireDate = session.start.addingTimeInterval(-30 * 60)
            // Teil 19: in einer Pause (Urlaub/Krank) keine Trainings-Erinnerungen – die Einheit bleibt im Plan.
            guard fireDate > Date(), !PauseCenter.suppresses(.training, at: session.start) else { continue }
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
    /// Teil 19: einzelne Sonntage, wenn in den nächsten 4 Wochen eine Pause die Planung aussetzt.
    private static let sundayIDs = (0..<4).map { "hm.weekprompt.sunday.\($0)" }

    static func scheduleSundayPrompt(enabled: Bool, requestPermission: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [sundayID] + sundayIDs)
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
        let sundays = nextSundays(4)
        if sundays.contains(where: { PauseCenter.suppresses(.training, at: $0) }) {
            for (index, sunday) in sundays.enumerated() where !PauseCenter.suppresses(.training, at: sunday) {
                let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: sunday)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: sundayIDs[index], content: content, trigger: trigger))
            }
        } else {
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 18, minute: 0, weekday: 1), repeats: true)
            try? await center.add(UNNotificationRequest(identifier: sundayID, content: content, trigger: trigger))
        }
    }

    /// Die nächsten Sonntage um 18:00.
    private static func nextSundays(_ count: Int) -> [Date] {
        let calendar = Calendar.current
        var result: [Date] = []
        var cursor = Date()
        while result.count < count,
              let next = calendar.nextDate(after: cursor, matching: DateComponents(hour: 18, minute: 0, weekday: 1), matchingPolicy: .nextTime) {
            result.append(next)
            cursor = next
        }
        return result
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
    /// Teil 21: Tab, den eine angetippte Mitteilung öffnet (Training, Ernährung …).
    @Published var pendingTab: RootTab?
    /// Teil 21: erkannte Einheit, deren "Training übernehmen" im Tab Training geöffnet werden soll.
    @Published var pendingDetectedID: String?
    /// Teil 20: Ziel, dessen Detail im Tab Training geöffnet werden soll (Anpassungsvorschlag).
    @Published var pendingGoalID: UUID?
    /// Teil 22: Planer-Mitteilung (Los-Check, Abendroutine, Tagesrückblick) → Heute mit Planer-Sheet.
    @Published var pendingPlanner = false
    /// Teil 22: "Nächste Woche planen" → Heute mit Wochenplanung.
    @Published var pendingWeekPlan = false
    /// Schlüssel in `userInfo` für den Ziel-Tab (Rohwert von `RootTab`).
    static let tabKey = "hm.tab"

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
        // Teil 21: Mitteilungen mit Ziel-Tab (z. B. Intervallfasten → Ernährung).
        let requestID = response.notification.request.identifier
        // Teil 22: Der Planer ist kein Tab mehr – seine Mitteilungen öffnen Heute mit dem Sheet.
        if requestID.hasPrefix("hm.plan.") || requestID == "hm.windDownReminder" {
            await MainActor.run { self.pendingPlanner = true }
            return
        }
        if requestID.hasPrefix("hm.weekprompt.") {
            await MainActor.run { self.pendingWeekPlan = true }
            return
        }
        let tabRaw = userInfo[Self.tabKey] as? String ?? (requestID.hasPrefix("hm.fasting.") ? RootTab.nutrition.rawValue : nil)
        if let tab = tabRaw.flatMap(RootTab.init(rawValue:)) {
            await MainActor.run { self.pendingTab = tab }
        }
        if let goalID = (userInfo[GoalLifecycle.goalIDKey] as? String).flatMap(UUID.init(uuidString:)) {
            await MainActor.run { self.pendingGoalID = goalID }
            return
        }
        guard let template = userInfo[WeekPlanReminders.templateKey] as? String else { return }
        await MainActor.run { self.pendingTemplate = template }
    }
}
