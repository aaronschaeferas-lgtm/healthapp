import SwiftUI

// Vela · Heute (Phase 4): feste Struktur – Fokus-Skala → AyriAI-Zeile → zwei Metrik-Karten → Jetzt-Slot →
// Tagesziele. Ersetzt Tagesform-Karte, Leiste „Als Nächstes“ und die Kontextkarten auf Heute.
extension DashboardView {
    /// Gewählter Hauptwert (Einstellungen → Allgemein).
    var todayMain: TodayMainMetric { TodayMainMetric(stored: todayMainRaw) }

    /// Noch nichts geladen: Skeleton statt Ring an der Dynamic Island.
    var showsTodaySkeleton: Bool {
        viewModel.isLoading && dataStore.today == nil && dataStore.todayRecovery == nil && dataStore.todayStrain == nil
    }

    // MARK: - Bildschirm

    var todayScreen: some View {
        VelaScreen(compactTitle: "Heute", bottomInset: VelaSpace.s6, onRefresh: pullRefresh,
                   scrollToTopToken: scrollTokens[.home] ?? 0) {
            header
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s2)
        } content: {
            Group {
                if showsTodaySkeleton {
                    TodaySkeleton()
                        .padding(.horizontal, VelaLayout.margin)
                } else {
                    todayContent
                }
            }
            .animation(VelaMotion.enter(), value: showsTodaySkeleton)
        }
        // Abendroutine komplett: kurz ein Toast.
        .onChange(of: eveningRoutineProgress.done) { old, new in
            let total = eveningRoutineProgress.total
            guard isEvening, total > 0, new == total, old < total else { return }
            toast.show("Abendroutine erledigt – gute Nacht")
            Feedback.play(.success)
        }
        .velaSheet(isPresented: $showingBriefing, detents: [.medium, .large]) {
            TodayBriefingSheet(
                text: fitnessBriefingStore.text ?? "",
                generatedAt: fitnessBriefingStore.generatedAt,
                canRegenerate: APIKeySettingsStore.hasAnyKey,
                onRegenerate: {
                    showingBriefing = false
                    requestTodayBriefing()
                },
                onClose: { showingBriefing = false }
            )
        }
        .velaSheet(isPresented: $showingNowSlotList, detents: [.medium, .large]) {
            NowSlotListSheet(items: Array(nowSlotItems.dropFirst())) { showingNowSlotList = false }
        }
        .fullScreenCover(isPresented: $showingStepsDetail) {
            GoalDetailView(
                accent: .steps,
                recoveryHistory: dataStore.recoveryHistory,
                strainHistory: dataStore.strainHistory,
                userProfile: dataStore.userProfile,
                goalsStore: fitnessGoalsStore,
                onSaveWeight: { kg in await viewModel.saveWeight(kg) }
            )
        }
    }

    private var todayContent: some View {
        let main = todayValue(todayMain, focus: true)
        let items = nowSlotItems
        return VStack(spacing: VelaLayout.gutter) {
            TodayFocus(
                value: main,
                reveal: todayReveal,
                pauseLine: activePause.flatMap { PauseText.headline(recovery: dataStore.todayRecovery?.recoveryScore, pause: $0) },
                onOpen: { openScreen(main.screen) }
            )
            .cardFrame("today/screen-" + main.screen.id)
            .tourTarget(.todayFocus)
            .velaCascade(1)
            .padding(.bottom, VelaSpace.s1)

            VStack(spacing: 10) {
                TodayAyriRow(
                    state: todayAyriState,
                    onOpen: { showingBriefing = true },
                    onGenerate: requestTodayBriefing,
                    onSetup: { openSettings(.calendar) }
                )
                .velaCascade(2)
                HStack(alignment: .top, spacing: VelaLayout.gutter) {
                    ForEach(todayMain.others) { metric in
                        let value = todayValue(metric, focus: false)
                        TodayMetricCard(value: value) { openScreen(value.screen) }
                            .cardFrame("today/screen-" + value.screen.id)
                    }
                }
                .velaCascade(3)
                nowSlot(items)
                    .tourTarget(.nowSlot)
                TodayGoalsCard(rows: todayGoalRows)
                    .padding(.top, VelaSpace.s3)
            }
            .padding(.horizontal, VelaLayout.margin)
        }
        .task { await refreshDayContext() }
    }

    @ViewBuilder
    private func nowSlot(_ items: [NowSlotItem]) -> some View {
        if let first = items.first {
            VStack(alignment: .leading, spacing: 2) {
                NowSlotCard(item: first)
                    .id(first.id)
                    .transition(.opacity)
                if items.count > 1 {
                    Button("+ \(items.count - 1) weitere") { showingNowSlotList = true }
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(minHeight: 44)
                        .padding(.leading, VelaSpace.s1)
                }
            }
            .animation(VelaMotion.standard, value: first.id)
        }
    }

    // MARK: - Werte

    /// Durchschnitt der letzten 7 Tage vor heute.
    private func sevenDayAverage(_ values: [Double]) -> Double? {
        let previous = Array(values.dropLast().suffix(7))
        guard !previous.isEmpty else { return nil }
        return previous.reduce(0, +) / Double(previous.count)
    }

    func todayValue(_ metric: TodayMainMetric, focus: Bool) -> TodayMetricValue {
        switch metric {
        case .recovery:
            let score = dataStore.todayRecovery?.recoveryScore
            let average = sevenDayAverage(dataStore.recoveryHistory.map(\.recoveryScore))
            let state = score.map { VelaScoreState(score: $0) }
            let context: String
            if let score {
                context = average.map { VelaFormat.signed(score - $0) + " zu Ø 7 Tage" } ?? state?.word ?? ""
            } else {
                context = "Noch keine Werte der letzten Nacht"
            }
            var value = TodayMetricValue(
                metric: .recovery, dialValue: score, valueText: score.map { VelaFormat.integer($0) },
                context: focus || score == nil ? context : (state?.word ?? context),
                state: state, stateDetail: state.map(Self.recoveryDetail), screen: .recovery,
                accessibility: score.map { "Erholung \(Int($0.rounded())) von 100, \(VelaScoreState(score: $0).word)" } ?? "Erholung, keine Daten"
            )
            value.deviation = VelaDeviation.evaluate(score, history: dataStore.recoveryHistory.dropLast().map(\.recoveryScore),
                                                     higherIsBetter: true)
            return value
        case .sleep:
            let night = dataStore.today
            let score = night?.sleepPerformanceScore
            let duration = night.map { PremiumFormat.duration($0.timeAsleep) }
            let need = night.map { PremiumFormat.duration($0.sleepNeed) }
            let state = score.map { VelaScoreState(score: $0) }
            let deviation = VelaDeviation.evaluate(score, history: dataStore.sleepHistory.dropLast().map(\.sleepPerformanceScore),
                                                   higherIsBetter: true)
            if focus {
                var value = TodayMetricValue(
                    metric: .sleep, dialValue: score, valueText: score.map { VelaFormat.integer($0) },
                    context: duration.map { "\($0) h · Bedarf \(need ?? "–")" } ?? "Für die letzte Nacht liegen keine Daten vor",
                    state: state, stateDetail: nil, screen: .sleep,
                    accessibility: score.map { "Schlaf-Score \(Int($0.rounded())) von 100" } ?? "Schlaf, keine Daten"
                )
                value.deviation = deviation
                return value
            }
            var card = TodayMetricValue(
                metric: .sleep, dialValue: score, valueText: duration, unit: "h",
                context: score.map { "Score \(Int($0.rounded())) · Bedarf \(need ?? "–")" } ?? "Keine Daten der letzten Nacht",
                state: state, screen: .sleep,
                accessibility: duration.map { "Schlaf \($0) Stunden" + (score.map { ", Score \(Int($0.rounded()))" } ?? "") } ?? "Schlaf, keine Daten"
            )
            card.deviation = deviation
            return card
        case .strain:
            let strain = dataStore.todayStrain.flatMap { Calendar.current.isDateInToday($0.date) ? $0.strainScore : nil }
            let target = PremiumInsights.strainTarget(forRecovery: dataStore.todayRecovery?.recoveryScore)
            let targetText = VelaFormat.range(target)
            return TodayMetricValue(
                metric: .strain, dialValue: strain ?? 0, valueText: VelaFormat.decimal(strain ?? 0, 1),
                context: "Ziel heute " + targetText,
                stateDetail: focus ? Self.strainDetail(strain ?? 0, target: target) : nil,
                target: target, screen: .strain,
                accessibility: "Belastung \(VelaFormat.decimal(strain ?? 0, 1)) von 21, Ziel \(targetText)"
            )
        }
    }

    static func recoveryDetail(_ state: VelaScoreState) -> String {
        switch state {
        case .high: return "bereit für Intensität"
        case .mid: return "solide Basis"
        case .low: return "Erholung hat Vorrang"
        }
    }

    static func strainDetail(_ value: Double, target: ClosedRange<Double>) -> String {
        if value > target.upperBound { return "über Ziel" }
        if value >= target.lowerBound { return "im Zielbereich" }
        return "noch \(VelaFormat.decimal(target.lowerBound - value, 1)) bis zum Zielbereich"
    }

    // MARK: - AyriAI-Zeile

    var todayAyriState: TodayAyriState {
        if todayBriefingLoading { return .loading }
        if todayBriefingFailed { return .failed }
        if let text = fitnessBriefingStore.text, !text.isEmpty { return .briefing(text) }
        return APIKeySettingsStore.hasAnyKey ? .offer : .setup
    }

    /// Einschätzung für jetzt holen (wie in der Morgen-Tour) und im Briefing-Speicher sichern.
    func requestTodayBriefing() {
        guard !todayBriefingLoading else { return }
        todayBriefingFailed = false
        withAnimation(VelaMotion.standard) { todayBriefingLoading = true }
        Task {
            do {
                _ = try await generateAyriBriefing()
                withAnimation(VelaMotion.standard) { todayBriefingLoading = false }
            } catch {
                withAnimation(VelaMotion.standard) {
                    todayBriefingLoading = false
                    todayBriefingFailed = true
                }
                VelaHaptic.error.play()
            }
        }
    }

    // MARK: - Tagesziele

    var todayGoalRows: [TodayGoalsCard.Row] {
        let steps = dataStore.todayStrain.flatMap { Calendar.current.isDateInToday($0.date) ? $0.steps : nil } ?? 0
        let dayKey = NutritionStore.dayKey(for: now)
        let nutrition = NutritionStore.shared
        let eaten = nutrition.entries(on: dayKey).isEmpty ? 0 : nutrition.totals(on: dayKey).kcal
        let kcalGoal = NutritionGoals.shared.targets(on: dayKey).kcal
        let weekendGuide = activePause.map { $0.type == .weekend && $0.effects.calorieGoal } ?? false
        let caloriesPaused = activePause.map { $0.type != .weekend && $0.effects.calorieGoal } ?? false
        let weekGoal = PauseCenter.weeklyGoal(base: fitnessGoalsStore.targetWeeklyWorkouts, weekContaining: now)
            ?? fitnessGoalsStore.targetWeeklyWorkouts
        let done = trainingStore.doneCount(inWeekOf: now)
        return [
            TodayGoalsCard.Row(
                id: "steps", title: "Schritte", value: steps, goal: Double(max(fitnessGoalsStore.targetSteps, 1)),
                valueText: VelaFormat.integer(steps), goalText: VelaFormat.integer(Double(fitnessGoalsStore.targetSteps)),
                onTap: { showingStepsDetail = true }
            ),
            TodayGoalsCard.Row(
                id: "kcal", title: "Kalorien", value: eaten, goal: max(kcalGoal, 1),
                valueText: VelaFormat.integer(eaten), goalText: VelaFormat.integer(kcalGoal) + " kcal",
                note: weekendGuide ? "Richtwert" : nil, paused: caloriesPaused,
                onTap: openNutritionTab
            ),
            TodayGoalsCard.Row(
                id: "week", title: "Training diese Woche", value: Double(done), goal: Double(max(weekGoal, 1)),
                valueText: "\(done)", goalText: "\(weekGoal)", ticks: max(min(weekGoal, 14), 1),
                paused: PauseCenter.trainingGoalPausedNow,
                onTap: { selectTab(.training) }
            ),
        ]
    }

    // MARK: - Jetzt-Slot

    /// Alle Karten, die gerade dran sein könnten – sortiert nach der Priorität aus redesign-map.md §2.
    var nowSlotItems: [NowSlotItem] {
        var items: [NowSlotItem] = []
        let calendar = Calendar.current

        // 1 · Pause (nicht der Wochenend-Modus, der steht im Kopf).
        if let pause = activePause, pause.type != .weekend {
            items.append(NowSlotItem(
                id: "pause", priority: 1, caption: PauseText.bandTitle(pause, now: now),
                title: pause.type == .sick ? "Gute Besserung" : "Pause aktiv",
                detail: PauseText.bandSubtitle(pause),
                accessory: .buttons([
                    NowSlotButton(title: pause.type == .sick ? "Wieder fit" : "Pause beenden") {
                        withAnimation(VelaMotion.standard) { endPause(pause) }
                    },
                    NowSlotButton(title: "Details") { openPauseDetails(pause) },
                ]),
                onTap: { openPauseDetails(pause) }
            ))
        }

        // 2 · Erkanntes Training übernehmen/verwerfen.
        if let candidate = detection.openCandidates.first {
            let day = calendar.isDateInToday(candidate.start) ? "heute"
                : (calendar.isDateInYesterday(candidate.start) ? "gestern" : PremiumFormat.weekdayShort(candidate.start))
            let more = detection.openCandidates.count > 1 ? " · \(detection.openCandidates.count) erkannt" : ""
            items.append(NowSlotItem(
                id: "detected-" + candidate.id, priority: 2, caption: "Training erkannt · \(day)" + more,
                title: candidate.type.label,
                detail: "\(PremiumFormat.time(candidate.start))–\(PremiumFormat.time(candidate.end))"
                    + (candidate.placeName.map { " · \($0)" } ?? ""),
                accessory: .buttons([
                    NowSlotButton(title: "Übernehmen") {
                        detectedSheet = DetectedSheetRequest(candidate: candidate, type: candidate.type)
                    },
                    NowSlotButton(title: "Verwerfen") {
                        TrainingDetectionStore.shared.reject(candidate)
                        toast.show("Gemerkt – so etwas schlage ich nicht mehr vor.")
                    },
                ]),
                onTap: { detectedSheet = DetectedSheetRequest(candidate: candidate, type: candidate.type) }
            ))
        }

        // 3 · Ziel-Event bzw. Ergebnis.
        if let goal = goalStore.unseenResult, let result = goal.result {
            items.append(NowSlotItem(
                id: "goal-result-" + goal.id.uuidString, priority: 3, caption: "Ergebnis · " + goal.title,
                title: result.achieved ? "Ziel erreicht" : "Ergebnis eingetragen",
                detail: result.personalBest ? "Neue Bestzeit" : nil,
                accessory: .buttons([
                    NowSlotButton(title: "Nächstes Ziel") {
                        goalStore.markResultSeen(goal.id)
                        goalStore.request = .create(nil)
                    },
                    NowSlotButton(title: "Schließen") {
                        withAnimation(VelaMotion.standard) { goalStore.markResultSeen(goal.id) }
                    },
                ]),
                onTap: nil
            ))
        }
        if let goal = GoalLifecycle.eventToday(now: now) {
            items.append(NowSlotItem(
                id: "goal-event-" + goal.id.uuidString, priority: 3,
                caption: goal.kind == .run ? "Heute ist dein Event" : "Heute ist dein Testtag",
                title: goal.title,
                detail: "Pace-Plan und Aufwärmen sind vorbereitet.",
                accessory: .play(label: "Event starten", action: { startEventDay(goal) }),
                onTap: { openScreen(.goal(goal.id)) }
            ))
        }

        // 4 · Laufendes Training, wenn die Live-Leiste weggewischt wurde.
        if let workout = workoutController.workout, hiddenLiveWorkoutID == workout.id, !workoutController.isPresented {
            items.append(NowSlotItem(
                id: "running", priority: 4, caption: "Läuft gerade",
                title: workout.name.isEmpty ? workout.type.label : workout.name,
                detail: "seit \(PremiumFormat.time(workout.startedAt))",
                accessory: .play(label: "Training fortsetzen", action: { workoutController.open() }),
                onTap: { workoutController.open() }
            ))
        }

        // 5, 11, 12 · Planer: Los-Check, Tag planen/abschließen, nächster Termin.
        let next = nextUpState
        switch next.kind {
        case .losCheck:
            items.append(NowSlotItem(
                id: "los", priority: 5, caption: next.label ?? "Los-Check", title: next.title, detail: next.subtitle,
                trailing: next.trailingTime, onTap: { openPlanner() }
            ))
        case .planDay, .closeDay, .afterClose:
            items.append(NowSlotItem(
                id: "planner-" + "\(next.kind)", priority: 11, caption: next.label ?? (isEvening ? "Heute Abend" : "Heute"),
                title: next.title, detail: next.subtitle, onTap: { handleNextUp(next.action) }
            ))
        case .next, .nothing:
            items.append(NowSlotItem(
                id: "next", priority: 12, caption: next.label ?? "Als Nächstes", title: next.title, detail: next.subtitle,
                onTap: { openPlanner() }
            ))
        case .pause:
            break
        }

        // 6 · Geplantes Training heute.
        if let session = plannedTodaySession {
            let goal = session.goal.flatMap { link in goalStore.goals.first { $0.id == link.goalID } }
            let caption = "Heute geplant" + (goal.map { " · Ziel " + $0.title } ?? "")
            let detail = "\(session.startText) · ca. \(session.durationMin) min" + (session.goal.map { " · " + $0.detail } ?? "")
            items.append(NowSlotItem(
                id: "session-" + session.id.uuidString, priority: 6, caption: caption, title: session.template,
                detail: detail,
                accessory: .play(label: "\(session.template) starten", action: { startPlannedSession(session) }),
                onTap: { selectTab(.training) },
                termsText: session.template + " " + (session.goal?.detail ?? "")
            ))
        }

        // 7 · Check-in fehlt.
        if !isEvening && !showsTourHint && checkInStore.showsBanner(now: now) {
            items.append(NowSlotItem(
                id: "checkin", priority: 7, caption: "Check-in", title: "Wie fühlst du dich heute?",
                detail: "Fünf kurze Fragen – dein Gefühl ist der beste Abgleich zu deinen Messwerten.",
                onTap: { openScreen(.checkIn) }
            ))
        }

        // 8 · Morgen-Tour noch offen.
        if showsTourHint {
            items.append(NowSlotItem(
                id: "tour", priority: 8, caption: "Morgen-Tour", title: "Dein Tag in 30 Sekunden",
                detail: "Schlaf, Erholung und was heute ansteht.",
                onTap: startTourManually
            ))
        }

        // 9 · Woche planen.
        if !showsReviewHint, let weekStart = weekPlans.needsPlanning(now: now) {
            let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart)
            items.append(NowSlotItem(
                id: "weekplan", priority: 9, caption: "Woche \(week)", title: "Nächste Woche planen",
                detail: weekPlanSubtitle.isEmpty ? nil : weekPlanSubtitle,
                onTap: openWeekPlan
            ))
        }

        // 10 · Wochenrückblick.
        if showsReviewHint {
            let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now))
            items.append(NowSlotItem(
                id: "review", priority: 10, caption: "Wochenrückblick · Woche \(week)",
                title: makeReview().headline.trimmingCharacters(in: CharacterSet(charactersIn: ".")),
                onTap: { openScreen(.review) }
            ))
        }

        // 11 · Abendroutine.
        if showsEveningBox {
            let progress = eveningRoutineProgress
            items.append(NowSlotItem(
                id: "evening-routine", priority: 11, caption: "Abendroutine · Bett um \(PremiumFormat.time(sleepPlan.bedtime))",
                title: progress.total == 0 ? "Abendroutine einrichten" : "\(progress.done) von \(progress.total) erledigt",
                onTap: { openPlanner() }
            ))
        }

        return items.enumerated()
            .sorted { lhs, rhs in
                lhs.element.priority == rhs.element.priority ? lhs.offset < rhs.offset : lhs.element.priority < rhs.element.priority
            }
            .map(\.element)
    }

    /// Heute noch offene Einheit aus dem übernommenen Wochenplan – Ziel-Einheiten zuerst (wie im Tab Training).
    var plannedTodaySession: WeekPlan.Session? {
        guard let plan = weekPlans.plan(containing: now), plan.adoptedAt != nil else { return nil }
        let open = plan.sessions(on: now).filter { $0.status == .planned }
        return (open.filter { $0.goal != nil } + open.filter { $0.goal == nil }).first
    }

    /// Geplante Einheit starten (Ziel-Einheit mit Vorgaben, sonst Vorlage bzw. Cardio-Setup).
    func startPlannedSession(_ session: WeekPlan.Session) {
        let training = ActiveWorkoutController.shared
        if session.goal != nil {
            training.startGoalSession(session, store: trainingStore)
        } else if let template = trainingStore.templates.first(where: { $0.name == session.template }) {
            if template.type.isStrength {
                training.startStrength(template: template, store: trainingStore)
            } else {
                training.open()
                training.showSetup(template.type)
            }
        } else {
            training.open()
            if !session.type.isStrength { training.showSetup(session.type) }
        }
    }
}
