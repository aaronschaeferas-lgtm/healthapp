import SwiftUI

/// Gemeinsame Fortschritts-Formeln für `GoalRow`/`GoalDetailView`: bei Gewicht zählt Nähe zum Ziel in
/// beide Richtungen (ab-/zunehmen sind beide "Fortschritt"), bei Schritten/Kalorien ein einfaches
/// Verhältnis zum Tagesziel.
func weightGoalProgress(current: Double?, target: Double) -> Double {
    guard let current, target > 0 else { return 0 }
    return Statistics.clamp(1 - abs(current - target) / max(target, 1), 0, 1)
}

func ratioGoalProgress(current: Double?, target: Double) -> Double {
    guard let current, target > 0 else { return 0 }
    return Statistics.clamp(current / target, 0, 1)
}

extension View {
    /// Alias auf `.playfulCard()` mit den Standardmaßen der Referenzvorlage – seit `PlayfulCardStyle`
    /// exakt an diese Vorlage angeglichen ist, gibt es keinen eigenen Karten-Stil mehr hier.
    func goalGlassCard(radius: CGFloat = VelaRadius.xl, padding: CGFloat = 20) -> some View {
        playfulCard(padding: padding, cornerRadius: radius)
    }
}

