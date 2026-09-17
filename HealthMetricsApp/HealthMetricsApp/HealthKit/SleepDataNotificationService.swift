import UserNotifications

/// Stellt die lokale Push-Benachrichtigung, die feuert, sobald `AppDelegate` über den
/// `HKObserverQuery` in `HealthKitManager` neue Schlafdaten aus Health meldet. Braucht keinen
/// eigenen Info.plist-Eintrag (anders als HealthKit/Kamera) – die Berechtigung wird zur Laufzeit
/// über die API angefragt.
enum SleepDataNotificationService {
    private static let lastNotifiedDayKey = "sleepNotification.lastNotifiedDay"

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Feuert die Benachrichtigung nur beim ersten Mal an einem Kalendertag – der `HKObserverQuery`
    /// kann morgens mehrfach neue Schlafdaten melden (z.B. wenn die Watch in mehreren Schüben
    /// synchronisiert), das soll aber nicht zu wiederholten Mitteilungen führen. Die Daten selbst
    /// werden trotzdem bei jedem Aufruf neu geladen (siehe `.healthDataDidUpdateInBackground` in
    /// `AppDelegate`) – nur die Mitteilung ist gedrosselt.
    static func notifyNewSleepDataIfNeededToday() {
        let defaults = UserDefaults.standard
        let today = Calendar.current.startOfDay(for: Date())
        if let lastNotified = defaults.object(forKey: lastNotifiedDayKey) as? Date,
           Calendar.current.isDate(lastNotified, inSameDayAs: today) {
            return
        }
        notifyNewSleepData()
        defaults.set(today, forKey: lastNotifiedDayKey)
    }

    private static func notifyNewSleepData() {
        let content = UNMutableNotificationContent()
        content.title = "Neue Health-Daten"
        content.body = "Deine Schlafdaten wurden aus Health übertragen – öffne die App für dein Update."
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
