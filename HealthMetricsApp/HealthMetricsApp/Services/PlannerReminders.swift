import Foundation
import UserNotifications

/// Lokale Erinnerungen des Planers (Routinen-Seite): Los-Check 20 Min. vor Abfahrt (täglich), Abendroutine
/// zur Runterfahr-Zeit und Tagesrückblick 15 Min. danach (jeweils für den laufenden Abend neu geplant, da
/// sich die Zeiten täglich ändern) sowie Wasser alle 2 Std. zwischen 9 und 19 Uhr.
enum PlannerReminders {
    private static let departureID = "hm.plan.departure"
    private static let eveningID = "hm.plan.evening"
    private static let reviewID = "hm.plan.review"
    private static let waterIDs = (0..<6).map { "hm.plan.water.\($0)" }

    /// Plant alle eingeschalteten Erinnerungen neu. `false`, wenn Mitteilungen nicht erlaubt sind.
    @discardableResult
    static func reschedule(routines: PlannerRoutines, windDown: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [departureID, eveningID, reviewID] + waterIDs)
        let anyOn = routines.remindDeparture || routines.remindEvening || routines.remindReview || routines.remindWater
        guard anyOn else { return true }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }

        if routines.remindDeparture {
            let minutes = max(0, routines.departureMinutes - 20)
            await add(center, id: departureID, title: "Los-Check",
                      body: "In 20 Minuten geht's los – hast du alles dabei?",
                      components: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        }
        if routines.remindEvening, windDown > Date() {
            await add(center, id: eveningID, title: "Abendroutine",
                      body: "Zeit runterzufahren – deine Abendroutine wartet.",
                      components: components(of: windDown), repeats: false)
        }
        let reviewTime = windDown.addingTimeInterval(15 * 60)
        if routines.remindReview, reviewTime > Date() {
            await add(center, id: reviewID, title: "Tagesrückblick",
                      body: "Wie war dein Tag? Zwei Minuten für deinen Rückblick.",
                      components: components(of: reviewTime), repeats: false)
        }
        if routines.remindWater {
            for (index, hour) in [9, 11, 13, 15, 17, 19].enumerated() {
                await add(center, id: waterIDs[index], title: "Wasser",
                          body: "Ein Glas Wasser zwischendurch? 💧",
                          components: DateComponents(hour: hour, minute: 0), repeats: true)
            }
        }
        return true
    }

    private static func components(of date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    private static func add(_ center: UNUserNotificationCenter, id: String, title: String, body: String, components: DateComponents, repeats: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
