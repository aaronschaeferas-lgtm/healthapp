import Foundation

/// Teil 22 · Tagesplan je Kalendertag (`hm.days`, Schlüssel "yyyy-MM-dd"): ob der Tag über "Tag planen"
/// geplant wurde. Die bestehenden Planer-Daten (Top 3, Routinen, Journal) bleiben in `PlannerStore`.
/// Neue Felder kommen als Optionals dazu, damit ältere Einträge lesbar bleiben.
struct DayPlan: Codable, Equatable {
    var planned = false
    var plannedAt: Date?
}

@MainActor
final class DayPlanStore: ObservableObject {
    static let shared = DayPlanStore()
    nonisolated static let storageKey = "hm.days"
    /// Ältere Tage werden beim Speichern entfernt.
    private static let keepDays = 60

    @Published private(set) var days: [String: DayPlan]

    private init() {
        days = UserDefaults.standard.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([String: DayPlan].self, from: $0) } ?? [:]
    }

    func plan(for date: Date) -> DayPlan {
        days[CheckInDay.key(date)] ?? DayPlan()
    }

    func update(_ date: Date = Date(), _ change: (inout DayPlan) -> Void) {
        let key = CheckInDay.key(date)
        var plan = days[key] ?? DayPlan()
        change(&plan)
        var list = days
        list[key] = plan
        if let cutoff = Calendar.current.date(byAdding: .day, value: -Self.keepDays, to: date) {
            let oldest = CheckInDay.key(cutoff)
            list = list.filter { $0.key >= oldest }
        }
        days = list
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
