import ActivityKit
import Foundation

/// Attribute/Zustand der Live-Aktivität eines laufenden Live-Krafttrainings (siehe
/// `LiveWorkoutActivityController` in der Haupt-App und `LiveWorkoutLiveActivity` in der Widget-Extension).
/// Zeigt die hochzählende Trainingsdauer und – während einer Satzpause – den Pausen-Countdown. Beides
/// wird systemgesteuert über Timer-Texte gerendert und läuft daher auch bei gesperrtem Gerät weiter.
struct LiveWorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Ende der laufenden Satzpause, `nil` außerhalb einer Pause.
        var restEndDate: Date?
        /// Übung der letzten abgehakten Satzes (für "Pause · Beinpresse").
        var exerciseName: String?
    }

    /// Name der Einheit (z.B. "Push"), über die ganze Aktivität konstant.
    var workoutName: String
    /// Trainingsbeginn – Basis der hochzählenden Dauer.
    var startDate: Date
}
