import SwiftUI

/// Morgen-Tour beim ersten Öffnen des Tages (Teil 7, Teil 17): Story-Prinzip mit sieben
/// Fortschrittssegmenten und "Überspringen". Schritte: 1 Begrüßung, 2 Schlaf, 3 Erholung, 4 Vitalzeichen
/// (je mit Frage-Karte, die nach den Messwerten einfährt – erst die Daten, dann das Gefühl), 5 Gestern
/// (Mehrfachauswahl), 6 Dein Tag, 7 AyriAI-Frage, 8 Einschätzung (beide im letzten Segment). Die Seiten
/// laufen nach 6 s automatisch weiter; auf den Frage-Seiten wartet die Tour auf die Antwort (danach nach
/// 1,8 s weiter – jede weitere Berührung der Karte hält die Seite an, dann geht es über "Weiter"). Tippen rechts (⅔) weiter, links (⅓) zurück, Wischen nach links überspringt, Halten
/// pausiert, nach unten Wischen schließt. Die Antworten landen sofort im heutigen Check-in und gehen in
/// die Einschätzung ein.
struct MorningTourView: View {
    let data: MorningTourData
    /// Health-Daten geladen (vorher bleibt Schritt 1 stehen).
    let dataReady: Bool
    /// Ausgeblendet (Zustand bleibt erhalten).
    var isHidden = false
    /// Bereits gespeicherte Antworten von heute (z.B. Tour erneut geöffnet).
    let initialCheckIn: CheckInEntry?
    /// Antworten speichern (bei jeder Änderung).
    let onSaveCheckIn: (CheckInEntry) -> Void
    /// Die Fragen wurden gezeigt (dann kein "Check-in nachholen" auf der Startseite).
    let onQuestionsSeen: () -> Void
    let generate: () async throws -> String
    /// Stand der Morgenroutine (Los-Check) für die Karte "Morgen vorbereiten" am Ende.
    var routineDone = 0
    var routineTotal = 0
    /// "Morgen vorbereiten" gewählt → Planer im Morgenmodus öffnen.
    var onOpenPlanner: () -> Void = {}
    /// Teil 22: "Tag planen · 1 Min." am Ende der Tour.
    var onPlanDay: () -> Void = {}
    /// Teil 19: Urlaub → kurze Tour ohne die Fragen (Seiten 2–4).
    var skipsQuestions = false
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
    // Teil 17: Antworten
    @State private var answers = CheckInEntry(day: CheckInDay.key(Date()), savedAt: Date())
    /// Zusatz-Chips auf dieser Seite angetippt → kein automatisches Weiter nach der Antwort.
    @State private var chipsTouched = false
    /// Auf dieser Seite schon einmal geantwortet – eine geänderte Antwort schaltet nicht mehr automatisch weiter.
    @State private var pickedOnce = false
    @State private var autoToken = 0
    /// Wartezeit nach der Antwort, damit Zusatz-Chips noch in Ruhe angetippt werden können.
    private static let autoAdvanceDelay: TimeInterval = 1.8

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    /// Seiten mit Tippen/Wischen und Zeitgeber (Gestern hat eigene Buttons).
    private static let storySteps = 6
    private static let segments = 7
    private static let questionSteps = 2...4
    private static let yesterdayStep = 5
    private static let askStep = 7
    private static let answerStep = 8
    private static let stepDuration: TimeInterval = 6
    /// Ab hier fährt die Frage-Karte ein (nach dem Aufbau der Messwerte).
    private static let questionDelay: Double = 2.0

    private var isQuestionStep: Bool { Self.questionSteps.contains(step) }
    private var usesTapLayer: Bool { step <= Self.storySteps && step != Self.yesterdayStep }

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
                    .padding(.bottom, usesTapLayer && !isQuestionStep ? 90 : 40)
                    .offset(y: dragOffset * 0.45)
                    .opacity(1 - Self.fade(closeProgress, over: 0.45))

                if usesTapLayer && closingAt == nil {
                    gestureLayer
                    if !isQuestionStep {
                        Text("Tippen für weiter  ›")
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(.bottom, 40)
                            .tourIn(t, 2.4)
                            .allowsHitTesting(false)
                    }
                }

                // Teil 17: Frage-Karte über der Tipp-Fläche (gleitet nach den Messwerten von unten ein).
                if isQuestionStep && closingAt == nil {
                    questionCard
                        // Tipps in Lücken der Karte nicht zur Tipp-Fläche dahinter durchlassen – sie halten
                        // nur das automatische Weiter an.
                        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .onTapGesture { holdOnPage() }
                        .id("q\(step)")
                        .padding(.horizontal, 12)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 28)
                        .offset(y: 60 * (1 - TourMotion.ease(t, delay: Self.questionDelay, duration: 0.8)) + dragOffset * 0.45)
                        .opacity(TourMotion.ease(t, delay: Self.questionDelay, duration: 0.8))
                        .allowsHitTesting(t >= Self.questionDelay)
                        .opacity(1 - Self.fade(closeProgress, over: 0.4))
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
                    if value.translation.height > 180, value.predictedEndTranslation.height > 260,
                       abs(value.translation.width) < 120 { close(completed: true) }
                }
        )
        .onReceive(ticker) { now in tick(now) }
        .onChange(of: answers) { _, entry in
            guard entry.hasAnswers else { return }
            var saved = entry
            saved.savedAt = Date()
            saved.source = "tour"
            onSaveCheckIn(saved)
        }
        .onAppear {
            tourStart = Date()
            stepStart = Date()
            if let initialCheckIn { answers = initialCheckIn }
        }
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
        case 2: TourSleepStep(t: t, sleep: data.sleep, compact: true)
        case 3: TourRecoveryStep(t: t, recovery: data.recovery, compact: true)
        case 4: TourVitalsStep(t: t, vitals: data.vitals, compact: true)
        case Self.yesterdayStep:
            IntroYesterdayQuestion(
                selection: answers.yesterday,
                onToggle: { tag in answers.yesterday = IntroSelection.toggled(answers.yesterday, tag) },
                onContinue: { goTo(step + 1) },
                onNone: {
                    answers.yesterday = []
                    goTo(step + 1)
                }
            )
            .tourIn(t, 0.15)
        case 6: TourDayStep(t: t, day: data.day)
        case Self.askStep:
            TourAskStep(
                t: t, paused: isPaused,
                onYes: { goTo(Self.answerStep); startGeneration() },
                onNo: {
                    ai = .skipped
                    goTo(Self.answerStep)
                }
            )
        default:
            TourAnswerStep(
                t: t, now: now, paused: isPaused, state: ai, keyPoints: data.keyPoints,
                answers: answers.hasAnswers ? answers : nil,
                routineDone: routineDone, routineTotal: routineTotal,
                onPlanDay: { close(completed: true, toPlanDay: true) },
                onDashboard: { close(completed: true) },
                onRegenerate: { startGeneration() },
                onEditAnswers: { goTo(2) }
            )
        }
    }

    // MARK: Fragen (Teil 17)

    @ViewBuilder
    private var questionCard: some View {
        switch step {
        case 2:
            IntroQuestionCard(
                label: "Und gefühlt?", color: AppPalette.accentBlue, title: "Wie erholt bist du aufgewacht?",
                options: CheckInOptions.sleepWords, selection: answers.sleepFeel, onPick: { value in pick { answers.sleepFeel = value } }
            ) {
                cardChips(tags: CheckInOptions.sleepNotes, selection: answers.sleepNotes, color: AppPalette.accentBlue, title: nil) { tag in
                    answers.sleepNotes = IntroSelection.toggled(answers.sleepNotes, tag)
                }
            }
        case 3:
            IntroQuestionCard(
                label: "Und gefühlt?", color: AppPalette.fillSuccess, title: "Wie fühlt sich dein Körper an?",
                options: CheckInOptions.fitWords, selection: answers.fit, onPick: { value in pick { answers.fit = value } }
            ) {
                cardChips(tags: CheckInOptions.sore, selection: answers.sore, color: AppPalette.fillSuccess, title: "Muskelkater?") { tag in
                    answers.sore = IntroSelection.toggled(answers.sore, tag, exclusive: CheckInOptions.soreNone)
                }
            }
        default:
            IntroQuestionCard(
                label: "Und im Kopf?", color: AppPalette.lilac, title: "Wie ist deine Stimmung heute?",
                options: CheckInOptions.moodWords, selection: answers.mood, onPick: { value in pick { answers.mood = value } }
            ) {
                let tension = answers.tension.map { CheckInOptions.tensionWords[$0] }
                cardChips(tags: CheckInOptions.tensionWords, selection: tension.map { [$0] } ?? [], color: AppPalette.lilac, title: "Angespannt?") { tag in
                    let index = CheckInOptions.tensionWords.firstIndex(of: tag)
                    answers.tension = answers.tension == index ? nil : index
                }
            }
        }
    }

    /// Zusatz-Chips der Karte; danach wird nicht mehr automatisch weitergeschaltet ("Weiter" erscheint).
    private func cardChips(tags: [String], selection: [String], color: Color, title: String?, onToggle: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IntroChipSection(title: title, tags: tags, selection: selection, color: color) { tag in
                holdOnPage()
                onToggle(tag)
            }
            if currentAnswer != nil {
                Button { advance() } label: {
                    HStack(spacing: 5) {
                        Text("Weiter").font(AppPalette.font(14.5, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
    }

    /// Antwort der aktuellen Frage-Seite.
    private var currentAnswer: Int? {
        switch step {
        case 2: return answers.sleepFeel
        case 3: return answers.fit
        case 4: return answers.mood
        default: return nil
        }
    }

    /// Option gewählt: speichern, nach 1,8 s weiter – außer die Karte wurde danach noch berührt (Chips,
    /// Lücken) oder die Antwort geändert. Dann geht es über "Weiter", Tippen rechts oder Wischen.
    private func pick(_ change: () -> Void) {
        change()
        guard !chipsTouched, !pickedOnce else {
            holdOnPage()
            return
        }
        pickedOnce = true
        autoToken += 1
        let token = autoToken
        let current = step
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.autoAdvanceDelay) {
            guard token == autoToken, step == current, closingAt == nil, pausedAt == nil else { return }
            advance()
        }
    }

    /// Automatisches Weiter auf dieser Seite abbrechen.
    private func holdOnPage() {
        chipsTouched = true
        autoToken += 1
    }

    // MARK: Kopfzeile

    private func topBar(t: Double) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(1...Self.segments, id: \.self) { index in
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
            // Zweistufig: erster Tipp fragt, zweiter beendet (kein versehentliches Schließen).
            ConfirmEndButton { close(completed: true) } label: { confirming in
                Text(confirming ? "Wirklich beenden?" : "Überspringen")
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(confirming ? AppPalette.bgApp : AppPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(confirming ? AppPalette.textPrimary : Color.white.opacity(0.07), in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Tour überspringen")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func segmentFill(_ index: Int, t: Double) -> Double {
        // Das letzte Segment umfasst AyriAI-Frage und Einschätzung.
        if index == Self.segments { return step >= Self.askStep ? 1 : 0 }
        if step > index { return 1 }
        if step < index { return 0 }
        let fill = min(1, max(0, t / Self.stepDuration))
        if step == 1 && !dataReady { return min(fill, 0.92) }
        // Frage offen → der Zeitgeber steht, bis geantwortet ist.
        if isQuestionStep && currentAnswer == nil { return min(fill, Self.questionDelay / Self.stepDuration) }
        if step == Self.yesterdayStep { return 0.5 }
        return fill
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
                            // Schließen nur mit deutlichem Wisch nach unten (nicht schon bei einem kurzen Zucken).
                            if value.translation.height > 180, value.predictedEndTranslation.height > 260,
                               abs(value.translation.width) < 120 {
                                close(completed: true)
                                return
                            }
                            if let pausedAt {
                                pausedTotal += Date().timeIntervalSince(pausedAt)
                                self.pausedAt = nil
                            }
                            // Nach links wischen überspringt die Seite (auch eine offene Frage).
                            if value.translation.width < -60, abs(value.translation.height) < 90 {
                                advance()
                                return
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
        guard !isHidden, closingAt == nil, step <= Self.storySteps, step != Self.yesterdayStep, pausedAt == nil else { return }
        // Frage-Seiten schalten nur per Antwort, Tippen oder Wischen weiter.
        if isQuestionStep { return }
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
        // Von der AyriAI-Frage geht es nur über ihre Buttons weiter.
        if step < Self.askStep { goTo(step + 1) }
    }

    private func goTo(_ requested: Int) {
        var newStep = requested
        if skipsQuestions, Self.questionSteps.contains(newStep) {
            newStep = requested > step ? Self.questionSteps.upperBound + 1 : Self.questionSteps.lowerBound - 1
        }
        guard newStep != step else { return }
        withAnimation(.easeOut(duration: 0.25)) { step = newStep }
        stepStart = Date()
        pausedTotal = 0
        pausedAt = nil
        chipsTouched = false
        pickedOnce = false
        autoToken += 1
        if newStep > Self.yesterdayStep { onQuestionsSeen() }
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

    private func close(completed: Bool, toPlanner: Bool = false, toPlanDay: Bool = false) {
        guard closingAt == nil else { return }
        aiTask?.cancel()
        closingAt = Date()
        if toPlanner { onOpenPlanner() }
        if toPlanDay { onPlanDay() }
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
