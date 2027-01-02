import Foundation

/// Ein einzelner Satz einer Übung: Gewicht/Wiederholungen sind optional, bis der Satz per
/// Häkchen als abgeschlossen markiert wird (`isDone`) – nur abgeschlossene Sätze zählen für
/// Vergleiche/Historie.
struct SetEntry: Identifiable, Codable {
    var id = UUID()
    var kg: Double?
    var reps: Int?
    var isDone: Bool = false
    /// Zeitpunkt, zu dem der Satz während des Trainings abgehakt wurde – nur gesetzt, wenn die Einheit
    /// live in der App mitgeschrieben wurde (siehe `ActiveWorkoutController.completeSet`). Grundlage für "Puls max" und
    /// "Pause" je Satz in der Detailansicht und für die eindeutige Zuordnung zum Uhr-Workout
    /// (`WorkoutMatcher`). Optional, damit ältere gespeicherte Einheiten weiter dekodierbar bleiben.
    var completedAt: Date?
    /// Gewicht/Wiederholungen wurden beim Abhaken automatisch aus der letzten Einheit übernommen statt
    /// eingetippt – die Detailansicht markiert solche Sätze zum Bestätigen ("Werte übernommen").
    var isEstimated: Bool?
    /// Teil 14: Satzbeginn (`t0`, Ende der vorigen Pause bzw. Übungsbeginn) – `completedAt` ist `t1`.
    var startedAt: Date?
    /// Teil 14: Pulsspitze des Satzes (`t0` bis `t1` + 15 s), live gemessen.
    var peakHeartRate: Double?
}

/// Eine Übung innerhalb einer Trainingseinheit, mit ihren einzelnen Sätzen.
struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    let name: String
    var sets: [SetEntry]
}

/// Ein gespeicherter Trainingseintrag (eine abgeschlossene Einheit) – frei nach Trainingsart
/// (`WorkoutType`) statt der früheren vier festen Wochen-Slots. Wird dauerhaft persistiert, sowohl als
/// Verlauf/Statistik-Grundlage (`WorkoutsView`, `TrainingDevelopmentView`) als auch als Referenz für
/// künftige Einheiten derselben Übung (Vergleich "besser/schlechter als letztes Mal").
struct WorkoutSessionEntry: Identifiable, Codable {
    var id = UUID()
    var type: WorkoutType
    var date: Date
    var name: String
    /// Dauer in Minuten – bei Krafttraining vom Nutzer geschätzt, bei Cardio-Einheiten aus Apple Health
    /// übernommen (siehe `WorkoutDisplayEntry`) oder frei eingetragen.
    var durationMinutes: Int
    /// 1–10 (RPE-Skala im Abschluss, `WorkoutSummaryView`), `nil` wenn nicht angegeben.
    var rpe: Int?
    /// Nur bei Krafttraining befüllt.
    var exercises: [ExerciseEntry]
    /// Nur bei Cardio-Arten befüllt.
    var distanceKm: Double?
    var avgHeartRate: Double?
    var note: String
    /// Ob diese Einheit auf das Wochenziel (`FitnessGoalsStore.targetWeeklyWorkouts`) angerechnet wird.
    var countsTowardGoal: Bool
    /// Nur bei live aufgezeichneten Einheiten: exaktes Trainingsende (`date` ist dann der Start) –
    /// Grundlage für das Health-Workout und den Pulszeitraum.
    var endedAt: Date?
    /// Teil 14: Herkunft – `app` (in der App aufgezeichnet) oder `import` (früher aus Apple/Google Health
    /// übernommen). Ältere Einträge ohne Angabe gelten als in der App erfasst.
    var source: WorkoutSource?
    /// Das früher automatisch erkannte Health-Workout eines importierten Eintrags (Zeitraum, kcal, Zonen).
    var importedActivity: WorkoutSummary?
    /// Live gemessen (Teil 14): Kalorien aus dem Puls, Max-Puls, Höhenmeter, Kadenz, Schritte, Bahnen.
    var activeEnergyKcal: Double?
    var maxHeartRate: Double?
    var elevationGainMeters: Double?
    var cadence: Int?
    var steps: Int?
    var poolLaps: Int?
    /// Aktive Zeit ohne Pausen (Sekunden).
    var activeSeconds: Double?
    /// Aufzeichnungsart ("draußen", "Laufband", "Becken 25 m" …).
    var modeLabel: String?
    /// Puls-Erholung: Abfall in der ersten Minute nach dem Ende (bpm).
    var heartRateRecovery: Double?
    /// Rad Indoor: optional nachgetragene Leistung (Watt).
    var watts: Int?
    /// Laufen: schnellste Zeit (s) über 1/5/10 km innerhalb der Einheit (Schlüssel "1", "5", "10").
    var bestEfforts: [String: Double]?

    var isImported: Bool { source == .import }

    var displayTitle: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? type.label : trimmed
    }

    init(
        id: UUID = UUID(), type: WorkoutType, date: Date = Date(), name: String, durationMinutes: Int,
        rpe: Int? = nil, exercises: [ExerciseEntry] = [], distanceKm: Double? = nil, avgHeartRate: Double? = nil,
        note: String = "", countsTowardGoal: Bool = true
    ) {
        self.id = id
        self.type = type
        self.date = date
        self.name = name
        self.durationMinutes = durationMinutes
        self.rpe = rpe
        self.exercises = exercises
        self.distanceKm = distanceKm
        self.avgHeartRate = avgHeartRate
        self.note = note
        self.countsTowardGoal = countsTowardGoal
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

/// Herkunft einer Einheit (Teil 14): Trainings werden nur noch in der App aufgezeichnet; früher aus
/// Health übernommene bleiben als `import` im Verlauf.
enum WorkoutSource: String, Codable {
    case app
    case `import`
    /// Nachgetragen (Formular bzw. AyriAI), Puls aus Google/Apple Health.
    case manual
    /// Teil 18: automatisch erkannt und übernommen.
    case detected
}
