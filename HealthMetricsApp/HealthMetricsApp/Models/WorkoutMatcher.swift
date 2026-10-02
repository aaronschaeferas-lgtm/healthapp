import Foundation

/// Ordnet manuell protokollierte Trainingseinheiten (`WorkoutSessionEntry`) den von Health automatisch
/// erkannten Workouts (`WorkoutSummary`) zu. Seit Teil 14 nur noch für die einmalige Übernahme der alten
/// Historie (`TrainingImportMigration`) – neue Trainings werden ausschließlich in der App aufgezeichnet.
///
/// Früher galt nur "Start liegt höchstens 3 h auseinander". Das hat oft nicht gereicht: Eine Einheit wird
/// gern erst abends oder nach dem Duschen eingetragen, das Datum der manuellen Einheit war dann die
/// Speicherzeit, und das Uhr-Workout lag außerhalb des Fensters – beide erschienen getrennt. Jetzt drei
/// Stufen, von eindeutig bis plausibel; global werden immer zuerst die eindeutigsten Paare vergeben:
/// 1. **Überlappung**: Die in der App live abgehakten Sätze (`SetEntry.completedAt`) liegen innerhalb des
///    aufgezeichneten Workouts (± 10 min) – praktisch sicher dasselbe Training.
/// 2. **Zeitfenster**: Beginn/Ende des Workouts liegen höchstens 3 h vom Zeitpunkt der Einheit entfernt.
/// 3. **Gleicher Tag + passende Art**: am selben Kalendertag, und die Trainingsart passt zusammen (Kraft ↔
///    Krafttraining, Cardio ↔ Cardio; ein Workout ohne erkennbare Art passt zu allem).
enum WorkoutMatcher {
    static let linkWindow: TimeInterval = 3 * 60 * 60
    /// Toleranz um das aufgezeichnete Workout herum für Stufe 1 (Aufwärmen vor dem Start, Nachzügler-Satz).
    static let overlapTolerance: TimeInterval = 10 * 60

    struct Result {
        let matched: [(session: WorkoutSessionEntry, activity: WorkoutSummary)]
        let unmatchedSessions: [WorkoutSessionEntry]
        let unmatchedActivities: [WorkoutSummary]
    }

    private struct Candidate {
        let sessionIndex: Int
        let activityIndex: Int
        let tier: Int
        let distance: TimeInterval
    }

    static func match(activities: [WorkoutSummary], sessions: [WorkoutSessionEntry], calendar: Calendar = .current) -> Result {
        var candidates: [Candidate] = []
        for (sessionIndex, session) in sessions.enumerated() {
            for (activityIndex, activity) in activities.enumerated() {
                if let candidate = candidate(session: session, sessionIndex: sessionIndex, activity: activity, activityIndex: activityIndex, calendar: calendar) {
                    candidates.append(candidate)
                }
            }
        }
        candidates.sort { ($0.tier, $0.distance) < ($1.tier, $1.distance) }

        var usedSessions = Set<Int>()
        var usedActivities = Set<Int>()
        var pairs: [(sessionIndex: Int, activityIndex: Int)] = []
        for candidate in candidates where !usedSessions.contains(candidate.sessionIndex) && !usedActivities.contains(candidate.activityIndex) {
            usedSessions.insert(candidate.sessionIndex)
            usedActivities.insert(candidate.activityIndex)
            pairs.append((candidate.sessionIndex, candidate.activityIndex))
        }

        return Result(
            matched: pairs.map { (sessions[$0.sessionIndex], activities[$0.activityIndex]) },
            unmatchedSessions: sessions.indices.filter { !usedSessions.contains($0) }.map { sessions[$0] },
            unmatchedActivities: activities.indices.filter { !usedActivities.contains($0) }.map { activities[$0] }
        )
    }

    private static func candidate(session: WorkoutSessionEntry, sessionIndex: Int, activity: WorkoutSummary, activityIndex: Int, calendar: Calendar) -> Candidate? {
        let distance = min(abs(activity.startDate.timeIntervalSince(session.date)), abs(activity.endDate.timeIntervalSince(session.date)))

        let setTimes = session.exercises.flatMap(\.sets).compactMap(\.completedAt)
        if let first = setTimes.min(), let last = setTimes.max(),
           first >= activity.startDate.addingTimeInterval(-overlapTolerance),
           last <= activity.endDate.addingTimeInterval(overlapTolerance) {
            return Candidate(sessionIndex: sessionIndex, activityIndex: activityIndex, tier: 0, distance: distance)
        }
        if distance <= linkWindow {
            return Candidate(sessionIndex: sessionIndex, activityIndex: activityIndex, tier: 1, distance: distance)
        }
        if calendar.isDate(session.date, inSameDayAs: activity.startDate), isCompatible(session.type, activityName: activity.activityName) {
            return Candidate(sessionIndex: sessionIndex, activityIndex: activityIndex, tier: 2, distance: distance)
        }
        return nil
    }

    private static func isCompatible(_ type: WorkoutType, activityName: String) -> Bool {
        let activityType = WorkoutType.from(healthActivityName: activityName)
        return activityType == .sonst || type == .sonst || activityType.group == type.group
    }
}
