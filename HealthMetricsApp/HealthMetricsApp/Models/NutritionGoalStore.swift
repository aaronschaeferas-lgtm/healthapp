import Foundation

/// Persistiert das tägliche Kalorienziel für die "Ernährung"-Karte (`NutritionCard`) in UserDefaults,
/// analog zu `FitnessGoalsStore` – rein persönliche Zielgröße, daher kein Household-Sync wie bei
/// `BudgetStore`.
@MainActor
final class NutritionGoalStore: ObservableObject {
    @Published var calorieGoal: Double {
        didSet { UserDefaults.standard.set(calorieGoal, forKey: Self.key) }
    }

    private static let key = "nutrition.calorieGoal"

    init() {
        let stored = UserDefaults.standard.double(forKey: Self.key)
        calorieGoal = stored > 0 ? stored : 2200
    }

    func adjustGoal(by delta: Double) {
        calorieGoal = max(1000, min(5000, calorieGoal + delta))
    }
}
