import Foundation

/// Persönliche Basisdaten, die für individuelle Berechnungen (Sleep Need, HF-Zonen) benötigt werden.
struct UserProfile: Codable, Equatable {
    enum BiologicalSex: String, Codable {
        case male, female, other, notSet
    }

    var dateOfBirth: Date?
    var biologicalSex: BiologicalSex
    var maxHeartRateOverride: Int?
    /// Individueller Basis-Schlafbedarf ohne Anpassung durch Schlafdefizit/Belastung. WHOOP-Default: 8h.
    var baselineSleepNeed: TimeInterval
    /// Körpergröße in cm, aus Apple Health (siehe `HealthKitManager.fetchHeight`) – für BMI und den
    /// Grundumsatz (siehe `EnergyBalanceCalculator`) in der Kalorien-Detailansicht. `nil`, solange der
    /// Nutzer noch keine Körpergröße in der Health-App hinterlegt hat.
    var heightCm: Double?

    var age: Int? {
        guard let dateOfBirth else { return nil }
        return Calendar.current.dateComponents([.year], from: dateOfBirth, to: Date()).year
    }

    /// Tanaka-Formel (208 - 0.7 * Alter) statt der ungenaueren 220-Alter-Faustregel, sofern kein manueller Wert gesetzt ist.
    func estimatedMaxHeartRate() -> Double {
        if let maxHeartRateOverride { return Double(maxHeartRateOverride) }
        let age = self.age ?? 30
        return 208.0 - (0.7 * Double(age))
    }

    static let `default` = UserProfile(
        dateOfBirth: nil,
        biologicalSex: .notSet,
        maxHeartRateOverride: nil,
        baselineSleepNeed: 8 * 3600,
        heightCm: nil
    )
}
