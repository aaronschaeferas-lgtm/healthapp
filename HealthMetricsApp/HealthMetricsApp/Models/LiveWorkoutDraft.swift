import Foundation

/// Ein Satz im Eintragsformular (`WorkoutEntryView`) – Gewicht/Wiederholungen als Text, so wie getippt.
/// `Codable`, damit ein laufendes Live-Training (`LiveWorkoutDraft`) jederzeit gesichert werden kann.
struct WorkoutSetInput: Identifiable, Codable, Equatable {
    var id = UUID()
    var kgText: String = ""
    var repsText: String = ""
    var isDone: Bool = false
    var completedAt: Date?
    var isEstimated = false
}

/// Eine Übung im Eintragsformular, mit ihren Sätzen.
struct WorkoutExerciseInput: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var sets: [WorkoutSetInput]
}

/// Ein gerade laufendes Live-Training – Kraft oder Cardio (gestartet über "… live starten" in `WorkoutEntryView`).
/// Wird bei jeder Änderung im `TrainingAvatarStore` gesichert – so geht nichts verloren, wenn die App
/// zwischendurch geschlossen, vom System beendet oder das Formular minimiert wird. Die Übersichtskarte
/// zeigt dann "Training fortsetzen" statt "Workout hinzufügen".
struct LiveWorkoutDraft: Codable {
    var startedAt: Date
    var name: String
    var exercises: [WorkoutExerciseInput]
    var rpe: Int
    var note: String
    var countsTowardGoal: Bool
    var templateID: UUID?
    /// Art der Einheit – fehlt bei älteren Entwürfen (dann Krafttraining).
    var type: WorkoutType?
    /// Live-Cardio: bisher eingetragene Distanz.
    var distanceText: String?
}

/// Stand der Übertragung einer live aufgezeichneten Einheit nach Apple Health. Auf ausdrücklichen Wunsch
/// wird ein Workout nur VOLLSTÄNDIG geschrieben, also mit lückenlosem Pulsverlauf – der kommt erst mit
/// Verzögerung von der Uhr über Google Health. Bis dahin bleibt die Einheit `pending` und wird bei jedem
/// Laden erneut geprüft (siehe `DashboardViewModel.exportPendingLiveWorkouts`).
enum HealthExportState: Codable, Equatable {
    /// Wartet auf vollständige Pulsdaten.
    case pending
    /// Als Workout (mit Puls und kcal) in Apple Health gespeichert.
    case exported
    /// Für denselben Zeitraum gibt es schon ein Workout in Apple Health (z.B. von der Uhr) – nicht doppelt schreiben.
    case alreadyInHealth
    /// Auch nach 72 Stunden kein lückenloser Pulsverlauf – bewusst NICHT übertragen.
    case incomplete

    var label: String {
        switch self {
        case .pending: return "Wartet auf Pulsdaten deiner Uhr, danach wird das Training übertragen."
        case .exported: return "Mit Pulsverlauf und Kalorien übertragen."
        case .alreadyInHealth: return "Für diesen Zeitraum gibt es dort schon ein Workout – nicht doppelt übertragen."
        case .incomplete: return "Pulsdaten blieben lückenhaft – daher nicht übertragen."
        }
    }
}
