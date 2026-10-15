import SwiftUI

/// AyriAI-Zeichen im Pulse-Stil (ersetzt die bunte Aurora-Kugel, Name und Schnittstelle bleiben): dunkle
/// Scheibe mit feiner Teal-Spur, ein Teal-Bogen kreist langsam (`period`), dazu ein ruhig atmender Ring (3 s).
/// Keine Verläufe, kein Schein. Langes Drücken öffnet weiterhin Frag AyriAI.
struct AuroraOrb: View {
    let size: CGFloat
    var showsHalo = true
    /// Hält Drehen und Atmen an (z.B. wenn die Tour pausiert ist).
    var paused = false
    /// Dauer einer Umdrehung des Bogens (beim Laden schneller, Teil 12).
    var period: Double = 7

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Ausgeblendeter Bereich bzw. von einer Unterseite verdeckt → steht still.
    @Environment(\.decorativeMotion) private var decorativeMotion
    /// Teil 12: Langes Drücken auf jedes AyriAI-Zeichen öffnet Frag AyriAI.
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        // 30 Bilder/s reichen für die ruhige Bewegung; außerhalb des Vordergrunds steht sie still.
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused || reduceMotion || scenePhase != .active || !decorativeMotion)) { context in
            let clock = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            let breathe = (1 - cos(2 * .pi * clock / 3)) / 2
            ring(angle: clock.truncatingRemainder(dividingBy: period) / period * 360)
                .background {
                    if showsHalo {
                        Circle()
                            .strokeBorder(AppPalette.fillSuccess.opacity(0.35 - 0.2 * breathe), lineWidth: 1)
                            .frame(width: size * (1.28 + 0.1 * breathe), height: size * (1.28 + 0.1 * breathe))
                            .allowsHitTesting(false)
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

    private func ring(angle: Double) -> some View {
        let width = max(2, size * 0.07)
        return ZStack {
            Circle().fill(AppPalette.surface)
            Circle()
                .strokeBorder(AppPalette.fillSuccess.opacity(0.18), lineWidth: width)
            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .padding(width / 2)
                .rotationEffect(.degrees(angle - 90))
            Circle()
                .fill(AppPalette.fillSuccess)
                .frame(width: size * 0.16, height: size * 0.16)
        }
        .frame(width: size, height: size)
    }
}

/// Wortmarke "✦ AyriAI" in Teal.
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
        // Pulse: einfarbig Teal statt Verlauf.
        .foregroundStyle(AppPalette.fillSuccess)
    }
}
