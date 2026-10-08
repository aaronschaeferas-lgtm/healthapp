import SwiftUI

/// Teil 20 · Plan entsteht (`2a/2b_plan_entsteht.png`, `Ziel-Plan-Entsteht.dc.html`): Während AyriAI rechnet,
/// zeichnet sich der Weg vom heutigen Stand bis zum Ziel. Route, Wochen-Punkte, leuchtende Spitze und
/// Ziel-Flagge sind ein `Canvas` in einer `TimelineView`; die Statusliste läuft auf Zeit (0,3 / 0,9 / 1,5 s).
/// Zeile 4 und die Flagge kommen erst mit der echten Antwort (Leitplanken schon geprüft), frühestens nach
/// 2,8 s. Dauert es länger, pulsiert die Spitze am Ende der Linie. Ohne AyriAI liefert der Planer einen
/// Regel-Plan – einen Fehlerzustand gibt es deshalb nicht. Bei reduzierter Bewegung steht der Weg sofort.
struct GoalPlanLoadingView: View {
    let goal: TrainingGoal
    let strengthDays: [Int]
    /// Antwort (nil, solange AyriAI rechnet).
    let plan: GoalPlan?
    let onCancel: () -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var rowsShown = 0
    @State private var rowsDone = 0
    @State private var minimumReached = false
    @State private var ready = false
    /// Sekunden seit `start`, zu denen die Flagge aufploppt.
    @State private var flagTime: Double?
    @State private var showsButton = false
    @State private var showsCancel = false
    @State private var finished = false

    fileprivate static let routeStart = 0.5
    fileprivate static let routeDuration = 2.4
    fileprivate static let routeEase = GoalEase(0.45, 0.05, 0.55, 0.95)
    fileprivate static let popEase = GoalEase(0.34, 1.56, 0.64, 1)
    fileprivate static let outEase = GoalEase(0.16, 1, 0.3, 1)
    private static let popAnimation = Animation.spring(response: 0.42, dampingFraction: 0.58)
    private static let ringColor = Color(hex: "#0B0B10")
    private static let routeGradient = Gradient(stops: [
        .init(color: AppPalette.accentBlue, location: 0),
        .init(color: AppPalette.fillSuccess, location: 0.5),
        .init(color: AppPalette.accentCoral, location: 0.8),
        .init(color: AppPalette.age, location: 1),
    ])
    private static let flagGradient = Gradient(stops: [
        .init(color: Color(hex: "#FFE7A8"), location: 0),
        .init(color: AppPalette.gold, location: 0.6),
        .init(color: Color(hex: "#A87F22"), location: 1),
    ])

    private var weeks: Int { max(1, goal.weeks) }

    /// Testlauf-Wochen nach der Regel (die Antwort kann abweichen; der Plan zeigt dann die echten).
    private var testWeeks: Set<Int> {
        GoalPlanner.expectedTestWeeks(weeks: weeks, kind: goal.kind, needsBaseline: goal.startValue == nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 24)
            routeCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            statusList
                .padding(.horizontal, 24)
            doneButton
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)
        }
        .background(ScreenGlow(colors: (AppPalette.lilac.opacity(0.18), AppPalette.accentCoral.opacity(0.10))))
        .overlay(alignment: .topLeading) {
            if showsCancel && flagTime == nil {
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Abbrechen", action: onCancel)
                    .padding(.leading, 16)
                    .padding(.top, 8)
                    .transition(.opacity)
            }
        }
        .onAppear { ready = plan != nil }
        .onChange(of: plan != nil) { _, hasPlan in
            ready = hasPlan
            completeIfPossible()
        }
        .task { await runSequence() }
    }

    // MARK: Kopf

    private var header: some View {
        VStack(spacing: 10) {
            AuroraOrb(size: 64, period: 6)
            HStack(spacing: 6) {
                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AppPalette.lilac)
                PremiumLabel(text: "AyriAI plant", color: AppPalette.lilac)
            }
            .padding(.top, 4)
            Text(goal.pathTitle)
                .font(AppPalette.font(24, .bold))
                .tracking(-0.6)
                .foregroundStyle(AppPalette.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 24)
        }
    }

    // MARK: Route

    private var routeCanvas: some View {
        let weeks = self.weeks
        let tests = testWeeks
        let phases = GoalPhase.phases(weeks: weeks)
        let fractions = (1...weeks).map { Self.fraction(week: $0, of: weeks) }
        let reachTimes = fractions.map { Self.routeStart + Self.routeDuration * Self.routeEase.inverse($0) }
        return TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { timeline in
            let elapsed = reduceMotion ? 100 : timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                let frame = RouteFrame(size: size)
                drawRoute(context, frame: frame, t: elapsed)
                drawWeeks(context, frame: frame, t: elapsed, fractions: fractions, reachTimes: reachTimes, phases: phases, tests: tests)
                drawTip(context, frame: frame, t: elapsed)
                drawFlag(context, frame: frame, size: size, t: elapsed)
            } symbols: {
                Image(systemName: "flag")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .tag(0)
                datePill.tag(1)
                todayPill.tag(2)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(goal.pathTitle): \(weeks) Wochen bis \(GoalFormat.day(goal.date))")
    }

    /// Wochen-Punkte gleichmäßig auf der Route (wie in der Vorlage: W1 bei 7 %, Wn bei 92 %).
    private static func fraction(week: Int, of weeks: Int) -> Double {
        (Double(week) - 0.32) / (Double(weeks) + 0.4)
    }

    private func routeProgress(_ t: Double) -> Double {
        Self.routeEase.value((t - Self.routeStart) / Self.routeDuration)
    }

    private func drawRoute(_ context: GraphicsContext, frame: RouteFrame, t: Double) {
        let path = GoalRoute.shared.path(in: frame)
        context.stroke(path, with: .color(Color.white.opacity(0.08)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 6]))
        let progress = routeProgress(t)
        if progress > 0.001 {
            var glow = context
            glow.addFilter(.shadow(color: AppPalette.accentCoral.opacity(0.45), radius: 6))
            glow.stroke(
                path.trimmedPath(from: 0, to: progress),
                with: .linearGradient(Self.routeGradient, startPoint: frame.point(GoalRoute.start), endPoint: frame.point(GoalRoute.end)),
                style: StrokeStyle(lineWidth: 4, lineCap: .round)
            )
        }
        // Start "Heute" mit Pille darunter.
        let origin = frame.point(GoalRoute.start)
        dot(context, at: origin, radius: 6, color: AppPalette.textPrimary, glow: false)
        if let pill = context.resolveSymbol(id: 2) {
            let position = CGPoint(x: max(8, frame.point(CGPoint(x: 4, y: 0)).x), y: max(frame.point(CGPoint(x: 0, y: 276)).y, origin.y + 12))
            context.draw(pill, at: position, anchor: .topLeading)
        }
    }

    private func drawWeeks(_ context: GraphicsContext, frame: RouteFrame, t: Double, fractions: [Double],
                           reachTimes: [Double], phases: [GoalPhase], tests: Set<Int>) {
        let count = fractions.count
        let radius: CGFloat = count <= 12 ? 7 : (count <= 20 ? 5.5 : 4)
        let labelStep = count <= 12 ? 1 : Int((Double(count) / 10).rounded(.up))
        for index in 0..<count {
            let week = index + 1
            let local = t - reachTimes[index]
            guard local > 0 else { continue }
            let location = GoalRoute.shared.location(at: fractions[index])
            let center = frame.point(location.point)
            let isTest = tests.contains(week)

            var layer = context
            layer.opacity = min(1, local / 0.2)
            layer.translateBy(x: center.x, y: center.y)
            let scale = max(0.01, Self.popEase.value(local / 0.5))
            layer.scaleBy(x: scale, y: scale)
            dot(layer, at: .zero, radius: radius, color: phases[index].color, glow: true)

            if isTest, local > 0.1 {
                var ring = context
                ring.opacity = min(1, (local - 0.1) / 0.2)
                ring.translateBy(x: center.x, y: center.y)
                let ringScale = max(0.01, Self.popEase.value((local - 0.1) / 0.5))
                ring.scaleBy(x: ringScale, y: ringScale)
                ring.stroke(circle(.zero, radius + 6), with: .color(AppPalette.age), lineWidth: 1.5)
            }

            // Beschriftung seitlich (oben/links der Linie), verdeckt keinen Punkt.
            if local > 0.1, week == 1 || week == count || week % labelStep == 0 {
                var label = context
                label.opacity = min(1, (local - 0.1) / 0.45)
                let distance = radius + (isTest ? 10 : 4)
                let position = CGPoint(x: center.x + location.normal.dx * (distance + 8),
                                       y: center.y + location.normal.dy * (distance + 6))
                label.draw(
                    Text("W\(week)").font(AppPalette.font(9.5, .bold)).foregroundStyle(AppPalette.textMuted),
                    at: position, anchor: .center
                )
            }
        }
    }

    /// Leuchtender Punkt an der Spitze; wartet AyriAI noch, pulsiert er am Ende der Linie.
    private func drawTip(_ context: GraphicsContext, frame: RouteFrame, t: Double) {
        guard !reduceMotion, t >= Self.routeStart else { return }
        let routeEnd = Self.routeStart + Self.routeDuration
        var opacity = 1.0
        var pulse: CGFloat = 1
        if t >= routeEnd {
            if let flagTime {
                opacity = max(0, 1 - (t - max(routeEnd, flagTime)) / 0.3)
            } else {
                pulse = 1 + 0.35 * CGFloat(1 - cos(2 * .pi * (t - routeEnd) / 1.2)) / 2
            }
        }
        guard opacity > 0 else { return }
        let point = frame.point(GoalRoute.shared.location(at: routeProgress(t)).point)
        let glowRadius = 18 * pulse
        context.fill(circle(point, glowRadius), with: .radialGradient(
            Gradient(colors: [AppPalette.accentCoral.opacity(0.8 * opacity), AppPalette.accentCoral.opacity(0)]),
            center: point, startRadius: 0, endRadius: glowRadius
        ))
        context.fill(circle(point, 6), with: .color(Color.white.opacity(opacity)))
    }

    /// Gold-Flagge mit zwei Ringen (Gold, dann Pfirsich) und der Pille "So, 6. Dez · 55:00".
    private func drawFlag(_ context: GraphicsContext, frame: RouteFrame, size: CGSize, t: Double) {
        guard let flagTime else { return }
        let local = t - flagTime
        guard local > 0 else { return }
        let center = frame.point(GoalRoute.end)

        if !reduceMotion {
            for (delay, color) in [(0.1, AppPalette.gold), (0.4, AppPalette.accentCoral)] {
                let ringLocal = local - delay
                guard ringLocal > 0, ringLocal < 1.4 else { continue }
                let progress = Self.outEase.value(ringLocal / 1.4)
                context.stroke(circle(center, 30 * (0.4 + 2.2 * progress)), with: .color(color.opacity(0.8 * (1 - progress))), lineWidth: 2)
            }
        }

        var layer = context
        layer.opacity = min(1, local / 0.15)
        layer.translateBy(x: center.x, y: center.y)
        let scale = max(0.01, Self.popEase.value(local / 0.5))
        layer.scaleBy(x: scale, y: scale)
        layer.fill(circle(.zero, 40), with: .radialGradient(
            Gradient(colors: [AppPalette.gold.opacity(0.5), AppPalette.gold.opacity(0)]),
            center: .zero, startRadius: 0, endRadius: 40
        ))
        layer.fill(circle(.zero, 22), with: .radialGradient(
            Self.flagGradient, center: CGPoint(x: -22 + 0.35 * 44, y: -22 + 0.3 * 44), startRadius: 0, endRadius: 42
        ))
        if let icon = layer.resolveSymbol(id: 0) {
            layer.draw(icon, at: CGPoint(x: 1, y: 0), anchor: .center)
        }

        let pillLocal = local - 0.2
        if pillLocal > 0, let pill = context.resolveSymbol(id: 1) {
            let progress = Self.outEase.value(pillLocal / 0.55)
            var pillLayer = context
            pillLayer.opacity = progress
            let right = min(size.width - 12, frame.point(CGPoint(x: 346, y: 0)).x)
            let y = min(frame.point(CGPoint(x: 0, y: -15)).y, center.y - 41) + (1 - progress) * 10
            pillLayer.draw(pill, at: CGPoint(x: right, y: y), anchor: .trailing)
        }
    }

    private func dot(_ context: GraphicsContext, at point: CGPoint, radius: CGFloat, color: Color, glow: Bool) {
        if glow {
            let glowRadius = radius * 2.4
            context.fill(circle(point, glowRadius), with: .radialGradient(
                Gradient(colors: [color.opacity(0.45), color.opacity(0)]),
                center: point, startRadius: 0, endRadius: glowRadius
            ))
        }
        context.fill(circle(point, radius + 3), with: .color(Self.ringColor))
        context.fill(circle(point, radius), with: .color(color))
    }

    private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private var datePill: some View {
        Text("\(GoalFormat.dayShort(goal.date)) · \(GoalPlanner.eventTarget(goal).replacingOccurrences(of: "unter ", with: ""))")
            .font(AppPalette.font(11.5, .heavy))
            .monospacedDigit()
            .foregroundStyle(AppPalette.gold)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(AppPalette.gold.opacity(0.14), in: Capsule())
            .overlay(Capsule().strokeBorder(AppPalette.gold.opacity(0.3), lineWidth: 1))
    }

    private var todayPill: some View {
        HStack(spacing: 6) {
            Text("Heute")
                .foregroundStyle(AppPalette.textPrimary)
            Text(todayValue)
                .foregroundStyle(AppPalette.textSecondary)
        }
        .font(AppPalette.font(11.5, .bold))
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Color.white.opacity(0.06), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
    }

    private var todayValue: String {
        guard let value = goal.startValue else { return goal.kind == .run ? "Test in W1" : "–" }
        switch goal.kind {
        case .run: return GoalFormat.time(value)
        case .strength: return GoalFormat.kg((value * 2).rounded() / 2)
        case .custom: return GoalFormat.number(value)
        }
    }

    // MARK: Statusliste

    private struct StatusLine {
        let title: String
        let detail: String
    }

    private var lines: [StatusLine] {
        let phases = GoalPhase.phases(weeks: weeks)
        var distinct: [GoalPhase] = []
        for phase in phases where !distinct.contains(phase) { distinct.append(phase) }
        let weekTitle = "\(weeks) Woche\(weeks == 1 ? "" : "n") in \(distinct.count) Phase\(distinct.count == 1 ? "" : "n")"
        let phaseDetail = distinct.map(\.title).joined(separator: " · ")
        switch goal.kind {
        case .run:
            let current = goal.startValue.map { "heute möglich: \(GoalFormat.time($0))" } ?? "Testlauf in Woche 1"
            let tests = (plan?.testWeeks ?? testWeeks).count
            let testDetail = tests == 0 ? "max. 2 pro Woche" : "\(tests == 1 ? "1 Testlauf" : "\(tests) Testläufe") · max. 2 pro Woche"
            return [
                StatusLine(title: "Form aus deinen letzten Läufen", detail: current),
                StatusLine(title: weekTitle, detail: phaseDetail),
                StatusLine(title: "Schlüssel-Einheiten gesetzt", detail: testDetail),
                StatusLine(title: "Kraft-Tage berücksichtigt",
                           detail: strengthDays.isEmpty ? "Kraft planst du sonntags drumherum" : "Beine weit weg vom Schlüssel-Lauf"),
            ]
        case .strength:
            let current = goal.startValue.map { "geschätztes 1RM: \(GoalFormat.kg(($0 * 2).rounded() / 2))" } ?? "Schätzung nach deiner ersten Einheit"
            return [
                StatusLine(title: "Form aus deinen letzten Sätzen", detail: current),
                StatusLine(title: weekTitle, detail: phaseDetail),
                StatusLine(title: "Topsätze gesetzt", detail: "höchstens +2,5 kg pro Woche"),
                StatusLine(title: "Entlastung & Testtag", detail: "jede 5. Woche leichter · Test in Woche \(weeks)"),
            ]
        case .custom:
            let current = goal.startValue.map { "heute: \(GoalFormat.number($0)) \(goal.customUnit ?? "")" } ?? "Startwert folgt"
            return [
                StatusLine(title: "Dein Startwert", detail: current),
                StatusLine(title: weekTitle, detail: phaseDetail),
                StatusLine(title: "Steigerung gesetzt", detail: "alle 4 Wochen etwas leichter"),
                StatusLine(title: "Kraft-Tage berücksichtigt", detail: "Test in Woche \(weeks)"),
            ]
        }
    }

    private var statusList: some View {
        let lines = self.lines
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(lines.indices, id: \.self) { index in
                statusRow(lines[index], index: index)
            }
        }
    }

    private func statusRow(_ line: StatusLine, index: Int) -> some View {
        let shown = rowsShown > index
        let done = rowsDone > index
        return HStack(spacing: 12) {
            ZStack {
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(width: 24, height: 24)
                        .background(AppPalette.fillSuccess.opacity(0.16), in: Circle())
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else {
                    GoalSpinner()
                        .transition(.opacity)
                }
            }
            .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(line.title)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(line.detail)
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .opacity(shown ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : 10)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(!shown)
    }

    private var doneButton: some View {
        Button(action: finish) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy))
                Text("Plan ist fertig").font(AppPalette.font(17, .heavy))
            }
            .foregroundStyle(AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle())
        .opacity(showsButton ? 1 : 0)
        .offset(y: showsButton || reduceMotion ? 0 : 10)
        .allowsHitTesting(showsButton)
        .accessibilityHidden(!showsButton)
    }

    // MARK: Ablauf

    private func runSequence() async {
        let begin = start
        func wait(until seconds: Double) async {
            let delay = seconds - Date().timeIntervalSince(begin)
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
        }
        // (Zeit, sichtbare Zeilen, abgehakte Zeilen)
        let steps: [(Double, Int, Int)] = [(0.3, 1, 0), (0.9, 2, 0), (1.0, 2, 1), (1.5, 3, 1), (1.7, 3, 2), (2.1, 4, 2), (2.4, 4, 3)]
        for (time, shown, done) in steps {
            await wait(until: time)
            if Task.isCancelled { return }
            if shown != rowsShown { withAnimation(.premium(0.55)) { rowsShown = shown } }
            if done != rowsDone { withAnimation(Self.popAnimation) { rowsDone = done } }
        }
        await wait(until: 2.8)
        if Task.isCancelled { return }
        minimumReached = true
        completeIfPossible()
        // Dauert es länger, darf man zurück zum Formular.
        await wait(until: 6)
        if Task.isCancelled || flagTime != nil { return }
        withAnimation(.premium(0.4)) { showsCancel = true }
    }

    private func completeIfPossible() {
        guard minimumReached, ready, flagTime == nil else { return }
        flagTime = Date().timeIntervalSince(start)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            withAnimation(Self.popAnimation) { rowsDone = 4 }
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(.premium(0.55)) { showsButton = true }
            Feedback.play(.success)
            try? await Task.sleep(nanoseconds: 800_000_000)
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinished()
    }
}

// MARK: - Bausteine

/// Lila Ring-Spinner der Statuszeilen.
private struct GoalSpinner: View {
    @State private var spinning = false

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(AppPalette.lilac, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(spinning ? 360 : 0))
        }
        .frame(width: 20, height: 20)
        .onAppear {
            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) { spinning = true }
        }
    }
}

/// Lage der Route im verfügbaren Platz: Vorlage 326 × 300, oben Platz für die Datums-Pille, unten für
/// "Heute".
private struct RouteFrame {
    let origin: CGPoint
    let scale: CGFloat

    init(size: CGSize) {
        let box = GoalRoute.viewBox
        let fitted = min((size.width - 48) / box.width, (size.height - 80) / box.height, 1.25)
        scale = max(0.4, fitted)
        origin = CGPoint(x: (size.width - box.width * scale) / 2,
                         y: 44 + max(0, (size.height - 80 - box.height * scale) / 2))
    }

    func point(_ point: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }
}

/// Der geschwungene Weg aus der Vorlage (`M18 262 C150 262 30 150 160 146 C290 142 170 36 300 30`) mit
/// Bogenlängen-Tabelle: Punkt und Seitenrichtung an einem Anteil der Länge (wie `trimmedPath`).
private struct GoalRoute {
    static let viewBox = CGSize(width: 326, height: 300)
    static let start = CGPoint(x: 18, y: 262)
    static let end = CGPoint(x: 300, y: 30)
    private static let segments: [[CGPoint]] = [
        [CGPoint(x: 18, y: 262), CGPoint(x: 150, y: 262), CGPoint(x: 30, y: 150), CGPoint(x: 160, y: 146)],
        [CGPoint(x: 160, y: 146), CGPoint(x: 290, y: 142), CGPoint(x: 170, y: 36), CGPoint(x: 300, y: 30)],
    ]
    static let shared = GoalRoute()

    private let samples: [CGPoint]
    private let lengths: [CGFloat]

    private init() {
        var points: [CGPoint] = []
        for segment in Self.segments {
            for step in 0..<160 { points.append(Self.bezier(segment, CGFloat(step) / 160)) }
        }
        points.append(Self.end)
        var lengths: [CGFloat] = [0]
        for index in 1..<points.count {
            lengths.append(lengths[index - 1] + hypot(points[index].x - points[index - 1].x, points[index].y - points[index - 1].y))
        }
        samples = points
        self.lengths = lengths
    }

    private static func bezier(_ p: [CGPoint], _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let a = u * u * u
        let b = 3 * u * u * t
        let c = 3 * u * t * t
        let d = t * t * t
        return CGPoint(x: a * p[0].x + b * p[1].x + c * p[2].x + d * p[3].x,
                       y: a * p[0].y + b * p[1].y + c * p[2].y + d * p[3].y)
    }

    func path(in frame: RouteFrame) -> Path {
        var path = Path()
        path.move(to: frame.point(Self.start))
        for segment in Self.segments {
            path.addCurve(to: frame.point(segment[3]), control1: frame.point(segment[1]), control2: frame.point(segment[2]))
        }
        return path
    }

    /// Punkt und Normale zur Seite oben/links der Laufrichtung bei `fraction` der Länge.
    func location(at fraction: Double) -> (point: CGPoint, normal: CGVector) {
        let total = lengths.last ?? 0
        let target = CGFloat(min(max(fraction, 0), 1)) * total
        var low = 0
        var high = lengths.count - 1
        while low < high {
            let mid = (low + high) / 2
            if lengths[mid] < target { low = mid + 1 } else { high = mid }
        }
        let index = max(1, low)
        let a = samples[index - 1]
        let b = samples[index]
        let span = lengths[index] - lengths[index - 1]
        let t = span > 0 ? (target - lengths[index - 1]) / span : 0
        let dx = b.x - a.x
        let dy = b.y - a.y
        let length = max(hypot(dx, dy), 0.0001)
        return (CGPoint(x: a.x + dx * t, y: a.y + dy * t), CGVector(dx: dy / length, dy: -dx / length))
    }
}

/// CSS-`cubic-bezier` als Zeitkurve für die Canvas-Animationen.
struct GoalEase {
    let x1: Double
    let y1: Double
    let x2: Double
    let y2: Double

    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }

    private func sample(_ a: Double, _ b: Double, _ t: Double) -> Double {
        let u = 1 - t
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    }

    /// Kurvenwert bei Zeitanteil `progress` (0…1, außerhalb begrenzt).
    func value(_ progress: Double) -> Double {
        let clamped = min(max(progress, 0), 1)
        var low = 0.0
        var high = 1.0
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if sample(x1, x2, mid) < clamped { low = mid } else { high = mid }
        }
        return sample(y1, y2, (low + high) / 2)
    }

    /// Zeitanteil, zu dem eine monotone Kurve `target` erreicht.
    func inverse(_ target: Double) -> Double {
        var low = 0.0
        var high = 1.0
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if value(mid) < target { low = mid } else { high = mid }
        }
        return (low + high) / 2
    }
}
