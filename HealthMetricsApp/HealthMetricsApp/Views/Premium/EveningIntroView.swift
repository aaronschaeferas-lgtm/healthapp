import SwiftUI

/// Abend-Intro beim ersten Öffnen am Abend (Teil 8, `Abend-Intro.dc.html`): Nachthimmel mit sinkendem
/// Sonnenuntergangs-Schein, die Aurora-Kugel (zugleich Ladeanzeige) verwandelt sich in den Mond, der zur
/// Sichel wird; Sterne, Sternschnuppe, Begrüßung, Zeitleiste jetzt → Runterfahren → Bett → Wecker,
/// Tagesbilanz und die Auswahl "Abend vorbereiten" (Planer) oder "Zum Dashboard". Alle Zeiten 1:1 aus der
/// Vorlage. Die Mond-Verwandlung (ab 1,0 s) startet erst, wenn `dataReady` – höchstens 8 s Wartezeit.
struct EveningIntroView: View {
    struct Content {
        let dateText: String
        let greeting: String
        let bedtime: Date
        let windDown: Date
        let wake: Date
        let steps: String
        let strain: String
        let top3: String
        let routineDone: Int
        let routineTotal: Int
    }

    enum Choice { case planner, dashboard }

    let content: Content
    let dataReady: Bool
    /// Position des Mond-Symbols im Abendroutine-Kasten (Ziel bei "Zum Dashboard").
    let dashboardTarget: CGRect
    /// Auswahl getroffen – Ziel öffnen (die Ebene animiert danach selbst aus).
    let onChoose: (Choice) -> Void
    /// Vollständig ausgeblendet.
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start = Date()
    @State private var readyAt: Date?
    @State private var skipped = false
    @State private var choice: Choice?
    @State private var choiceAt: Date?

    private static let lilac = AppPalette.lilac
    private static let gold = Color(hex: "E8B84B")

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            TimelineView(.animation) { context in
                let now = context.date
                let times = clock(now)
                let exit = choiceAt.map { min(1, max(0, now.timeIntervalSince($0) / 0.9)) } ?? 0
                ZStack {
                    sky(times.t)
                        .opacity(1 - min(1, exit / 0.75))
                    stars(times, now: now, size: size)
                        .opacity(1 - min(1, exit / 0.6))
                    shootingStar(times.m)
                    orbAndMoon(times, now: now, size: size, exit: exit)
                    texts(times.m, now: now)
                        .position(x: size.width / 2, y: y(318, size) + 48)
                        .opacity(1 - min(1, exit / 0.4))
                    timeline(times.m, now: now)
                        .frame(width: size.width - 48)
                        .position(x: size.width / 2, y: y(452, size) + 18)
                        .opacity(1 - min(1, exit / 0.4))
                    tiles(times.m)
                        .frame(width: size.width - 48)
                        .position(x: size.width / 2, y: y(530, size) + 28)
                        .opacity(1 - min(1, exit / 0.4))
                    choices(times.m, now: now)
                        .frame(width: size.width - 32)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 36)
                        .opacity(1 - min(1, exit / 0.3))
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { if choice == nil { skipped = true } }
        .onAppear {
            start = Date()
            if dataReady { readyAt = Date() }
        }
        .onChange(of: dataReady) { _, ready in
            if ready, readyAt == nil { readyAt = Date() }
        }
        .accessibilityElement(children: .contain)
    }

    /// Positionen der Vorlage (844 pt hoch) auf die Bildschirmhöhe übertragen.
    private func y(_ value: CGFloat, _ size: CGSize) -> CGFloat {
        value * min(1, size.height / 844)
    }

    // MARK: Zeit

    /// `t`: seit Start. `m`: Zeitachse der Mond-Phase – bleibt bei 1,0 s stehen, bis die Daten da sind
    /// (höchstens 8 s), danach läuft sie weiter.
    private func clock(_ now: Date) -> (t: Double, m: Double) {
        if skipped || reduceMotion { return (99, 99) }
        let t = now.timeIntervalSince(start)
        let ready = readyAt.map { $0.timeIntervalSince(start) } ?? (t > 8 ? 8 : nil)
        guard let ready else { return (t, min(t, 1.0)) }
        let shift = max(0, ready - 1.0)
        return (t, t - shift)
    }

    private static func p(_ t: Double, _ delay: Double, _ duration: Double) -> Double {
        min(1, max(0, (t - delay) / duration))
    }

    private static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    private static let inOut = UnitBezier(0.65, 0, 0.35, 1)
    private static let sinkCurve = UnitBezier(0.45, 0, 0.2, 1)
    private static let shootCurve = UnitBezier(0.4, 0, 0.2, 1)
    private static let spring = UnitBezier(0.34, 1.56, 0.64, 1)
    private static let ease = UnitBezier(0.25, 0.1, 0.25, 1)

    // MARK: Himmel

    private func sky(_ t: Double) -> some View {
        let sink = Self.sinkCurve.solve(Self.p(t, 0.1, 2.6))
        return ZStack {
            LinearGradient(stops: [
                .init(color: Color(hex: "05060C"), location: 0),
                .init(color: Color(hex: "0A0F24"), location: 0.45),
                .init(color: Color(hex: "141633"), location: 0.7),
                .init(color: Color(hex: "060608"), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            GeometryReader { proxy in
                let w = proxy.size.width * 1.4, h = proxy.size.height * 0.8
                EllipticalGradient(stops: [
                    .init(color: AppPalette.accentCoral.opacity(0.55), location: 0),
                    .init(color: AppPalette.age.opacity(0.25), location: 0.35),
                    .init(color: AppPalette.lilac.opacity(0.12), location: 0.6),
                    .init(color: .clear, location: 0.75),
                ], center: UnitPoint(x: 0.5, y: 0.3))
                .frame(width: w, height: h)
                .blur(radius: 28)
                .opacity(1 - 0.65 * sink)
                .position(x: proxy.size.width / 2, y: proxy.size.height * 1.4 - h / 2 + h * CGFloat(-0.18 + 0.4 * sink))
            }
        }
    }

    private static let starSpec: [(x: CGFloat, y: CGFloat, size: CGFloat, delay: Double, twinkle: Double)] = [
        (176, 235, 2.9, 1.31, 1.76), (72, 215, 2.6, 0.73, 0.91), (35, 340, 2.4, 1.98, 2.89), (255, 259, 1.5, 1.34, 0.18),
        (74, 102, 2.0, 1.22, 2.53), (202, 269, 2.4, 1.24, 0.83), (389, 418, 2.7, 1.04, 0.69), (113, 29, 2.6, 1.79, 1.16),
        (374, 356, 1.6, 1.87, 1.41), (382, 167, 2.3, 1.69, 0.81), (34, 140, 2.9, 0.77, 0.74), (39, 25, 2.6, 1.38, 1.34),
        (74, 307, 2.4, 0.76, 1.26), (83, 113, 2.9, 1.03, 2.65), (82, 166, 2.7, 0.74, 2.97), (83, 108, 2.6, 1.01, 0.22),
        (35, 245, 2.3, 1.12, 1.36), (374, 203, 2.8, 0.86, 0.46), (354, 343, 1.6, 1.64, 2.82), (77, 399, 2.8, 1.19, 0.31),
        (15, 404, 2.5, 0.96, 2.47), (233, 123, 2.5, 0.70, 0.69), (218, 358, 2.3, 1.88, 0.61), (6, 113, 2.0, 0.85, 1.11),
        (223, 55, 2.8, 1.97, 1.97), (270, 245, 1.5, 0.63, 2.73), (273, 404, 2.3, 1.28, 2.19), (124, 420, 2.2, 1.63, 2.70),
        (287, 296, 2.8, 1.09, 2.06), (351, 366, 2.6, 1.81, 1.72), (244, 161, 2.3, 0.71, 1.92), (387, 370, 2.5, 1.63, 1.74),
        (172, 352, 2.6, 0.64, 1.80), (188, 97, 2.5, 1.46, 2.76), (100, 5, 2.4, 0.88, 0.51), (353, 277, 2.8, 1.06, 2.00),
        (77, 181, 2.8, 1.83, 1.15), (227, 133, 2.1, 1.77, 2.55), (277, 399, 1.7, 1.23, 0.83), (83, 174, 2.3, 1.04, 2.52),
        (383, 190, 1.3, 1.82, 0.12), (276, 240, 2.6, 0.63, 0.41),
    ]

    /// 42 Sterne: blenden versetzt ein (1 s) und funkeln danach (3 s).
    private func stars(_ times: (t: Double, m: Double), now: Date, size: CGSize) -> some View {
        let clock = reduceMotion ? 0 : now.timeIntervalSince(start)
        let scaleX = size.width / 390
        return Canvas { context, _ in
            for star in Self.starSpec {
                let appear = reduceMotion || skipped ? 0.85 : 0.85 * Self.ease.solve(Self.p(times.t, star.delay, 1.0))
                guard appear > 0 else { continue }
                let phase = clock > star.twinkle ? (1 - cos(2 * .pi * (clock - star.twinkle) / 3)) / 2 : 0
                let opacity = appear * (1 - 0.7 * phase)
                let rect = CGRect(x: star.x * scaleX, y: y(star.y, size), width: star.size, height: star.size)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
            }
        }
        .allowsHitTesting(false)
    }

    /// Sternschnuppe ab 2,9 s (0,9 s) quer über den Himmel.
    @ViewBuilder
    private func shootingStar(_ m: Double) -> some View {
        let p = Self.p(m, 2.9, 0.9)
        if !reduceMotion, p > 0, p < 1 {
            let e = Self.shootCurve.solve(p)
            let opacity = p < 0.15 ? p / 0.15 : 1 - (p - 0.15) / 0.85
            GeometryReader { proxy in
                LinearGradient(colors: [.white.opacity(0), .white], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 120, height: 1.5)
                    .clipShape(Capsule())
                    .rotationEffect(.degrees(-28))
                    .position(x: proxy.size.width * (310 / 390) - 220 * CGFloat(e), y: 90 + 118 * CGFloat(e))
                    .opacity(opacity)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: Kugel → Mond

    private func orbAndMoon(_ times: (t: Double, m: Double), now: Date, size: CGSize, exit: Double) -> some View {
        let center = CGPoint(x: size.width / 2, y: y(150, size) + 60)
        // popIn 0,8 s ab 0,2 s; orbFade 0,8 s ab 1,05 s (Mond-Zeitachse)
        let pop = Self.p(times.t, 0.2, 0.8)
        let orbScale = pop <= 0 ? 0.6 : 0.6 + 0.4 * Self.spring.solve(pop)
        let fade = Self.ease.solve(Self.p(times.m, 1.05, 0.8))
        let moonIn = Self.expoOut.solve(Self.p(times.m, 1.0, 1.0))
        let phase = Self.inOut.solve(Self.p(times.m, 1.3, 1.4))
        let mx = 1.7 + (0.78 - 1.7) * phase

        // Ausgang: Planer → Mond fliegt nach oben links in den Leucht-Hintergrund; Dashboard → Mond gleitet
        // klein in das Mond-Symbol des Abendroutine-Kastens (600 ms).
        var offset = CGSize.zero
        var exitScale: CGFloat = 1
        var exitBlur: CGFloat = 0
        var exitOpacity = 1.0
        if let choice {
            switch choice {
            case .planner:
                let e = UnitBezier(0.7, 0, 0.84, 0).solve(exit)
                offset = CGSize(width: -size.width * 0.32 * e, height: -center.y * 1.1 * e)
                exitScale = 1 + 1.6 * e
                exitBlur = 24 * e
                exitOpacity = 1 - e
            case .dashboard:
                let e = Self.inOut.solve(min(1, exit / 0.67))
                let target = dashboardTarget == .zero ? CGPoint(x: 54, y: 170) : CGPoint(x: dashboardTarget.midX, y: dashboardTarget.midY)
                offset = CGSize(width: (target.x - center.x) * e, height: (target.y - center.y) * e)
                exitScale = 1 - (1 - 18 / 120) * e
                exitOpacity = exit < 0.67 ? 1 : 1 - (exit - 0.67) / 0.33
            }
        }

        return ZStack {
            if !reduceMotion && fade < 1 {
                AuroraOrb(size: 120)
                    .scaleEffect(orbScale * (1 - 0.1 * fade))
                    .blur(radius: 6 * fade)
                    .opacity((pop <= 0 ? 0 : min(1, Self.spring.solve(pop) * 1.4)) * (1 - fade))
            }
            MoonView(mx: reduceMotion ? 0.78 : mx, clock: now.timeIntervalSince(start), animated: !reduceMotion)
                .scaleEffect(0.9 + 0.1 * moonIn)
                .opacity(reduceMotion ? 1 : moonIn)
        }
        .frame(width: 120, height: 120)
        .scaleEffect(exitScale)
        .blur(radius: exitBlur)
        .opacity(exitOpacity)
        .position(x: center.x + offset.width, y: center.y + offset.height)
        .allowsHitTesting(false)
    }

    // MARK: Texte

    private func texts(_ m: Double, now: Date) -> some View {
        let minutes = max(0, Int(content.bedtime.timeIntervalSince(now) / 60))
        let countdown = minutes >= 60 ? "noch \(minutes / 60) Std. \(minutes % 60) Min." : (minutes > 0 ? "noch \(minutes) Min." : "jetzt")
        return VStack(spacing: 8) {
            PremiumLabel(text: content.dateText)
                .tourIn(m, 1.6)
            Text(content.greeting)
                .font(AppPalette.font(30, .semibold))
                .tracking(-0.9)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(AppPalette.textPrimary)
                .tourIn(m, 1.75)
            Text("Bett um \(PremiumFormat.time(content.bedtime)) · \(countdown)")
                .font(AppPalette.font(15, .semibold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.accentBlue)
                .tourIn(m, 2.0)
        }
        .padding(.horizontal, 24)
    }

    // MARK: Zeitleiste

    private func timeline(_ m: Double, now: Date) -> some View {
        let total = max(content.wake.timeIntervalSince(now), 1)
        let position: (Date) -> CGFloat = { CGFloat(min(1, max(0, $0.timeIntervalSince(now) / total))) }
        let bedX = position(content.bedtime)
        let windX = position(content.windDown)
        let grow = Self.expoOut.solve(Self.p(m, 2.6, 1.4))
        let allPoints: [(x: CGFloat, color: Color, delay: Double)] = [
            (0, AppPalette.textPrimary, 2.7),
            (windX, Self.lilac, 2.85),
            (bedX, AppPalette.accentBlue, 3.0),
            (1, Self.gold, 3.15),
        ]
        // Bereits vorbei (z.B. Runterfahren) → Punkt entfällt; "jetzt" bleibt immer.
        let points = allPoints.enumerated().filter { $0.offset == 0 || $0.element.x > 0.001 }.map(\.element)

        return VStack(spacing: 10) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06)).frame(height: 6)
                    Capsule()
                        .fill(LinearGradient(stops: [
                            .init(color: .white.opacity(0.25), location: 0),
                            .init(color: Self.lilac.opacity(0.6), location: max(0.01, windX)),
                            .init(color: AppPalette.accentBlue.opacity(0.7), location: max(0.02, bedX)),
                            .init(color: AppPalette.accentBlue.opacity(0.25), location: 1),
                        ], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 6)
                        .scaleEffect(x: max(grow, 0.0001), y: 1, anchor: .leading)
                    ForEach(points.indices, id: \.self) { index in
                        let point = points[index]
                        let pop = Self.p(m, point.delay, 0.7)
                        Circle()
                            .fill(point.color)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(Color(hex: "0B0D1C"), lineWidth: 3).padding(-3))
                            .shadow(color: point.color, radius: 5)
                            .scaleEffect(pop <= 0 ? 0.6 : 0.6 + 0.4 * Self.spring.solve(pop))
                            .opacity(pop <= 0 ? 0 : min(1, Self.spring.solve(pop) * 1.4))
                            .offset(x: width * point.x - 6)
                    }
                }
                .frame(height: 12)
            }
            .frame(height: 12)

            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    label(PremiumFormat.time(now), "jetzt", AppPalette.textPrimary, alignment: .leading)
                    label(PremiumFormat.time(content.bedtime), "Bett", AppPalette.accentBlue, alignment: .leading)
                        .offset(x: max(52, proxy.size.width * bedX - 12))
                    label(PremiumFormat.time(content.wake), "Wecker", Self.gold, alignment: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(height: 30)
            .tourIn(m, 2.9)
        }
    }

    private func label(_ time: String, _ caption: String, _ color: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(time).font(AppPalette.font(11, .bold)).foregroundStyle(color)
            Text(caption).font(AppPalette.font(11)).foregroundStyle(AppPalette.textMuted)
        }
        .monospacedDigit()
    }

    // MARK: Kacheln & Auswahl

    private func tiles(_ m: Double) -> some View {
        HStack(spacing: 8) {
            tile("Schritte", content.steps, AppPalette.accentBlue).tourIn(m, 3.1)
            tile("Belastung", content.strain, AppPalette.accentCoral).tourIn(m, 3.22)
            tile("Top 3", content.top3, AppPalette.age).tourIn(m, 3.34)
        }
    }

    private func tile(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            PremiumLabel(text: label, size: 9)
            Text(value)
                .font(AppPalette.font(16, .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func choices(_ m: Double, now: Date) -> some View {
        let up1 = Self.expoOut.solve(Self.p(m, 3.6, 0.9))
        let up2 = Self.expoOut.solve(Self.p(m, 3.75, 0.9))
        // Lichtreflex alle 2,8 s ab 4,6 s (läuft in den ersten 40 % über die Karte).
        let sheenT = m - 4.6
        let sheen: Double? = sheenT > 0 ? (sheenT.truncatingRemainder(dividingBy: 2.8)) / 2.8 / 0.4 : nil
        return VStack(spacing: 10) {
            Button { choose(.planner) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "moon")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .frame(width: 48, height: 48)
                        .background(AppPalette.accentBlue.opacity(0.18), in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Abend vorbereiten")
                            .font(AppPalette.font(17, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("Abendroutine \(content.routineDone)/\(content.routineTotal) · Tagesrückblick · Packliste für morgen")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .background(LinearGradient(colors: [AppPalette.accentBlue.opacity(0.22), Self.lilac.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    if let sheen, sheen < 1, !reduceMotion {
                        GeometryReader { proxy in
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0.3),
                                .init(color: .white.opacity(0.12), location: 0.5),
                                .init(color: .clear, location: 0.7),
                            ], startPoint: .leading, endPoint: .trailing)
                            .offset(x: proxy.size.width * CGFloat(-1 + 2 * Self.ease.solve(sheen)))
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.35), lineWidth: 1))
                .shadow(color: AppPalette.accentBlue.opacity(0.45), radius: 25, y: 20)
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
            .opacity(up1)
            .offset(y: 40 * (1 - up1))

            Button { choose(.dashboard) } label: {
                Text("Zum Dashboard")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
            }
            .buttonStyle(PlayfulPressStyle())
            .opacity(up2)
            .offset(y: 40 * (1 - up2))
        }
        .allowsHitTesting(up1 > 0.5 && choice == nil)
    }

    private func choose(_ selected: Choice) {
        guard choice == nil else { return }
        choice = selected
        choiceAt = Date()
        onChoose(selected)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { onFinished() }
    }
}

/// Der Mond: heller Verlauf, drei Krater, lila/blauer Lichthof; eine Scheibe bei (`mx` · Breite, 38 %)
/// schneidet die Sichel aus (CSS-Maske `radial-gradient(circle at var(--mx) 38%, transparent 49%, …)`).
private struct MoonView: View {
    let mx: Double
    let clock: Double
    let animated: Bool

    var body: some View {
        let size: CGFloat = 120
        let cx = size * CGFloat(mx)
        let cy = size * 0.38
        // "circle" misst bis zur entferntesten Ecke; 49 % davon bilden die ausgeschnittene Scheibe.
        let radius = 0.495 * hypot(max(cx, size - cx), max(cy, size - cy))
        let breathe = animated ? (1 - cos(2 * .pi * clock / 4)) / 2 : 0

        return ZStack {
            Circle()
                .fill(RadialGradient(stops: [
                    .init(color: AppPalette.lilac.opacity(0.30), location: 0.22),
                    .init(color: AppPalette.accentBlue.opacity(0.12), location: 0.42),
                    .init(color: .clear, location: 0.66),
                ], center: .center, startRadius: 0, endRadius: 212))
                .frame(width: 300, height: 300)
                .scaleEffect(1 + 0.08 * breathe)
                .opacity(1 - 0.25 * breathe)

            ZStack {
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: Color(hex: "FFFDF5"), location: 0),
                        .init(color: Color(hex: "EAE4FF"), location: 0.45),
                        .init(color: Color(hex: "B9B4E8"), location: 0.8),
                    ], center: UnitPoint(x: 0.35, y: 0.35), startRadius: 0, endRadius: size * 0.75))
                crater(x: 0.22, y: 0.30, d: 0.18)
                crater(x: 0.40, y: 0.58, d: 0.12)
                crater(x: 0.18, y: 0.62, d: 0.09)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .mask {
                ZStack {
                    Rectangle()
                    Circle()
                        .frame(width: radius * 2, height: radius * 2)
                        .position(x: cx, y: cy)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
                .frame(width: size, height: size)
            }
            .shadow(color: Color(red: 220 / 255, green: 215 / 255, blue: 1).opacity(0.35), radius: 20)
        }
        .frame(width: size, height: size)
    }

    private func crater(x: CGFloat, y: CGFloat, d: CGFloat) -> some View {
        Circle()
            .fill(Color(red: 150 / 255, green: 140 / 255, blue: 200 / 255).opacity(0.25))
            .frame(width: 120 * d, height: 120 * d)
            .position(x: 120 * (x + d / 2), y: 120 * (y + d / 2))
    }
}
