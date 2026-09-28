import Foundation

/// Eine wiederverwendbare Trainings-Vorlage ("Meine Vorlagen" in `WorkoutsView`/"Aus Vorlage starten" in
/// `WorkoutEntryView`) – startet ein neues Workout mit vorausgefüllter Art, Name und (bei Krafttraining)
/// Übungsliste, statt jede Woche alles neu zusammenzustellen.
struct WorkoutTemplate: Identifiable, Codable {
    var id = UUID()
    var name: String
    var type: WorkoutType
    var exerciseNames: [String]
    /// Zeitpunkt der letzten Nutzung dieser Vorlage, für "Zuletzt: …" in `WorkoutsView`. `nil`, wenn noch
    /// nie verwendet.
    var lastUsedAt: Date?
}
