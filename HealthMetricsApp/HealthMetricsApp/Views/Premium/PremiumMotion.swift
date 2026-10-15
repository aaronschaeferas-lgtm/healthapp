import SwiftUI
import UIKit

// Bewegungssystem des Premium-Updates (Briefing Abschnitt 3). Alle Einblend-Animationen laufen nur beim
// ERSTEN Erscheinen einer View: der Zustand "schon gezeigt" liegt als `@State` in der jeweiligen View und
// überlebt damit jedes spätere Neuzeichnen (Datenwechsel, Zurückkehren von einer Unterseite). Mit
// "Bewegung reduzieren" (Bedienungshilfen) erscheint alles sofort im Endzustand.

enum PremiumMotion {
    /// `cubic-bezier(.16,1,.3,1)`.
    static func ease(_ duration: Double) -> Animation { .timingCurve(0.16, 1, 0.3, 1, duration: duration) }
    /// easeOutCubic fürs Hochzählen.
    static let countUp = Animation.timingCurve(0.33, 1, 0.68, 1, duration: 0.9)
    /// Unterseite öffnen (iOS-Sheet-Gefühl) bzw. schließen.
    static let push = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.48)
    static let pop = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.36)
    /// Teil 12: rollende Zahlen, `cubic-bezier(.65,0,.35,1)` über 900 ms.
    static let roll = Animation.timingCurve(0.65, 0, 0.35, 1, duration: 0.9)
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
            .animation(reduceMotion ? nil : PremiumMotion.roll, value: value)
    }
}

extension View {
    func rollingNumber<Value: Equatable>(_ value: Value) -> some View {
        modifier(RollingNumberModifier(value: value))
    }
}

// MARK: - Karten-Einblendung

/// `opacity 0→1`, `translateY(14) scale(.985) → none`, 800 ms, gestaffelt je 80 ms.
private struct FadeUpModifier: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .scaleEffect(shown ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(PremiumMotion.ease(0.8).delay(Double(index) * 0.08)) { shown = true }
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
            withAnimation(PremiumMotion.ease(1.1).delay(0.15 + delay)) { shown = target }
        } else {
            withAnimation(PremiumMotion.ease(0.6)) { shown = target }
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

// MARK: - Zahlen hochzählen

/// Animierbarer Text: interpoliert den Zahlenwert selbst, damit er beim Hochzählen durch alle
/// Zwischenwerte läuft. Ziffern in fester Breite (`tabular-nums`), damit nichts springt.
private struct CountingText: View, Animatable {
    var value: Double
    let decimals: Int

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(String(format: "%.\(decimals)f", value))
            .monospacedDigit()
    }
}

/// Große Kennzahl, die beim ersten Erscheinen in 900 ms von 0 hochzählt (easeOutCubic) und danach bei
/// Wertänderungen nur noch kurz zum neuen Wert gleitet. `nil` zeigt einen Platzhalter.
struct AnimatedNumber: View {
    let value: Double?
    var decimals: Int = 0
    var placeholder: String = "–"

    @State private var shown: Double = 0
    @State private var didIntro = false
    /// Nach dem ersten Hochzählen rollen spätere Änderungen Ziffer für Ziffer (Teil 12).
    @State private var rolling = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if value == nil {
                Text(placeholder)
            } else if rolling {
                Text(String(format: "%.\(decimals)f", shown))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: shown))
            } else {
                CountingText(value: shown, decimals: decimals)
            }
        }
        .onAppear { update(value) }
        .onChange(of: value) { _, newValue in update(newValue) }
    }

    private func update(_ target: Double?) {
        guard let target else { return }
        if reduceMotion {
            shown = target
            didIntro = true
            rolling = true
        } else if !didIntro {
            didIntro = true
            shown = 0
            withAnimation(PremiumMotion.countUp.delay(0.1)) { shown = target }
            // Nach dem Hochzählen auf den rollenden Text umschalten (gleiche Darstellung, kein Sprung).
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { rolling = true }
        } else if rolling {
            withAnimation(PremiumMotion.roll) { shown = target }
        } else {
            withAnimation(PremiumMotion.ease(0.5)) { shown = target }
        }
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
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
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
            withAnimation(PremiumMotion.ease(1.6).delay(0.2)) { drawn = clamped }
        } else {
            withAnimation(PremiumMotion.ease(0.8)) { drawn = clamped }
        }
    }
}

/// Pulsierender Punkt (Stress "jetzt", Training "heute"): Deckkraft 1 ↔ .35, 2400 ms, endlos.
/// Läuft als Core-Animation im Render-Server – eine SwiftUI-Dauerschleife hielt sonst die ganze Oberfläche
/// auf bis zu 120 Bildern/s am Zeichnen, solange der Punkt sichtbar war. Steht still in ausgeblendeten
/// Bereichen (`decorativeMotion`) und bei reduzierter Bewegung.
struct PulsingDot: View {
    let color: Color
    var size: CGFloat = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.decorativeMotion) private var decorativeMotion

    var body: some View {
        PulseDotLayer(color: UIColor(color), animated: !reduceMotion && decorativeMotion)
            .frame(width: size, height: size)
    }
}

private struct PulseDotLayer: UIViewRepresentable {
    let color: UIColor
    let animated: Bool

    func makeUIView(context: Context) -> PulseDotView { PulseDotView() }

    func updateUIView(_ view: PulseDotView, context: Context) {
        view.configure(color: color, animated: animated)
    }
}

final class PulseDotView: UIView {
    private static let key = "pulse"
    private var animated = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        // Core Animation entfernt Animationen beim Wechsel in den Hintergrund – danach neu starten.
        NotificationCenter.default.addObserver(
            self, selector: #selector(restart), name: UIApplication.willEnterForegroundNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { nil }

    @objc private func restart() {
        updateAnimation()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.width, bounds.height) / 2
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateAnimation()
    }

    func configure(color: UIColor, animated: Bool) {
        backgroundColor = color
        guard animated != self.animated else { return }
        self.animated = animated
        updateAnimation()
    }

    private func updateAnimation() {
        guard animated, window != nil else {
            layer.removeAnimation(forKey: Self.key)
            return
        }
        guard layer.animation(forKey: Self.key) == nil else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.35
        pulse.duration = 1.2
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.isRemovedOnCompletion = false
        layer.add(pulse, forKey: Self.key)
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
