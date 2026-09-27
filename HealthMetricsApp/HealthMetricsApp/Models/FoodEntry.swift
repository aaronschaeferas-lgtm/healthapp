import Foundation

/// Eine einzeln geloggte Mahlzeiten-Position (siehe "Mahlzeiten"-Karte in der Kalorien-Detailansicht,
/// `GoalDetailView`) – bewusst ein eigenes, schlankes Modell statt einer Wiederverwendung von
/// `Recipe`/`BudgetStore` (das ist die geplante Rezept-/Einkaufslisten-Verwaltung der separaten
/// Budget-App und bleibt unangetastet, siehe `NutritionCard`): hier geht es um tatsächlich heute
/// gegessene Positionen, nicht um geplante Rezepte.
struct FoodEntry: Identifiable, Codable, Equatable {
    enum MealType: String, Codable, CaseIterable, Identifiable {
        case breakfast, lunch, dinner, snack
        var id: String { rawValue }

        var label: String {
            switch self {
            case .breakfast: return "Frühstück"
            case .lunch: return "Mittagessen"
            case .dinner: return "Abendessen"
            case .snack: return "Snacks"
            }
        }
        var shortLabel: String {
            switch self {
            case .breakfast: return "Früh"
            case .lunch: return "Mittag"
            case .dinner: return "Abend"
            case .snack: return "Snack"
            }
        }
    }

    let id: UUID
    var name: String
    var kcal: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double
    var mealType: MealType
    /// Kalendertag, zu dem der Eintrag gehört (nicht der exakte Logging-Zeitpunkt) – so landet ein
    /// Eintrag auch dann im richtigen Tag, wenn er kurz nach Mitternacht nachgetragen wird.
    var day: Date
    var loggedAt: Date

    init(
        id: UUID = UUID(), name: String, kcal: Double, proteinG: Double = 0, carbsG: Double = 0, fatG: Double = 0,
        mealType: MealType, day: Date = Calendar.current.startOfDay(for: Date()), loggedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.mealType = mealType
        self.day = day
        self.loggedAt = loggedAt
    }
}
