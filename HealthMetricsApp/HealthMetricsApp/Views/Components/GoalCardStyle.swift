import SwiftUI

/// Feste, theme-unabhängige Design-Sprache für die "Ziele"-Karte (Gewicht/Schritte/Kalorien) und ihre
/// Vollbild-Detailansichten (siehe `TrendCard`/`GoalDetailView` in TrendCard.swift) – 1:1 nach einer vom
/// Nutzer bereitgestellten Referenzvorlage umgesetzt. Bewusst NICHT an `AppPalette.theme` gekoppelt: Der
/// dunkle Glas-Look bleibt hier immer derselbe, unabhängig davon ob sonst "Verspielt" oder "Liquid Glass"
/// aktiv ist – für genau diese drei Bereiche wurde exakt diese Vorlage gewünscht, unabhängig vom Rest der App.
enum GoalCardPalette {
    static let background = Color(hex: "#0A0A0D")
    static let textPrimary = Color(hex: "#F2F2F5")
    static let textMuted = Color(hex: "#A7A7B4")
    static let textFaint = Color(hex: "#7A7A88")
    static let track = Color.white.opacity(0.08)
    static let cardBorderTop = Color.white.opacity(0.32)
    static let cardBorderSide = Color.white.opacity(0.14)
    static let cardRadius: CGFloat = 30
    static let tileRadius: CGFloat = 16

    /// Die drei Ziel-Kategorien mit ihrer jeweiligen Akzentfarbe (heller/dunkler Ton für die
    /// Verlaufsfüllung von Ringen/Balken/Button, siehe `.gradient`/`.buttonGradient`) – exakt dieselben
    /// zwei Farbtöne, mit denen die Referenzvorlage auch die Recovery/Sleep/Strain-Ringe einfärbt.
    enum Accent: String, Identifiable, CaseIterable {
        case weight, steps, calories
        var id: String { rawValue }

        var bright: Color {
            switch self {
            case .weight: return Color(hex: "#5CF0C0")
            case .steps: return Color(hex: "#8FD4FF")
            case .calories: return Color(hex: "#FDB27E")
            }
        }
        var dark: Color {
            switch self {
            case .weight: return Color(hex: "#1F9C74")
            case .steps: return Color(hex: "#4A87C4")
            case .calories: return Color(hex: "#D9702E")
            }
        }
        /// Für Balken/Ringe (dunkel → hell).
        var gradient: LinearGradient {
            LinearGradient(colors: [dark, bright], startPoint: .leading, endPoint: .trailing)
        }
        /// Für den primären CTA-Button (hell → dunkel, andere Richtung als `.gradient` – 1:1 wie in der Vorlage).
        var buttonGradient: LinearGradient {
            LinearGradient(colors: [bright, dark], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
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

/// Die dunkle "Glas"-Karte der Referenzvorlage: dezenter Verlaufs-Überzug, oben heller angelaufener Rand
/// (wirkt wie ein Lichtreflex am oberen Kartenrand), weicher Streuschatten. Anders als `PlayfulCardStyle`
/// (siehe `AppPalette.swift`) fix auf dieses eine dunkle Aussehen, nicht auf `AppPalette.theme` reagierend.
struct GoalGlassCard: ViewModifier {
    var radius: CGFloat = GoalCardPalette.cardRadius
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(GoalCardPalette.background)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.1), Color.white.opacity(0.02)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [GoalCardPalette.cardBorderTop, GoalCardPalette.cardBorderSide],
                            startPoint: .top, endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 17, x: 0, y: 12)
    }
}

extension View {
    func goalGlassCard(radius: CGFloat = GoalCardPalette.cardRadius, padding: CGFloat = 20) -> some View {
        modifier(GoalGlassCard(radius: radius, padding: padding))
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
            withAnimation(.easeOut(duration: 0.8)) { animatedProgress = Statistics.clamp(progress, 0, 1) }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.6)) { animatedProgress = Statistics.clamp(newValue, 0, 1) }
        }
    }
}

/// Schmaler Verlaufsbalken (Kapsel-Track + Kapsel-Füllung) für `GoalRow`.
struct AccentProgressBar: View {
    let fraction: Double
    let accent: GoalCardPalette.Accent
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(GoalCardPalette.track)
                Capsule()
                    .fill(accent.gradient)
                    .frame(width: proxy.size.width * Statistics.clamp(fraction, 0, 1))
            }
        }
        .frame(height: height)
    }
}

/// Eine der kleinen beschrifteten Kacheln (z.B. "START 81,2 kg") in `GoalDetailView`.
struct GoalStatTile: View {
    let label: String
    let value: String
    var valueColor: Color = GoalCardPalette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(value)
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .foregroundStyle(valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: GoalCardPalette.tileRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: GoalCardPalette.tileRadius, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}
