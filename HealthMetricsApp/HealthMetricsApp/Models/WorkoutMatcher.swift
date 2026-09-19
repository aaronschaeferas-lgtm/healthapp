import Foundation

/// Ordnet manuell protokollierte Krafttraining-Einheiten (`WorkoutSessionEntry`) den zeitlich
/// naheliegendsten, von Health automatisch erkannten Workouts (`WorkoutSummary`) zu – geteilte Logik für
/// `DailyOverviewCard` (zeigt beide als eine verknüpfte Zeile statt doppelt) und
/// `TrainingAvatarStore.syncCardioCompletion` (Cardio gilt als erledigt, sobald ein automatisch erkanntes
/// Workout OHNE zugeordnete Krafttraining-Einheit übrig bleibt).
enum WorkoutMatcher {
    /// Maximaler Abstand zwischen manuell eingetragener Einheit und automatisch erkanntem Workout, damit
    /// beide noch als "dasselbe Training" gelten (z.B. Apple Watch erkennt den Beginn, die Sätze werden
    /// aber erst nach dem Training in der App eingetragen).
    static let linkWindow: TimeInterval = 3 * 60 * 60

    struct Result {
        let matched: [(session: WorkoutSessionEntry, activity: WorkoutSummary)]
        let unmatchedSessions: [WorkoutSessionEntry]
        let unmatchedActivities: [WorkoutSummary]
    }

    /// Ordnet jeder Krafttraining-Einheit das zeitlich naheliegendste (noch nicht verwendete) automatisch
    /// erkannte Workout zu.
    static func match(activities: [WorkoutSummary], sessions: [WorkoutSessionEntry]) -> Result {
        var remainingActivities = activities
        var matched: [(session: WorkoutSessionEntry, activity: WorkoutSummary)] = []
        var unmatchedSessions: [WorkoutSessionEntry] = []

        for session in sessions {
            let candidates = remainingActivities.indices.filter {
                abs(remainingActivities[$0].startDate.timeIntervalSince(session.date)) <= linkWindow
            }
            if let bestIndex = candidates.min(by: {
                abs(remainingActivities[$0].startDate.timeIntervalSince(session.date))
                    < abs(remainingActivities[$1].startDate.timeIntervalSince(session.date))
            }) {
                let activity = remainingActivities.remove(at: bestIndex)
                matched.append((session, activity))
            } else {
                unmatchedSessions.append(session)
            }
        }

        return Result(matched: matched, unmatchedSessions: unmatchedSessions, unmatchedActivities: remainingActivities)
    }
}
