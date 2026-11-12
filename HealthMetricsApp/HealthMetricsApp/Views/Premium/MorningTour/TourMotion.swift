import SwiftUI

// Zeitbasierte Animationen der Morgen-Tour: Jeder Schritt bekommt seine Laufzeit `t` (Sekunden seit
// Schrittbeginn, steht still, solange die Tour pausiert ist) und berechnet daraus die CSS-Keyframes der
// Vorlage (`tIn`, `popIn`, `gx`, Zähler). So hält "Gedrückt halten" wirklich alles an.

enum TourMotion {
    static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    static let spring = UnitBezier(0.34, 1.56, 0.64, 1)

    static func progress(_ t: Double, delay: Double, duration: Double) -> Double {
        min(1, max(0, (t - delay) / duration))
    }

    /// cubic-bezier(.16,1,.3,1) über `duration` ab `delay`.
    static func ease(_ t: Double, delay: Double, duration: Double) -> Double {
        expoOut.solve(progress(t, delay: delay, duration: duration))
    }
}

/// tIn: 0,9 s, opacity 0 → 1, 16 pt von unten, Unschärfe 8 → 0.
private struct TourTextIn: ViewModifier {
    let t: Double
    let delay: Double

    func body(content: Content) -> some View {
        let p = TourMotion.ease(t, delay: delay, duration: 0.9)
        return content
            .opacity(p)
            .offset(y: 16 * (1 - p))
    }
}

/// popIn: 0,7 s federnd, scale .6 → 1.
private struct TourPopIn: ViewModifier {
    let t: Double
    let delay: Double

    func body(content: Content) -> some View {
        let raw = TourMotion.progress(t, delay: delay, duration: 0.7)
        let e = TourMotion.spring.solve(raw)
        return content
            .scaleEffect(raw <= 0 ? 0.6 : 0.6 + 0.4 * e)
            .opacity(raw <= 0 ? 0 : min(1, e * 1.4))
    }
}

extension View {
    func tourIn(_ t: Double, _ delay: Double) -> some View { modifier(TourTextIn(t: t, delay: delay)) }
    func tourPop(_ t: Double, _ delay: Double) -> some View { modifier(TourPopIn(t: t, delay: delay)) }
}

/// Unscharfes Ausblenden beim Schrittwechsel (250 ms).
struct TourBlurOut: ViewModifier {
    let amount: Double

    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
    }
}

extension AnyTransition {
    static var tourStepOut: AnyTransition {
        .asymmetric(insertion: .identity, removal: .modifier(active: TourBlurOut(amount: 1), identity: TourBlurOut(amount: 0)))
    }
}

/// CSS-`cubic-bezier(x1,y1,x2,y2)` als Zeitkurve: `solve(x)` liefert den Fortschritt y zum Zeitanteil x.
/// Auch von Start-Animation und Morgen-Tour genutzt.
struct UnitBezier {
    private let cx, bx, ax, cy, by, ay: Double

    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        cx = 3 * x1; bx = 3 * (x2 - x1) - cx; ax = 1 - cx - bx
        cy = 3 * y1; by = 3 * (y2 - y1) - cy; ay = 1 - cy - by
    }

    private func sampleX(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
    private func sampleY(_ t: Double) -> Double { ((ay * t + by) * t + cy) * t }
    private func derivativeX(_ t: Double) -> Double { (3 * ax * t + 2 * bx) * t + cx }

    func solve(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        var t = x
        for _ in 0..<8 {
            let error = sampleX(t) - x
            if abs(error) < 1e-5 { return sampleY(t) }
            let d = derivativeX(t)
            if abs(d) < 1e-6 { break }
            t -= error / d
        }
        // Fallback: Bisektion
        var lo = 0.0, hi = 1.0
        t = x
        for _ in 0..<20 {
            let value = sampleX(t)
            if abs(value - x) < 1e-5 { break }
            if value < x { lo = t } else { hi = t }
            t = (lo + hi) / 2
        }
        return sampleY(t)
    }
}
