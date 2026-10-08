import Foundation
import UserNotifications

/// Lokale Erinnerung "Zeit runterzufahren" zur Runterfahr-Zeit aus dem `SleepPlan` – die EINE Abendroutine-
/// Erinnerung (Schalter in Einstellungen, Planer-Abend und Routinen teilen sich `windDownReminder`). Rein lokal – keine Push-Infrastruktur nötig. Wird bei jedem Laden der Daten neu für den
/// laufenden Abend geplant, da sich Bettzeit/Runterfahr-Zeit täglich ändern.
enum BedtimeReminder {
    private static let identifier = "hm.windDownReminder"

    /// Fragt bei Bedarf die Mitteilungs-Berechtigung an und plant die Erinnerung. `false`, wenn der Nutzer
    /// Mitteilungen nicht erlaubt hat.
    @discardableResult
    static func schedule(windDown: Date, bedtime: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        // Teil 19: Krank-Pause → keine Erinnerung (Urlaub/Wochenende behalten die Abendroutine).
        guard windDown > Date(), !PauseCenter.suppresses(.evening, at: windDown) else { return true }

        let content = UNMutableNotificationContent()
        content.title = "Zeit runterzufahren"
        content.body = "Deine Abendroutine wartet – um \(PremiumFormat.time(bedtime)) solltest du im Bett liegen."
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: windDown)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
