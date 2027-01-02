import ActivityKit
import Foundation

/// Startet/aktualisiert/beendet die Live-Aktivität des Pausentimers (früher außerhalb eines Live-Trainings; seit Teil 14 laufen Pausen in `LiveWorkoutActivityController`). Die
/// Aktivität selbst zeigt den Countdown über `Text(timerInterval:)`/`ProgressView(timerInterval:)`
/// systemgesteuert an (siehe `RestTimerLiveActivity` in der Widget-Extension) – sie läuft dadurch
/// unabhängig vom App-Prozess weiter, wenn die App minimiert oder das Gerät gesperrt wird, ohne dafür
/// Push-Updates (und damit die auf einem kostenlosen Account nicht verfügbare Push-Notifications-
/// Capability) zu benötigen.
@MainActor
final class RestTimerActivityController {
    static let shared = RestTimerActivityController()
    private init() {}

    private var activity: Activity<RestTimerAttributes>?

    func start(categoryLabel: String, exerciseName: String, endDate: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end() // Es soll immer nur eine Pausen-Aktivität gleichzeitig laufen.

        let attributes = RestTimerAttributes(categoryLabel: categoryLabel)
        let state = RestTimerAttributes.ContentState(exerciseName: exerciseName, endDate: endDate)
        do {
            activity = try Activity.request(attributes: attributes, content: .init(state: state, staleDate: nil))
        } catch {
            // Live-Aktivität ist ein reines Komfort-Feature (z.B. vom Nutzer in den Einstellungen
            // deaktiviert) – ein Fehlschlag darf den Trainingsablauf nicht stören.
            activity = nil
        }
    }

    func update(exerciseName: String, endDate: Date) {
        guard let activity else { return }
        let state = RestTimerAttributes.ContentState(exerciseName: exerciseName, endDate: endDate)
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }

    func end() {
        guard let activity else { return }
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
        self.activity = nil
    }
}
