import UserNotifications

/// Stellt die lokale Push-Benachrichtigung, die feuert, sobald `AppDelegate` über den
/// `HKObserverQuery` in `HealthKitManager` neue Schlafdaten aus Health meldet. Braucht keinen
/// eigenen Info.plist-Eintrag (anders als HealthKit/Kamera) – die Berechtigung wird zur Laufzeit
/// über die API angefragt.
enum SleepDataNotificationService {
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func notifyNewSleepData() {
        let content = UNMutableNotificationContent()
        content.title = "Neue Health-Daten"
        content.body = "Deine Schlafdaten wurden aus Health übertragen – öffne die App für dein Update."
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
