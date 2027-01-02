import Foundation

/// Teil 14: Trainings kommen nicht mehr aus Apple/Google Health. Damit die bisherige Historie sichtbar
/// bleibt, werden die zuletzt automatisch erkannten Workouts einmalig als Einheiten mit `source: .import`
/// übernommen (bereits zugeordnete Einheiten behalten ihre Messwerte). Danach findet kein Abgleich mehr
/// statt – `WorkoutMatcher` wird nur noch hier benutzt.
enum TrainingImportMigration {
    private static let doneKey = "hm.training.importMigrated"

    @MainActor
    static func runIfNeeded(store: TrainingAvatarStore, strainHistory: [StrainMetrics]) {
        guard !UserDefaults.standard.bool(forKey: doneKey) else { return }
        // Erst, wenn der Verlauf geladen ist – sonst ginge die Historie verloren.
        guard !strainHistory.isEmpty else { return }
        UserDefaults.standard.set(true, forKey: doneKey)

        let activities = strainHistory.flatMap(\.workouts)
        let result = WorkoutMatcher.match(activities: activities, sessions: store.history)
        var updated: [WorkoutSessionEntry] = []
        for pair in result.matched where pair.session.source != .app {
            var session = pair.session
            session.importedActivity = pair.activity
            if session.endedAt == nil, pair.activity.endDate > pair.activity.startDate {
                let minutes = Int(pair.activity.endDate.timeIntervalSince(pair.activity.startDate) / 60)
                if minutes > 0 { session.durationMinutes = minutes }
            }
            if session.distanceKm == nil { session.distanceKm = pair.activity.totalDistance.map { $0 / 1000 } }
            if session.avgHeartRate == nil { session.avgHeartRate = pair.activity.averageHeartRate }
            if session.activeEnergyKcal == nil { session.activeEnergyKcal = pair.activity.totalEnergyBurned }
            updated.append(session)
        }
        let added = result.unmatchedActivities.map { activity -> WorkoutSessionEntry in
            var entry = WorkoutSessionEntry(
                type: WorkoutType.from(healthActivityName: activity.activityName),
                date: activity.startDate,
                name: activity.activityName,
                durationMinutes: max(0, Int(activity.endDate.timeIntervalSince(activity.startDate) / 60)),
                distanceKm: activity.totalDistance.map { $0 / 1000 },
                avgHeartRate: activity.averageHeartRate,
                countsTowardGoal: false
            )
            entry.source = .import
            entry.importedActivity = activity
            entry.activeEnergyKcal = activity.totalEnergyBurned
            entry.maxHeartRate = activity.maxHeartRate
            return entry
        }
        store.applyImport(updated: updated, added: added)
    }
}
