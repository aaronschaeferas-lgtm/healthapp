import Foundation

/// Die vier fest definierten Trainingskategorien für die MVP-Version des Trainingsavatars.
/// Detail-Logging einzelner Übungen (Sätze, Wiederholungen, ...) folgt in einem späteren Schritt –
/// hier zählt für jede Kategorie nur der binäre Status "erledigt/offen" für die laufende Woche.
enum WorkoutCategory: String, CaseIterable, Identifiable, Codable {
    case push, pull, legsAbs, cardio

    var id: String { rawValue }

    var label: String {
        switch self {
        case .push: return "Push Einheit"
        case .pull: return "Pull Einheit"
        case .legsAbs: return "Beine + Bauch"
        case .cardio: return "Cardio Einheit"
        }
    }

    var systemImage: String {
        switch self {
        case .push: return "dumbbell.fill"
        case .pull: return "figure.pull.up"
        case .legsAbs: return "figure.core.training"
        case .cardio: return "bolt.fill"
        }
    }
}
