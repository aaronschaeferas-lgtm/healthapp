import SwiftUI

/// Die Aurora-Kugel der Premium-Animationen (Start-Animation, Morgen-Tour, AyriAI): dunkler Kern mit vier
/// unscharfen Farbflecken, die sich in 7 s einmal drehen, dazu Schatten, Glanzlicht, feiner Rand und ein
/// atmender Halo (3 s). Maße 1:1 aus den Vorlagen (`.orb`, `.halo`), skaliert mit `size`.
struct AuroraOrb: View {
    let size: CGFloat
    var showsHalo = true
    /// Hält Drehung und Atmen an (z.B. wenn die Tour pausiert ist).
    var paused = false
    /// Dauer einer Umdrehung des Innenlebens (beim Laden schneller, Teil 12).
    var period: Double = 7

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Ausgeblendeter Bereich bzw. von einer Unterseite verdeckt → steht still.
    @Environment(\.decorativeMotion) private var decorativeMotion
    /// Teil 12: Langes Drücken auf jede Aurora-Kugel öffnet Frag AyriAI.
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        // Langsame Drehung (7 s) und Atmen (3 s): 30 Bilder/s reichen sichtbar aus und halbieren auf
        // ProMotion-Geräten die Last gegenüber 60/120 Hz. Außerhalb des Vordergrunds steht sie still.
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused || reduceMotion || scenePhase != .active || !decorativeMotion)) { context in
            let clock = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            orb(swirl: clock.truncatingRemainder(dividingBy: period) / period * 360)
                .background {
                    if showsHalo {
                        let breathe = (1 - cos(2 * .pi * clock / 3)) / 2
                        halo
                            .scaleEffect(1 + 0.08 * breathe)
                            .opacity(1 - 0.25 * breathe)
                    }
                }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                Feedback.play(.tick)
                askAyri?()
            },
            including: askAyri == nil ? .subviews : .all
        )
    }

    /// .halo: inset ≈ −42 % der Kugel, radial-gradient(circle, blau .26 35 %, lila .10 55 %, transparent 70 %).
    private var halo: some View {
        let diameter = size * 1.84
        return Circle()
            .fill(RadialGradient(
                stops: [
                    .init(color: AppPalette.accentBlue.opacity(0.26), location: 0.35),
                    .init(color: AppPalette.lilac.opacity(0.10), location: 0.55),
                    .init(color: .clear, location: 0.7),
                ],
                center: .center, startRadius: 0, endRadius: diameter / 2 * 1.414
            ))
            .frame(width: diameter, height: diameter)
            .allowsHitTesting(false)
    }

    private func orb(swirl angle: Double) -> some View {
        ZStack {
            Color(hex: "1A1630")
            // Die unscharfen Flecken einmal rastern und nur noch drehen (statt die Unschärfe in jedem
            // Bild neu zu berechnen).
            swirlSpots
                .drawingGroup()
                .rotationEffect(.degrees(angle))
            RadialGradient(stops: [.init(color: .clear, location: 0.62), .init(color: .black.opacity(0.5), location: 1)],
                           center: .center, startRadius: 0, endRadius: size / 2 * 1.414)
            EllipticalGradient(stops: [.init(color: .white.opacity(0.55), location: 0), .init(color: .clear, location: 0.7)],
                               center: UnitPoint(x: 0.45, y: 0.4), startRadiusFraction: 0, endRadiusFraction: 0.8)
                .frame(width: size * 0.66, height: size * 0.42)
                .position(x: size * 0.45, y: size * 0.29)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
        .shadow(color: .black.opacity(0.9), radius: size * 0.18, y: size * 0.18)
    }

    /// .sw: 136 % der Kugel, vier unscharfe Farbflecken (Unschärfe ≈ 12 % der Größe).
    private var swirlSpots: some View {
        let box = size * 1.36
        let blur = size * 0.12
        let spots: [(x: CGFloat, y: CGFloat, size: CGFloat, color: Color)] = [
            (0.08, 0.08, 0.52, AppPalette.fillSuccess),
            (0.46, 0.10, 0.48, AppPalette.accentBlue),
            (0.42, 0.46, 0.52, AppPalette.accentCoral),
            (0.06, 0.44, 0.48, AppPalette.lilac),
        ]
        return ZStack(alignment: .topLeading) {
            ForEach(spots.indices, id: \.self) { index in
                let spot = spots[index]
                Circle()
                    .fill(spot.color)
                    .frame(width: box * spot.size, height: box * spot.size)
                    .blur(radius: blur)
                    .offset(x: box * spot.x, y: box * spot.y)
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
    }
}

/// Wortmarke "✦ AyriAI" als Verlauf grün → blau → lila.
struct AyriAIWordmark: View {
    var size: CGFloat = 14
    var showsIcon = true

    var body: some View {
        HStack(spacing: 7) {
            if showsIcon {
                Image(systemName: "sparkle")
                    .font(.system(size: size * 0.9, weight: .bold))
            }
            Text("AyriAI")
                .font(AppPalette.font(size, .black))
                .tracking(size * 0.02)
        }
        .foregroundStyle(LinearGradient(colors: [AppPalette.fillSuccess, AppPalette.accentBlue, AppPalette.lilac], startPoint: .leading, endPoint: .trailing))
    }
}
