import Foundation

/// Hält den Erledigt-Status der vier Trainingskategorien für die laufende Kalenderwoche und
/// persistiert ihn in UserDefaults – geschlüsselt nach ISO-Kalenderwoche (yearForWeekOfYear +
/// weekOfYear, korrekt auch über Jahresgrenzen hinweg), damit jede neue Woche automatisch mit
/// leerem Status startet, ohne eigene Reset-Logik.
@MainActor
final class TrainingAvatarStore: ObservableObject {
    @Published private(set) var completed: Set<WorkoutCategory>

    private let defaults: UserDefaults
    private let weekKey: String

    init(defaults: UserDefaults = .standard, referenceDate: Date = Date(), calendar: Calendar = .current) {
        self.defaults = defaults
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: referenceDate)
        self.weekKey = "trainingAvatar.completed.\(components.yearForWeekOfYear ?? 0)-W\(components.weekOfYear ?? 0)"

        let storedRawValues = defaults.stringArray(forKey: weekKey) ?? []
        self.completed = Set(storedRawValues.compactMap(WorkoutCategory.init(rawValue:)))
    }

    var allDone: Bool { completed.count == WorkoutCategory.allCases.count }

    func isDone(_ category: WorkoutCategory) -> Bool {
        completed.contains(category)
    }

    func toggle(_ category: WorkoutCategory) {
        if completed.contains(category) {
            completed.remove(category)
        } else {
            completed.insert(category)
        }
        defaults.set(completed.map(\.rawValue), forKey: weekKey)
    }
}
