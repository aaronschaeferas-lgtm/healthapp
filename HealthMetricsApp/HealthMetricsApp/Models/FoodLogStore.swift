import Foundation

/// Hält die geloggten Mahlzeiten-Positionen (siehe `FoodEntry`) dauerhaft in UserDefaults (JSON) –
/// gleiches Muster wie `TrainingAvatarStore.history`. Nur begrenzt rückwirkend aufbewahrt (90 Tage), da
/// die Karte nur "heute" und die "Favoriten" (häufigste Positionen) braucht.
@MainActor
final class FoodLogStore: ObservableObject {
    @Published private(set) var entries: [FoodEntry]

    private let defaults: UserDefaults
    private static let key = "foodLog.entries"
    private static let retentionDays = 90

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([FoodEntry].self, from: data) {
            self.entries = decoded
        } else {
            self.entries = []
        }
    }

    func entries(for day: Date, calendar: Calendar = .current) -> [FoodEntry] {
        entries.filter { calendar.isDate($0.day, inSameDayAs: day) }
    }

    func entries(for day: Date, mealType: FoodEntry.MealType, calendar: Calendar = .current) -> [FoodEntry] {
        entries(for: day, calendar: calendar).filter { $0.mealType == mealType }
    }

    @discardableResult
    func add(name: String, kcal: Double, proteinG: Double, carbsG: Double, fatG: Double, mealType: FoodEntry.MealType, day: Date = Date()) -> FoodEntry {
        let entry = FoodEntry(
            name: name, kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG,
            mealType: mealType, day: Calendar.current.startOfDay(for: day)
        )
        entries.append(entry)
        persist()
        return entry
    }

    func delete(_ entry: FoodEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    /// Die häufigsten distinkten Positionen (nach Name) der letzten 90 Tage, für "Schnell hinzufügen" –
    /// je Name die zuletzt geloggten Nährwerte (falls sich diese über die Zeit leicht unterschieden).
    func favorites(limit: Int = 6) -> [FoodEntry] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retentionDays, to: Date()) ?? .distantPast
        let recent = entries.filter { $0.loggedAt >= cutoff }
        var latestByName: [String: FoodEntry] = [:]
        var countByName: [String: Int] = [:]
        for entry in recent {
            countByName[entry.name, default: 0] += 1
            if let existing = latestByName[entry.name], existing.loggedAt > entry.loggedAt { continue }
            latestByName[entry.name] = entry
        }
        return countByName
            .sorted { $0.value > $1.value }
            .compactMap { latestByName[$0.key] }
            .prefix(limit)
            .map { $0 }
    }

    private func persist() {
        // Alte Einträge beim Speichern verwerfen statt bei jedem Lesezugriff neu zu filtern.
        let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retentionDays, to: Date()) ?? .distantPast
        entries.removeAll { $0.day < cutoff }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
