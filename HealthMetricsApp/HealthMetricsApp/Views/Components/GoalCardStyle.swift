import SwiftUI

/// Hilfstypen speziell für die "Ziele"-Karte (Gewicht/Schritte/Kalorien) und ihre Vollbild-
/// Detailansichten (siehe `TrendCard`/`GoalDetailView` in TrendCard.swift). Die Farben/Radien selbst
/// leben nicht mehr getrennt hier, sondern sind reine Aliase auf die Vela-Tokens (seit es nur noch ein
/// einziges, dunkles App-Design gibt, siehe `VelaTokens.swift` – vorher war das hier bewusst
/// theme-unabhängig, weil es neben "Verspielt" existierte).
enum GoalCardPalette {
    static var background: Color { VelaColor.bgBase }
    static var textPrimary: Color { VelaColor.textPrimary }
    static var textMuted: Color { VelaColor.textSecondary }
    static var textFaint: Color { VelaColor.textTertiary }
    static var track: Color { VelaColor.borderDefault }
    static let tileRadius: CGFloat = 16

    /// Die drei Ziel-Kategorien mit ihrer jeweiligen Akzentfarbe (heller/dunkler Ton für die
    /// Verlaufsfüllung von Ringen/Balken/Button, siehe `.gradient`/`.buttonGradient`) – exakt dieselben
    /// zwei Farbtöne, mit denen die App auch die Recovery/Sleep/Strain-Ringe einfärbt.
    enum Accent: String, Identifiable, CaseIterable {
        case weight, steps, calories
        var id: String { rawValue }

        var bright: Color {
            switch self {
            case .weight: return VelaColor.actionPrimary
            case .steps: return VelaColor.accentRecovery
            case .calories: return VelaColor.accentStrain
            }
        }
        var dark: Color {
            switch self {
            case .weight: return VelaColor.actionPrimaryPressed
            case .steps: return VelaColor.accentRecovery
            case .calories: return VelaColor.accentStrain
            }
        }
        /// Für Balken/Ringe (dunkel → hell).
        var gradient: LinearGradient { LinearGradient(colors: [bright, bright], startPoint: .leading, endPoint: .trailing) }
        /// Für den primären CTA-Button (hell → dunkel, andere Richtung als `.gradient` – 1:1 wie in der Vorlage).
        var buttonGradient: LinearGradient { LinearGradient(colors: [bright, bright], startPoint: .topLeading, endPoint: .bottomTrailing) }
        var tint: Color { bright.opacity(0.14) }
        var tintBorder: Color { bright.opacity(0.35) }

        var icon: String {
            switch self {
            case .weight: return "scalemass"
            case .steps: return "figure.walk"
            case .calories: return "flame.fill"
            }
        }
        var title: String {
            switch self {
            case .weight: return "Gewicht"
            case .steps: return "Schritte"
            case .calories: return "Kalorien"
            }
        }
    }
}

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

/// Konzentrischer Einzelring mit Verlaufsfüllung (siehe `GoalCardPalette.Accent.gradient`) für die
/// "X% ZUM ZIEL"-Anzeige in `GoalDetailView`.
struct AccentRingView: View {
    let progress: Double
    let accent: GoalCardPalette.Accent
    var diameter: CGFloat = 88
    var lineWidth: CGFloat = 11

    @State private var animatedProgress: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(GoalCardPalette.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(accent.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(VelaMotion.standard(VelaMotion.reveal)) { animatedProgress = Statistics.clamp(progress, 0, 1) }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(VelaMotion.standard(VelaMotion.slow)) { animatedProgress = Statistics.clamp(newValue, 0, 1) }
        }
    }
}

/// Schmaler, einfarbiger 4-pt-Balken (Premium-Update: kein Verlauf mehr) für `GoalRow` – wächst beim
/// ersten Erscheinen von links.
struct AccentProgressBar: View {
    let fraction: Double
    let accent: GoalCardPalette.Accent
    var height: CGFloat = 4

    var body: some View {
        SolidBar(fraction: fraction, color: accent.bright, height: height)
    }
}

/// Eine der kleinen beschrifteten Kacheln (z.B. "START 81,2 kg") in `GoalDetailView`. Feste Höhe (statt
/// nur vertikalem Padding), damit alle Kachel-Reihen auf allen drei Unterseiten (Gewicht/Schritte/
/// Kalorien) exakt gleich hoch sind, egal ob eine Reihe 3 oder 4 Kacheln hat oder Label/Wert
/// unterschiedlich lang sind – `lineLimit`/`minimumScaleFactor` verhindern, dass längere Texte die Höhe
/// sprengen.
struct GoalStatTile: View {
    static let height: CGFloat = 60

    let label: String
    let value: String
    var valueColor: Color = GoalCardPalette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(VelaFont.micro)
                .tracking(0.6)
                .foregroundStyle(GoalCardPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(VelaFont.bodyM)
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
        .padding(.horizontal, 12)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: GoalCardPalette.tileRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: GoalCardPalette.tileRadius, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 1))
    }
}
