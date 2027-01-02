import Foundation
import UserNotifications

/// Teil 16 · Intervallfasten (optional, standardmäßig aus): Plan 16:8, 18:6 oder eigener, Essensfenster ab
/// einer Uhrzeit, Fasten-Timer mit Start/Stopp und Erinnerung zum Ende des Essensfensters.
struct FastingSettings: Codable, Equatable {
    var enabled = false
    /// Fastenstunden (Essensfenster = 24 − Fasten).
    var fastHours = 16
    /// Beginn des Essensfensters in Minuten seit Mitternacht.
    var windowStartMinutes = 12 * 60
    var remind = true
    /// Laufendes Fasten seit.
    var fastStart: Date?
    /// Zuletzt abgeschlossenes Fasten (Dauer in Stunden).
    var lastFastHours: Double?

    var eatHours: Int { max(1, 24 - fastHours) }
    var windowEndMinutes: Int { (windowStartMinutes + eatHours * 60) % 1440 }
    var planTitle: String { "\(fastHours):\(eatHours)" }

    /// Liegt `date` im Essensfenster?
    func isInWindow(_ date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let start = windowStartMinutes
        let end = start + eatHours * 60
        if end <= 1440 { return minutes >= start && minutes < end }
        return minutes >= start || minutes < end - 1440
    }

    /// Nächstes Ende des Essensfensters ab `date`.
    func windowEnd(after date: Date, calendar: Calendar = .current) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        var end = startOfDay.addingTimeInterval(Double(windowEndMinutes) * 60)
        if end <= date { end = end.addingTimeInterval(86_400) }
        return end
    }
}

@MainActor
final class FastingStore: ObservableObject {
    static let shared = FastingStore()

    @Published var settings: FastingSettings {
        didSet {
            guard settings != oldValue else { return }
            if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: Self.key) }
            if settings.enabled != oldValue.enabled || settings.remind != oldValue.remind
                || settings.windowStartMinutes != oldValue.windowStartMinutes || settings.fastHours != oldValue.fastHours {
                Task { await Self.scheduleReminder(settings) }
            }
        }
    }

    private static let key = "hm.nutrition.fasting"
    private static let reminderID = "hm.fasting.windowEnd"

    private init() {
        let stored = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(FastingSettings.self, from: $0) }
        _settings = Published(initialValue: stored ?? FastingSettings())
    }

    func start(at date: Date = Date()) {
        settings.fastStart = date
    }

    func stop(at date: Date = Date()) {
        guard let start = settings.fastStart else { return }
        settings.lastFastHours = date.timeIntervalSince(start) / 3600
        settings.fastStart = nil
    }

    /// Tägliche Erinnerung zum Ende des Essensfensters (nur wenn aktiv und gewünscht).
    private static func scheduleReminder(_ settings: FastingSettings) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminderID])
        guard settings.enabled, settings.remind else { return }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Dein Essensfenster endet"
        content.body = "Zeit für dein \(settings.planTitle)-Fasten – starte den Timer in Ernährung."
        content.sound = .default
        // Teil 21: Antippen öffnet den Tab "Ernährung".
        content.userInfo = [NotificationRouter.tabKey: RootTab.nutrition.rawValue]
        var components = DateComponents()
        components.hour = settings.windowEndMinutes / 60
        components.minute = settings.windowEndMinutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger))
    }
}
