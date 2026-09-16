import Foundation

/// Persistiert die drei Fitness-Ziele (Zielgewicht, Ziel-Schlafdauer, Ziel-Trainingseinheiten/Woche)
/// in UserDefaults, analog zu `FitnessBriefingStore`. Die Werte werden in der "Ziele"-Karte
/// (`TrendCard`) angezeigt und dort per +/- editiert.
@MainActor
final class FitnessGoalsStore: ObservableObject {
    @Published var targetWeightKg: Double {
        didSet { UserDefaults.standard.set(targetWeightKg, forKey: Self.weightKey) }
    }
    @Published var targetSleepHours: Double {
        didSet { UserDefaults.standard.set(targetSleepHours, forKey: Self.sleepKey) }
    }
    /// Anzahl geplanter Trainingseinheiten pro Woche – begrenzt auf 1...4, da `TrainingAvatarCard`
    /// strukturell genau vier feste Kategorien-Slots pro Woche kennt.
    @Published var targetWeeklyWorkouts: Int {
        didSet { UserDefaults.standard.set(targetWeeklyWorkouts, forKey: Self.workoutsKey) }
    }

    private static let weightKey = "fitnessGoals.targetWeightKg"
    private static let sleepKey = "fitnessGoals.targetSleepHours"
    private static let workoutsKey = "fitnessGoals.targetWeeklyWorkouts"

    init() {
        let defaults = UserDefaults.standard
        let storedWeight = defaults.double(forKey: Self.weightKey)
        targetWeightKg = storedWeight > 0 ? storedWeight : 75
        let storedSleep = defaults.double(forKey: Self.sleepKey)
        targetSleepHours = storedSleep > 0 ? storedSleep : 8
        let storedWorkouts = defaults.integer(forKey: Self.workoutsKey)
        targetWeeklyWorkouts = storedWorkouts > 0 ? storedWorkouts : 4
    }

    func adjustTargetWeight(by delta: Double) {
        targetWeightKg = max(30, min(200, (targetWeightKg + delta).rounded(toPlaces: 1)))
    }

    func adjustTargetSleep(by delta: Double) {
        targetSleepHours = max(4, min(11, (targetSleepHours + delta).rounded(toPlaces: 1)))
    }

    func adjustTargetWeeklyWorkouts(by delta: Int) {
        targetWeeklyWorkouts = max(1, min(4, targetWeeklyWorkouts + delta))
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (self * factor).rounded() / factor
    }
}
