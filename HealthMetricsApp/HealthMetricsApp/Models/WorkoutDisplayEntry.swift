import Foundation

/// Ein einzelner Eintrag für die Trainings-Listen (Übersichtskarte, `WorkoutsView`). Seit Teil 14 werden
/// Trainings nur noch in der App aufgezeichnet – die Liste besteht damit ausschließlich aus den Einheiten
/// im Verlauf (`TrainingAvatarStore.history`); früher aus Health übernommene tragen `source: .import`.
struct WorkoutDisplayEntry: Identifiable {
    let id: String
    let date: Date
    let type: WorkoutType
    let title: String
    let durationMinutes: Int
    let distanceKm: Double?
    let avgHeartRate: Double?
    let rpe: Int?
    let exerciseCount: Int
    /// Früher automatisch aus Apple/Google Health übernommen – zeigt das kleine "Import"-Label.
    let isImported: Bool
    let session: WorkoutSessionEntry?
    /// Bei importierten Einheiten das damals erkannte Health-Workout (Zeitraum, kcal, Zonen).
    let activity: WorkoutSummary?
    let countsTowardGoal: Bool

    init(session: WorkoutSessionEntry) {
        id = "session-\(session.id)"
        date = session.importedActivity?.startDate ?? session.date
        type = session.type
        title = session.displayTitle
        durationMinutes = session.durationMinutes
        distanceKm = session.distanceKm
        avgHeartRate = session.avgHeartRate
        rpe = session.rpe
        exerciseCount = session.exercises.count
        isImported = session.isImported
        self.session = session
        activity = session.importedActivity
        countsTowardGoal = session.countsTowardGoal
    }

    static func rows(history: [WorkoutSessionEntry]) -> [WorkoutDisplayEntry] {
        history.map(WorkoutDisplayEntry.init(session:)).sorted { $0.date > $1.date }
    }
}

extension WorkoutDisplayEntry {
    /// Wie `rows(history:)`, aber zwischengespeichert: neu berechnet nur, wenn sich der Verlauf ändert.
    @MainActor
    static func rows(store: TrainingAvatarStore) -> [WorkoutDisplayEntry] {
        WorkoutRowsMemo.shared.rows(store: store)
    }
}

@MainActor
private final class WorkoutRowsMemo {
    static let shared = WorkoutRowsMemo()

    private var storeID: ObjectIdentifier?
    private var revision = -1
    private var cached: [WorkoutDisplayEntry] = []

    func rows(store: TrainingAvatarStore) -> [WorkoutDisplayEntry] {
        if storeID == ObjectIdentifier(store), revision == store.historyRevision { return cached }
        cached = WorkoutDisplayEntry.rows(history: store.history)
        storeID = ObjectIdentifier(store)
        revision = store.historyRevision
        return cached
    }
}
