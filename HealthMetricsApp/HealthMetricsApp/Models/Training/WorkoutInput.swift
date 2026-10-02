import Foundation

/// Ein Satz im laufenden Krafttraining (`StrengthLiveView`) – Gewicht/Wiederholungen als Text, so wie
/// getippt bzw. über die Stepper der "Jetzt"-Karte gesetzt. `Codable`, damit das laufende Training
/// (`ActiveWorkout`) jederzeit gesichert werden kann.
struct WorkoutSetInput: Identifiable, Codable, Equatable {
    var id = UUID()
    var kgText: String = ""
    var repsText: String = ""
    var isDone: Bool = false
    /// Satzende (`t1`): Zeitpunkt des Hakens bzw. "Satz fertig".
    var completedAt: Date?
    var isEstimated = false
    /// Satzbeginn (`t0`): Ende der vorigen Pause bzw. Beginn der Übung.
    var startedAt: Date?
    /// Pulsspitze des Satzes (`t0` bis `t1` + 15 s).
    var peak: Int?

    var kg: Double? { Double(kgText.replacingOccurrences(of: ",", with: ".")) }
    var reps: Int? { Int(repsText) }
}

/// Eine Übung im laufenden Krafttraining, mit ihren Sätzen.
struct WorkoutExerciseInput: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var sets: [WorkoutSetInput]
}

/// Früheres Live-Krafttraining (vor Teil 14, Schlüssel `trainingAvatar.liveDraft`) – wird beim ersten Start
/// einmalig in ein `ActiveWorkout` übernommen (siehe `ActiveWorkoutController.restore`).
struct LegacyLiveWorkoutDraft: Codable {
    var startedAt: Date
    var name: String
    var exercises: [WorkoutExerciseInput]
    var rpe: Int
    var note: String
    var countsTowardGoal: Bool
    var templateID: UUID?
    var type: WorkoutType?

    static let key = "trainingAvatar.liveDraft"
}
