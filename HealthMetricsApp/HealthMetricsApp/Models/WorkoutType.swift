import SwiftUI

/// Trainingsart, frei wählbar beim Eintragen eines Workouts (`WorkoutEntryView`) – ersetzt das frühere
/// feste 4-Slot-System (`WorkoutCategory`, "Workout 1..3" + Cardio). 1:1 nach Referenzvorlage
/// ("Workout-Bereich Redesign").
enum WorkoutType: String, CaseIterable, Identifiable, Codable, Hashable {
    case kraft, laufen, rad, schwimmen, hiit, yoga, gehen, sonst

    var id: String { rawValue }

    var label: String {
        switch self {
        case .kraft: return "Krafttraining"
        case .laufen: return "Laufen"
        case .rad: return "Radfahren"
        case .schwimmen: return "Schwimmen"
        case .hiit: return "HIIT"
        case .yoga: return "Mobility"
        case .gehen: return "Gehen"
        case .sonst: return "Sonstiges"
        }
    }

    /// Kurzform für die Typ-Auswahl-Kacheln in `WorkoutEntryView` (1:1 nach Referenzvorlage: "Kraft"
    /// statt "Krafttraining").
    var shortLabel: String {
        switch self {
        case .kraft: return "Kraft"
        default: return label
        }
    }

    var systemImage: String {
        switch self {
        case .kraft: return "dumbbell.fill"
        case .laufen: return "figure.run"
        case .rad: return "bicycle"
        case .schwimmen: return "figure.pool.swim"
        case .hiit: return "bolt.fill"
        case .yoga: return "figure.mind.and.body"
        case .gehen: return "figure.walk"
        case .sonst: return "questionmark.circle"
        }
    }

    /// 1:1 nach Referenzvorlage: Kraft grün, Mobility blau, alle übrigen (Cardio-artigen) Arten orange.
    var color: Color {
        switch self {
        case .kraft: return AppPalette.fillSuccess
        case .yoga: return AppPalette.accentBlue
        default: return AppPalette.accentCoral
        }
    }

    /// Übungen/Sätze statt Distanz/Herzfrequenz.
    var isStrength: Bool { self == .kraft }
    /// Zeigt die Distanz-/Ø-Herzfrequenz-Felder im Eintragungsformular.
    var isCardio: Bool { [.laufen, .rad, .schwimmen, .gehen, .hiit].contains(self) }

    /// Grobe Einordnung für die Trainingsentwicklung (Wochen-Balken nach Art, Verteilung, HF-Zonen).
    enum Group: String, Hashable { case kraft, cardio, mobility }
    var group: Group {
        switch self {
        case .kraft: return .kraft
        case .yoga: return .mobility
        default: return .cardio
        }
    }

    /// Ordnet den deutschen Anzeigenamen eines automatisch aus Apple Health erkannten Workouts
    /// (`HKWorkoutActivityType.displayName`, siehe `HealthKitManager`) einer Trainingsart zu, für die
    /// gemeinsame Verlaufsliste aus manuellen und automatisch erkannten Einheiten (`WorkoutDisplayEntry`).
    static func from(healthActivityName name: String) -> WorkoutType {
        switch name {
        case "Laufen": return .laufen
        case "Gehen", "Wandern", "Treppensteigen": return .gehen
        case "Radfahren": return .rad
        case "Schwimmen": return .schwimmen
        case "Funktionelles Krafttraining", "Krafttraining", "Core-Training": return .kraft
        case "Yoga", "Pilates": return .yoga
        case "HIIT", "Cardio (gemischt)", "Crosstrainer": return .hiit
        default: return .sonst
        }
    }
}
