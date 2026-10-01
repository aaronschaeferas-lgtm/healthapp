import SwiftUI

/// Intro beim ersten Öffnen der App am Tag (Premium-Update, "Intro beim ersten Start des Tages"):
/// vier Farbwolken fliegen in die Mitte und bilden die Aurora-Kugel, darunter erscheinen Datum, Begrüßung,
/// der hochzählende Tagesform-Wert und die Tages-Headline. Nach ~4 s fliegt die Kugel nach oben aus dem
/// Bild, der dunkle Hintergrund blendet aus und gibt die Startseite frei.
///
/// Zwei Phasen (gesteuert von `DashboardView`):
/// - `start == nil`: Die Health-Werte laden noch – nur der dunkle Hintergrund, oben läuft der Island-Ring.
/// - `start != nil`: Werte erfolgreich geladen, das Intro läuft ab diesem Zeitpunkt.
/// Alle Zeiten und Kurven 1:1 aus der Vorlage (CSS-Keyframes, siehe Kommentare), zeitbasiert über
/// `TimelineView` gerechnet.
struct DailyIntroView: View {
    let start: Date?
    let dateText: String
    let greeting: String
    let score: Int?
    let headline: String
    let onSkip: () -> Void

    /// Ab hier wird die Startseite darunter eingeblendet (Hintergrund beginnt bei 4,0 s auszublenden).
    static let revealTime: TimeInterval = 3.95
    /// Danach ist das Intro vollständig ausgeblendet.
    static let totalDuration: TimeInterval = 4.85

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { context in
                let t = start.map { context.date.timeIntervalSince($0) } ?? -1
                ZStack {
                    background(t)
                    if t >= 0 {
                        blobs(t, size: size)
                        orb(t, now: context.date)
                            .position(x: size.width / 2, y: size.height * 0.34)
                        // .ix-text: Oberkante bei 52 % der Höhe, 24 pt Rand.
                        textBlock(t)
                            .frame(width: size.width - 48)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .padding(.top, size.height * 0.52)
                        // Hinweis 44 pt über der Unterkante.
                        skipHint(t)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .padding(.bottom, 44)
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onSkip)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(greeting). Tagesform \(score.map(String.init) ?? "–"). \(headline)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tippen zum Überspringen")
    }

    // MARK: Hintergrund

    /// .ix-bg: radial-gradient(80% 60% at 50% 34%, #0E0D16, #040406 70%), ab 4,0 s in 0,8 s ausblenden.
    private func background(_ t: TimeInterval) -> some View {
        EllipticalGradient(
            stops: [
                .init(color: Color(hex: "0E0D16"), location: 0),
                .init(color: Color(hex: "040406"), location: 0.7),
            ],
            center: UnitPoint(x: 0.5, y: 0.34),
            startRadiusFraction: 0,
            endRadiusFraction: 0.8
        )
        .background(Color(hex: "040406"))
        .opacity(1 - Self.inOut.solve(Self.progress(t, from: 4.0, duration: 0.8)))
    }

    // MARK: Farbwolken

    private struct Blob {
        let color: Color
        let from: CGSize
        let fromScale: CGFloat
        let to: CGSize
        let toScale: CGFloat
        let peak: Double
    }

    private static let blobsSpec: [Blob] = [
        Blob(color: AppPalette.fillSuccess, from: CGSize(width: -190, height: -330), fromScale: 1.3, to: CGSize(width: -12, height: -10), toScale: 0.32, peak: 0.85),
        Blob(color: AppPalette.accentBlue, from: CGSize(width: 200, height: -300), fromScale: 1.2, to: CGSize(width: 14, height: -8), toScale: 0.3, peak: 0.85),
        Blob(color: AppPalette.accentCoral, from: CGSize(width: 190, height: 360), fromScale: 1.3, to: CGSize(width: 10, height: 14), toScale: 0.3, peak: 0.8),
        Blob(color: AppPalette.lilac, from: CGSize(width: -200, height: 330), fromScale: 1.2, to: CGSize(width: -12, height: 12), toScale: 0.32, peak: 0.8),
    ]

    /// fly1–4: 1,5 s ab 0,05 s, cubic-bezier(.45,0,.25,1); Deckkraft 0 → Spitze (30 %) → 0.
    @ViewBuilder
    private func blobs(_ t: TimeInterval, size: CGSize) -> some View {
        if !reduceMotion, t < 1.6 {
            let duration = 1.5, delay = 0.05
            let raw = Self.progress(t, from: delay, duration: duration)
            let move = Self.blobCurve.solve(raw)
            ForEach(Self.blobsSpec.indices, id: \.self) { index in
                let blob = Self.blobsSpec[index]
                let opacity: Double = raw <= 0.3
                    ? blob.peak * Self.blobCurve.solve(raw / 0.3)
                    : blob.peak * (1 - Self.blobCurve.solve((raw - 0.3) / 0.7))
                Circle()
                    .fill(blob.color)
                    .frame(width: 240, height: 240)
                    .blur(radius: 42)
                    .scaleEffect(blob.fromScale + (blob.toScale - blob.fromScale) * move)
                    .offset(x: blob.from.width + (blob.to.width - blob.from.width) * move,
                            y: blob.from.height + (blob.to.height - blob.from.height) * move)
                    .opacity(raw <= 0 ? 0 : opacity)
                    .position(x: size.width / 2, y: size.height * 0.34)
            }
        }
    }

    // MARK: Kugel

    /// .ix-orbwrap (168 pt): orbIn 1,1 s ab 0,95 s (scale .35 → 1, Unschärfe 10 → 0),
    /// orbOut 1 s ab 3,95 s (cubic-bezier(.7,0,.84,0): 330 pt nach oben, scale 3.2, Unschärfe 30, ausblenden).
    private func orb(_ t: TimeInterval, now: Date) -> some View {
        let inP = reduceMotion ? 1 : Self.expoOut.solve(Self.progress(t, from: 0.95, duration: 1.1))
        let outP = Self.orbOutCurve.solve(Self.progress(t, from: 3.95, duration: 1.0))
        let scale = (0.35 + 0.65 * inP) * (1 + 2.2 * outP)
        let blur = 10 * (1 - inP) + 30 * outP
        let opacity = inP * (1 - outP)
        let clock = now.timeIntervalSinceReferenceDate
        // halo: 3 s ease-in-out, bei 50 % scale(1.08), Deckkraft .75
        let haloPhase = reduceMotion ? 0 : (1 - cos(2 * .pi * clock / 3)) / 2
        // swirl: 7 s linear
        let swirlAngle = reduceMotion ? 0 : clock.truncatingRemainder(dividingBy: 7) / 7 * 360

        return ZStack {
            Circle()
                // radial-gradient(circle, …) misst bis zur entferntesten Ecke: 154 · √2 ≈ 218 pt.
                .fill(RadialGradient(
                    stops: [
                        .init(color: AppPalette.accentBlue.opacity(0.26), location: 0.35),
                        .init(color: AppPalette.lilac.opacity(0.10), location: 0.55),
                        .init(color: .clear, location: 0.7),
                    ],
                    center: .center, startRadius: 0, endRadius: 218
                ))
                .frame(width: 308, height: 308)
                .scaleEffect(1 + 0.08 * haloPhase)
                .opacity(1 - 0.25 * haloPhase)

            ZStack {
                Color(hex: "1A1630")
                swirl
                    .rotationEffect(.degrees(swirlAngle))
                RadialGradient(stops: [.init(color: .clear, location: 0.62), .init(color: .black.opacity(0.5), location: 1)],
                               center: .center, startRadius: 0, endRadius: 119)
                EllipticalGradient(stops: [.init(color: .white.opacity(0.55), location: 0), .init(color: .clear, location: 0.7)],
                                   center: UnitPoint(x: 0.45, y: 0.4), startRadiusFraction: 0, endRadiusFraction: 0.8)
                    .frame(width: 168 * 0.66, height: 168 * 0.42)
                    .position(x: 168 * (0.12 + 0.33), y: 168 * (0.08 + 0.21))
            }
            .frame(width: 168, height: 168)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
            .shadow(color: .black.opacity(0.9), radius: 30, y: 30)
        }
        .frame(width: 168, height: 168)
        .scaleEffect(scale)
        .blur(radius: blur)
        .offset(y: -330 * outP)
        .opacity(opacity)
    }

    /// .ix-swirl: 136 % der Kugel, vier unscharfe Farbflecken.
    private var swirl: some View {
        let box: CGFloat = 168 * 1.36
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
                    .blur(radius: 20)
                    .offset(x: box * spot.x, y: box * spot.y)
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
    }

    // MARK: Text

    private func textBlock(_ t: TimeInterval) -> some View {
        // textOut: ab 3,85 s in 0,6 s (cubic-bezier(.65,0,.35,1)) ausblenden, 18 pt hoch, Unschärfe 6.
        let out = Self.inOut.solve(Self.progress(t, from: 3.85, duration: 0.6))
        // track: Laufweite .22em → -.025em in 1,4 s ab 1,6 s.
        let trackP = Self.expoOut.solve(Self.progress(t, from: 1.6, duration: 1.4))
        let tracking = 36 * (0.22 + (-0.025 - 0.22) * trackP)
        // cnt: 0 → Tagesform in 1,3 s ab 2,35 s.
        let countP = Self.expoOut.solve(Self.progress(t, from: 2.35, duration: 1.3))

        return VStack(spacing: 10) {
            PremiumLabel(text: dateText)
                .modifier(BlurIn(progress: blurIn(t, at: 1.45)))
            Text(greeting)
                .font(AppPalette.font(36, .semibold))
                .tracking(tracking)
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .modifier(BlurIn(progress: blurIn(t, at: 1.6)))
            if let score {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Int((Double(score) * countP).rounded()))")
                        .font(AppPalette.font(64, .ultraLight))
                        .tracking(-3.2)
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                    PremiumLabel(text: "Tagesform", color: AppPalette.fillSuccess)
                }
                .padding(.top, 14)
                .modifier(BlurIn(progress: blurIn(t, at: 2.3)))
            }
            Text(headline)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .modifier(BlurIn(progress: blurIn(t, at: 2.85)))
        }
        .opacity(1 - out)
        .offset(y: -18 * out)
        .blur(radius: 6 * out)
    }

    private func skipHint(_ t: TimeInterval) -> some View {
        let out = Self.progress(t, from: 3.85, duration: 0.4)
        return Text("Tippen zum Überspringen")
            .font(AppPalette.font(12))
            .foregroundStyle(AppPalette.textMuted)
            .modifier(BlurIn(progress: blurIn(t, at: 1.8)))
            .opacity(1 - out)
    }

    /// blurIn: 0,9 s, cubic-bezier(.16,1,.3,1).
    private func blurIn(_ t: TimeInterval, at delay: TimeInterval) -> Double {
        reduceMotion ? (t >= delay ? 1 : 0) : Self.expoOut.solve(Self.progress(t, from: delay, duration: 0.9))
    }

    // MARK: Zeitkurven

    private static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    private static let inOut = UnitBezier(0.65, 0, 0.35, 1)
    private static let blobCurve = UnitBezier(0.45, 0, 0.25, 1)
    private static let orbOutCurve = UnitBezier(0.7, 0, 0.84, 0)

    private static func progress(_ t: TimeInterval, from start: TimeInterval, duration: TimeInterval) -> Double {
        min(1, max(0, (t - start) / duration))
    }
}

/// opacity 0 → 1, Unschärfe 12 → 0, 8 pt von unten.
private struct BlurIn: ViewModifier {
    let progress: Double

    func body(content: Content) -> some View {
        content
            .opacity(progress)
            .blur(radius: 12 * (1 - progress))
            .offset(y: 8 * (1 - progress))
    }
}
