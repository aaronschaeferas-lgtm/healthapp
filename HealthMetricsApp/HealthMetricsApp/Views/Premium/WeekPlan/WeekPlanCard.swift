import SwiftUI

/// Einstieg in die Wochenplanung (Teil 10, `0_startseite-sonntag.png`): Karte über der Tagesform mit
/// animiertem Aurora-Rand (konischer Verlauf, 6 s Umlauf, 1 pt), Lichtreflex alle 3,2 s, Kugel 44 pt,
/// "AYRIAI · KW 41" im Verlauf, Titel, Untertitel und weißer Pille "✦ Planen". Auch im Abend-Intro.
struct WeekPlanCard: View {
    let weekNumber: Int
    let subtitle: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.decorativeMotion) private var decorativeMotion

    private static let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                AuroraOrb(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    AyriGradientLabel(text: "AyriAI · KW \(weekNumber)", size: 10)
                    Text("Nächste Woche planen")
                        .font(AppPalette.font(15.5, .bold))
                        .tracking(-0.15)
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(subtitle)
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 12, weight: .bold))
                    Text("Planen")
                        .font(AppPalette.font(13, .heavy))
                }
                .foregroundStyle(AppPalette.bgApp)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(AppPalette.fillSuccess, in: Capsule())
            }
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 14))
            .frame(minHeight: 76)
            .background(
                LinearGradient(stops: [
                    .init(color: AppPalette.lilac.opacity(0.16), location: 0),
                    .init(color: AppPalette.fillSuccess.opacity(0.07), location: 0.55),
                    .init(color: Color.white.opacity(0.02), location: 1),
                ], startPoint: UnitPoint(x: 0.1, y: 0), endPoint: UnitPoint(x: 0.9, y: 1)),
                in: Self.shape
            )
            .overlay { animatedChrome }
            .contentShape(Self.shape)
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("AyriAI: Nächste Woche planen, Kalenderwoche \(weekNumber). \(subtitle)")
    }

    /// Aurora-Rand (dreht in 6 s) und Lichtreflex (3,2 s, ab 1,2 s) – eine gemeinsame Zeitleiste.
    private var animatedChrome: some View {
        // Dekorative Dauerschleife: 30 Bilder/s, im Hintergrund angehalten.
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active || !decorativeMotion)) { context in
            let clock = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            ZStack {
                Self.shape
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                AppPalette.fillSuccess.opacity(0.7), AppPalette.accentBlue.opacity(0.5),
                                AppPalette.lilac.opacity(0.7), AppPalette.accentCoral.opacity(0.5),
                                AppPalette.fillSuccess.opacity(0.7),
                            ],
                            center: .center,
                            angle: .degrees(clock.truncatingRemainder(dividingBy: 6) / 6 * 360)
                        ),
                        lineWidth: 1
                    )
                if !reduceMotion {
                    SheenSweep(phase: Self.sheenPhase(clock))
                        .clipShape(Self.shape)
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// sheenA: 3,2 s, wandert in den ersten 45 % von links nach rechts, danach Pause.
    private static func sheenPhase(_ clock: Double) -> Double? {
        let cycle = clock.truncatingRemainder(dividingBy: 3.2) / 3.2
        guard cycle < 0.45 else { return nil }
        return UnitBezier(0.42, 0, 0.58, 1).solve(cycle / 0.45)
    }
}

/// Lichtreflex: schräger weißer Streifen (110°), `phase` 0…1 = links außerhalb → rechts außerhalb.
struct SheenSweep: View {
    let phase: Double?

    var body: some View {
        GeometryReader { proxy in
            if let phase {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.3),
                    .init(color: .white.opacity(0.10), location: 0.5),
                    .init(color: .clear, location: 0.7),
                ], startPoint: UnitPoint(x: 0, y: 0.32), endPoint: UnitPoint(x: 1, y: 0.68))
                .offset(x: proxy.size.width * CGFloat(-1 + 2 * phase))
            }
        }
    }
}

/// Großbuchstaben-Label im AyriAI-Verlauf (grün → blau → lila), z.B. "AYRIAI · KW 41".
struct AyriGradientLabel: View {
    let text: String
    var size: CGFloat = 10.5

    var body: some View {
        Text(text.uppercased())
            .font(AppPalette.font(size, .heavy))
            .tracking(size * 0.14)
            .foregroundStyle(LinearGradient(colors: [AppPalette.fillSuccess, AppPalette.accentBlue, AppPalette.lilac], startPoint: .leading, endPoint: .trailing))
            .lineLimit(1)
    }
}
