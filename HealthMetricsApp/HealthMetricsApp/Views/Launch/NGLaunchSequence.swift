import Combine
import SwiftUI
import UIKit

// Nachtgold · Auftakt (`LaunchSequence` aus design/nachtgold/components, Regie im README „App-Start“, Bewegung.md
// „App-Start (Auftakt)“). Spielt, bis die Daten da sind: Plasma, ein Lichtband mit Schwung, ein großer Satz und die
// Wortmarke. Keine Werte, keine Ringe, kein Fortschritt; nichts wiederholt sich.

/// Ein großer Satz im Auftakt oder in einem Ablauf: Text, betonte Wörter (durch Leerzeichen getrennt) und Ton.
struct NGBeat: Equatable, Identifiable {
    let key: String
    let text: String
    var accent: String?
    var tone: NGTone = .gold

    var id: String { key }
}

// MARK: - Satz mit Schwung (Auftakt 46 pt, Abläufe 34 pt)

/// Zeilenumbruch für Wörter mit fester Zeilenhöhe (`line-height` der Referenz).
struct NGWordFlow: Layout {
    var lineHeight: CGFloat

    private struct Item {
        var index: Int
        var x: CGFloat
    }

    private struct Row {
        var items: [Item] = []
        var width: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let widest = rows.map(\.width).max() ?? 0
        let width = proposal.width.map { $0.isFinite ? $0 : widest } ?? widest
        return CGSize(width: width, height: CGFloat(rows.count) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for (rowIndex, row) in rows.enumerated() {
            let y = bounds.minY + CGFloat(rowIndex) * lineHeight + lineHeight / 2
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: y), anchor: .leading, proposal: .unspecified)
            }
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let current = rows[rows.count - 1].width
            if current > 0 && current + size.width > width + 0.5 {
                rows.append(Row())
            }
            let x = rows[rows.count - 1].width
            rows[rows.count - 1].items.append(Item(index: index, x: x))
            rows[rows.count - 1].width = x + size.width
        }
        return rows
    }
}

/// Ein Wort, das aus 26 pt links und 30 pt unten, 5° gedreht und unscharf (9 pt) in seine Lage kommt.
struct NGFlyWord: View {
    let word: String
    let size: CGFloat
    let color: Color
    var glow: Color?
    var delay: Double = 0
    var duration: Double = 0.9
    var animated = true

    @State private var shown = false

    var body: some View {
        let on = shown || !animated
        Text(word)
            .font(NGFont.fixed(size, weight: 700, tabular: false))
            .tracking(-size * 0.031)
            .foregroundStyle(color)
            .shadow(color: glow ?? Color.clear, radius: glow == nil ? 0 : size * 0.33)
            .shadow(color: Color(ngRed: 0, 0, 0, 0.45), radius: 16, x: 0, y: 2)
            .padding(.trailing, size * 0.24)
            .fixedSize()
            .blur(radius: on ? 0 : 9)
            .rotationEffect(.degrees(on ? 0 : 5), anchor: .bottomLeading)
            .offset(x: on ? 0 : -26, y: on ? 0 : 30)
            .opacity(on ? 1 : 0)
            .onAppear {
                guard animated, !shown else { return }
                withAnimation(NGMotion.luxe(duration).delay(delay)) { shown = true }
            }
    }
}

/// Ein ganzer Satz: Wörter nacheinander, betonte Wörter leuchten im Ton. VoiceOver liest den Satz am Stück.
struct NGFlyLine: View {
    let beat: NGBeat
    var size: CGFloat = 46
    var lineHeight: CGFloat = 49
    var stagger: Double = 0.07
    var duration: Double = 0.9
    var delay: Double = 0
    var animated = true

    var body: some View {
        let accents = Set((beat.accent ?? "").split(separator: " ").map { Self.bare(String($0)) })
        let words = beat.text.split(separator: " ").map(String.init)
        NGWordFlow(lineHeight: lineHeight) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                let lit = accents.contains(Self.bare(word))
                NGFlyWord(word: word, size: size,
                          color: lit ? beat.tone.light : NGColor.ink,
                          glow: lit ? beat.tone.light : nil,
                          delay: delay + Double(index) * stagger,
                          duration: duration,
                          animated: animated)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(beat.text)
        .accessibilityAddTraits(.isHeader)
    }

    static func bare(_ word: String) -> String {
        word.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?…:;"))
    }
}

/// Satz geht: als Ganzes 42 pt nach rechts, 34 pt nach oben, unscharf und aus (beschleunigend).
struct NGFlyOut: ViewModifier {
    let active: Bool
    var duration: Double = 0.38
    var delay: Double = 0

    @State private var gone = false

    func body(content: Content) -> some View {
        content
            .blur(radius: gone ? 7 : 0)
            .offset(x: gone ? 42 : 0, y: gone ? -34 : 0)
            .opacity(gone ? 0 : 1)
            .onAppear { trigger() }
            .onChange(of: active) { _, _ in trigger() }
    }

    private func trigger() {
        guard active, !gone else { return }
        withAnimation(.timingCurve(0.5, 0, 0.9, 0.4, duration: duration).delay(delay)) { gone = true }
    }
}

// MARK: - Lichtband

/// Bahn und Farbe des Lichtbands. Kein beobachtetes Objekt: Der Canvas liest und schreibt es bei jedem Bild.
final class NGRibbon {
    struct Point {
        var x: CGFloat
        var y: CGFloat
        var u: Double
    }

    /// Kurzzeitig höheres Tempo (Start +3,4, je Satz +2,6, Übergabe +7), klingt exponentiell ab.
    var boost: Double = 3.4
    var tone: NGTone = .gold

    private var points: [Point] = []
    private var u: Double = -1.95
    private var color: (r: Double, g: Double, b: Double) = NGRibbon.rgb(.gold)
    private var last: Date?
    private var size = CGSize(width: 1, height: 1)
    private var settled = false

    /// Helle Tonfarben des Bands (LAUNCH_RGB der Referenz).
    static func rgb(_ tone: NGTone) -> (r: Double, g: Double, b: Double) {
        switch tone {
        case .gold: return (r: 231, g: 201, b: 143)
        case .jade: return (r: 166, g: 227, b: 198)
        case .copper: return (r: 240, g: 165, b: 124)
        case .moon: return (r: 185, g: 203, b: 242)
        case .leaf: return (r: 211, g: 228, b: 166)
        case .dawn: return (r: 248, g: 210, b: 181)
        case .alert: return (r: 245, g: 161, b: 155)
        }
    }

    /// Kopf des Bands: vier Schwingungen (waagrecht 1 und 2,31, senkrecht 1,37 und 3,17), die sich nicht wiederholen.
    private func head(_ v: Double) -> Point {
        let w = Double(size.width)
        let h = Double(size.height)
        return Point(
            x: CGFloat(w * (0.5 + 0.62 * sin(v + 0.3) + 0.12 * sin(v * 2.31 + 1.7))),
            y: CGFloat(h * (0.56 + 0.25 * sin(v * 1.37 + 2.1) + 0.08 * sin(v * 3.17 + 0.4))),
            u: v
        )
    }

    func advance(to date: Date, size newSize: CGSize) {
        size = newSize
        let dt = Swift.min(0.05, last.map { date.timeIntervalSince($0) } ?? 0)
        last = date
        guard dt > 0 else { return }
        step(dt)
    }

    /// Bewegung reduzieren: ein ruhiger Bogen, einmal berechnet.
    func settle(size newSize: CGSize) {
        guard !settled || newSize != size else { return }
        settled = true
        size = newSize
        points = []
        u = 0.4
        boost = 0
        for _ in 0..<70 { step(1.0 / 60) }
    }

    private func step(_ dt: Double) {
        boost *= exp(-dt * 1.9)
        let count = Swift.max(1, Int((dt * 240).rounded(.up)))
        let dv = dt * (1.05 + boost) / Double(count)
        for _ in 0..<count {
            u += dv
            points.append(head(u))
        }
        // Länge nach Weg, nicht nach Zeit: schnell = lang gezogen (bis 900 pt).
        var length: CGFloat = 0
        var k = points.count - 1
        while k > 0 {
            length += hypot(points[k].x - points[k - 1].x, points[k].y - points[k - 1].y)
            if length > 900 { break }
            k -= 1
        }
        if k > 0 { points.removeFirst(k) }
        // Farbe gleitet in etwa 0,6 s in den Ton des Satzes.
        let target = Self.rgb(tone)
        let q = Swift.min(1, dt * 2.4)
        color = (r: color.r + (target.r - color.r) * q,
                 g: color.g + (target.g - color.g) * q,
                 b: color.b + (target.b - color.b) * q)
    }

    /// Band wie gedrehte Seide: Breite schwankt (bis 34 pt), läuft an beiden Enden aus; vorn fast weiß, hinten im
    /// Ton und durchsichtig, mit weichem Schein.
    func draw(in context: inout GraphicsContext) {
        let n = points.count
        guard n >= 4 else { return }
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        left.reserveCapacity(n)
        right.reserveCapacity(n)
        for i in 0..<n {
            let a = points[Swift.max(0, i - 1)]
            let b = points[Swift.min(n - 1, i + 1)]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let raw = hypot(dx, dy)
            let d = raw > 0 ? raw : 1
            let fraction = Double(i) / Double(n - 1)
            let taper = pow(Swift.max(0, sin(Double.pi * pow(fraction, 1.6))), 0.7)
            let width = CGFloat(17 * taper * (0.22 + 0.78 * abs(sin(points[i].u * 2.3 + 0.6))))
            let p = points[i]
            left.append(CGPoint(x: p.x - dy / d * width, y: p.y + dx / d * width))
            right.append(CGPoint(x: p.x + dy / d * width, y: p.y - dx / d * width))
        }
        var path = Path()
        path.move(to: left[0])
        for point in left.dropFirst() { path.addLine(to: point) }
        for point in right.reversed() { path.addLine(to: point) }
        path.closeSubpath()

        let r = color.r.rounded()
        let g = color.g.rounded()
        let b = color.b.rounded()
        let hot = (r: (color.r * 0.4 + 153).rounded(), g: (color.g * 0.4 + 150).rounded(), b: (color.b * 0.4 + 144).rounded())
        let gradient = Gradient(stops: [
            .init(color: Color(ngRed: r, g, b, 0), location: 0),
            .init(color: Color(ngRed: r, g, b, 0.46), location: 0.4),
            .init(color: Color(ngRed: r, g, b, 0.8), location: 0.82),
            .init(color: Color(ngRed: hot.r, hot.g, hot.b, 0.92), location: 1)
        ])
        var layer = context
        layer.addFilter(.shadow(color: Color(ngRed: r, g, b, 0.9), radius: 17))
        layer.fill(path, with: .linearGradient(gradient,
                                               startPoint: CGPoint(x: points[0].x, y: points[0].y),
                                               endPoint: CGPoint(x: points[n - 1].x, y: points[n - 1].y)))
    }
}

/// Das Band als Fläche: läuft im Takt des Bildschirms, steht bei „Bewegung reduzieren“ als Bogen.
private struct NGRibbonView: View {
    let ribbon: NGRibbon
    let paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                Canvas { context, size in
                    ribbon.settle(size: size)
                    ribbon.draw(in: &context)
                }
            } else {
                TimelineView(.animation(minimumInterval: nil, paused: paused)) { timeline in
                    Canvas { context, size in
                        ribbon.advance(to: timeline.date, size: size)
                        ribbon.draw(in: &context)
                    }
                }
            }
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Übergabe und Wortmarke

/// Weicher Lichtstreif (26° geneigt), fegt in 900 ms von links unten nach rechts oben.
private struct NGLaunchSweep: View {
    let start: Date

    private static let curve = UnitBezier(0.3, 0, 0.2, 1)

    var body: some View {
        TimelineView(.animation) { timeline in
            GeometryReader { proxy in
                let t = Swift.min(1, Swift.max(0, timeline.date.timeIntervalSince(start) / 0.9))
                let p = CGFloat(Self.curve.solve(t))
                let width = proxy.size.width * 1.8
                let height = proxy.size.height * 0.46
                let fade = t < 0.3 ? t / 0.3 : (1 - t) / 0.7
                LinearGradient(stops: [
                    .init(color: Color(ngRed: 255, 243, 217, 0), location: 0),
                    .init(color: Color(ngRed: 255, 243, 217, 0.34), location: 0.45),
                    .init(color: Color(ngRed: 255, 250, 240, 0.5), location: 0.5),
                    .init(color: Color(ngRed: 255, 243, 217, 0.34), location: 0.55),
                    .init(color: Color(ngRed: 255, 243, 217, 0), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .frame(width: width, height: height)
                .blur(radius: 26)
                .rotationEffect(.degrees(-26))
                .offset(x: width * (-0.3 + 0.6 * p), y: height * (0.95 - 1.9 * p))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                .opacity(Swift.max(0, fade))
            }
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// „VELA“ klein unten in der Mitte: blendet nach 0,4 s ein und zieht die Laufweite zusammen (1,2 s).
private struct NGLaunchMark: View {
    let hidden: Bool
    @State private var shown = false

    var body: some View {
        let tracking: CGFloat = shown ? 6 : 11.7
        Text("VELA")
            .font(NGFont.fixed(13, weight: 600, tabular: false))
            .tracking(tracking)
            .padding(.leading, tracking)
            .foregroundStyle(NGColor.inkMuted)
            .opacity(hidden ? 0 : (shown ? 1 : 0))
            .animation(.easeOut(duration: 0.32), value: hidden)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: 1.2).delay(0.4)) { shown = true }
            }
    }
}

// MARK: - Regie

/// Wann welcher Satz kommt und wann übergeben wird (Regie-Tabelle im README „App-Start“).
@MainActor
final class NGLaunchDirector: ObservableObject {
    enum Phase { case intro, read, reveal, done }

    @Published private(set) var phase: Phase = .intro
    @Published private(set) var beat: NGBeat?
    @Published private(set) var previous: NGBeat?
    @Published private(set) var count = 0

    let ribbon = NGRibbon()
    var greeting = NGBeat(key: "__gruss", text: "Hallo.")
    var facts: [NGBeat] = []
    var moments: [NGBeat] = []
    var ready = false
    var onTone: (NGTone?) -> Void = { _ in }
    var onReveal: () -> Void = {}
    var onDone: () -> Void = {}

    private var seen: Set<String> = []
    private var start = Date()
    private var beatAt: TimeInterval = 0
    private var revealAt: TimeInterval = 0
    private var reduceMotion = false
    private var timer: AnyCancellable?

    func run(reduceMotion reduce: Bool) {
        guard timer == nil, phase == .intro else { return }
        reduceMotion = reduce
        start = Date()
        timer = Timer.publish(every: 0.05, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    private func next(in list: [NGBeat]) -> NGBeat? {
        list.first { !seen.contains($0.key) }
    }

    private func tick() {
        let now = Date().timeIntervalSince(start)
        let since = now - beatAt
        switch phase {
        case .intro:
            // Gruß nach 0,7 s, der Name leuchtet in Gold.
            if now >= (reduceMotion ? 0.2 : 0.7) {
                phase = .read
                show(greeting, at: now, quiet: true)
            }
        case .read:
            // Übergabe, sobald alles geladen ist und der gezeigte Satz 0,9 s steht (der Gruß 1,5 s).
            if ready && since >= (count <= 1 ? 1.5 : 0.9) {
                phase = .reveal
                revealAt = now
                ribbon.boost = 7
                Feedback.ng(.success)
                onTone(nil)
                onReveal()
                return
            }
            if let fact = next(in: facts) {
                if since >= 1.5 { show(fact, at: now, quiet: false) }
            } else if let moment = next(in: moments), since >= 2.1 {
                show(moment, at: now, quiet: false)
            }
        case .reveal:
            if now - revealAt >= 1 {
                phase = .done
                stop()
                onDone()
            }
        case .done:
            break
        }
    }

    private func show(_ item: NGBeat, at now: TimeInterval, quiet: Bool) {
        seen.insert(item.key)
        previous = beat
        beat = item
        count += 1
        beatAt = now
        ribbon.tone = item.tone
        if !quiet {
            ribbon.boost = Swift.max(ribbon.boost, 2.6)
            Feedback.ng(.veryLight)
        }
        onTone(item.tone)
        UIAccessibility.post(notification: .announcement, argument: item.text)
    }
}

// MARK: - Auftakt

/// Start der App. `facts` wächst während des Ladens (je Quelle ein Satz), `moments` sind lokale Sätze für Lücken.
/// `onTone` färbt das Plasma, `onReveal` blendet die Startseite ein, `onDone` entfernt den Auftakt.
struct NGLaunchSequence: View {
    let greeting: NGBeat
    let facts: [NGBeat]
    let moments: [NGBeat]
    let ready: Bool
    let onTone: (NGTone?) -> Void
    let onReveal: () -> Void
    let onDone: () -> Void

    @StateObject private var director = NGLaunchDirector()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepAt: Date?

    private var revealing: Bool {
        director.phase == .reveal || director.phase == .done
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                // Während des Auftakts ist nichts zu tippen.
                Color.clear
                    .contentShape(Rectangle())
                NGRibbonView(ribbon: director.ribbon, paused: director.phase == .done)
                    .opacity(revealing ? 0 : (reduceMotion ? 0.45 : 0.9))
                    .animation(.easeOut(duration: 0.7).delay(0.2), value: revealing)
                if let sweepAt {
                    NGLaunchSweep(start: sweepAt)
                }
                lines
                    .frame(width: Swift.max(0, proxy.size.width - 48), alignment: .topLeading)
                    .padding(.leading, 24)
                    .padding(.top, proxy.size.height * 0.31)
                NGLaunchMark(hidden: revealing)
                    .frame(width: proxy.size.width, height: Swift.max(0, proxy.size.height - 58), alignment: .bottom)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(!revealing)
        .onAppear {
            director.greeting = greeting
            director.facts = facts
            director.moments = moments
            director.ready = ready
            director.onTone = onTone
            director.onReveal = onReveal
            director.onDone = onDone
            director.run(reduceMotion: reduceMotion)
        }
        .onDisappear { director.stop() }
        .onChange(of: facts) { _, value in director.facts = value }
        .onChange(of: ready) { _, value in director.ready = value }
        .onChange(of: director.phase) { _, phase in
            if phase == .reveal && !reduceMotion { sweepAt = Date() }
        }
    }

    private var lines: some View {
        ZStack(alignment: .topLeading) {
            if let previous = director.previous, !reduceMotion {
                NGFlyLine(beat: previous, animated: false)
                    .modifier(NGFlyOut(active: true))
                    .id("out-\(director.count - 1)")
                    .accessibilityHidden(true)
            }
            if let beat = director.beat {
                // Übergabe: der Satz fliegt mit dem Lichtstreif hinaus (420 ms); ohne Bewegung ein Schnitt.
                NGFlyLine(beat: beat, animated: !reduceMotion)
                    .modifier(NGFlyOut(active: revealing && !reduceMotion, duration: 0.42, delay: 0.06))
                    .opacity(revealing && reduceMotion ? 0 : 1)
                    .id("in-\(director.count)")
            }
        }
    }
}
