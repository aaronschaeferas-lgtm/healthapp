import SwiftUI
import UIKit

// Bewegungssystem, seit Vela Phase 5 auf `VelaMotion` abgebildet (kurz, ruhig, keine Dauerschleifen).
// Alle Einblend-Animationen laufen nur beim
// ERSTEN Erscheinen einer View: der Zustand "schon gezeigt" liegt als `@State` in der jeweiligen View und
// überlebt damit jedes spätere Neuzeichnen (Datenwechsel, Zurückkehren von einer Unterseite). Mit
// "Bewegung reduzieren" (Bedienungshilfen) erscheint alles sofort im Endzustand.

enum PremiumMotion {
    /// Vela: Standardkurve, höchstens 360 ms (DESIGN.md §2.6).
    static func ease(_ duration: Double) -> Animation { VelaMotion.standard(min(duration, VelaMotion.slow)) }
    /// Zahlen zählen nicht mehr hoch – bleibt für bestehende Aufrufe als kurzer Crossfade.
    static let countUp = VelaMotion.standard(VelaMotion.fast)
    /// Unterseite öffnen (Sheet-Feder) bzw. schließen.
    static let push = VelaMotion.sheet
    static let pop = VelaMotion.standard(VelaMotion.slow)
    /// Zahlenwechsel: Crossfade 160 ms über `.numericText()`.
    static let roll = VelaMotion.standard(VelaMotion.fast)
}

// MARK: - Rollende Zahlen (Teil 12)

/// Ändert sich ein angezeigter Wert durch neue Daten, rollt er Ziffer für Ziffer zum neuen Wert (aufwärts
/// bei steigendem, abwärts bei fallendem Wert) – über den systemeigenen Zahlen-Übergang, der auch
/// Dezimal- und Tausenderpunkt sowie neu hinzukommende Stellen beherrscht. Beim ersten Anzeigen passiert
/// nichts (dort zählt die Einblend-Animation hoch).
private struct RollingNumberModifier<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(.numericText())
            .animation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : PremiumMotion.roll, value: value)
    }
}

extension View {
    func rollingNumber<Value: Equatable>(_ value: Value) -> some View {
        modifier(RollingNumberModifier(value: value))
    }
}

// MARK: - Karten-Einblendung

/// Vela: `opacity 0→1`, 6 pt von unten, 240 ms (enter), gestaffelt je 40 ms (höchstens 160 ms).
private struct FadeUpModifier: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 6)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(VelaMotion.enter().delay(min(Double(index), 4) * 0.04)) { shown = true }
                }
            }
    }
}

// MARK: - Balken wachsen

/// Horizontal (`scaleX(0) → fraction`, von links) bzw. vertikal (`scaleY`, von unten). Spätere
/// Wertänderungen gleiten sanft zum neuen Wert statt erneut von 0 zu starten.
private struct GrowModifier: ViewModifier {
    let fraction: Double
    let axis: Axis
    let delay: Double
    var anchor: UnitPoint? = nil
    @State private var shown: Double = 0
    @State private var didIntro = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let value = CGFloat(max(shown, 0.0001))
        return content
            .scaleEffect(x: axis == .horizontal ? value : 1, y: axis == .vertical ? value : 1,
                         anchor: anchor ?? (axis == .horizontal ? .leading : .bottom))
            .onAppear { update(fraction) }
            .onChange(of: fraction) { _, newValue in update(newValue) }
    }

    private func update(_ target: Double) {
        if reduceMotion {
            shown = target
            didIntro = true
        } else if !didIntro {
            didIntro = true
            withAnimation(VelaMotion.enter(VelaMotion.slow).delay(min(delay, 0.2))) { shown = target }
        } else {
            withAnimation(VelaMotion.standard(VelaMotion.slow)) { shown = target }
        }
    }
}

extension View {
    func fadeUp(_ index: Int = 0) -> some View {
        modifier(FadeUpModifier(index: index))
    }

    /// Breite als Anteil 0…1, wächst beim ersten Erscheinen von links.
    func growX(fraction: Double = 1, delay: Double = 0, anchor: UnitPoint = .leading) -> some View {
        modifier(GrowModifier(fraction: fraction, axis: .horizontal, delay: delay, anchor: anchor))
    }

    /// Wächst beim ersten Erscheinen von unten (volle Höhe = Rahmen der View).
    func growY(delay: Double = 0) -> some View {
        modifier(GrowModifier(fraction: 1, axis: .vertical, delay: delay))
    }
}

// MARK: - Zahlen

/// Große Kennzahl. Vela: Zahlen zählen nicht hoch – der Wert steht sofort da, spätere Änderungen wechseln
/// per `.numericText()` in 160 ms. `nil` zeigt einen Platzhalter.
struct AnimatedNumber: View {
    let value: Double?
    var decimals: Int = 0
    var placeholder: String = "–"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let value {
                Text(String(format: "%.\(decimals)f", value))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: value))
            } else {
                Text(placeholder)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : PremiumMotion.roll, value: value)
    }
}

// MARK: - 270°-Gauge

/// Offener Bogen (Standard 270°, offene Seite unten) nach dem `gauge()`-Helfer aus dem Briefing: grauer
/// Track, optional ein breiteres Zielbereich-Band (Kennzahlfarbe 22 %, Strich +8) und der farbige
/// Wertbogen mit weichem Schein, der sich beim ersten Erscheinen in 1600 ms zeichnet.
struct ArcGauge: View {
    /// Füllgrad 0…1 (`nil` = noch kein Wert, nur der Track).
    let fraction: Double?
    let color: Color
    var lineWidth: CGFloat = 6
    var sweep: Double = 270
    /// Zielbereich als Anteile 0…1 (z.B. 12/21…15/21).
    var band: ClosedRange<Double>? = nil
    var glowRadius: CGFloat = 8
    /// Abstand des Bogens (Mittellinie) vom Rand – Standard: halbe Strichstärke (+4 mit Band).
    /// Die Detailseiten-Hero (210 pt, r 92) nutzt 13, die Startseiten-Gauges (86 pt, r 36) 7.
    var inset: CGFloat? = nil

    @State private var drawn: Double = 0
    @State private var didIntro = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sweepFraction: Double { sweep / 360 }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: sweepFraction)
                .stroke(VelaColor.dataGrid, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            if let band {
                Circle()
                    .trim(from: sweepFraction * Statistics.clamp(band.lowerBound, 0, 1),
                          to: sweepFraction * Statistics.clamp(band.upperBound, 0, 1))
                    .stroke(color.opacity(0.22), style: StrokeStyle(lineWidth: lineWidth + 8, lineCap: .butt))
            }
            Circle()
                .trim(from: 0, to: sweepFraction * drawn)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                // Pulse: kein Schein – `glowRadius` bleibt nur für bestehende Aufrufe.
                .opacity(drawn > 0.001 ? 1 : 0)
        }
        .padding(inset ?? (lineWidth / 2 + (band == nil ? 0 : 4)))
        .rotationEffect(.degrees(90 + (360 - sweep) / 2))
        .onAppear { update(fraction) }
        .onChange(of: fraction) { _, newValue in update(newValue) }
    }

    private func update(_ target: Double?) {
        guard let target else {
            drawn = 0
            return
        }
        let clamped = Statistics.clamp(target, 0, 1)
        if reduceMotion {
            drawn = clamped
            didIntro = true
        } else if !didIntro {
            didIntro = true
            withAnimation(VelaMotion.standard(VelaMotion.reveal)) { drawn = clamped }
        } else {
            withAnimation(VelaMotion.standard(VelaMotion.slow)) { drawn = clamped }
        }
    }
}

/// Status-Punkt (Stress "jetzt", Training "heute"). Vela: steht still – pulsieren darf nur der Live-Puls
/// (`VelaPulseDot`, DESIGN.md §2.6).
struct PulsingDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

// MARK: - Sichtbarkeit für Dauer-Animationen

private struct DecorativeMotionKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// `false`, solange ein Bereich ausgeblendet oder von einer Unterseite verdeckt ist: dekorative
    /// Dauer-Animationen (Kugeln, Pulsieren, Sterne) stehen dann still und kosten keine Energie.
    var decorativeMotion: Bool {
        get { self[DecorativeMotionKey.self] }
        set { self[DecorativeMotionKey.self] = newValue }
    }
}
