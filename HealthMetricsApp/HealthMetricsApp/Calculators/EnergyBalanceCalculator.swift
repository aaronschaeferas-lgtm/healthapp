import Foundation

/// Grundumsatz (BMR, "Energiebilanz" in der Kalorien-Detailansicht) nach der Mifflin-St-Jeor-Formel –
/// gilt allgemein als genauer als die ältere Harris-Benedict-Formel. Braucht Gewicht/Größe/Alter/
/// Geschlecht; fehlt eine dieser Angaben (v.a. Körpergröße, die viele nie in Apple Health eintragen),
/// gibt es bewusst keinen geschätzten Ersatzwert zurück, sondern `nil` – die Karte blendet den
/// Grundumsatz dann einfach aus, statt einen erfundenen Wert zu zeigen.
enum EnergyBalanceCalculator {
    static func basalMetabolicRate(weightKg: Double, heightCm: Double, age: Int, biologicalSex: UserProfile.BiologicalSex) -> Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        switch biologicalSex {
        case .male: return base + 5
        case .female: return base - 161
        case .other, .notSet: return base - 78  // Mittelwert aus männlicher/weiblicher Konstante.
        }
    }
}
