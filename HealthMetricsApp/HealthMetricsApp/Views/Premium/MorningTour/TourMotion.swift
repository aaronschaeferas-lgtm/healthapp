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
            .blur(radius: 8 * (1 - p))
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
            .blur(radius: 10 * amount)
    }
}

extension AnyTransition {
    static var tourStepOut: AnyTransition {
        .asymmetric(insertion: .identity, removal: .modifier(active: TourBlurOut(amount: 1), identity: TourBlurOut(amount: 0)))
    }
}

/// Schimmernder Platzhalter (`.sk` aus Teil 4).
struct ShimmerBar: View {
    let t: Double
    var width: CGFloat? = nil
    var height: CGFloat = 14

    var body: some View {
        let phase = (t.truncatingRemainder(dividingBy: 1.6)) / 1.6
        RoundedRectangle(cornerRadius: height / 2, style: .continuous)
            .fill(LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.04), location: max(0, 1 - phase * 1.5 - 0.2)),
                    .init(color: .white.opacity(0.10), location: max(0, min(1, 1.2 - phase * 1.5))),
                    .init(color: .white.opacity(0.04), location: min(1, 1.4 - phase * 1.5 + 0.2)),
                ],
                startPoint: .leading, endPoint: .trailing
            ))
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}
