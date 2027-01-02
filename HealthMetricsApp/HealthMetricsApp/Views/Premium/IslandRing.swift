import SwiftUI
import UIKit

/// Lade-Anzeige "Island-Ring" (1:1 nach `island-ring-demo.html`): Solange Health-Daten laden, läuft ein
/// Farbverlauf-Ring (mit weichem Schein) um die Dynamic Island, die Insel "atmet" leicht. Nach dem Laden
/// leuchtet der Ring einmal im vollen Farbkreis auf und blendet aus, die Insel ploppt kurz.
/// Auf Geräten ohne Dynamic Island wird eine gleich große schwarze Pille unter der Statusleiste gezeigt.
struct IslandRing: View {
    let isLoading: Bool

    private enum Phase { case idle, loading, done }

    // Maße aus der Vorlage: Insel 126 × 37 (Radius 19), Ring 5 pt außen herum (Radius 24).
    private static let pillSize = CGSize(width: 126, height: 37)
    private static let ringOutset: CGFloat = 5
    /// Ring mindestens so lange zeigen, damit er nicht flackert (MIN_VISIBLE).
    private static let minVisible: TimeInterval = 0.9
    private static let doneDuration: TimeInterval = 1.3
    private static let spinPeriod: TimeInterval = 1.6

    @State private var phase: Phase = .idle
    @State private var phaseStart = Date()
    @State private var loadStart = Date()
    @State private var sequence = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if phase != .idle {
                TimelineView(.animation) { context in
                    islandLayer(at: context.date)
                }
                .frame(width: Self.pillSize.width, height: Self.pillSize.height)
                .padding(.top, Self.islandTop)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if isLoading { start() } }
        .onChange(of: isLoading) { _, loading in
            loading ? start() : done()
        }
    }

    // MARK: - Darstellung

    private func islandLayer(at date: Date) -> some View {
        let t = max(0, date.timeIntervalSince(phaseStart))
        let angle = reduceMotion ? 0 : date.timeIntervalSinceReferenceDate
            .truncatingRemainder(dividingBy: Self.spinPeriod) / Self.spinPeriod * 360

        var ringOpacity = 0.0
        var glowOpacity = 0.0
        var fullOpacity = 0.0
        var scale = CGSize(width: 1, height: 1)

        switch phase {
        case .loading:
            // opacity .6s cubic-bezier(.16,1,.3,1); Schein auf .85; reduzierte Bewegung: .6
            let fadeIn = Self.expoOut.solve(min(1, t / 0.6))
            ringOpacity = (reduceMotion ? 0.6 : 1) * fadeIn
            glowOpacity = (reduceMotion ? 0.6 : 0.85) * fadeIn
            if !reduceMotion {
                // ir-breathe: 2.4s ease-in-out, bei 50 % scale(1.015)
                let s = 1 + 0.0075 * (1 - cos(2 * .pi * t / 2.4))
                scale = CGSize(width: s, height: s)
            }
        case .done:
            // ir-flash: 0–35 % voll sichtbar, danach mit cubic-bezier(.16,1,.3,1) auf 0
            let hold = Self.doneDuration * 0.35
            let flash = t < hold ? 1 : 1 - Self.expoOut.solve(min(1, (t - hold) / (Self.doneDuration - hold)))
            ringOpacity = flash
            glowOpacity = flash
            fullOpacity = min(1, t / 0.25)
            if !reduceMotion { scale = Self.pop(at: t) }
        case .idle:
            break
        }

        let ringSize = CGSize(width: Self.pillSize.width + 2 * Self.ringOutset,
                              height: Self.pillSize.height + 2 * Self.ringOutset)

        return ZStack {
            ring(lineWidth: 3, angle: angle, fullOpacity: fullOpacity)
                .frame(width: ringSize.width, height: ringSize.height)
                .blur(radius: 7)
                .opacity(glowOpacity)
            ring(lineWidth: 2, angle: angle, fullOpacity: fullOpacity)
                .frame(width: ringSize.width, height: ringSize.height)
                .opacity(ringOpacity)
            RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                .fill(Color.black)
                .scaleEffect(x: scale.width, y: scale.height)
        }
    }

    private func ring(lineWidth: CGFloat, angle: Double, fullOpacity: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        return ZStack {
            shape.strokeBorder(Self.spinGradient(angle), lineWidth: lineWidth)
            if fullOpacity > 0 {
                shape.strokeBorder(Self.fullGradient(angle), lineWidth: lineWidth)
                    .opacity(fullOpacity)
            }
        }
    }

    /// conic-gradient: transparent bis 150°, dann Lila → Blau → Mint → fast Weiß, bei 360° wieder transparent.
    /// CSS beginnt oben (0°), SwiftUI rechts – daher −90°.
    private static func spinGradient(_ angle: Double) -> AngularGradient {
        AngularGradient(
            gradient: Gradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .clear, location: 150.0 / 360),
                .init(color: Color(hex: "B79CF0"), location: 210.0 / 360),
                .init(color: Color(hex: "8FD4FF"), location: 260.0 / 360),
                .init(color: Color(hex: "5CF0C0"), location: 310.0 / 360),
                .init(color: Color(hex: "F4FFFB"), location: 350.0 / 360),
                .init(color: .clear, location: 1)
            ]),
            center: .center,
            angle: .degrees(angle - 90)
        )
    }

    /// Voller Farbkreis für das Aufleuchten nach dem Laden.
    private static func fullGradient(_ angle: Double) -> AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [
                Color(hex: "5CF0C0"), Color(hex: "8FD4FF"), Color(hex: "B79CF0"), Color(hex: "FDB27E"), Color(hex: "5CF0C0")
            ]),
            center: .center,
            angle: .degrees(angle - 90)
        )
    }

    /// ir-pop: Insel wächst in 0,28 s auf scale(1.07, 1.12) (federnde Kurve cubic-bezier(.34,1.56,.64,1))
    /// und schrumpft danach in 0,62 s weich und ohne Unterschwingen wieder exakt auf ihre normale Größe
    /// (ease-in-out) – sie wird also nicht kurz kleiner als normal, sondern gleitet zurück.
    private static func pop(at t: TimeInterval) -> CGSize {
        let grow = 0.28, shrink = 0.62
        if t < grow {
            let e = overshoot.solve(t / grow)
            return CGSize(width: 1 + 0.07 * e, height: 1 + 0.12 * e)
        }
        if t < grow + shrink {
            let e = shrinkBack.solve((t - grow) / shrink)
            return CGSize(width: 1.07 - 0.07 * e, height: 1.12 - 0.12 * e)
        }
        return CGSize(width: 1, height: 1)
    }

    private static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    private static let overshoot = UnitBezier(0.34, 1.56, 0.64, 1)
    private static let shrinkBack = UnitBezier(0.45, 0, 0.25, 1)

    /// Oberkante der Insel: Geräte mit Dynamic Island haben einen oberen Safe-Area-Abstand ≥ 51 pt
    /// (59 bzw. 62), die Insel sitzt dann 11 pt (bzw. 14 pt bei 62) unter der Displaykante.
    /// Ohne Insel: knapp unter der Statusleiste.
    private static var islandTop: CGFloat {
        let inset = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?.safeAreaInsets.top ?? 0
        if inset >= 51 { return inset >= 62 ? 14 : 11 }
        return inset + 6
    }

    // MARK: - Ablauf (IslandRing.start / done aus der Vorlage)

    private func start() {
        sequence += 1
        let now = Date()
        loadStart = now
        phaseStart = now
        withAnimation(.easeOut(duration: 0.2)) { phase = .loading }
    }

    private func done() {
        guard phase == .loading else { return }
        sequence += 1
        let current = sequence
        let wait = max(0, Self.minVisible - Date().timeIntervalSince(loadStart))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard current == sequence else { return }
            phaseStart = Date()
            phase = .done
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.doneDuration) {
                guard current == sequence else { return }
                withAnimation(.easeOut(duration: 0.25)) { phase = .idle }
            }
        }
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
