import SwiftUI

/// Wer den Tagesrückblick geöffnet hat (Teil 17): Abend-Intro, Planer ("Geführt beantworten") oder Nacht
/// ("Kurz nachtragen", speichert beim logischen Vortag, Abschluss ohne Abendroutine).
struct DayReviewRequest: Identifiable, Equatable {
    enum Origin: String { case intro, planner, night }

    let id = UUID()
    let day: Date
    let origin: Origin
}

private struct DayReviewRequestKey: EnvironmentKey {
    static let defaultValue: ((Date, DayReviewRequest.Origin) -> Void)? = nil
}

extension EnvironmentValues {
    /// Öffnet den geführten Tagesrückblick für einen (logischen) Tag – gesetzt von der Startseite für Planer
    /// und Nacht.
    var dayReviewRequest: ((Date, DayReviewRequest.Origin) -> Void)? {
        get { self[DayReviewRequestKey.self] }
        set { self[DayReviewRequestKey.self] = newValue }
    }
}

/// "Tag abschließen" als Ablauf (Teil 17, ab Teil 22 in fünf Schritten): Nachthimmel, oben Segmente und
/// "Später". 1 Stimmung (Tageszahlen + Frage-Karte, nach 1,8 s weiter), 2 Top 3 (erledigt / auf morgen / Datum /
/// streichen), 3 Was lief gut?, optional "Wofür bist du dankbar?" (Einstellungen → Tag abschließen), 4 Kopf leeren
/// (AyriAI sortiert), 5 Morgen vorbereiten (Vorhaben → Top 1 von morgen, Wecker), danach "Tag abgeschlossen."
/// mit Zusammenfassung und Abendroutine bzw. sonntags zuerst "Woche planen". Gespeichert wird beim logischen
/// Tag, bei jedem Schritt (auch "Später" behält das bisher Beantwortete).
struct DayReviewFlowView: View {
    struct Context {
        let recovery: String
        let strain: String
        let calories: String
        /// Teil 16: "Kalorien 2.150 / 2.200 · Protein 152 g" (nur mit Einträgen).
        var nutrition: String? = nil
        let top3: String
        let goodSuggestions: [IntroSuggestion]
        let tomorrowSuggestions: [IntroSuggestion]
        let routineDone: Int
        let routineTotal: Int
        let bedtime: Date
        let wake: Date
        /// Sonntags (Woche noch nicht geplant): "Woche planen" vor der Abendroutine.
        let weekPlan: EveningIntroView.WeekPlanOption?
        /// Teil 22: Termine und Training des Folgetags für "Morgen vorbereiten".
        var tomorrow: Tomorrow? = nil
    }

    /// Teil 22 · Der Folgetag für "Morgen vorbereiten".
    struct Tomorrow {
        let date: Date
        /// Erster Termin mit Uhrzeit (kein Training).
        let firstEvent: PlannerEvent?
        /// Los-Zeit, wenn der erste Termin außer Haus ist.
        let leaveAt: Date?
        let commute: CommuteMode?
        let training: PlannerEvent?
        let trainingFromPlan: Bool
        /// Gewohnte Weckzeit aus dem Schlafplan.
        let plannedWake: Date
    }

    enum Step: Equatable {
        case mood, top3, good, grateful, brain, tomorrow
    }

    @ObservedObject var planner: PlannerStore
    let calendar: CalendarService
    let request: DayReviewRequest
    let context: Context
    let onStartRoutine: () -> Void
    let onPlanWeek: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var index = 0
    @State private var includeGrateful = AppSettings.closeGrateful
    @State private var loaded = false
    @State private var mood: Int?
    @State private var tags: [String] = []
    @State private var good = ""
    @State private var grateful = ""
    @State private var tomorrow = ""
    @State private var brainText = ""
    @State private var brainCount: Int?
    @State private var top3Done = 0
    @State private var top3Total = 0
    @State private var alarm = Date()
    @State private var alarmOn = false
    @State private var suggestedAlarm: Date?
    @State private var suggestedReason: String?
    @State private var chipsTouched = false
    @State private var autoToken = 0
    @State private var cardVisible = false
    @State private var moonIn = false

    static let tagOptions = ["Arbeit", "Training", "Freunde", "Familie", "Stress", "Erholung"]

    private var steps: [Step] {
        includeGrateful ? [.mood, .top3, .good, .grateful, .brain, .tomorrow] : [.mood, .top3, .good, .brain, .tomorrow]
    }

    private var currentStep: Step? { index < steps.count ? steps[index] : nil }

    var body: some View {
        ZStack {
            ReviewSky()
            VStack(alignment: .leading, spacing: 0) {
                if let step = currentStep {
                    IntroSegments(count: steps.count, current: index, color: Self.color(step), trailing: "Später") {
                        persist()
                        onClose()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                }
                Group {
                    if let step = currentStep {
                        stepView(step)
                    } else {
                        donePage
                    }
                }
                .id(index)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(x: reduceMotion ? 0 : 24)),
                    removal: .opacity.combined(with: .offset(x: reduceMotion ? 0 : -24))
                ))
                .padding(.horizontal, index == 0 ? 0 : 20)
                .padding(.top, currentStep == nil ? 0 : 26)
                .padding(.bottom, 20)
            }
        }
        .onAppear(perform: load)
    }

    @ViewBuilder
    private func stepView(_ step: Step) -> some View {
        switch step {
        case .mood:
            moodPage
        case .top3:
            DayCloseTop3Step(planner: planner, day: request.day, label: label(.top3), onContinue: advance)
        case .good:
            IntroTextQuestion(
                label: label(.good), labelColor: AppPalette.fillSuccess,
                title: "Was lief gut?", subtitle: "Sprechen oder tippen – ein Satz reicht.",
                text: $good, suggestions: context.goodSuggestions,
                onContinue: advance, onSkip: advance
            )
        case .grateful:
            IntroTextQuestion(
                label: label(.grateful), labelColor: AppPalette.lilac,
                title: "Wofür bist du dankbar?", subtitle: "Etwas Kleines zählt genauso.",
                text: $grateful,
                onContinue: advance, onSkip: advance
            )
        case .brain:
            DayCloseBrainStep(
                label: label(.brain), day: request.day, text: $brainText,
                onApply: applyBrain,
                onSkip: {
                    brainCount = 0
                    advance()
                }
            )
        case .tomorrow:
            DayCloseTomorrowStep(
                label: label(.tomorrow), info: tomorrowInfo, suggestions: context.tomorrowSuggestions,
                plan: $tomorrow, alarm: $alarm, alarmOn: $alarmOn, alarmNote: alarmNote,
                onFinish: finish
            )
        }
    }

    /// "Tag abschließen · 2 von 5".
    private func label(_ step: Step) -> String {
        "Tag abschließen · \((steps.firstIndex(of: step) ?? 0) + 1) von \(steps.count)"
    }

    static func color(_ step: Step) -> Color {
        switch step {
        case .mood, .tomorrow: return AppPalette.accentBlue
        case .top3: return AppPalette.gold
        case .good: return AppPalette.fillSuccess
        case .grateful, .brain: return AppPalette.lilac
        }
    }

    // MARK: Laden & Speichern

    private func load() {
        guard !loaded else { return }
        loaded = true
        let state = planner.state(for: request.day)
        mood = state.mood
        tags = state.tags ?? []
        good = state.good
        grateful = state.grateful
        tomorrow = state.tomorrow
        top3Done = state.top3.filter(\.done).count
        top3Total = state.top3.count
        brainText = state.thoughts.map(\.text).joined(separator: "\n")

        let suggestion = Self.suggestedAlarm(tomorrowInfo)
        suggestedAlarm = suggestion.date
        suggestedReason = suggestion.reason
        if let stored = DayPlanStore.shared.plan(for: request.day).tomorrow, stored.alarm > Date() {
            alarm = stored.alarm
            alarmOn = stored.alarmOn
        } else {
            alarm = suggestion.date
            alarmOn = UserDefaults.standard.bool(forKey: AppSettings.wakeAlarmKey)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.6)) {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.8)) { cardVisible = true }
        }
    }

    private var source: String {
        switch request.origin {
        case .intro: return "intro"
        case .planner: return "planer"
        case .night: return "nacht"
        }
    }

    private func persist() {
        let hasContent = mood != nil || !tags.isEmpty || !good.trimmed.isEmpty || !grateful.trimmed.isEmpty || !tomorrow.trimmed.isEmpty
        guard hasContent else { return }
        let source = self.source
        planner.update(request.day) { state in
            state.mood = mood
            state.tags = tags.isEmpty ? nil : tags
            state.good = good.trimmed
            state.grateful = grateful.trimmed
            state.tomorrow = tomorrow.trimmed
            state.reviewSource = source
            state.reviewSavedAt = Date()
        }
    }

    private func advance() {
        persist()
        chipsTouched = false
        autoToken += 1
        withAnimation(.premium(0.32)) { index += 1 }
    }

    /// "Kopf leeren" übernehmen: ablegen (Kalender, Wochenplan, morgen) und weiter.
    private func applyBrain(_ items: [BrainDumpItem]) {
        brainCount = items.count
        brainText = ""
        let day = request.day
        let planner = self.planner
        let calendar = self.calendar
        Task { await DayCloseBrain.apply(items, day: day, planner: planner, calendar: calendar) }
        Feedback.play(.success)
        advance()
    }

    /// Letzter Schritt: speichern, Tag abschließen (Vorhaben → Top 1 von morgen), Wecker stellen, Abschluss zeigen.
    private func finish() {
        persist()
        planner.closeDay(request.day)
        saveAlarm()
        Feedback.play(.success)
        withAnimation(.premium(0.4)) { index = steps.count }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.6, dampingFraction: 0.55)) { moonIn = true }
        }
    }

    // MARK: Morgen & Wecker

    private var tomorrowInfo: Tomorrow {
        if let info = context.tomorrow { return info }
        let calendar = Calendar.current
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: request.day)) ?? request.day
        return Tomorrow(
            date: next, firstEvent: nil, leaveAt: nil, commute: nil, training: nil, trainingFromPlan: false,
            plannedWake: context.wake
        )
    }

    /// Weckzeit: gewohnt – oder früher, wenn der erste Termin (Los-Zeit) bzw. das Training vor 12 Uhr eine
    /// Stunde Vorlauf braucht.
    static func suggestedAlarm(_ info: Tomorrow) -> (date: Date, reason: String?) {
        let calendar = Calendar.current
        let noon = calendar.date(byAdding: .hour, value: 12, to: calendar.startOfDay(for: info.date)) ?? info.date
        var anchor: (time: Date, text: String)?
        if let event = info.firstEvent {
            let time = info.leaveAt ?? event.start
            if time < noon {
                anchor = (time: time, text: "\(PlannerDayContext.shortTitle(event.title)) \(PremiumFormat.time(event.start))")
            }
        }
        if let training = info.training, training.start < noon, training.start < (anchor?.time ?? .distantFuture) {
            anchor = (time: training.start, text: "\(PlannerDayContext.shortTitle(training.title)) \(PremiumFormat.time(training.start))")
        }
        guard let found = anchor else { return (date: info.plannedWake, reason: nil) }
        let needed = found.time.addingTimeInterval(-60 * 60)
        if needed < info.plannedWake {
            return (date: needed, reason: "passt zu \(found.text)")
        }
        return (date: info.plannedWake, reason: "reicht für \(found.text)")
    }

    private var alarmNote: String {
        if let suggestedAlarm, abs(alarm.timeIntervalSince(suggestedAlarm)) < 30 {
            return suggestedReason ?? "dein gewohnter Wecker"
        }
        return "selbst gewählt"
    }

    /// Wecker merken und stellen (nur mit Schalter) – "Wecker stellen" der Abendroutine ist dann erledigt.
    private func saveAlarm() {
        let date = alarm
        let on = alarmOn && alarm > Date()
        let note: String? = alarmNote == "selbst gewählt" ? nil : suggestedReason
        DayPlanStore.shared.update(request.day) { $0.tomorrow = DayTomorrow(alarm: date, alarmOn: on, reason: note) }
        UserDefaults.standard.set(alarmOn, forKey: AppSettings.wakeAlarmKey)
        guard on else {
            WakeAlarm.cancel()
            return
        }
        if let step = planner.routines.evening.first(where: { $0.auto == .alarm }) {
            planner.update(request.day) { $0.checks["e:" + step.id.uuidString] = true }
        }
        Task { await WakeAlarm.schedule(at: date, reason: note) }
    }

    // MARK: 1 · Stimmung

    private var moodPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                PremiumLabel(text: label(.mood), color: AppPalette.accentBlue, size: 11)
                Text("Wie war dein Tag?")
                    .font(AppPalette.font(32, .bold))
                    .tracking(-0.9)
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.top, 12)
                Text("Dein Tag in Zahlen – und wie er sich angefühlt hat.")
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)

            HStack(spacing: 8) {
                IntroStatTile(label: "Erholung", value: context.recovery, color: AppPalette.fillSuccess)
                IntroStatTile(label: "Belastung", value: context.strain, color: AppPalette.accentCoral)
                IntroStatTile(label: "Aktiv kcal", value: context.calories, color: AppPalette.accentCoral)
                IntroStatTile(label: "Top 3", value: context.top3, color: AppPalette.age)
            }
            .padding(.horizontal, 16)
            .padding(.top, 26)

            if let nutrition = context.nutrition {
                HStack(spacing: 7) {
                    Image(systemName: "fork.knife").font(.system(size: 11, weight: .bold))
                    Text(nutrition).font(AppPalette.font(13, .semibold)).monospacedDigit()
                }
                .foregroundStyle(AppPalette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }

            Spacer(minLength: 20)

            VStack(spacing: 6) {
                IntroQuestionCard(
                    label: "Stimmung", color: AppPalette.age, title: "Wie war dein Tag insgesamt?",
                    options: PlannerReviewCard.moodWords, style: .dots, selection: mood,
                    onPick: { value in
                        mood = value
                        guard !chipsTouched else { return }
                        autoToken += 1
                        let token = autoToken
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            guard token == autoToken, currentStep == .mood else { return }
                            advance()
                        }
                    }
                ) {
                    IntroChipSection(title: "Was hat den Tag geprägt?", tags: Self.tagOptions, selection: tags, color: AppPalette.age) { tag in
                        chipsTouched = true
                        autoToken += 1
                        tags = IntroSelection.toggled(tags, tag)
                    }
                }
                HStack {
                    Spacer()
                    Button { advance() } label: {
                        HStack(spacing: 5) {
                            Text(mood == nil ? "Überspringen" : "Weiter").font(AppPalette.font(14.5, .bold))
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(AppPalette.textSecondary)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .offset(y: cardVisible ? 0 : 60)
            .opacity(cardVisible ? 1 : 0)
        }
    }

    // MARK: Abschluss

    private var donePage: some View {
        VStack(spacing: 0) {
            MoonView(mx: 0.78, clock: 0, animated: false)
                .scaleEffect(moonIn ? 1 : 0.6)
                .opacity(moonIn ? 1 : 0)
                .padding(.top, 70)
                .padding(.bottom, 40)
            Text("Tag abgeschlossen.")
                .font(AppPalette.font(32, .bold))
                .tracking(-0.9)
                .foregroundStyle(AppPalette.textPrimary)
            Text(closingSentence)
                .font(AppPalette.font(15.5))
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .padding(.horizontal, 12)
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(Array(summaryChips.enumerated()), id: \.offset) { _, chip in
                    HStack(spacing: 7) {
                        Circle().fill(chip.color).frame(width: 7, height: 7)
                        Text(chip.text)
                            .font(AppPalette.font(13.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 13)
                    .frame(height: 36)
                    .background(Color.white.opacity(0.05), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                }
            }
            .padding(.top, 22)
            Spacer(minLength: 20)
            doneActions
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var doneActions: some View {
        VStack(spacing: 10) {
            if request.origin == .night {
                IntroPrimaryButton(title: "Fertig", action: onClose)
            } else {
                if let weekPlan = context.weekPlan {
                    WeekPlanCard(weekNumber: weekPlan.weekNumber, subtitle: weekPlan.subtitle, action: onPlanWeek)
                }
                RoutineChoiceCard(
                    kind: .evening,
                    subtitle: routineSubtitle,
                    title: "Abendroutine starten",
                    icon: "checklist",
                    action: onStartRoutine
                )
                GlassDashboardButton(action: onClose)
            }
        }
    }

    /// "3/6 · Bett um 22:40 · Wecker 06:40" – mit gestelltem Wecker dessen Zeit, sonst der Schlafplan.
    private var routineSubtitle: String {
        let bed = alarmOn ? alarm.addingTimeInterval(-AppSettings.sleepNeed) : context.bedtime
        let wake = alarmOn ? alarm : context.wake
        return "\(context.routineDone)/\(context.routineTotal) · Bett um \(PremiumFormat.time(bed)) · Wecker \(PremiumFormat.time(wake))"
    }

    /// Ein Satz von AyriAI (lokal): greift auf, was gut lief, das Vorhaben für morgen und den Wecker.
    private var closingSentence: String {
        var parts: [String] = []
        if let highlight = Self.firstPhrase(good) {
            parts.append("Schön, dass „\(highlight)“ heute gepasst hat.")
        }
        if let plan = Self.firstPhrase(tomorrow) {
            parts.append("„\(plan)“ steht morgen ganz oben.")
        }
        if alarmOn {
            parts.append("Dein Wecker klingelt um \(PremiumFormat.time(alarm)).")
        }
        if parts.isEmpty {
            switch mood ?? 3 {
            case 4...5: parts.append("Ein guter Tag. Gönn dir jetzt Ruhe – schlaf gut.")
            case 1...2: parts.append("Morgen ist ein neuer Tag. Jetzt zählt nur noch guter Schlaf.")
            default: parts.append("Danke fürs Festhalten. Schlaf gut.")
            }
        }
        return parts.joined(separator: " ")
    }

    /// Stimmung · Top 3 · Kopf geleert · Morgen.
    private var summaryChips: [(text: String, color: Color)] {
        var chips: [(text: String, color: Color)] = []
        if let mood, mood >= 1, mood <= PlannerReviewCard.moodWords.count {
            chips.append((text: "Stimmung: \(PlannerReviewCard.moodWords[mood - 1])", color: AppPalette.age))
        }
        if top3Total > 0 {
            chips.append((text: "Top 3: \(top3Done) von \(top3Total)", color: AppPalette.gold))
        }
        if let brainCount {
            chips.append((text: brainCount > 0 ? "Kopf geleert: \(brainCount)" : "Kopf geleert", color: AppPalette.lilac))
        }
        if let plan = Self.firstPhrase(tomorrow, maxLength: 22) {
            chips.append((text: "Morgen: \(plan)", color: AppPalette.accentBlue))
        } else if alarmOn {
            chips.append((text: "Morgen: Wecker \(PremiumFormat.time(alarm))", color: AppPalette.accentBlue))
        }
        return chips
    }

    /// Erster Satzteil, ohne Schlusszeichen, gekürzt.
    static func firstPhrase(_ text: String, maxLength: Int = 48) -> String? {
        let first = text.trimmed
            .components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        guard !first.isEmpty else { return nil }
        guard first.count > maxLength else { return first }
        let cut = first.prefix(maxLength)
        let words = cut.split(separator: " ").dropLast()
        return (words.isEmpty ? String(cut) : words.joined(separator: " ")) + " …"
    }
}

/// Nachthimmel des Tagesrückblicks: Verlauf wie im Abend-Intro und leise funkelnde Sterne.
private struct ReviewSky: View {
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, phase: Double)] = (0..<36).map { index in
        let seed = Double(index) * 12.9898
        let x = CGFloat((sin(seed) * 43758.5453).truncatingRemainder(dividingBy: 1)).magnitude
        let y = CGFloat((sin(seed * 1.7) * 24634.6345).truncatingRemainder(dividingBy: 1)).magnitude * 0.7
        return (x, y, 1.4 + CGFloat(index % 3) * 0.6, Double(index) * 0.37)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: Color(hex: "05060C"), location: 0),
                .init(color: Color(hex: "0A0F24"), location: 0.45),
                .init(color: Color(hex: "141633"), location: 0.75),
                .init(color: Color(hex: "060608"), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1.0 / 10, paused: reduceMotion)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    for star in Self.stars {
                        let opacity = 0.2 + 0.5 * (0.5 + 0.5 * sin(time * 0.8 + star.phase * 2))
                        let rect = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                        canvas.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
