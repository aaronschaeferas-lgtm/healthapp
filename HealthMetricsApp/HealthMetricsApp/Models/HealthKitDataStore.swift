import Foundation
import Combine

/// Zentraler Datenspeicher (Model-Layer): hält historische und aktuelle Metriken sowie das Nutzerprofil.
/// Wird von HealthKitManager befüllt und von ViewModels/Views beobachtet.
@MainActor
final class HealthKitDataStore: ObservableObject {
    @Published var userProfile: UserProfile

    @Published var sleepHistory: [SleepMetrics] = [] { didSet { historyRevision &+= 1 } }
    @Published var recoveryHistory: [RecoveryMetrics] = [] { didSet { historyRevision &+= 1 } }
    @Published var strainHistory: [StrainMetrics] = [] { didSet { historyRevision &+= 1 } }
    /// Zählt jede Änderung am Verlauf – Schlüssel für zwischengespeicherte Auswertungen in den Views
    /// (z.B. AyriAge), damit die nicht bei jedem Neuzeichnen alles neu berechnen.
    private(set) var historyRevision = 0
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

    func weeklySleepDebt() -> TimeInterval {
        sleepHistory.suffix(7).reduce(0) { $0 + max(0, $1.sleepNeed - $1.timeAsleep) }
    }
}
