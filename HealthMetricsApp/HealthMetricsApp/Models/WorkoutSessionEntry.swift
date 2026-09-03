import Foundation

/// Eingetragenes Gewicht/Wiederholungen zu einer einzelnen Übung – beide optional, da im Sheet
/// nichts eingegeben werden muss, um eine Einheit als erledigt zu markieren.
struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    let name: String
    let weightKg: Double?
    let reps: Int?
}

/// Ein gespeicherter Trainingseintrag (eine "Speichern"-Aktion im Übungs-Sheet). Wird dauerhaft
/// persistiert, damit eine künftige Historien-Ansicht vergangene Einheiten anzeigen kann – die
/// History-UI selbst ist nicht Teil dieses Schritts.
struct WorkoutSessionEntry: Identifiable, Codable {
    var id = UUID()
    let category: WorkoutCategory
    let date: Date
    let exercises: [ExerciseEntry]
}
