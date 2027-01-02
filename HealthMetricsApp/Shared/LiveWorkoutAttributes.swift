import ActivityKit
import Foundation

/// Attribute/Zustand der Live-Aktivität eines laufenden Trainings (siehe `LiveWorkoutActivityController`
/// in der Haupt-App und `LiveWorkoutLiveActivity` in der Widget-Extension). Zeigt die hochzählende
/// Trainingszeit (ohne Pausen), den Puls und je nach Art Distanz bzw. aktuelle Übung und Satz – und
/// während einer Satzpause den Pausen-Countdown. Die Zeiten laufen systemgesteuert über Timer-Texte und
/// daher auch bei gesperrtem Gerät weiter.
struct LiveWorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Ende der laufenden Satzpause, `nil` außerhalb einer Pause.
        var restEndDate: Date?
        /// Übung des letzten abgehakten Satzes (für "Pause · Beinpresse").
        var exerciseName: String?
        /// Teil 14: aktueller Puls.
        var heartRate: Int?
        /// Teil 14: "4,12 km" bzw. "Latzug · Satz 2 von 3".
        var detail: String?
        /// Teil 14: Start minus Pausen – Basis der hochzählenden aktiven Zeit.
        var timerStart: Date?
        /// Teil 14: Training pausiert – feste aktive Zeit in Sekunden statt laufender Uhr.
        var pausedSeconds: Double?
    }

    /// Name der Einheit (z.B. "Push"), über die ganze Aktivität konstant.
    var workoutName: String
    /// Trainingsbeginn – Basis der hochzählenden Dauer.
    var startDate: Date
}
