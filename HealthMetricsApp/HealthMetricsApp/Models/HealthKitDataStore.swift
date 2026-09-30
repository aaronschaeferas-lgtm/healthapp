import Foundation
import Combine

/// Zentraler Datenspeicher (Model-Layer): hält historische und aktuelle Metriken sowie das Nutzerprofil.
/// Wird von HealthKitManager befüllt und von ViewModels/Views beobachtet.
@MainActor
final class HealthKitDataStore: ObservableObject {
    @Published var userProfile: UserProfile

    @Published var sleepHistory: [SleepMetrics] = []
    @Published var recoveryHistory: [RecoveryMetrics] = []
    @Published var strainHistory: [StrainMetrics] = []
    /// Stresswerte der letzten 28 Tage (siehe `StressCalculator`), ältester zuerst.
    @Published var stressHistory: [StressDay] = []

    @Published var isAuthorized: Bool = false

    init(userProfile: UserProfile = .default) {
        self.userProfile = userProfile
    }

    var today: SleepMetrics? { sleepHistory.last }
    var todayRecovery: RecoveryMetrics? { recoveryHistory.last }
    var todayStrain: StrainMetrics? { strainHistory.last }
    var todayStress: StressDay? {
        guard let last = stressHistory.last, Calendar.current.isDateInToday(last.date) else { return nil }
        return last
    }

    func rhrBaseline(days: Int = 30) -> (mean: Double, stdDev: Double)? {
        let values = recoveryHistory.suffix(days).compactMap { $0.restingHeartRate }
        guard values.count >= 5 else { return nil }
        return (Statistics.mean(values), Statistics.standardDeviation(values))
    }

    func weeklyAverageStrain() -> Double? {
        let values = strainHistory.suffix(7).map { $0.strainScore }
        guard !values.isEmpty else { return nil }
        return Statistics.mean(values)
    }

    func weeklySleepDebt() -> TimeInterval {
        sleepHistory.suffix(7).reduce(0) { $0 + max(0, $1.sleepNeed - $1.timeAsleep) }
    }
}
