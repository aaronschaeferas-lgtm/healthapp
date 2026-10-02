import SwiftUI

/// AyriAge-Enthüllung beim ersten Öffnen des Bereichs pro Tag (Teil 7, `AyriAge-Intro.dc.html`):
/// 0–1,4 s zeichnen sich sieben Champagner-"Jahresringe" um das Kalenderalter, 1,4–3,1 s drehen sie sich
/// zurück, das Label wechselt zu "Dein AyriAge", die Ziffern rollen wie ein Zählwerk zum AyriAge und
/// Partikel strömen zur Zahl; bei 3,0 s ein Lichtblitz, die Zahl glüht, die Pille federt auf; danach
/// zeichnet sich die Skala und der Marker gleitet vom Kalenderalter zum AyriAge. Alles zeitbasiert ab
/// `start` – `start` in der Vergangenheit (≥ 5 s) zeigt sofort den Endzustand.
struct AyriAgeRevealHero: View {
    let bodyAge: Double
    let calendarAge: Double
    /// Veränderung zur Vorwoche (nur montags gezeigt, sonst `nil`).
    let weekDelta: Double?
    let start: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nach 5 s ist alles im Endzustand – dann hält die Zeitleiste an (sonst liefe sie, solange der
    /// Bereich existiert, auch ausgeblendet weiter).
    @State private var settled = false

    private static let champagne = AppPalette.age
    private static let cream = Color(hex: "FFF6DE")
    private static let numberSize: CGFloat = 104

    private var younger: Bool { bodyAge <= calendarAge }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: settled)) { context in
            let raw = context.date.timeIntervalSince(start)
            let t = reduceMotion ? 99 : raw
            content(t: t)
                .opacity(reduceMotion ? min(1, raw / 0.4) : 1)
        }
        .task(id: start) {
            settled = false
            let remaining = 5 - Date().timeIntervalSince(start)
            if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            settled = true
        }
    }

    private func content(t: Double) -> some View {
        VStack(spacing: 0) {
            labels(t)
                .frame(height: 16)
            odometer(t)
                .padding(.top, 12)
                .background {
                    ZStack {
                        rings(t)
                        particles(t)
                        flash(t)
                    }
                    .allowsHitTesting(false)
                }
                .tourIn(t, 0.6)
            badge
                .tourPop(t, 3.05)
                .padding(.top, 22)
            if let weekDelta {
                let better = weekDelta <= 0
                Text("\(weekDelta <= 0 ? "−" : "+")\(PremiumFormat.fix(abs(weekDelta))) seit letzter Woche")
                    .font(AppPalette.font(12, .bold))
                    .foregroundStyle(better ? AppPalette.fillSuccess : AppPalette.gold)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background((better ? AppPalette.fillSuccess : AppPalette.gold).opacity(0.1), in: Capsule())
                    .padding(.top, 8)
                    .tourPop(t, 3.25)
            }
            scale(t)
                .padding(.top, 30)
                .padding(.horizontal, 14)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Label

    private func labels(_ t: Double) -> some View {
        let out = Self.progress(t, delay: 1.4, duration: 0.4)
        return ZStack {
            PremiumLabel(text: "Kalenderalter")
                .tourIn(t, 0.5)
                .opacity(1 - out)
                .offset(y: -8 * out)
                .blur(radius: 4 * out)
            PremiumLabel(text: "Dein AyriAge", color: Self.champagne)
                .tourIn(t, 1.75)
        }
    }

    // MARK: Zählwerk

    private enum Column {
        case fixed(String)
        case roll(strip: [Int], delay: Double)
    }

    /// Je Ziffernstelle ein Streifen von der Kalenderalter- zur AyriAge-Ziffer (jünger: abwärts, älter:
    /// aufwärts zählen; unveränderte Stellen bleiben stehen). Nachkommastelle startet 120 ms später.
    private var columns: [Column] {
        var from = Array(String(format: "%.1f", calendarAge))
        var to = Array(String(format: "%.1f", bodyAge))
        while from.count < to.count { from.insert(" ", at: 0) }
        while to.count < from.count { to.insert(" ", at: 0) }
        var afterPoint = false
        return zip(from, to).map { (a, b) -> Column in
            if b == "." { afterPoint = true; return .fixed(".") }
            guard let da = a.wholeNumberValue, let db = b.wholeNumberValue else { return .fixed(String(b)) }
            if da == db { return .fixed(String(b)) }
            let steps = younger ? (da - db + 10) % 10 : (db - da + 10) % 10
            let strip = (0...steps).map { younger ? (da - $0 + 10) % 10 : (da + $0) % 10 }
            return .roll(strip: strip, delay: afterPoint ? 1.62 : 1.5)
        }
    }

    private func odometer(_ t: Double) -> some View {
        let glow = glowAmount(t)
        let cell = Self.numberSize * 1.08
        return HStack(spacing: 0) {
            ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                switch column {
                case .fixed(let text):
                    Text(text == " " ? "" : text)
                        .frame(height: cell)
                case .roll(let strip, let delay):
                    let p = Self.progress(t, delay: delay, duration: 1.5)
                    let e = Self.rollCurve.solve(p)
                    VStack(spacing: 0) {
                        ForEach(Array(strip.enumerated()), id: \.offset) { _, digit in
                            Text("\(digit)").frame(height: cell)
                        }
                    }
                    .offset(y: -CGFloat(strip.count - 1) * cell * CGFloat(e))
                    .blur(radius: 2 * sin(.pi * p))
                    .frame(height: cell, alignment: .top)
                    .clipped()
                }
            }
        }
        .font(AppPalette.font(Self.numberSize, .ultraLight))
        .tracking(-6.2)
        .monospacedDigit()
        .foregroundStyle(Self.cream)
        .shadow(color: Self.champagne.opacity(0.9 * glow.strong), radius: 40 * max(glow.strong, 0.01))
        .shadow(color: Self.champagne.opacity(0.5 * glow.strong + 0.35 * glow.rest), radius: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AyriAge \(PremiumFormat.fix(bodyAge)) Jahre")
    }

    /// glowN ab 3,0 s (1,2 s): Schein baut sich bis 40 % stark auf und klingt auf einen leichten Rest ab.
    private func glowAmount(_ t: Double) -> (strong: Double, rest: Double) {
        let p = Self.progress(t, delay: 3.0, duration: 1.2)
        guard p > 0 else { return (0, 0) }
        if p < 0.4 { return (p / 0.4, 0) }
        let fade = (p - 0.4) / 0.6
        return (1 - fade, fade)
    }

    // MARK: Ringe, Partikel, Blitz

    private func rings(_ t: Double) -> some View {
        let rewind = Self.rollCurve.solve(Self.progress(t, delay: 1.5, duration: 1.6))
        return ZStack {
            ForEach(0..<7, id: \.self) { index in
                let draw = Self.expoOut.solve(Self.progress(t, delay: 0.08 * Double(index), duration: 1.4))
                let radius = 70 + 22 * CGFloat(index)
                Circle()
                    .trim(from: 0, to: 0.82 * draw)
                    .stroke(Self.champagne, style: StrokeStyle(lineWidth: 1.4 - 0.1 * CGFloat(index), lineCap: .round))
                    .frame(width: radius * 2, height: radius * 2)
                    .opacity((0.55 - 0.06 * Double(index)) * draw)
            }
        }
        .rotationEffect(.degrees((younger ? -90 : 90) * rewind))
        .scaleEffect(1 + (younger ? -0.14 : 0.08) * rewind)
        .frame(width: 420, height: 420)
    }

    private static let particleSpec: [(dx: CGFloat, dy: CGFloat, delay: Double)] = [
        (16, 213, 1.67), (-175, -134, 1.49), (236, 20, 1.61), (25, 248, 1.73),
        (108, -178, 1.83), (129, 179, 1.97), (-227, -33, 1.85), (212, 90, 1.80),
        (-55, 164, 1.97), (-224, 39, 1.98), (-54, -238, 1.69), (65, -195, 2.01),
        (129, -123, 1.53), (51, 242, 1.71), (-136, -139, 1.75), (-149, 130, 1.80),
    ]

    private func particles(_ t: Double) -> some View {
        ZStack {
            ForEach(Self.particleSpec.indices, id: \.self) { index in
                let spec = Self.particleSpec[index]
                let p = Self.progress(t, delay: spec.delay, duration: 1.4)
                if p > 0 && p < 1 {
                    let e = Self.inflowCurve.solve(p)
                    let opacity = p < 0.2 ? p / 0.2 : 1 - (p - 0.2) / 0.8
                    Circle()
                        .fill(Self.champagne)
                        .frame(width: 5, height: 5)
                        .shadow(color: Self.champagne, radius: 5)
                        .scaleEffect(1 - 0.6 * e)
                        .offset(x: spec.dx * (1 - e), y: spec.dy * (1 - e))
                        .opacity(opacity)
                }
            }
        }
    }

    private func flash(_ t: Double) -> some View {
        let p = Self.progress(t, delay: 3.0, duration: 1.0)
        let e = Self.expoOut.solve(p)
        return Circle()
            .fill(Self.cream)
            .frame(width: 10, height: 10)
            .scaleEffect(1 + 59 * e)
            .opacity(p > 0 && p < 1 ? 0.9 * (1 - e) : 0)
    }

    // MARK: Pille & Skala

    private var badge: some View {
        let difference = bodyAge - calendarAge
        let magnitude = abs(difference)
        let color: Color = magnitude < 0.05 ? AppPalette.textSecondary : (difference < 0 ? AppPalette.fillSuccess : AppPalette.gold)
        let text = magnitude < 0.05
            ? "Genau dein Kalenderalter"
            : "\(PremiumFormat.fix(magnitude)) Jahre \(difference < 0 ? "jünger" : "älter") als dein Kalenderalter"
        return HStack(spacing: 7) {
            if magnitude >= 0.05 {
                Image(systemName: difference < 0 ? "arrow.down" : "arrow.up")
                    .font(.system(size: 12, weight: .bold))
            }
            Text(text)
                .font(AppPalette.font(14, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 15)
        .frame(height: 36)
        .background(color.opacity(0.1), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.28), lineWidth: 1))
    }

    private func scale(_ t: Double) -> some View {
        let lower = (calendarAge - 7).rounded(.down)
        let upper = lower + 20
        let position: (Double) -> CGFloat = { CGFloat(Statistics.clamp(($0 - lower) / (upper - lower), 0, 1)) }
        let grow = Self.expoOut.solve(Self.progress(t, delay: 3.1, duration: 1.0))
        let slide = Self.rollCurve.solve(Self.progress(t, delay: 3.3, duration: 1.1))
        let ageX = position(bodyAge), calX = position(calendarAge)

        return VStack(spacing: 12) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let marker = calX + (ageX - calX) * CGFloat(slide)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(stops: [
                            .init(color: AppPalette.fillSuccess.opacity(0.5), location: 0),
                            .init(color: Self.champagne.opacity(0.35), location: 0.45),
                            .init(color: Color(hex: "E8B84B").opacity(0.35), location: 0.7),
                            .init(color: Color(hex: "FF7A7A").opacity(0.4), location: 1),
                        ], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 8)
                        .scaleEffect(x: max(grow, 0.0001), y: 1, anchor: .leading)
                    Rectangle()
                        .fill(AppPalette.textSecondary)
                        .frame(width: 2, height: 24)
                        .offset(x: width * calX - 1)
                        .opacity(grow)
                    // Spur vom Kalenderalter zum aktuellen Markerstand.
                    Capsule()
                        .fill(LinearGradient(colors: younger ? [Self.champagne, Self.champagne.opacity(0)] : [Self.champagne.opacity(0), Self.champagne],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, width * abs(calX - marker)), height: 4)
                        .offset(x: width * min(calX, marker))
                    Circle()
                        .fill(Self.champagne)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 3))
                        .shadow(color: Self.champagne, radius: 9)
                        .offset(x: width * marker - 9)
                        .opacity(grow)
                }
                .frame(height: 24)
            }
            .frame(height: 24)

            HStack {
                Text("\(Int(lower))")
                Spacer()
                (Text(PremiumFormat.fix(bodyAge)).bold().foregroundColor(Self.champagne)
                 + Text(" AyriAge · ")
                 + Text(PremiumFormat.fix(calendarAge)).bold().foregroundColor(AppPalette.textPrimary)
                 + Text(" Kalender"))
                Spacer()
                Text("\(Int(upper))")
            }
            .font(AppPalette.font(11))
            .monospacedDigit()
            .foregroundStyle(AppPalette.textMuted)
            .tourIn(t, 3.4)
        }
    }

    // MARK: Kurven

    private static let expoOut = UnitBezier(0.16, 1, 0.3, 1)
    private static let rollCurve = UnitBezier(0.65, 0, 0.35, 1)
    private static let inflowCurve = UnitBezier(0.55, 0, 0.3, 1)

    private static func progress(_ t: Double, delay: Double, duration: Double) -> Double {
        min(1, max(0, (t - delay) / duration))
    }
}
