import ActivityKit
import Foundation

/// Startet/aktualisiert/beendet die Live-Aktivität eines laufenden Live-Krafttrainings (siehe
/// `LiveWorkoutAttributes`/`LiveWorkoutLiveActivity`). Ersetzt während eines Live-Trainings die reine
/// Pausen-Aktivität (`RestTimerActivityController`): Die Satzpausen laufen dann als Zustand dieser einen
/// Aktivität mit, statt eine zweite zu öffnen.
@MainActor
final class LiveWorkoutActivityController {
    static let shared = LiveWorkoutActivityController()
    private init() {}

    private var activity: Activity<LiveWorkoutAttributes>?

    /// Startet die Aktivität – oder übernimmt eine bereits laufende (z.B. nach einem App-Neustart mitten im
    /// Training, dann existiert sie systemseitig noch).
    func start(workoutName: String, startDate: Date) {
        if let existing = Activity<LiveWorkoutAttributes>.activities.first(where: { $0.attributes.startDate == startDate }) {
            activity = existing
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        endAll()
        let attributes = LiveWorkoutAttributes(workoutName: workoutName, startDate: startDate)
        let state = LiveWorkoutAttributes.ContentState(restEndDate: nil, exerciseName: nil)
        do {
            activity = try Activity.request(attributes: attributes, content: .init(state: state, staleDate: nil))
        } catch {
            // Reines Komfort-Feature – ein Fehlschlag darf das Training nicht stören.
            activity = nil
        }
    }

    func updateRest(endDate: Date?, exerciseName: String?) {
        guard let activity else { return }
        let state = LiveWorkoutAttributes.ContentState(restEndDate: endDate, exerciseName: exerciseName)
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }

    func endAll() {
        activity = nil
        for running in Activity<LiveWorkoutAttributes>.activities {
            Task { await running.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
