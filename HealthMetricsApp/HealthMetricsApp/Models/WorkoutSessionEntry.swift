import Foundation

/// Ein einzelner Satz einer Übung: Gewicht/Wiederholungen sind optional, bis der Satz per
/// Häkchen als abgeschlossen markiert wird (`isDone`) – nur abgeschlossene Sätze zählen für
/// Vergleiche/Historie.
struct SetEntry: Identifiable, Codable {
    var id = UUID()
    var kg: Double?
    var reps: Int?
    var isDone: Bool = false
}

/// Eine Übung innerhalb einer Trainingseinheit, mit ihren einzelnen Sätzen.
struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    let name: String
    var sets: [SetEntry]
}

/// Ein gespeicherter Trainingseintrag (eine abgeschlossene Einheit). Wird dauerhaft persistiert,
/// sowohl für die Tagesübersicht als auch als Referenz für künftige Einheiten derselben Kategorie
/// (Vergleich "besser/schlechter als letztes Mal", Verlaufs-Sparkline, Trainingsentwicklung).
struct WorkoutSessionEntry: Identifiable, Codable {
    var id = UUID()
    let category: WorkoutCategory
    let date: Date
    var exercises: [ExerciseEntry]
    /// Frei vom Nutzer vergebener Name dieser Einheit (z.B. "Brust & Trizeps") statt des neutralen
    /// Slot-Namens ("Workout 1"). `nil` bei älteren, vor dieser Funktion gespeicherten Einträgen –
    /// Aufrufer fallen dann auf `category.label` zurück (siehe `displayTitle`).
    var customTitle: String? = nil

    var displayTitle: String {
        let trimmed = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? category.label : trimmed
    }
}

/// Verdichtete Kennzahl einer Übung innerhalb einer Sitzung, für Vergleiche zwischen Sitzungen:
/// Anzahl abgeschlossener Sätze, die niedrigsten Wiederholungen und das höchste Gewicht darunter
/// (konservative Zusammenfassung – ein Satz mit weniger Wiederholungen zählt als das schwächste Glied).
struct ExerciseSnapshot {
    let sets: Int
    let reps: Int
    let kg: Double

    /// `nil`, wenn keine abgeschlossenen Sätze mit gültigen Wiederholungen vorliegen.
    static func from(_ exercise: ExerciseEntry) -> ExerciseSnapshot? {
        let doneSets = exercise.sets.filter { $0.isDone && ($0.reps ?? 0) > 0 }
        guard !doneSets.isEmpty else { return nil }
        return ExerciseSnapshot(
            sets: doneSets.count,
            reps: doneSets.compactMap(\.reps).min() ?? 0,
            kg: doneSets.compactMap(\.kg).max() ?? 0
        )
    }
}
