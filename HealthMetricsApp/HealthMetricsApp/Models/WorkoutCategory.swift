import Foundation

/// Die vier festen wöchentlichen Trainings-"Slots" des Trainingsavatars (für Rang-Fortschritt/Badge).
/// Die ersten drei sind bewusst neutral als "Workout 1..3" statt Muskelgruppen-Namen beschriftet – was
/// in einem Slot trainiert wird, bestimmt der Nutzer jetzt frei im Eintragungs-Sheet (Workout-Art-Feld +
/// freie Übungsauswahl aus `exercisePool`, siehe `WorkoutSheetView`), statt an eine feste Kategorie
/// gebunden zu sein. Push/Pull/Beine+Bauch dienen intern weiterhin als Fallback-Übungsliste (Slot 1-3
/// starten mit einer sinnvollen Vorauswahl, falls noch keine eigene Historie existiert).
/// "Cardio" ist der vierte Slot und funktioniert anders als die anderen drei: keine Übungsliste, kein
/// manuelles Antippen zum Umschalten – er wird automatisch erledigt markiert, sobald in der laufenden
/// Woche ein von Health automatisch erkanntes Workout vorliegt, dem keine manuell protokollierte
/// Krafttraining-Einheit zeitlich zugeordnet werden konnte (siehe `WorkoutMatcher`,
/// `TrainingAvatarStore.syncCardioCompletion`).
enum WorkoutCategory: String, CaseIterable, Identifiable, Codable {
    case push, pull, legsAbs, cardio

    var id: String { rawValue }

    var label: String {
        switch self {
        case .push: return "Workout 1"
        case .pull: return "Workout 2"
        case .legsAbs: return "Workout 3"
        case .cardio: return "Cardio"
        }
    }

    /// Bewusst dasselbe Symbol für alle vier Slots – seit der Umbenennung zu "Workout 1..4" sind die
    /// Kategorien frei belegbar und nicht mehr an eine feste Muskelgruppe gebunden, unterschiedliche
    /// Icons je Kategorie würden also eine Festlegung suggerieren, die es gar nicht mehr gibt.
    var systemImage: String { "dumbbell.fill" }

    /// Feste Übungsauswahl für das Eintragungs-Sheet. `nil` bedeutet: keine Liste (nur Cardio, dort
    /// automatisch statt über das Sheet erledigt, siehe oben).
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

    /// Anzahl abgeschlossener Kategorien dieser Woche → Rangname. Geteilte Quelle der Wahrheit für
    /// `RankBadgeView` (Kreis-Abzeichen) und die Liquid-Glass-Kopfzeile der `TrainingAvatarCard`
    /// (kleiner Text-Tag) – beide sollen bei gleichem Fortschritt denselben Rang zeigen.
    enum TrainingRank {
        static func name(doneCount: Int) -> String {
            switch doneCount {
            case 0, 1: return "Beta"
            case 2: return "Twink"
            case 3: return "Sigma"
            default: return "True Alpha Sigma"
            }
        }
    }

    struct ExercisePoolGroup: Identifiable {
        let title: String
        let exercises: [String]
        var id: String { title }
    }

    /// Alle bekannten Übungen, gruppiert nach ursprünglicher Muskelgruppe – Grundlage für die freie
    /// Übungsauswahl im Eintragungs-Sheet ("+ Übung hinzufügen"), unabhängig vom gewählten Workout-Slot.
    static var exercisePool: [ExercisePoolGroup] {
        [
            ExercisePoolGroup(title: "Push", exercises: WorkoutCategory.push.exercises ?? []),
            ExercisePoolGroup(title: "Pull", exercises: WorkoutCategory.pull.exercises ?? []),
            ExercisePoolGroup(title: "Beine + Bauch", exercises: WorkoutCategory.legsAbs.exercises ?? []),
        ]
    }
}
