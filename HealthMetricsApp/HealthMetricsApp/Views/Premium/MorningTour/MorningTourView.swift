import SwiftUI

/// Morgen-Tour beim ersten Öffnen des Tages (Teil 7): sieben Schritte im Story-Prinzip – oben fünf
/// Fortschrittssegmente und "Überspringen", Schritte 1–5 laufen nach 6 s automatisch weiter, Tippen rechts
/// (⅔) weiter, links (⅓) zurück, Gedrückthalten pausiert, nach unten Wischen schließt. Schritt 1 wartet,
/// bis die Health-Daten da sind (höchstens 8 s). Schritt 6 fragt nach einer AyriAI-Einschätzung, Schritt 7
/// zeigt sie (gleiche API wie "Neu erstellen" im Fitness-Briefing, Ergebnis wird als heutiges Briefing
/// gespeichert). Beim Schließen fliegt die Kugel nach oben aus dem Bild, die Startseite baut sich auf.
struct MorningTourView: View {
    let data: MorningTourData
    /// Health-Daten geladen (vorher bleibt Schritt 1 stehen).
    let dataReady: Bool
    let canCheckIn: Bool
    /// Während des Check-ins ausgeblendet, Zustand bleibt erhalten.
    let isHidden: Bool
    /// Zählt hoch, wenn der Check-in aus der Tour heraus abgeschlossen wurde → Schritt 7 + Generierung.
    let checkInReturnToken: Int
    let generate: () async throws -> String
    let onCheckIn: () -> Void
    /// Stand der Morgenroutine (Los-Check) für die Karte "Morgen vorbereiten" am Ende.
    var routineDone = 0
    var routineTotal = 0
    /// "Morgen vorbereiten" gewählt → Planer im Morgenmodus öffnen.
    var onOpenPlanner: () -> Void = {}
    /// Schließen beginnt (Startseite darf sich aufbauen).
    let onCloseStart: () -> Void
    /// Tour vollständig ausgeblendet. `completed` = gesehen (nicht wegen fehlender Daten abgebrochen).
    let onFinished: (_ completed: Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 1
    @State private var stepStart = Date()
    @State private var pausedAt: Date?
    @State private var pausedTotal: TimeInterval = 0
    @State private var tourStart = Date()
    @State private var closingAt: Date?
    @State private var ai: TourAIState = .idle
    @State private var aiTask: Task<Void, Never>?
    // Gesten
    @State private var pressBegan: Date?
    @State private var pressToken = 0
    @State private var dragOffset: CGFloat = 0

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    private static let storySteps = 5
    private static let stepDuration: TimeInterval = 6

    private var isPaused: Bool { pausedAt != nil }

    private func time(at now: Date) -> Double {
        (pausedAt ?? now).timeIntervalSince(stepStart) - pausedTotal
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: isHidden)) { context in
            let now = context.date
            let realT = time(at: now)
            let t = reduceMotion ? 99 : realT
            let closeProgress = closingAt.map { min(1, max(0, now.timeIntervalSince($0) / 0.9)) } ?? 0

            ZStack {
                TourGlow(step: step)
                    .opacity(1 - Self.fade(closeProgress, over: 0.75))

                stepContent(t: t, now: now)
                    .id(step)
                    .transition(.tourStepOut)
                    // Vorlage: 120 pt ab Displayoberkante – hier ab der Safe Area gemessen.
                    .padding(.top, 64)
                    .padding(.horizontal, 24)
                    .padding(.bottom, step <= Self.storySteps ? 90 : 40)
                    .offset(y: dragOffset * 0.45)
                    .opacity(1 - Self.fade(closeProgress, over: 0.45))

                if step <= Self.storySteps && closingAt == nil {
                    gestureLayer
                    Text("Tippen für weiter  ›")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 40)
                        .tourIn(t, 2.4)
                        .allowsHitTesting(false)
                }

                topBar(t: realT)
                    .opacity(1 - Self.fade(closeProgress, over: 0.4))

                if closingAt != nil {
                    flyingOrb(closeProgress)
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .background(Color(hex: "060608").opacity(closingAt == nil ? 1 : 0).ignoresSafeArea().animation(.easeOut(duration: 0.7), value: closingAt == nil))
        .opacity(isHidden ? 0 : 1)
        .allowsHitTesting(!isHidden && closingAt == nil)
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard step > Self.storySteps else { return }
                    if value.translation.height > 110, abs(value.translation.width) < 120 { close(completed: true) }
                }
        )
        .onReceive(ticker) { now in tick(now) }
        .onChange(of: checkInReturnToken) { _, _ in
            goTo(7)
            startGeneration()
        }
        .onAppear { tourStart = Date(); stepStart = Date() }
        .onDisappear { aiTask?.cancel() }
    }

    private static func fade(_ progress: Double, over fraction: Double) -> Double {
        min(1, progress / fraction)
    }

    // MARK: Schritte

    @ViewBuilder
    private func stepContent(t: Double, now: Date) -> some View {
        switch step {
        case 1: TourWelcomeStep(t: t, data: data, paused: isPaused)
        case 2: TourSleepStep(t: t, sleep: data.sleep)
        case 3: TourRecoveryStep(t: t, recovery: data.recovery)
        case 4: TourVitalsStep(t: t, vitals: data.vitals)
        case 5: TourDayStep(t: t, day: data.day)
        case 6:
            TourAskStep(
                t: t, paused: isPaused, canCheckIn: canCheckIn,
                onYes: { goTo(7); startGeneration() },
                onCheckIn: onCheckIn,
                onNo: {
                    ai = .skipped
                    goTo(7)
                }
            )
        default:
            TourAnswerStep(
                t: t, now: now, paused: isPaused, state: ai, keyPoints: data.keyPoints,
                routineDone: routineDone, routineTotal: routineTotal,
                onMorning: { close(completed: true, toPlanner: true) },
                onDashboard: { close(completed: true) },
                onRegenerate: { startGeneration() }
            )
        }
    }

    // MARK: Kopfzeile

    private func topBar(t: Double) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(1...Self.storySteps, id: \.self) { index in
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.18))
                            Capsule()
                                .fill(Color.white.opacity(0.9))
                                .frame(width: proxy.size.width * CGFloat(segmentFill(index, t: t)))
                        }
                    }
                    .frame(height: 3)
                }
            }
            Button { close(completed: true) } label: {
                Text("Überspringen")
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Color.white.opacity(0.07), in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tour überspringen")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func segmentFill(_ index: Int, t: Double) -> Double {
        if step > index { return 1 }
        if step < index { return 0 }
        let fill = min(1, max(0, t / Self.stepDuration))
        return step == 1 && !dataReady ? min(fill, 0.92) : fill
    }

    // MARK: Gesten

    /// Fläche unter der Kopfzeile: kurz tippen = vor/zurück, halten = Pause, nach unten wischen = schließen.
    private var gestureLayer: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if pressBegan == nil {
                                pressBegan = Date()
                                pressToken += 1
                                let token = pressToken
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                    guard token == pressToken, pressBegan != nil, pausedAt == nil else { return }
                                    pausedAt = Date()
                                }
                            }
                            dragOffset = max(0, value.translation.height)
                        }
                        .onEnded { value in
                            let held = Date().timeIntervalSince(pressBegan ?? Date())
                            pressBegan = nil
                            pressToken += 1
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dragOffset = 0 }
                            if value.translation.height > 100, abs(value.translation.width) < 120 {
                                close(completed: true)
                                return
                            }
                            if let pausedAt {
                                pausedTotal += Date().timeIntervalSince(pausedAt)
                                self.pausedAt = nil
                            }
                            let moved = hypot(value.translation.width, value.translation.height)
                            guard held < 0.22, moved < 12 else { return }
                            if value.location.x < proxy.size.width / 3 {
                                if step > 1 { goTo(step - 1) }
                            } else {
                                advance()
                            }
                        }
                )
        }
        .padding(.top, 44)
        .accessibilityElement()
        .accessibilityLabel("Weiter")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { advance() }
    }

    // MARK: Ablauf

    private func tick(_ now: Date) {
        guard !isHidden, closingAt == nil, step <= Self.storySteps, pausedAt == nil else { return }
        let t = time(at: now)
        if step == 1 && !dataReady {
            // Höchstens 8 s auf die Daten warten, sonst ohne Tour zur Startseite.
            if now.timeIntervalSince(tourStart) > 8 { close(completed: false) }
            return
        }
        if t >= Self.stepDuration { advance() }
    }

    private func advance() {
        if step == 1 && !dataReady { return }
        if step < 7 { goTo(step + 1) }
    }

    private func goTo(_ newStep: Int) {
        guard newStep != step else { return }
        withAnimation(.easeOut(duration: 0.25)) { step = newStep }
        stepStart = Date()
        pausedTotal = 0
        pausedAt = nil
    }

    private func startGeneration() {
        aiTask?.cancel()
        ai = .thinking
        aiTask = Task { @MainActor in
            do {
                let text = try await generate()
                guard !Task.isCancelled else { return }
                ai = .done(text: text, at: Date(), revealedAt: Date())
            } catch {
                guard !Task.isCancelled else { return }
                ai = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            }
        }
    }

    private func close(completed: Bool, toPlanner: Bool = false) {
        guard closingAt == nil else { return }
        aiTask?.cancel()
        closingAt = Date()
        if toPlanner { onOpenPlanner() }
        onCloseStart()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { onFinished(completed) }
    }

    // MARK: Abschluss

    /// Die Kugel fliegt nach oben, wird groß, unscharf und durchsichtig (wie das Ende der Start-Animation).
    private func flyingOrb(_ progress: Double) -> some View {
        let e = UnitBezier(0.7, 0, 0.84, 0).solve(progress)
        return GeometryReader { proxy in
            AuroraOrb(size: 120)
                .scaleEffect(1 + 1.8 * e)
                .blur(radius: 26 * e)
                .opacity(reduceMotion ? 1 - progress : 1 - e)
                .offset(y: reduceMotion ? 0 : -300 * e)
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.42)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Leucht-Hintergrund je Schritt (zwei radiale Verläufe, überblendet in 600 ms).
private struct TourGlow: View {
    let step: Int

    private static let colors: [(Color, Color)] = [
        (AppPalette.lilac.opacity(0.18), AppPalette.fillSuccess.opacity(0.10)),
        (AppPalette.accentBlue.opacity(0.22), AppPalette.lilac.opacity(0.12)),
        (AppPalette.fillSuccess.opacity(0.22), AppPalette.accentBlue.opacity(0.10)),
        (AppPalette.accentBlue.opacity(0.16), Color(hex: "FF7A7A").opacity(0.10)),
        (AppPalette.accentCoral.opacity(0.18), AppPalette.age.opacity(0.10)),
        (AppPalette.lilac.opacity(0.22), AppPalette.accentBlue.opacity(0.12)),
        (AppPalette.lilac.opacity(0.18), AppPalette.fillSuccess.opacity(0.08)),
    ]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(hex: "060608")
                ForEach(0..<Self.colors.count, id: \.self) { index in
                    let pair = Self.colors[index]
                    ZStack {
                        RadialGradient(colors: [pair.0, .clear], center: UnitPoint(x: 0.3, y: -40 / max(proxy.size.height, 1)),
                                       startRadius: 0, endRadius: 330)
                        RadialGradient(colors: [pair.1, .clear], center: UnitPoint(x: 1, y: 1),
                                       startRadius: 0, endRadius: 300)
                    }
                    .opacity(index == step - 1 ? 1 : 0)
                }
            }
            .animation(.easeInOut(duration: 0.6), value: step)
        }
        .ignoresSafeArea()
    }
}
