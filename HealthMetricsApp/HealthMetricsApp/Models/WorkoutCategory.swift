import Foundation

/// Die vier fest definierten Trainingskategorien des Trainingsavatars. Push/Pull/Beine+Bauch haben
/// eine feste Übungsliste zum Eintragen von Gewicht/Wiederholungen (siehe `exercises`); Cardio hat
/// (noch) keine eigene Liste und wird direkt per Antippen als erledigt/offen umgeschaltet.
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

    /// Feste Übungsauswahl für das Eintragungs-Sheet. `nil` bedeutet: keine Liste, direkter Toggle (Cardio).
    var exercises: [String]? {
        switch self {
        case .push:
            return ["Butterfly", "Schrägbank", "Seitheben", "Trizepsdrücken (nach unten)", "Trizepsdrücken (nach oben)", "Dips"]
        case .pull:
            return ["Latzug", "Klimmzüge", "Rudern", "Reverse Flys", "Bizepscurls"]
        case .legsAbs:
            return ["Beinpresse", "Beinstrecker", "Beinbeuger", "Schenkelpresse", "Crunches"]
        case .cardio:
            return nil
        }
    }
}
