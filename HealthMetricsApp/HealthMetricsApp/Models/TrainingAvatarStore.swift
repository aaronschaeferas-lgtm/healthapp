import Foundation

/// Hält den Erledigt-Status der vier Trainingskategorien für die laufende Kalenderwoche (geschlüsselt
/// nach ISO-Kalenderwoche, damit jede neue Woche automatisch mit leerem Status startet) sowie eine
/// dauerhafte, wochenübergreifende Historie eingetragener Trainingseinheiten – beides in UserDefaults
/// persistiert (JSON für die Historie).
@MainActor
final class TrainingAvatarStore: ObservableObject {
    @Published private(set) var completed: Set<WorkoutCategory>
    @Published private(set) var history: [WorkoutSessionEntry]

    private let defaults: UserDefaults
    private let weekKey: String
    private static let historyKey = "trainingAvatar.history"

    init(defaults: UserDefaults = .standard, referenceDate: Date = Date(), calendar: Calendar = .current) {
        self.defaults = defaults
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: referenceDate)
        self.weekKey = "trainingAvatar.completed.\(components.yearForWeekOfYear ?? 0)-W\(components.weekOfYear ?? 0)"

        let storedRawValues = defaults.stringArray(forKey: weekKey) ?? []
        self.completed = Set(storedRawValues.compactMap(WorkoutCategory.init(rawValue:)))

        if let historyData = defaults.data(forKey: Self.historyKey),
           let decodedHistory = try? JSONDecoder().decode([WorkoutSessionEntry].self, from: historyData) {
            self.history = decodedHistory
        } else {
            self.history = []
        }
    }

    var allDone: Bool { completed.count == WorkoutCategory.allCases.count }

    func isDone(_ category: WorkoutCategory) -> Bool {
        completed.contains(category)
    }

    /// Cardio lässt sich nicht mehr manuell antippen – stattdessen wird bei jedem Laden/Aktualisieren der
    /// Health-Daten neu ausgewertet (siehe `DashboardView`), ob diese Woche ein automatisch erkanntes
    /// Workout vorliegt, dem keine manuell protokollierte Krafttraining-Einheit zeitlich zugeordnet werden
    /// konnte (siehe `WorkoutMatcher`). Nur dann gilt Cardio als erledigt.
    func syncCardioCompletion(strainHistory: [StrainMetrics]) {
        let calendar = Calendar.current
        let now = Date()
        let isThisWeek: (Date) -> Bool = {
            calendar.isDate($0, equalTo: now, toGranularity: .weekOfYear)
                && calendar.isDate($0, equalTo: now, toGranularity: .yearForWeekOfYear)
        }

        let thisWeekActivities = strainHistory.filter { isThisWeek($0.date) }.flatMap(\.workouts)
        let thisWeekSessions = history.filter { isThisWeek($0.date) }
        let hasUnmatchedActivity = !WorkoutMatcher.match(activities: thisWeekActivities, sessions: thisWeekSessions).unmatchedActivities.isEmpty

        if hasUnmatchedActivity, !completed.contains(.cardio) {
            completed.insert(.cardio)
            persistCompleted()
        } else if !hasUnmatchedActivity, completed.contains(.cardio) {
            completed.remove(.cardio)
            persistCompleted()
        }
    }

    /// Für Push/Pull/Beine+Bauch: markiert den Slot als erledigt und speichert die im Sheet
    /// eingetragenen Übungswerte dauerhaft als neuen Historien-Eintrag, inkl. frei vergebenem Namen.
    func logSession(category: WorkoutCategory, customTitle: String?, exercises: [ExerciseEntry]) {
        completed.insert(category)
        persistCompleted()

        history.insert(WorkoutSessionEntry(category: category, date: Date(), exercises: exercises, customTitle: customTitle), at: 0)
        persistHistory()
    }

    /// Entfernt einen Historien-Eintrag (z.B. aus der Tagesübersicht). War es der letzte Eintrag dieser
    /// Kategorie in der jeweiligen Woche, wird deren Erledigt-Status für diese Woche wieder zurückgesetzt.
    func deleteSession(_ entry: WorkoutSessionEntry) {
        history.removeAll { $0.id == entry.id }
        persistHistory()

        let calendar = Calendar.current
        let stillHasEntryThisWeek = history.contains { session in
            session.category == entry.category
                && calendar.isDate(session.date, equalTo: entry.date, toGranularity: .weekOfYear)
                && calendar.isDate(session.date, equalTo: entry.date, toGranularity: .yearForWeekOfYear)
        }
        if !stillHasEntryThisWeek {
            completed.remove(entry.category)
            persistCompleted()
        }
    }

    /// Bisherige Sitzungen dieser Kategorie, neueste zuerst. `excluding` lässt eine bestimmte Sitzung
    /// (z.B. die gerade in der Tagesübersicht angezeigte) aus dem Ergebnis heraus.
    func pastSessions(for category: WorkoutCategory, excluding: UUID? = nil, limit: Int = 20) -> [WorkoutSessionEntry] {
        history
            .filter { $0.category == category && $0.id != excluding }
            .sorted { $0.date > $1.date }
            .prefix(limit)
            .map { $0 }
    }

    /// Letzter bekannter Snapshot einer Übung aus vergangenen Sitzungen dieser Kategorie (neueste zuerst
    /// durchsucht, bis eine Sitzung mit mindestens einem abgeschlossenen Satz dieser Übung gefunden wird).
    func lastSnapshot(forExercise name: String, category: WorkoutCategory, excluding: UUID? = nil) -> ExerciseSnapshot? {
        for session in pastSessions(for: category, excluding: excluding) {
            if let exercise = session.exercises.first(where: { $0.name == name }),
               let snapshot = ExerciseSnapshot.from(exercise) {
                return snapshot
            }
        }
        return nil
    }

    private func persistCompleted() {
        defaults.set(completed.map(\.rawValue), forKey: weekKey)
    }

    private func persistHistory() {
        if let encoded = try? JSONEncoder().encode(history) {
            defaults.set(encoded, forKey: Self.historyKey)
        }
    }
}
