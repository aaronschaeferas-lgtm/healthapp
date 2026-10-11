import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
#endif

/// Teil 22 · Wecker aus "Morgen vorbereiten" (Tag abschließen) – nur, wenn der Schalter an ist. Ab iOS 26 ein
/// echter Wecker über AlarmKit (klingelt auch im Stumm- und Fokusmodus), davor eine zeitkritische Mitteilung
/// zur Weckzeit. Es gibt höchstens einen: ein neuer ersetzt den alten.
@MainActor
enum WakeAlarm {
    private static let alarmIDKey = "hm.wakeAlarm.id"
    private static let notificationID = "hm.wakeAlarm"

    /// Echter Wecker (AlarmKit) – sonst nur eine Mitteilung.
    static var isSystemAlarm: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    /// Fragt einmal nach der Erlaubnis (Wecker bzw. Mitteilungen) – `false`, wenn abgelehnt.
    static func requestAccess() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let manager = AlarmManager.shared
            switch manager.authorizationState {
            case .authorized:
                return true
            case .denied:
                return false
            default:
                let state = (try? await manager.requestAuthorization()) ?? .denied
                return state == .authorized
            }
        }
        #endif
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Stellt den Wecker (ersetzt einen früher gestellten). `false`, wenn es nicht geklappt hat.
    @discardableResult
    static func schedule(at date: Date, reason: String?) async -> Bool {
        cancel()
        guard date > Date(), await requestAccess() else { return false }
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            return await scheduleSystemAlarm(at: date)
        }
        #endif
        let content = UNMutableNotificationContent()
        content.title = "Guten Morgen"
        content.body = reason.map { "Zeit aufzustehen – \($0)." } ?? "Zeit aufzustehen."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        do {
            try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    /// Gestellten Wecker entfernen (Schalter aus).
    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *),
           let stored = UserDefaults.standard.string(forKey: alarmIDKey),
           let id = UUID(uuidString: stored) {
            try? AlarmManager.shared.cancel(id: id)
        }
        #endif
        UserDefaults.standard.removeObject(forKey: alarmIDKey)
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private static func scheduleSystemAlarm(at date: Date) async -> Bool {
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "Guten Morgen")
        } else {
            alert = AlarmPresentation.Alert(
                title: "Guten Morgen",
                stopButton: AlarmButton(text: "Aus", textColor: .white, systemImageName: "alarm")
            )
        }
        let attributes = AlarmAttributes<WakeAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            tintColor: AppPalette.accentCoral
        )
        let configuration = AlarmManager.AlarmConfiguration<WakeAlarmMetadata>.alarm(
            schedule: .fixed(date),
            attributes: attributes
        )
        let id = UUID()
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
            UserDefaults.standard.set(id.uuidString, forKey: alarmIDKey)
            return true
        } catch {
            return false
        }
    }
    #endif
}

#if canImport(AlarmKit)
/// Der Wecker braucht keine Zusatzdaten.
@available(iOS 26.0, *)
struct WakeAlarmMetadata: AlarmMetadata {}
#endif
