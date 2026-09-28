import Foundation

/// Persistiert die Fitness-Ziele (Zielgewicht, Ziel-Schlafdauer, Ziel-Trainingseinheiten/Woche,
/// Schritteziel) in UserDefaults, analog zu `FitnessBriefingStore`. Die aktuellen Werte werden in der
/// "Ziele"-Karte (`TrendCard`) angezeigt, editiert werden die Zielgrößen selbst in den Einstellungen
/// (`APIKeySettingsSheet`).
@MainActor
final class FitnessGoalsStore: ObservableObject {
    @Published var targetWeightKg: Double {
        didSet { UserDefaults.standard.set(targetWeightKg, forKey: Self.weightKey) }
    }
    @Published var targetSleepHours: Double {
        didSet { UserDefaults.standard.set(targetSleepHours, forKey: Self.sleepKey) }
    }
    /// Anzahl geplanter Trainingseinheiten pro Woche – seit dem freien Workout-Bereich (beliebig viele
    /// Einheiten statt vier fester Kategorie-Slots) auf 1...14 begrenzt statt fest auf 1...4.
    @Published var targetWeeklyWorkouts: Int {
        didSet { UserDefaults.standard.set(targetWeeklyWorkouts, forKey: Self.workoutsKey) }
    }
    @Published var targetSteps: Int {
        didSet { UserDefaults.standard.set(targetSteps, forKey: Self.stepsKey) }
    }

    private static let weightKey = "fitnessGoals.targetWeightKg"
    private static let sleepKey = "fitnessGoals.targetSleepHours"
    private static let workoutsKey = "fitnessGoals.targetWeeklyWorkouts"
    private static let stepsKey = "fitnessGoals.targetSteps"

    init() {
        let defaults = UserDefaults.standard
        let storedWeight = defaults.double(forKey: Self.weightKey)
        targetWeightKg = storedWeight > 0 ? storedWeight : 75
        let storedSleep = defaults.double(forKey: Self.sleepKey)
        targetSleepHours = storedSleep > 0 ? storedSleep : 8
        let storedWorkouts = defaults.integer(forKey: Self.workoutsKey)
        targetWeeklyWorkouts = storedWorkouts > 0 ? storedWorkouts : 4
        let storedSteps = defaults.integer(forKey: Self.stepsKey)
        targetSteps = storedSteps > 0 ? storedSteps : 10000
    }

    func adjustTargetWeight(by delta: Double) {
        targetWeightKg = max(30, min(200, (targetWeightKg + delta).rounded(toPlaces: 1)))
    }

    func adjustTargetSleep(by delta: Double) {
        targetSleepHours = max(4, min(11, (targetSleepHours + delta).rounded(toPlaces: 1)))
    }

    func adjustTargetWeeklyWorkouts(by delta: Int) {
        targetWeeklyWorkouts = max(1, min(14, targetWeeklyWorkouts + delta))
    }

    func adjustTargetSteps(by delta: Int) {
        targetSteps = max(1000, min(50000, targetSteps + delta))
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (self * factor).rounded() / factor
    }
}
