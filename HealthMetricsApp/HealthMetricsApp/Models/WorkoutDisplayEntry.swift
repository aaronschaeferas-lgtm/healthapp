import Foundation

/// Ein einzelner Eintrag für die Trainings-Listen (Übersichtskarte, `WorkoutsView`): vereint manuell
/// erfasste Einheiten (`WorkoutSessionEntry`) mit automatisch aus Apple Health erkannten Workouts, denen
/// keine manuelle Einheit zeitlich zugeordnet werden konnte (siehe `WorkoutMatcher`) – dieselbe
/// Zusammenführung, die zuvor `DailyOverviewCard` für die (entfernte) Tagesübersicht genutzt hat.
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
    /// Ob diese Einheit (auch) aus Apple Health stammt – zeigt das kleine "Health"-Label in der Zeile.
    let isFromHealth: Bool
    /// `nil` bei reinen Health-Einträgen ohne zugeordnete manuelle Einheit – die lassen sich nicht
    /// löschen, da sie nicht in `TrainingAvatarStore.history` liegen.
    let session: WorkoutSessionEntry?
    /// Der zugeordnete/automatisch erkannte Health-Workout, sofern vorhanden (bei gematchten und reinen
    /// Health-Einträgen) – liefert u.a. die Herzfrequenzzonen-Aufteilung für `WorkoutDetailView` und wird
    /// für `TrainingAvatarStore.promoteHealthActivity` gebraucht.
    let activity: WorkoutSummary?
    /// Ob diese Einheit auf das Wochenziel angerechnet wird. Bei manuellen (auch gematchten) Einheiten der
    /// dort gesetzte Schalter; reine Health-Einträge ohne manuelle Einheit zählen nicht, bis der Nutzer sie
    /// über `WorkoutDetailView` explizit dafür markiert (siehe `TrainingAvatarStore.promoteHealthActivity`).
    let countsTowardGoal: Bool

    static func combined(history: [WorkoutSessionEntry], activities: [WorkoutSummary]) -> [WorkoutDisplayEntry] {
        let result = WorkoutMatcher.match(activities: activities, sessions: history)
        var rows: [WorkoutDisplayEntry] = []

        for pair in result.matched {
            // Zeitpunkt und Dauer vom aufgezeichneten Workout (gemessen statt geschätzt/Speicherzeitpunkt),
            // Titel/Art/Übungen/RPE von der manuellen Einheit – zusammen EINE Einheit.
            let measuredMinutes = Int(pair.activity.endDate.timeIntervalSince(pair.activity.startDate) / 60)
            rows.append(WorkoutDisplayEntry(
                id: "session-\(pair.session.id)", date: pair.activity.startDate, type: pair.session.type,
                title: pair.session.displayTitle,
                durationMinutes: measuredMinutes > 0 ? measuredMinutes : pair.session.durationMinutes,
                distanceKm: pair.session.distanceKm ?? pair.activity.totalDistance.map { $0 / 1000 },
                avgHeartRate: pair.session.avgHeartRate ?? pair.activity.averageHeartRate,
                rpe: pair.session.rpe, exerciseCount: pair.session.exercises.count,
                isFromHealth: true, session: pair.session, activity: pair.activity,
                countsTowardGoal: pair.session.countsTowardGoal
            ))
        }
        for session in result.unmatchedSessions {
            rows.append(WorkoutDisplayEntry(
                id: "session-\(session.id)", date: session.date, type: session.type,
                title: session.displayTitle, durationMinutes: session.durationMinutes,
                distanceKm: session.distanceKm, avgHeartRate: session.avgHeartRate,
                rpe: session.rpe, exerciseCount: session.exercises.count,
                isFromHealth: false, session: session, activity: nil,
                countsTowardGoal: session.countsTowardGoal
            ))
        }
        for activity in result.unmatchedActivities {
            let minutes = max(0, Int(activity.endDate.timeIntervalSince(activity.startDate) / 60))
            rows.append(WorkoutDisplayEntry(
                id: "activity-\(activity.id)", date: activity.startDate,
                type: WorkoutType.from(healthActivityName: activity.activityName),
                title: activity.activityName, durationMinutes: minutes,
                distanceKm: activity.totalDistance.map { $0 / 1000 }, avgHeartRate: activity.averageHeartRate,
                rpe: nil, exerciseCount: 0, isFromHealth: true, session: nil, activity: activity,
                countsTowardGoal: false
            ))
        }
        return rows.sorted { $0.date > $1.date }
    }
}

extension WorkoutDisplayEntry {
    /// Wie `combined(history:activities:)`, aber zwischengespeichert: Der Abgleich von Einheiten und
    /// Health-Workouts läuft sonst bei jedem Neuzeichnen (Startseite, Training, Wochenplanung …) erneut.
    /// Neu berechnet wird nur, wenn sich die Einheiten oder die geladenen Workouts geändert haben.
    @MainActor
    static func combined(store: TrainingAvatarStore, strainHistory: [StrainMetrics]) -> [WorkoutDisplayEntry] {
        WorkoutRowsMemo.shared.rows(store: store, activities: strainHistory.flatMap(\.workouts))
    }
}

@MainActor
private final class WorkoutRowsMemo {
    static let shared = WorkoutRowsMemo()

    private var storeID: ObjectIdentifier?
    private var revision = -1
    private var activityIDs: [UUID] = []
    private var cached: [WorkoutDisplayEntry] = []

    func rows(store: TrainingAvatarStore, activities: [WorkoutSummary]) -> [WorkoutDisplayEntry] {
        let ids = activities.map(\.id)
        if storeID == ObjectIdentifier(store), revision == store.historyRevision, activityIDs == ids {
            return cached
        }
        cached = WorkoutDisplayEntry.combined(history: store.history, activities: activities)
        storeID = ObjectIdentifier(store)
        revision = store.historyRevision
        activityIDs = ids
        return cached
    }
}
