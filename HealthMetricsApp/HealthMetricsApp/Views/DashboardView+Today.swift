import SwiftUI

// Nachtgold · Heute (design/nachtgold/components/Startseite): Zifferblatt Erholung mit Status → Belastung und Schlaf →
// Kalorien und Schritte → Vitalwerte → nächste Einheit mit Schieber. Was sonst gerade dran ist (Pause, Check-in,
// Morgen-Tour, Woche planen, Rückblick), steht als eine Mitteilung im Kopf; Tag-Bezogenes lebt im Tab Tag.
extension DashboardView {
    /// Noch nichts geladen.
    var showsTodaySkeleton: Bool {
        viewModel.isLoading && dataStore.today == nil && dataStore.todayRecovery == nil && dataStore.todayStrain == nil
    }

    // MARK: - Bildschirm

    var todayScreen: some View {
        VelaScreen(compactTitle: "Heute", bottomInset: VelaSpace.s6, onRefresh: pullRefresh,
                   scrollToTopToken: scrollTokens[.home] ?? 0) {
            header
                .padding(.horizontal, NGLayout.margin)
                .padding(.bottom, NGSpace.xs)
        } content: {
            todayContent
        }
        // Abendroutine komplett: kurz ein Toast.
        .onChange(of: eveningRoutineProgress.done) { old, new in
            let total = eveningRoutineProgress.total
            guard isEvening, total > 0, new == total, old < total else { return }
            toast.show("Abendroutine erledigt – gute Nacht")
            Feedback.play(.success)
        }
    }

    private var todayContent: some View {
        VStack(spacing: NGSpace.m) {
            todayDial
                .velaCascade(1)
            HStack(alignment: .top, spacing: NGSpace.s) {
                todayLoadCard
                todaySleepCard
            }
            .velaCascade(2)
            HStack(alignment: .top, spacing: NGSpace.s) {
                todayCaloriesCard
                todayStepsCard
            }
            .velaCascade(3)
            NGVitalsCard(items: todayVitals, framePrefix: "today/screen-vital") { key in
                openScreen(.vital(key))
            }
            // E1: AyriAge als schmale Zeile unter den Vitalwerten (Gewicht steht im Tab Ernährung).
            NGBodyLinks(dataStore: dataStore, strengthDates: strengthDates, onOpen: openScreen)
            if let session = todaySessionCard {
                NGSessionCard(data: session)
                    .tourTarget(.nowSlot)
            }
        }
        .padding(.horizontal, NGLayout.margin)
        .task { await refreshDayContext() }
        .task(id: todayActivityKey) { await loadTodayActivity() }
    }

    // MARK: - Zifferblatt

    private var todayRecoveryScore: Double? {
        dataStore.todayRecovery.flatMap { Calendar.current.isDateInToday($0.date) ? $0.recoveryScore : nil }
    }

    private var todayDial: some View {
        let score = todayRecoveryScore
        let pauseLine = activePause.flatMap { PauseText.headline(recovery: dataStore.todayRecovery?.recoveryScore, pause: $0) }
        return VStack(spacing: NGSpace.xs) {
            NGTabDial(
                fill: (score ?? 0) / 100,
                tone: recoveryTone,
                showsMark: score != nil,
                label: "Erholung",
                value: score.map { VelaFormat.integer($0) } ?? "– –",
                sub: todayRecoveryDelta,
                subTone: score == nil ? nil : recoveryTone,
                accessibilityText: score.map { "Erholung \(Int($0.rounded())) von 100, Details öffnen" } ?? "Erholung, noch keine Werte",
                onPress: { openScreen(.recovery) }
            )
            .cardFrame("today/screen-recovery", circle: true)
            .ngZoomSource(score == nil ? nil : "today/zoom/recovery.dial")
            .tourTarget(.todayFocus)
            NGStatusPill(text: todayStatusText, tone: recoveryTone, showsIcon: score != nil)
            if let pauseLine {
                NGStatusPill(text: pauseLine, tone: .moon, showsIcon: false)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    /// „▲ 8 über Ø 7 Tage“.
    private var todayRecoveryDelta: String? {
        guard let score = todayRecoveryScore else {
            return showsTodaySkeleton ? nil : "Noch keine Werte der letzten Nacht"
        }
        let previous = Array(dataStore.recoveryHistory.map(\.recoveryScore).dropLast().suffix(7))
        guard !previous.isEmpty else { return nil }
        let delta = (score - previous.reduce(0, +) / Double(previous.count)).rounded()
        if delta > 0 { return "▲ \(Int(delta)) über Ø 7 Tage" }
        if delta < 0 { return "▼ \(Int(-delta)) unter Ø 7 Tage" }
        return "wie Ø 7 Tage"
    }

    private var todayStatusText: String {
        guard let score = todayRecoveryScore else {
            return showsTodaySkeleton ? "Lade deine Werte …" : "Trag die Uhr heute Nacht"
        }
        if score >= 67 { return "Bereit für Intensität" }
        if score >= 34 { return "Solide Basis" }
        return "Erholung hat Vorrang"
    }

    // MARK: - Karten

    private var todayStrainValue: StrainMetrics? {
        dataStore.todayStrain.flatMap { Calendar.current.isDateInToday($0.date) ? $0 : nil }
    }

    private var todayLoadCard: some View {
        let strain = todayStrainValue?.strainScore
        let target = PremiumInsights.strainTarget(forRecovery: dataStore.todayRecovery?.recoveryScore)
        let week = Array(dataStore.strainHistory.suffix(7).map(\.strainScore))
        let targetText = VelaFormat.range(target)
        return NGMetricCard(
            label: "Belastung", tone: .copper,
            value: strain.map { VelaFormat.decimal($0, 1) },
            caption: "Ziel " + targetText,
            accessibilityText: "Belastung \(VelaFormat.decimal(strain ?? 0, 1)) von 21, Ziel \(targetText)",
            onPress: { openScreen(.strain) },
            zoomKey: "today/zoom/strain"
        ) {
            NGLoadBars(values: week, target: target, tone: .copper, delay: 0.52,
                       accessibilityText: "Belastung der letzten sieben Tage")
        }
        .cardFrame("today/screen-strain")
    }

    private var todaySleepCard: some View {
        let night = dataStore.today
        let duration = night.map { PremiumFormat.duration($0.timeAsleep) }
        let score = night.map { Int($0.sleepPerformanceScore.rounded()) }
        return NGMetricCard(
            label: "Schlaf", tone: .moon,
            value: duration, unit: "h",
            caption: score.map { "Score \($0)" } ?? "Keine Daten der letzten Nacht",
            accessibilityText: duration.map { "Schlaf \($0) Stunden" + (score.map { ", Score \($0)" } ?? "") } ?? "Schlaf, keine Daten",
            onPress: { openScreen(.sleep) },
            zoomKey: "today/zoom/sleep"
        ) {
            NGStageBar(stages: night.map(Self.sleepStages) ?? [], delay: 0.64)
        }
        .cardFrame("today/screen-sleep")
    }

    /// Schlafphasen in der Reihenfolge der Leiste: Tief, Leicht, REM, Wach.
    static func sleepStages(_ night: SleepMetrics) -> [NGStage] {
        let all = [
            NGStage(id: "deep", label: "Tief", value: night.deepDuration, color: NGColor.stageDeep,
                    duration: PremiumFormat.duration(night.deepDuration) + " h"),
            NGStage(id: "core", label: "Leicht", value: night.coreDuration, color: NGColor.stageCore,
                    duration: PremiumFormat.duration(night.coreDuration) + " h"),
            NGStage(id: "rem", label: "REM", value: night.remDuration, color: NGColor.stageRem,
                    duration: PremiumFormat.duration(night.remDuration) + " h"),
            NGStage(id: "awake", label: "Wach", value: night.awakeDuration, color: NGColor.stageAwake,
                    duration: PremiumFormat.duration(night.awakeDuration) + " h")
        ]
        return all.filter { $0.value > 0 }
    }

    private var todayCaloriesCard: some View {
        let active = todayActivity.active.isEmpty
            ? (todayStrainValue?.activeEnergyBurned ?? 0)
            : todayActivity.active.reduce(0, +)
        let burned = todayRestingEnergy + active
        let hasData = todayStrainValue != nil || !todayActivity.active.isEmpty
        return NGMetricCard(
            label: "Kalorien", tone: .copper,
            value: hasData ? VelaFormat.integer(burned) : nil,
            caption: "davon \(VelaFormat.integer(active)) aktiv",
            accessibilityText: "Heute \(VelaFormat.integer(burned)) Kilokalorien verbrannt, davon \(VelaFormat.integer(active)) aktiv"
        ) {
            NGHourBars(values: todayActivity.active, tone: .copper, delay: 0.76,
                       accessibilityText: "Aktive Kalorien je Stunde bis jetzt")
        }
    }

    /// Grundumsatz anteilig bis jetzt (aus den Ernährungszielen, sonst mit 75 kg geschätzt).
    private var todayRestingEnergy: Double {
        let bmr = NutritionGoals.shared.plan?.bmr ?? EnergyMath.bmr(weightKg: 75, profile: dataStore.userProfile)
        let seconds = now.timeIntervalSince(Calendar.current.startOfDay(for: now))
        return bmr * min(1, max(0, seconds / 86_400))
    }

    private var todayStepsCard: some View {
        let steps = todayStrainValue?.steps
        let goal = Double(max(fitnessGoalsStore.targetSteps, 1))
        let calendar = Calendar.current
        let nowHour = Double(calendar.component(.hour, from: now)) + Double(calendar.component(.minute, from: now)) / 60
        return NGMetricCard(
            label: "Schritte", tone: .copper,
            value: steps.map { VelaFormat.integer($0) },
            caption: "Ziel " + VelaFormat.integer(goal),
            accessibilityText: "Heute \(VelaFormat.integer(steps ?? 0)) Schritte, Ziel \(VelaFormat.integer(goal))",
            onPress: { openScreen(.steps) }
        ) {
            NGGoalCurve(values: todayActivity.steps, goal: goal, nowHour: nowHour, tone: .copper, delay: 0.82,
                        accessibilityText: "Schritte über den Tag")
        }
        .cardFrame("today/screen-steps")
    }

    // MARK: - Aktivität je Stunde

    /// Lädt neu, wenn sich die Tagessumme der Schritte ändert (nach jedem Aktualisieren).
    private var todayActivityKey: Int {
        Int(todayStrainValue?.steps ?? -1)
    }

    /// Schritte und aktive Energie je Stunde bis jetzt (HealthKit, nur lesend).
    func loadTodayActivity() async {
        let moment = Date()
        let hour = Calendar.current.component(.hour, from: moment)
        async let stepsTask = HealthKitManager.shared.fetchHourlySteps(for: moment)
        async let activeTask = HealthKitManager.shared.fetchHourlyActiveEnergy(for: moment, until: moment)
        let steps = ((try? await stepsTask) ?? []).filter { $0.hour <= hour }.map { $0.steps }
        let active = ((try? await activeTask) ?? []).filter { $0.hour <= hour }.map { $0.kcal }
        guard !Task.isCancelled else { return }
        todayActivity = TodayActivity(steps: steps.contains { $0 > 0 } ? steps : [], active: active.contains { $0 > 0 } ? active : [])
    }

    // MARK: - Vitalwerte

    /// Die sechs Vitalwerte der letzten Nacht mit persönlichem Normalbereich (Ø ± Streuung der 30 Tage davor).
    var todayVitals: [NGVitalItem] {
        let history = dataStore.recoveryHistory
        let order: [VitalzeichenCard.TrendMetricKey] = [.respiratoryRate, .rhr, .hrv, .vo2max, .bloodOxygen, .skinTemperature]
        return order.map { Self.vitalItem($0, history: history) }
    }

    static func vitalItem(_ key: VitalzeichenCard.TrendMetricKey, history: [RecoveryMetrics]) -> NGVitalItem {
        let path = key.keyPath()
        let calendar = Calendar.current
        let today = history.last.flatMap { calendar.isDateInToday($0.date) ? $0 : nil }
        let baseline = Array(history.dropLast().suffix(30)).compactMap { $0[keyPath: path] }
        let status = vitalBaselineStatus(values: baseline)
        // Hauttemperatur als Abweichung von der eigenen Basis (wie die Uhr sie misst), sobald es eine Basis gibt.
        let relative = key == .skinTemperature && status != nil
        let shift = relative ? (status?.mean ?? 0) : 0
        let value = today?[keyPath: path].map { $0 - shift }

        var series: [Double] = []
        var labels: [String] = []
        var period = "Letzte 12 Nächte"
        if key == .vo2max {
            // VO₂max ändert sich langsam: ein Wert je Woche, zwölf Wochen.
            var weeks: [(week: Int, value: Double)] = []
            let iso = Calendar(identifier: .iso8601)
            for day in history {
                guard let dayValue = day[keyPath: path] else { continue }
                let week = iso.component(.weekOfYear, from: day.date)
                if let last = weeks.last, last.week == week {
                    weeks[weeks.count - 1].value = dayValue
                } else {
                    weeks.append((week: week, value: dayValue))
                }
            }
            let shown = weeks.suffix(12)
            series = shown.map { $0.value }
            labels = shown.map { "KW \($0.week)" }
            period = "Letzte \(shown.count) Wochen"
        } else {
            let nights = history.filter { $0[keyPath: path] != nil }.suffix(12)
            series = nights.compactMap { $0[keyPath: path].map { $0 - shift } }
            labels = nights.map { calendar.isDateInToday($0.date) ? "Heute" : PremiumFormat.weekdayShort($0.date) }
            period = nights.count == 12 ? "Letzte 12 Nächte" : "Letzte \(nights.count) Nächte"
        }

        var normal: ClosedRange<Double>?
        var scale = key.axisRange
        if let status {
            let mean = status.mean - shift
            normal = (mean - status.stdDev)...(mean + status.stdDev)
            var low = mean - 3.2 * status.stdDev
            var high = mean + 3.2 * status.stdDev
            if let value {
                low = min(low, value - 0.4 * status.stdDev)
                high = max(high, value + 0.4 * status.stdDev)
            }
            scale = low...high
        }

        let label: String
        let unit: String
        let tone: NGTone
        switch key {
        case .respiratoryRate: label = "Atemfrequenz"; unit = "/min"; tone = .moon
        case .rhr: label = "Ruhepuls"; unit = "bpm"; tone = .jade
        case .hrv: label = "HRV"; unit = "ms"; tone = .gold
        case .vo2max: label = "VO₂max"; unit = "ml/kg/min"; tone = .copper
        case .bloodOxygen: label = "Blutsauerstoff"; unit = "%"; tone = .moon
        case .skinTemperature: label = "Hauttemperatur"; unit = "°C"; tone = .copper
        }
        // Abweichungen in die gute Richtung (HRV hoch, Ruhepuls niedrig …) sind nicht auffällig.
        let alertsHigh = key.higherIsBetter != true
        let alertsLow = key.higherIsBetter != false
        return NGVitalItem(
            key: key, label: label, value: value, unit: unit, normal: normal, scale: scale, tone: tone,
            series: series, labels: labels, average: status.map { $0.mean - shift },
            decimals: key.decimals, signed: relative, period: period, alertsHigh: alertsHigh, alertsLow: alertsLow
        )
    }

    // MARK: - Nächste Einheit

    /// Was die Karte „Jetzt dran“ zeigt – alles Trainingsbezogene: läuft, Ergebnis, Event-Tag, geplant, frei.
    var todaySessionCard: NGSessionCardData? {
        if let workout = workoutController.workout {
            return NGSessionCardData(
                label: workout.isPaused ? "Pausiert" : "Läuft",
                meta: "seit " + PremiumFormat.time(workout.startedAt),
                title: workout.name.isEmpty ? workout.type.label : workout.name,
                action: .buttons([NGSessionButton(title: "Training öffnen") { workoutController.open() }])
            )
        }
        if let goal = goalStore.unseenResult, let result = goal.result {
            return NGSessionCardData(
                label: "Ergebnis",
                title: result.achieved ? "Ziel erreicht" : "Ergebnis eingetragen",
                detail: goal.title + (result.personalBest ? " · neue Bestzeit" : ""),
                action: .buttons([
                    NGSessionButton(title: "Nächstes Ziel") {
                        goalStore.markResultSeen(goal.id)
                        goalStore.request = .create(nil)
                    },
                    NGSessionButton(title: "Schließen", role: .quiet) {
                        withAnimation(NGMotion.luxe(NGMotion.fade)) { goalStore.markResultSeen(goal.id) }
                    }
                ])
            )
        }
        if let goal = GoalLifecycle.eventToday(now: now) {
            return NGSessionCardData(
                label: goal.kind == .run ? "Heute ist dein Event" : "Heute ist dein Testtag",
                title: goal.title,
                detail: "Pace-Plan und Aufwärmen sind vorbereitet.",
                action: .slide(label: "Zum Starten schieben", accessibility: "Event starten", run: { startEventDay(goal) }),
                onOpen: { openScreen(.goal(goal.id)) }
            )
        }
        // Krank: Erholung geht vor, keine Trainingskarte (die Mitteilung im Kopf führt zur Pause).
        if let pause = activePause, pause.type == .sick, pause.effects.trainingGoal { return nil }
        if let session = plannedTodaySession {
            let phases = Self.sessionPhases(session)
            let detail: String?
            if phases.isEmpty {
                detail = session.goal?.detail
            } else {
                detail = nil
            }
            return NGSessionCardData(
                label: "Jetzt dran",
                meta: "\(session.startText) · ca. \(session.durationMin) min",
                title: session.template,
                detail: detail,
                phases: phases,
                action: .slide(label: "Zum Starten schieben", accessibility: "\(session.template) starten",
                               run: { startPlannedSession(session) }),
                onOpen: { selectTab(.training) },
                termsText: session.template + " " + (session.goal?.detail ?? "")
            )
        }
        return NGSessionCardData(
            label: "Training",
            title: "Freies Training",
            detail: "Kraft aus einer Vorlage oder Cardio mit Live-Puls.",
            action: .slide(label: "Zum Starten schieben", accessibility: "Training starten",
                           run: { ActiveWorkoutController.shared.open() }),
            onOpen: { selectTab(.training) }
        )
    }

    /// Form der Einheit aus dem Plan-Text: Intervalle und Tempoläufe bekommen Ein- und Auslaufen (je 10 min) und den
    /// Hauptteil in Wiederholungen; alle anderen Einheiten sind ein Block und zeigen keine Zeitleiste.
    static func sessionPhases(_ session: WeekPlan.Session) -> [NGSessionPhase] {
        guard let link = session.goal, link.kind == "interval" || link.kind == "tempo" else { return [] }
        let total = Double(max(session.durationMin, 12))
        let edge = min(10, total / 4)
        let reps = GoalProgress.repetitions(in: session.template, pace: 300)?.rounds ?? 1
        let pace = link.detail.range(of: #"\d{1,2}:\d{2}(\s*[–-]\s*\d{1,2}:\d{2})?\s*/km"#, options: .regularExpression)
            .map { String(link.detail[$0]) }
        return [
            NGSessionPhase(name: "Einlaufen", detail: "\(Int(edge.rounded())) min", minutes: edge),
            NGSessionPhase(name: session.template, detail: pace ?? link.detail, minutes: max(1, total - edge * 2),
                           isMain: true, reps: reps),
            NGSessionPhase(name: "Auslaufen", detail: "\(Int(edge.rounded())) min", minutes: edge)
        ]
    }

    // MARK: - Mitteilung im Kopf

    /// Eine Mitteilung rechts neben „Heute“ – höchstens eine, nach Priorität: Pause, erkanntes Training, Check-in,
    /// Morgen-Tour, Woche planen, Wochenrückblick.
    var todayNoteAside: AnyView? {
        if let pause = activePause, pause.type != .weekend {
            return AnyView(NGNoteCapsule(icon: .pause, tone: .moon,
                                         title: pause.type == .sick ? "Gute Besserung" : "Pause aktiv",
                                         subtitle: PauseText.bandTitle(pause, now: now)) { openPauseDetails(pause) })
        }
        if let candidate = detection.openCandidates.first {
            return AnyView(
                NGDetectedNote(candidate: candidate, more: detection.openCandidates.count - 1) {
                    detectedSheet = DetectedSheetRequest(candidate: candidate, type: candidate.type)
                }
                .id(candidate.id)
            )
        }
        if !isEvening && !showsTourHint && checkInStore.showsBanner(now: now) {
            return AnyView(NGNoteCapsule(icon: .heart, tone: .jade, title: "Check-in",
                                         subtitle: "Wie fühlst du dich?") { openScreen(.checkIn) })
        }
        if showsTourHint {
            return AnyView(NGNoteCapsule(icon: .sunrise, tone: .dawn, title: "Morgen-Tour",
                                         subtitle: "Dein Tag in 30 Sekunden", onOpen: startTourManually))
        }
        if !showsReviewHint, let weekStart = weekPlans.needsPlanning(now: now) {
            let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart)
            return AnyView(NGNoteCapsule(icon: .kalender, tone: .copper, title: "Woche planen",
                                         subtitle: "Woche \(week)", onOpen: openWeekPlan))
        }
        if showsReviewHint {
            let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now))
            return AnyView(NGNoteCapsule(icon: .star, tone: .gold, title: "Wochenrückblick",
                                         subtitle: "Woche \(week)") { openScreen(.review) })
        }
        return nil
    }

    // MARK: - Einschätzung (AyriAI-Chat)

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
