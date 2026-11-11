import SwiftUI

/// Nachtgold · Tab „Training“ (Training.md „Ausdruck und Ordnung“): Kopf (Woche · Phase, „Training erkannt“ als
/// Mitteilung), **Diese Woche** als Ring (`NGTabDial` in Kupfer, Einheiten als Punkte, Schlüssel-Einheit gold) mit Kapseln
/// „n Wochen in Folge“ und „Woche planen“, darunter **Heute** zugeklappt (`NGTodayFold`: Form der Einheit, Bereitschaft,
/// Schieber). Läuft, krank, erledigt, freier Tag, Event-Tag und Ergebnis stehen als eigene Karte darunter. Danach
/// **Dein Ziel** (Weg zum Ziel bzw. Phasenleiste) und **Zuletzt** mit dem jüngsten Bestwert als Moment.
/// Vorlagen stehen nicht mehr im Tab, sondern in „Training starten“ und in „Alle Workouts“.
struct TrainingTabView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    /// Erholung von heute (Bereitschaft auf der Heute-Karte).
    let recoveryToday: Double?
    let maxHeartRate: Double
    /// Erneutes Tippen auf den Tab → erster Bereich.
    let scrollToTopToken: Int
    /// Erkanntes Training übernehmen (Blatt aus Teil 18).
    let onOpenDetected: (DetectedWorkout) -> Void
    let onOpenWeekPlan: () -> Void
    /// Event-Tag starten (wie auf Heute).
    var onStartEvent: ((TrainingGoal) -> Void)?

    @ObservedObject private var training = ActiveWorkoutController.shared
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    @ObservedObject private var detection = TrainingDetectionStore.shared
    @ObservedObject private var pauses = PauseStore.shared
    @ObservedObject private var goals = GoalStore.shared
    @State private var showingGoalFlow = false
    @State private var viewingGoal: TrainingGoal?
    /// Teil 20 · Ende der Hinzufügen-Animation: Tab wächst von 93 %, die neue Zielkarte erscheint mit goldenem Schein,
    /// danach ploppen die Ziel-Einheiten auf dem Wochenring auf.
    @State private var revealing = false
    @State private var hiddenGoalID: UUID?
    @State private var haloGoalID: UUID?
    @State private var goalMarksHidden = false
    @State private var weeklyQuestion: WeeklyGoalQuestion?
    @State private var flowPreset: GoalPreset?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingWorkouts = false
    @State private var showingDevelopment = false
    @State private var detailEntry: WorkoutDisplayEntry?
    @Namespace private var zoom

    // MARK: Daten

    private var weekGoal: Int? { PauseCenter.weeklyGoal(base: goalsStore.targetWeeklyWorkouts) }

    /// „Woche 45 · Entwicklungsphase“, „· Ziel pausiert“.
    private var headKicker: String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        var parts = ["Woche \(week)"]
        if let goal = activeGoals.first, let n = goal.planWeek(for: Date()),
           let phase = goal.plan?.weeks.first(where: { $0.n == n })?.phase {
            parts.append(Self.phaseName(phase))
        }
        if PauseCenter.trainingGoalPausedNow { parts.append("Ziel pausiert") }
        return parts.joined(separator: " · ")
    }

    /// Heute noch offene Einheiten aus dem übernommenen Wochenplan – Ziel-Einheiten zuerst (Teil 20).
    private var plannedTodaySessions: [WeekPlan.Session] {
        let today = Date()
        guard let plan = weekPlans.plan(containing: today), plan.adoptedAt != nil else { return [] }
        let open = plan.sessions(on: today).filter { $0.status == .planned }
        return open.filter { $0.goal != nil } + open.filter { $0.goal == nil }
    }

    private var plannedToday: WeekPlan.Session? { plannedTodaySessions.first }

    private func template(named name: String) -> WorkoutTemplate? {
        store.templates.first { $0.name == name }
    }

    /// Zuletzt genutzte Vorlage (sonst die erste).
    private var lastTemplate: WorkoutTemplate? {
        store.templates.max { ($0.lastUsedAt ?? .distantPast) < ($1.lastUsedAt ?? .distantPast) }
    }

    private var allRows: [WorkoutDisplayEntry] { WorkoutDisplayEntry.rows(store: store) }

    private var isSick: Bool {
        guard let pause = PauseCenter.pauseAt(), pause.type == .sick else { return false }
        return pause.effects.trainingGoal
    }

    private var activeGoals: [TrainingGoal] {
        goals.active
            .filter { $0.id != hiddenGoalID }
            .sorted { ($0.kind == .run ? 0 : 1) < ($1.kind == .run ? 0 : 1) }
    }

    // MARK: Ansicht

    var body: some View {
        VelaScreen(compactTitle: "Training", bottomInset: VelaSpace.s6, scrollToTopToken: scrollToTopToken) {
            header
                .padding(.horizontal, NGLayout.margin)
                .padding(.bottom, NGSpace.xs)
        } content: {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                weekSection
                    .velaCascade(1)
                todayStateCard
                    .velaCascade(2)
                goalSection
                    .velaCascade(2)
                recentSection
                    .velaCascade(3)
            }
            .padding(.horizontal, NGLayout.margin)
        }
        .scaleEffect(revealing ? 0.93 : 1)
        .opacity(revealing ? 0.5 : 1)
        .fullScreenCover(isPresented: $showingGoalFlow) {
            GoalFlowView(store: store, maxHeartRate: maxHeartRate, preset: flowPreset, onAdopt: { goal in
                // Gespeichert wird beim Übernehmen (hinter dem Blatt); die Karte erscheint erst beim Aufklappen.
                hiddenGoalID = goal.id
                goalMarksHidden = true
                if !reduceMotion { revealing = true }
                GoalSchedule.adopt(goal)
            }, onFinished: finishGoalFlow, onClose: { showingGoalFlow = false })
        }
        // Teil 20: Aufträge aus Einstellungen, Mitteilungen, Frag AyriAI und der Ergebnis-Karte.
        .onAppear(perform: handleGoalRequest)
        .onChange(of: goals.request) { _, _ in handleGoalRequest() }
        .fullScreenCover(item: $viewingGoal) { goal in
            if let plan = goal.plan {
                GoalPlanView(
                    goal: goal, plan: plan, strengthDays: GoalMath.strengthDays(history: store.history),
                    onBack: { viewingGoal = nil },
                    onDelete: {
                        viewingGoal = nil
                        withAnimation(NGMotion.luxe(0.5)) { GoalSchedule.remove(goal) }
                    },
                    history: store.history
                )
            }
        }
        .confirmationDialog(
            "Ziel-Läufe zählen zum Wochenziel",
            isPresented: Binding(get: { weeklyQuestion != nil }, set: { if !$0 { weeklyQuestion = nil } }),
            titleVisibility: .visible,
            presenting: weeklyQuestion
        ) { question in
            Button("Wochenziel auf \(question.total) anheben") {
                goalsStore.targetWeeklyWorkouts = question.total
                Feedback.play(.success)
            }
            Button("Kraft auf \(max(0, question.weekly - question.runs))× reduzieren") {
                Feedback.play(.select)
            }
            Button("Später", role: .cancel) {}
        } message: { question in
            Text("\(question.runs) Läufe + \(question.strength)× Kraft sind \(question.total) Einheiten – dein Wochenziel sind \(question.weekly). Die Sonntags-Planung legt Kraft um die festen Läufe.")
        }
        .fullScreenCover(isPresented: $showingWorkouts) {
            WorkoutsView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory, maxHeartRate: maxHeartRate)
                .cardDestination("workouts", in: zoom)
        }
        .fullScreenCover(isPresented: $showingDevelopment) {
            TrainingDevelopmentView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory)
                .cardDestination("development", in: zoom)
        }
        .fullScreenCover(item: $detailEntry) { entry in
            WorkoutDetailView(
                entry: entry, store: store, strainHistory: strainHistory, maxHeartRate: maxHeartRate,
                restingHeartRate: recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate
            )
            .cardDestination("workout-\(entry.id)", in: zoom)
        }
    }

    // MARK: Kopf

    /// Woche · Phase als kleine Zeile, darunter „Training“; rechts daneben „Training erkannt“ als Mitteilung.
    private var header: some View {
        VelaTabHeader(subtitle: headKicker, title: "Training", aside: detectedAside)
    }

    private var detectedAside: AnyView? {
        guard let candidate = detection.openCandidates.first else { return nil }
        return AnyView(
            NGDetectedNote(candidate: candidate, more: detection.openCandidates.count - 1) {
                onOpenDetected(candidate)
            }
            .id(candidate.id)
        )
    }

    // MARK: Diese Woche

    private enum DayState { case done, missed, planned, today, free }

    private struct WeekDay {
        let label: String
        let state: DayState
        let title: String?
        let key: Bool
        let isToday: Bool
        let isPast: Bool
    }

    private static let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    private var weekDays: [WeekDay] {
        let calendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: Date())
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let sessions = store.sessions(inWeekOf: today).filter(\.countsTowardGoal)
        let plan = weekPlans.plan(containing: today).flatMap { $0.adoptedAt == nil ? nil : $0 }
        return (0..<7).compactMap { offset -> WeekDay? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let done = sessions.first { calendar.isDate($0.date, inSameDayAs: day) }
            let planned = (plan?.sessions(on: day) ?? []).filter { $0.status != .moved && (!goalMarksHidden || $0.goal == nil) }
            let first = planned.first { $0.goal != nil } ?? planned.first
            let isToday = calendar.isDate(day, inSameDayAs: today)
            let isPast = day < today
            let state: DayState
            if done != nil {
                state = .done
            } else if isToday {
                state = .today
            } else if isPast && first != nil {
                state = .missed
            } else if first != nil {
                state = .planned
            } else {
                state = .free
            }
            let title = first?.template ?? done?.type.shortLabel
            return WeekDay(label: Self.weekdaySymbols[offset], state: state, title: title,
                           key: first?.goal?.key == true, isToday: isToday, isPast: isPast)
        }
    }

    private var weekSection: some View {
        let days = weekDays
        let todayIndex = days.firstIndex(where: \.isToday) ?? 0
        let done = store.doneCount()
        let goal = weekGoal
        let paused = PauseCenter.trainingGoalPausedNow
        let reached = goal.map { done >= $0 } ?? false
        var points: [NGDialPoint] = []
        var labels: [NGDialLabel] = []
        for (index, day) in days.enumerated() {
            let at = (Double(index) + 0.5) / 7
            labels.append(NGDialLabel(at: at, text: day.label, radius: 152,
                                      style: day.isToday ? .today : (day.isPast ? .past : .normal), fontSize: 13))
            guard day.title != nil, day.state != .free, day.state != .today else { continue }
            let state: NGDialPoint.State = day.state == .done ? .done : (day.state == .missed ? .missed : .upcoming)
            points.append(NGDialPoint(at: at, state: state, tone: .copper, isKey: day.key))
        }
        let sub: String
        if paused {
            sub = "Ziel pausiert"
        } else if reached {
            sub = "Wochenziel erreicht"
        } else if let goal {
            sub = "noch \(max(0, goal - done)) offen"
        } else {
            sub = done == 1 ? "1 Einheit" : "\(done) Einheiten"
        }
        let streak = goal.map { store.activeWeekStreak(goal: $0) } ?? 0
        let mode = todayMode
        return VStack(spacing: NGSpace.m) {
            NGTabDial(
                fill: (Double(todayIndex) + 0.5) / 7, tone: .copper, markTone: .gold, points: points, labels: labels,
                label: "Diese Woche", value: "\(done)", unit: goal.map { "/\($0)" }, sub: sub,
                subTone: reached && !paused ? .jade : nil,
                accessibilityText: weekAccessibility(days, done: done, goal: goal)
            )
            .padding(.top, 24)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity)
            HStack(spacing: NGSpace.xs) {
                if streak >= 2 {
                    HStack(spacing: 6) {
                        NGIcon(name: .bolt, size: 14, strokeWidth: 2.2)
                            .foregroundStyle(NGColor.goldLight)
                        Text("\(streak) Wochen in Folge")
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.ink)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                }
                Button {
                    Feedback.ng(.veryLight)
                    onOpenWeekPlan()
                } label: {
                    Text("Woche planen")
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.goldLight)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                        .frame(minHeight: NGLayout.hitTarget)
                        .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
            }
            if case .plan(let data) = mode {
                NGTodayFold(data: data)
            }
        }
    }

    private func weekAccessibility(_ days: [WeekDay], done: Int, goal: Int?) -> String {
        let head = goal.map { "Diese Woche: \(done) von \($0) Einheiten. " } ?? "Diese Woche: \(done) Einheiten. "
        let list = days.map { day -> String in
            let state: String
            switch day.state {
            case .done: state = "erledigt"
            case .missed: state = "verpasst"
            case .planned: state = "geplant"
            case .today: state = "heute"
            case .free: state = "frei"
            }
            return day.label + " " + state + (day.title.map { " " + $0 } ?? "")
        }
        return head + list.joined(separator: ", ")
    }

    // MARK: Heute

    private enum TodayMode {
        case running(ActiveWorkout)
        case result(TrainingGoal, GoalResult)
        case event(TrainingGoal)
        case sick
        case plan(NGTodayPlanData)
        case done(WorkoutDisplayEntry)
        case freeEmpty
    }

    private var todayMode: TodayMode {
        if let running = training.workout { return .running(running) }
        if let goal = goals.unseenResult, let result = goal.result { return .result(goal, result) }
        if let goal = GoalLifecycle.eventToday(now: Date()) { return .event(goal) }
        if isSick { return .sick }
        if let session = plannedToday { return .plan(planData(session)) }
        if let today = allRows.first(where: { Calendar.current.isDateInToday($0.date) }) { return .done(today) }
        if let template = lastTemplate { return .plan(suggestionData(template)) }
        return .freeEmpty
    }

    @ViewBuilder
    private var todayStateCard: some View {
        switch todayMode {
        case .running(let running):
            TimelineView(.periodic(from: running.startedAt, by: 1)) { context in
                NGTodayStateCard(
                    kicker: .pulse(paused: running.isPaused),
                    kickerText: running.isPaused ? "Pausiert" : "Läuft gerade",
                    title: running.title,
                    gold: (title: "Fortsetzen", icon: .play, sub: TrainingMath.clock(running.activeTime(at: context.date)),
                           action: { training.open() })
                )
            }
        case .result(let goal, let result):
            NGTodayStateCard(
                kicker: .icon(.trophy, .gold),
                kickerText: "Ergebnis",
                title: result.achieved ? "Ziel erreicht" : "Ergebnis eingetragen",
                text: goal.title + (result.personalBest ? " · neue Bestzeit" : ""),
                links: [
                    NGSessionButton(title: "Nächstes Ziel") {
                        goals.markResultSeen(goal.id)
                        flowPreset = nil
                        showingGoalFlow = true
                    },
                    NGSessionButton(title: "Schließen", role: .quiet) {
                        withAnimation(NGMotion.luxe(NGMotion.fade)) { goals.markResultSeen(goal.id) }
                    }
                ]
            )
        case .event(let goal):
            NGTodayStateCard(
                kicker: .icon(.flag, .gold),
                kickerText: goal.kind == .run ? "Heute ist dein Event" : "Heute ist dein Testtag",
                title: goal.title,
                text: "Pace-Plan und Aufwärmen sind vorbereitet.",
                recovery: NGRecoveryLine(recovery: recoveryToday),
                slide: (label: "Zum Starten schieben", accessibility: goal.kind == .run ? "Ziel-Lauf starten" : "Testtag starten",
                        action: { startEvent(goal) }),
                links: goal.plan == nil ? [] : [NGSessionButton(title: "Zum Plan", role: .quiet) { viewingGoal = goal }]
            )
        case .sick:
            NGTodayStateCard(
                kickerText: "Krank gemeldet",
                title: "Erholung geht vor",
                text: "Heute kein Training geplant – gute Besserung.",
                links: [NGSessionButton(title: "Trotzdem trainieren", role: .quiet) { training.open() }]
            )
        case .done(let entry):
            NGTodayStateCard(
                kicker: .check,
                kickerText: "Heute erledigt",
                title: entry.title,
                text: doneText(entry),
                links: [NGSessionButton(title: "Noch etwas trainieren", role: .quiet) { training.open() }]
            )
        case .freeEmpty:
            NGTodayStateCard(
                kickerText: "Freier Tag",
                title: "Bereit für heute",
                text: "Kraft aus einer Vorlage oder Cardio mit Live-Puls.",
                recovery: NGRecoveryLine(recovery: recoveryToday),
                gold: (title: "Training starten", icon: nil, sub: nil, action: { training.open() })
            )
        case .plan:
            EmptyView()
        }
    }

    private func doneText(_ entry: WorkoutDisplayEntry) -> String {
        var parts = [PremiumFormat.time(entry.date), "\(entry.durationMinutes) min"]
        if let distance = entry.distanceKm { parts.append(VelaFormat.decimal(distance, 1) + " km") }
        if let hr = entry.avgHeartRate { parts.append("Ø \(Int(hr.rounded())) bpm") }
        return parts.joined(separator: " · ")
    }

    private func startEvent(_ goal: TrainingGoal) {
        if let onStartEvent {
            onStartEvent(goal)
        } else {
            training.open()
        }
    }

    /// Geplante Einheit (Ziel-Einheit oder Vorlage aus dem Wochenplan).
    private func planData(_ session: WeekPlan.Session) -> NGTodayPlanData {
        let parts = NGTodayPlanData.split(session.template)
        let link = session.goal
        let detail = link?.detail ?? ""
        let pace = Self.paceRange(in: detail)
        let canSwap = link != nil && (recoveryToday ?? 100) < 50 && GoalSchedule.canSwap(session)
        var stats = [NGKeyStat(label: "Start", value: session.startText),
                     NGKeyStat(label: "Dauer", value: "\(session.durationMin)", unit: "min")]
        var summary = [session.startText, "\(session.durationMin) min"]
        let planTemplate = template(named: session.template)
        if let pace {
            stats.append(NGKeyStat(label: "Pace /km", value: pace))
            summary.append(pace + " /km")
        } else if let planTemplate, planTemplate.type.isStrength, !planTemplate.exerciseNames.isEmpty {
            stats.append(NGKeyStat(label: "Übungen", value: "\(planTemplate.exerciseNames.count)"))
            summary.append("\(planTemplate.exerciseNames.count) Übungen")
        } else if !detail.isEmpty {
            stats.append(NGKeyStat(label: "Plan", value: detail))
            summary.append(detail)
        }
        var recovery = NGRecoveryLine(recovery: recoveryToday)
        var swapAction: (() -> Void)?
        if canSwap {
            recovery = NGRecoveryLine(tone: .copper, text: "Erholung niedrig – heute lieber locker und \(session.template) morgen.")
            swapAction = {
                if GoalSchedule.swapKeyToTomorrow(session) { Feedback.play(.success) } else { Feedback.play(.error) }
            }
        }
        let next = plannedTodaySessions.dropFirst().first
        return NGTodayPlanData(
            type: session.type,
            kicker: link.map { "Heute · Woche \($0.week)" } ?? "Heute laut Plan",
            isKey: link?.key == true,
            name: parts.name,
            number: parts.number,
            summary: summary.joined(separator: " · "),
            segments: segments(for: session, template: planTemplate),
            stats: stats,
            recovery: recovery,
            actionLabel: link.map { Self.startTitle($0.kind) } ?? "\(session.template) starten",
            after: next.map { "\($0.template) · \($0.durationMin) min" },
            info: link.map { "\(session.template) · \($0.detail)" },
            onStart: { start(session) },
            onSwap: swapAction,
            onOther: { training.open() }
        )
    }

    /// Freier Tag: die zuletzt genutzte Vorlage als Vorschlag.
    private func suggestionData(_ template: WorkoutTemplate) -> NGTodayPlanData {
        let parts = NGTodayPlanData.split(template.name)
        let minutes = allRows.first { $0.title == template.name }?.durationMinutes
        var stats = [NGKeyStat(label: "Start", value: "jetzt"),
                     NGKeyStat(label: "Dauer", value: minutes.map { "\($0)" } ?? "–", unit: minutes == nil ? nil : "min")]
        var summary: [String] = []
        if let minutes { summary.append("etwa \(minutes) min") }
        if template.type.isStrength {
            stats.append(NGKeyStat(label: "Übungen", value: "\(template.exerciseNames.count)"))
            summary.append(template.exerciseNames.count == 1 ? "1 Übung" : "\(template.exerciseNames.count) Übungen")
        } else {
            stats.append(NGKeyStat(label: "Art", value: template.type.shortLabel))
            summary.append(template.type.label)
        }
        if let last = template.lastUsedAt { summary.append("zuletzt " + Self.relative(last)) }
        return NGTodayPlanData(
            type: template.type,
            kicker: "Vorschlag für heute",
            name: parts.name,
            number: parts.number,
            summary: summary.joined(separator: " · "),
            segments: template.type.isStrength ? strengthSegments(template.exerciseNames) : NGSessionShapes.steady,
            stats: stats,
            recovery: NGRecoveryLine(recovery: recoveryToday),
            actionLabel: "\(template.name) starten",
            onStart: { start(template) },
            onOther: { training.open() }
        )
    }

    private func segments(for session: WeekPlan.Session, template: WorkoutTemplate?) -> [NGShapeSegment] {
        if let template, template.type.isStrength, !template.exerciseNames.isEmpty {
            return strengthSegments(template.exerciseNames)
        }
        if let link = session.goal, link.kind == "interval" || link.kind == "tempo" || link.kind == "test" {
            let text = session.template + " " + link.detail
            let pace = GoalProgress.paceSeconds(in: link.detail) ?? 300
            if let reps = GoalProgress.repetitions(in: text, pace: pace), reps.rounds > 1 {
                let rest = Double(GoalProgress.restSeconds(in: text, pace: pace) ?? 120)
                let edge = min(10, Double(session.durationMin) / 4) * 60
                return NGSessionShapes.intervals(rounds: reps.rounds, workSeconds: Double(reps.workSeconds),
                                                 restSeconds: rest, edgeSeconds: max(120, edge))
            }
        }
        return NGSessionShapes.steady
    }

    /// Kraft: Höhe der Sätze nach dem zuletzt bewegten Gewicht je Übung.
    private func strengthSegments(_ names: [String]) -> [NGShapeSegment] {
        let progress = ExerciseProgress.cached(store: store)
        let kgs = names.map { name -> Double in
            let last = progress.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.last?.heaviest ?? 0
            return last > 0 ? last : 20
        }
        return kgs.isEmpty ? NGSessionShapes.steady : NGSessionShapes.strength(kgs: kgs)
    }

    /// „4:05–4:15“ aus der Vorgabe.
    private static func paceRange(in text: String) -> String? {
        guard let range = text.range(of: #"\d{1,2}:\d{2}\s*[–-]\s*\d{1,2}:\d{2}"#, options: .regularExpression) else { return nil }
        return text[range].replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "–")
    }

    private static func startTitle(_ kind: String) -> String {
        switch kind {
        case "interval": return "Intervalle starten"
        case "tempo": return "Tempolauf starten"
        case "test": return "Testlauf starten"
        case "race": return "Ziel-Lauf starten"
        default: return "Starten"
        }
    }

    // MARK: Ziel (Teil 20)

    @ViewBuilder
    private var goalSection: some View {
        let active = activeGoals
        if active.isEmpty {
            emptyGoal
                .transition(.opacity)
        } else {
            ForEach(Array(active.enumerated()), id: \.element.id) { index, goal in
                goalCard(goal, index: index)
                    .overlay {
                        if haloGoalID == goal.id { GoalRowHalo() }
                    }
                    .transition(.asymmetric(insertion: .scale(scale: 0.6, anchor: .top).combined(with: .opacity), removal: .opacity))
            }
            if active.count < 2 {
                NGTextButton("Weiteres Ziel", icon: .plus) {
                    Feedback.ng(.veryLight)
                    flowPreset = nil
                    showingGoalFlow = true
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// Zielkarte: Status, Tage bis zum Ziel, Event und Titel, der Weg (Lauf) bzw. die Phasenleiste, Woche und Prognose.
    private func goalCard(_ goal: TrainingGoal, index: Int) -> some View {
        let days = Self.daysUntil(goal.date)
        let week = goal.planWeek(for: Date())
        let weeks = goal.planWeeks
        let phase = week.flatMap { n in goal.plan?.weeks.first { $0.n == n }?.phase }
        let paused = PauseCenter.trainingGoalPausedNow
        let status = goal.status()
        return Button {
            Feedback.ng(.snap)
            viewingGoal = goal
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(index == 0 ? "Dein Ziel" : "Weiteres Ziel")
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                    Spacer()
                    if paused {
                        NGToneChip(text: "Pausiert", tone: .copper)
                    } else if let status {
                        NGToneChip(text: status.title, tone: status == .ahead || status == .onTrack ? .jade : .copper)
                    }
                }
                HStack(alignment: .bottom, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(days > 0 ? "\(days)" : (days == 0 ? "Heute" : "–"))
                            .font(NGFont.fixed(days > 0 ? 58 : 34, weight: 200))
                            .tracking(-2)
                            .foregroundStyle(NGColor.ink)
                        if days > 0 {
                            Text(days == 1 ? "Tag" : "Tage")
                                .font(Font(NGFont.uiFont(size: 15, weight: 500, tabular: false)))
                                .foregroundStyle(NGColor.inkMuted)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.eventName + " · " + Self.goalDate(goal.date))
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                        Text(goal.title)
                            .ngFont(.title)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.bottom, 1)
                }
                if goal.kind == .run {
                    NGGoalJourney(
                        week: week ?? 1, weeks: weeks,
                        milestones: (goal.plan?.milestones ?? []).map {
                            NGJourneyMilestone(week: $0.week, done: $0.week < (week ?? 0), race: $0.kind == "event")
                        },
                        start: goal.startValue.map(goal.formatted),
                        target: goal.targetValue.map(goal.formatted) ?? ""
                    )
                } else if let plan = goal.plan, !plan.weeks.isEmpty {
                    NGPhaseBar(weeks: plan.weeks, currentWeek: week)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(paused ? "Pausiert" : Self.goalWeekText(goal, week: week, weeks: weeks, phase: phase))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    Spacer(minLength: NGSpace.xs)
                    if let prediction = goal.prediction {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(GoalText.forecastLabel(goal.kind))
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                            Text(goal.formatted(prediction))
                                .font(NGFont.fixed(13, weight: 600))
                                .foregroundStyle(NGColor.ink)
                        }
                    }
                }
            }
            .padding(NGSpace.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ngMaterial()
            .contentShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
        }
        .buttonStyle(.ngCard)
        .accessibilityLabel("Ziel \(goal.title), \(goal.eventName), \(GoalText.countdown(goal.date))")
    }

    private var emptyGoal: some View {
        Button {
            Feedback.ng(.snap)
            flowPreset = nil
            showingGoalFlow = true
        } label: {
            HStack(spacing: 14) {
                NGIcon(name: .plus, size: 18, strokeWidth: 2.2)
                    .foregroundStyle(NGColor.goldLight)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(NGColor.fillSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ziel setzen")
                        .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text("Lauf-Event oder Kraft-Ziel – AyriAI plant bis dahin")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous)
                    .strokeBorder(NGColor.hairlineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            )
            .contentShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
        }
        .buttonStyle(.ngCard)
    }

    // MARK: Zuletzt

    /// Jüngster Bestwert der letzten 14 Tage als Moment (mit dem Workout dazu).
    private var latestMoment: (moment: NGMomentData, entryID: String)? {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()
        var best: (progress: ExerciseProgress, stat: ExerciseSessionStat, index: Int)?
        for progress in ExerciseProgress.cached(store: store) {
            for (index, stat) in progress.sessions.enumerated() where index > 0 && stat.isPR && stat.date >= cutoff {
                if let current = best, current.stat.date >= stat.date { continue }
                best = (progress: progress, stat: stat, index: index)
            }
        }
        guard let found = best else { return nil }
        let stat = found.stat
        let top = stat.topSet
        let value = stat.isBodyweight ? "\(top.reps) Wdh." : "\(Self.kgText(top.kg)) kg × \(top.reps)"
        var sub: String?
        if !stat.isBodyweight {
            let before = found.progress.sessions[..<found.index].map(\.primaryValue).max()
            var text = "e1RM \(Self.kgText(stat.e1RM)) kg"
            if let before, stat.e1RM > before { text += " · +\(Self.kgText(stat.e1RM - before)) kg" }
            sub = text
        }
        let moment = NGMomentData(kicker: "Neuer Bestwert · " + Self.dayName(stat.date), title: found.progress.name,
                                  value: value, sub: sub)
        return (moment: moment, entryID: "session-\(stat.id)")
    }

    private var recentSection: some View {
        let rows = allRows
        let moment = latestMoment
        let momentEntry = moment.flatMap { item in rows.first { $0.id == item.entryID } }
        let list = Array(rows.filter { $0.id != momentEntry?.id }.prefix(momentEntry == nil ? 3 : 2))
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Zuletzt")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !rows.isEmpty {
                    NGTextButton("Alle") { showingWorkouts = true }
                        .cardSource("workouts", in: zoom)
                }
            }
            .frame(minHeight: 28)
            if let moment, let momentEntry {
                NGMomentCard(moment: moment.moment) { detailEntry = momentEntry }
                    .cardSource("workout-\(momentEntry.id)", in: zoom)
                    .padding(.vertical, 6)
            }
            if list.isEmpty && momentEntry == nil {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Noch keine Workouts")
                        .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text("Starte oben dein erstes Training.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, row in
                        Button { detailEntry = row } label: {
                            NGWorkoutRow(entry: row)
                        }
                        .buttonStyle(.ngRow)
                        .overlay(alignment: .top) {
                            if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                        }
                        .cardSource("workout-\(row.id)", in: zoom)
                    }
                }
            }
            NGLinkRow(title: "Trainingsentwicklung") { showingDevelopment = true }
                .cardSource("development", in: zoom)
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    private func handleGoalRequest() {
        guard let request = goals.request else { return }
        goals.request = nil
        switch request {
        case .create(let preset):
            flowPreset = preset
            viewingGoal = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showingGoalFlow = true }
        case .open(let id):
            guard let goal = goals.goals.first(where: { $0.id == id }), goal.plan != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { viewingGoal = goal }
        }
    }

    /// Ende der Hinzufügen-Animation: Blatt gleitet weg, der Tab wächst auf volle Größe (650 ms), die
    /// Ziel-Zeile klappt mit Halo auf (Haptik `selection`), danach die Ziel-Punkte im Wochenstreifen.
    private func finishGoalFlow() {
        let goalID = hiddenGoalID
        showingGoalFlow = false
        withAnimation(reduceMotion ? nil : VelaMotion.standard(VelaMotion.slow)) { revealing = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 550_000_000)
            Feedback.play(.select)
            withAnimation(reduceMotion ? nil : .premium(0.6)) {
                hiddenGoalID = nil
                haloGoalID = reduceMotion ? nil : goalID
            }
            try? await Task.sleep(nanoseconds: 550_000_000)
            withAnimation(reduceMotion ? nil : VelaMotion.sheet) { goalMarksHidden = false }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            haloGoalID = nil
            if let goal = goals.active.first(where: { $0.id == goalID }) { askWeeklyGoalIfNeeded(goal) }
        }
    }

    /// Ziel-Läufe zählen zum Wochenziel: Mit Kraft mehr Einheiten als das Ziel → anheben oder Kraft reduzieren?
    private func askWeeklyGoalIfNeeded(_ goal: TrainingGoal) {
        guard goal.kind == .run, let plan = goal.plan else { return }
        let week = plan.weeks.first { $0.n == (goal.planWeek(for: Date()) ?? 1) } ?? plan.weeks.first
        let runs = week?.sessions.count ?? goal.runDays.count
        let strength = GoalMath.strengthDays(history: store.history).count
        let weekly = goalsStore.targetWeeklyWorkouts
        guard strength > 0, runs + strength > weekly else { return }
        weeklyQuestion = WeeklyGoalQuestion(runs: runs, strength: strength, weekly: weekly)
    }

    // MARK: Aktionen

    private func start(_ template: WorkoutTemplate) {
        if template.type.isStrength {
            training.startStrength(template: template, store: store)
        } else {
            training.open()
            training.showSetup(template.type)
        }
    }

    private func start(_ session: WeekPlan.Session) {
        if session.goal != nil {
            // Teil 20: Cardio-Setup bzw. Kraft-Live mit den Vorgaben der Ziel-Einheit.
            training.startGoalSession(session, store: store)
        } else if let planTemplate = template(named: session.template) {
            start(planTemplate)
        } else {
            training.open()
            if !session.type.isStrength { training.showSetup(session.type) }
        }
    }

    // MARK: Texte

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    /// Tage bis zum Ziel-Datum (negativ = vorbei).
    private static func daysUntil(_ date: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// "So., 22. Nov."
    private static func goalDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }

    /// "heute", "gestern", "Mo", "vor 8 T.".
    private static func relative(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: Date())).day ?? 0
        return days < 7 ? weekdayFormatter.string(from: date) : "vor \(days) T."
    }

    /// Phase als Kicker im Kopf.
    private static func phaseName(_ phase: GoalPhase) -> String {
        switch phase {
        case .build: return "Aufbauphase"
        case .develop: return "Entwicklungsphase"
        case .specific: return "Spezifische Phase"
        case .taper: return "Tapering"
        }
    }

    /// „Woche 5 von 9 · Entwicklung“, ohne Plan-Woche der Countdown.
    private static func goalWeekText(_ goal: TrainingGoal, week: Int?, weeks: Int, phase: GoalPhase?) -> String {
        guard let week else { return GoalText.countdown(goal.date) }
        let base = "Woche \(week) von \(weeks)"
        guard let phase else { return base }
        return base + " · " + phase.title
    }

    /// „Heute“, „Gestern“, „Montag“.
    private static func dayName(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        return PremiumFormat.weekdayLong(date)
    }

    /// „82,5“ bzw. „80“.
    private static func kgText(_ kg: Double) -> String {
        let rounded = (kg * 2).rounded() / 2
        return VelaFormat.decimal(rounded, rounded == rounded.rounded() ? 0 : 1)
    }
}

// MARK: - Teil 20

/// "Wochenziel anheben oder Kraft reduzieren?" nach dem Übernehmen eines Lauf-Ziels.
private struct WeeklyGoalQuestion {
    let runs: Int
    let strength: Int
    let weekly: Int

    var total: Int { runs + strength }
}

/// Goldener Schein um die neue Zielkarte (1,6 s).
private struct GoalRowHalo: View {
    @State private var faded = false

    var body: some View {
        RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous)
            .strokeBorder(NGColor.goldLight.opacity(faded ? 0 : 0.9), lineWidth: 2)
            .shadow(color: NGColor.gold.opacity(faded ? 0 : 0.6), radius: 10)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 1.6)) { faded = true }
            }
    }
}
