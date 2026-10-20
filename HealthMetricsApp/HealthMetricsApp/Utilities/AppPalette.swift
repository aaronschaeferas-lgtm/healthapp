import SwiftUI

// Gemeinsame Hilfen, die nach dem Vela-Overhaul übrig bleiben (Karten-Modifier, Übergänge, Trennlinie).
// Alle Werte kommen aus `VelaTokens.swift`. Die frühere Übergangsschicht `AppPalette` ist entfernt.
// Die Datei ist (wie `VelaTokens.swift`) in beiden Targets eingebunden, siehe project.yml.

/// Der zentrale Karten-Baustein: Vela-Ebene 1 (Surface, Radius 22, Haarlinie) – keine Schatten.
/// `shadowOffset` bleibt nur für bestehende Aufrufe.
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = VelaRadius.xl
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(VelaColor.bgSurface, in: shape)
            .overlay(shape.strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }
}

/// Innere Kachel/Zeile: Vela-Ebene 2 (Raised) mit Haarlinie.
struct SubTileStyle: ViewModifier {
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = VelaRadius.md

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(VelaColor.bgRaised, in: shape)
            .overlay(shape.strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }
}

extension View {
    func playfulCard(padding: CGFloat = 20, cornerRadius: CGFloat = VelaRadius.xl, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    func subTile(padding: CGFloat = 14, cornerRadius: CGFloat = VelaRadius.md) -> some View {
        modifier(SubTileStyle(padding: padding, cornerRadius: cornerRadius))
    }
}

// MARK: - Animationen

extension Animation {
    /// Auf-/Zuklapp- und Statuswechsel: Vela-Standardkurve 240 ms (DESIGN.md §2.6).
    static var playful: Animation { VelaMotion.standard }
    /// Für kleinere, schnellere Wechsel (Checkmarks, Chips, Ring-Fortschritt).
    static var playfulQuick: Animation { VelaMotion.standard(VelaMotion.fast) }
    /// Vela-Standardkurve, höchstens 360 ms – lange Einblendungen gibt es nicht mehr.
    static func premium(_ duration: Double) -> Animation { VelaMotion.standard(min(duration, VelaMotion.slow)) }
}

/// "Pop"-Transition fürs Erscheinen von Häkchen/Icons bei Statuswechsel (Todo/Einkauf/Satz abgehakt) –
/// startet klein+durchsichtig und federt auf volle Größe, statt einfach da zu sein.
extension AnyTransition {
    static var playfulPop: AnyTransition {
        .scale(scale: 0.4).combined(with: .opacity)
    }

    /// Für aufklappbare Inhalte (Detail-Panels, Kategorie-/Rezept-Zeilen, …): Einblenden mit leichtem
    /// Herauswachsen, ohne Unschärfe (DESIGN.md §2.6).
    static var playfulExpand: AnyTransition {
        .modifier(
            active: LiquidRevealModifier(blur: 0, opacity: 0, scale: 0.98),
            identity: LiquidRevealModifier(blur: 0, opacity: 1, scale: 1)
        )
    }
}

/// Träger-Modifier für `AnyTransition.playfulExpand`.
private struct LiquidRevealModifier: ViewModifier {
    let blur: CGFloat
    let opacity: Double
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale)
    }
}

/// Gestrichelte Trennlinie zwischen Listenzeilen .
struct DashedDivider: View {
    var color: Color = VelaColor.borderSubtle
    var lineWidth: CGFloat = 2

    var body: some View {
        Rectangle()
            .fill(.clear)
            .frame(height: lineWidth)
            .overlay(
                Rectangle()
                    .stroke(style: StrokeStyle(lineWidth: lineWidth, dash: [5, 4]))
                    .foregroundStyle(color)
            )
    }
}
