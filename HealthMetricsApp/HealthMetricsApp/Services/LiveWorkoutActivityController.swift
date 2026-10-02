import ActivityKit
import Foundation

/// Startet/aktualisiert/beendet die Live-Aktivität eines laufenden Trainings (siehe
/// `LiveWorkoutAttributes`/`LiveWorkoutLiveActivity`). Ersetzt während eines Krafttrainings die reine
/// Pausen-Aktivität (`RestTimerActivityController`): Die Satzpausen laufen dann als Zustand dieser einen
/// Aktivität mit, statt eine zweite zu öffnen.
@MainActor
final class LiveWorkoutActivityController {
    static let shared = LiveWorkoutActivityController()
    private init() {}

    private var activity: Activity<LiveWorkoutAttributes>?
    private var lastState: LiveWorkoutAttributes.ContentState?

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
        let state = LiveWorkoutAttributes.ContentState(timerStart: startDate)
        do {
            activity = try Activity.request(attributes: attributes, content: .init(state: state, staleDate: nil))
            lastState = state
        } catch {
            // Reines Komfort-Feature – ein Fehlschlag darf das Training nicht stören.
            activity = nil
        }
    }

    /// Neuer Zustand – nur, wenn sich etwas geändert hat.
    func update(_ state: LiveWorkoutAttributes.ContentState) {
        guard let activity, state != lastState else { return }
        lastState = state
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }

    func endAll() {
        activity = nil
        lastState = nil
        for running in Activity<LiveWorkoutAttributes>.activities {
            Task { await running.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
