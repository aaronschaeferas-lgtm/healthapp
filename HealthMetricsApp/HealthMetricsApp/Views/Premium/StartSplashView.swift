import SwiftUI

/// Start-Animation bei jedem Kaltstart (Teil 7, `Start.dc.html`, Pulse: Verlauf und Wortmarke „VELA“): mittig
/// das AyriAI-Zeichen (80 pt), drei leuchtende Bögen kreisen um sie (grün r 62 / 28 % / 1,4 s · blau r 76 /
/// 22 % / 1,9 s rückwärts · coral r 90 / 18 % / 2,6 s), bis die Daten da sind. Dann schließen sich die
/// Bögen zu Kreisen (0,55 s) und die Kugel federt (`ready`); 450 ms später fliegt alles nach oben, wird
/// groß, unscharf und durchsichtig, der Splash blendet aus (`exit`). Die Zeitpunkte setzt `DashboardView`.
struct StartSplashView: View {
    let loadingSince: Date
    let readyAt: Date?
    let exitAt: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct ArcSpec {
        let radius: CGFloat
        let visible: CGFloat
        let period: Double
        let reverse: Bool
        let color: Color
    }

    private static let arcs: [ArcSpec] = [
        ArcSpec(radius: 62, visible: 0.28, period: 1.4, reverse: false, color: AppPalette.fillSuccess),
        ArcSpec(radius: 76, visible: 0.22, period: 1.9, reverse: true, color: AppPalette.accentBlue),
        ArcSpec(radius: 90, visible: 0.18, period: 2.6, reverse: false, color: AppPalette.accentCoral),
    ]

    private static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    private static let spring = UnitBezier(0.34, 1.56, 0.64, 1)
    private static let exitCurve = UnitBezier(0.7, 0, 0.84, 0)
    private static let ease = UnitBezier(0.25, 0.1, 0.25, 1)

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation) { context in
                let now = context.date
                let t = now.timeIntervalSince(loadingSince)
                let close = readyAt.map { Self.expoOut.solve(Self.progress(now.timeIntervalSince($0), duration: 0.55)) } ?? 0
                let exit = exitAt.map { Self.exitCurve.solve(Self.progress(now.timeIntervalSince($0), duration: 0.9)) } ?? 0
                let backdrop = exitAt.map { 1 - Self.ease.solve(Self.progress(now.timeIntervalSince($0) - 0.05, duration: 0.7)) } ?? 1

                ZStack {
                    // Pulse: Hintergrund-Verlauf statt Schwarz.
                    AppPalette.bgGradient
                        .opacity(backdrop)

                    VStack(spacing: 30) {
                    ZStack {
                        ForEach(Self.arcs.indices, id: \.self) { index in
                            let arc = Self.arcs[index]
                            let turns = reduceMotion ? 0 : t / arc.period * (arc.reverse ? -1 : 1)
                            Circle()
                                .trim(from: 0, to: arc.visible + (1 - arc.visible) * close)
                                .stroke(arc.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .frame(width: arc.radius * 2, height: arc.radius * 2)
                                .rotationEffect(.degrees(turns * 360 - 90))
                        }
                        AuroraOrb(size: 80)
                            .scaleEffect(orbPop(now))
                    }
                    .frame(width: 220, height: 220)
                    // Wortmarke in Montserrat ExtraBold, Versalien mit weiter Laufweite.
                    Text("Vela")
                        .font(AppPalette.headline(34, .heavy))
                        .textCase(.uppercase)
                        .tracking(34 * 0.3)
                        .foregroundStyle(AppPalette.textPrimary)
                    }
                    .scaleEffect(1 + 1.8 * exit)
                    .blur(radius: 26 * exit)
                    .opacity(reduceMotion ? 1 - (exitAt == nil ? 0 : backdropFade(now)) : 1 - exit)
                    .offset(y: -300 * exit)
                    .position(x: proxy.size.width / 2, y: proxy.size.height * 0.42)
                    .opacity(Self.fadeIn(t))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(exitAt == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vela Health lädt deine Werte")
    }

    /// stPop: ab 0,05 s nach `ready` in 0,6 s auf 1.12 und zurück (federnd).
    private func orbPop(_ now: Date) -> CGFloat {
        guard let readyAt, !reduceMotion else { return 1 }
        let p = Self.progress(now.timeIntervalSince(readyAt) - 0.05, duration: 0.6)
        if p <= 0 || p >= 1 { return 1 }
        if p < 0.4 { return 1 + 0.12 * Self.spring.solve(p / 0.4) }
        return 1.12 - 0.12 * Self.spring.solve((p - 0.4) / 0.6)
    }

    private func backdropFade(_ now: Date) -> Double {
        guard let exitAt else { return 0 }
        return Self.progress(now.timeIntervalSince(exitAt), duration: 0.4)
    }

    /// Kurzes Einblenden beim Start, damit der Übergang vom Launch-Screen nicht springt.
    private static func fadeIn(_ t: TimeInterval) -> Double { progress(t, duration: 0.25) }

    private static func progress(_ t: TimeInterval, duration: TimeInterval) -> Double {
        min(1, max(0, t / duration))
    }
}
