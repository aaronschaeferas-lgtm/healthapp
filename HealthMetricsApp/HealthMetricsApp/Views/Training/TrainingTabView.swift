import SwiftUI

/// Vela · Tab "Training": Ziel-Kopf (Event, Countdown, Phasenleiste, Prognose) bzw. "Ziel setzen", Heute-Karte
/// ("Heute laut Plan" mit Primary "Starten", AyriAI-Hinweis zur Erholung, "Tauschen"/"Anderes"), erkanntes Training
/// (Teil 18), "Diese Woche" (7 Tage: erledigt/geplant/verpasst), Vorlagen zum Wischen und die letzten drei Workouts
/// mit "Alle" und "Entwicklung". Teil 20: Ziel-Knopf im Kopf und Ziel-Kopf öffnen "Ziel anlegen" bzw. den Plan.
struct TrainingTabView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    /// Erholung von heute (für "Heute laut Plan").
    let recoveryToday: Double?
    let maxHeartRate: Double
    /// Erneutes Tippen auf den Tab → erster Bereich.
    let scrollToTopToken: Int
    /// Erkanntes Training übernehmen (Blatt aus Teil 18).
    let onOpenDetected: (DetectedWorkout) -> Void
    let onOpenWeekPlan: () -> Void

    @ObservedObject private var training = ActiveWorkoutController.shared
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    @ObservedObject private var detection = TrainingDetectionStore.shared
    @ObservedObject private var pauses = PauseStore.shared
    @ObservedObject private var goals = GoalStore.shared
    @State private var showingGoalFlow = false
    @State private var viewingGoal: TrainingGoal?
    /// Teil 20 · Ende der Hinzufügen-Animation: Tab wächst von 93 %, die neue Ziel-Zeile klappt mit
    /// Pfirsich-Halo auf, danach ploppen die Ziel-Einheiten im Wochenstreifen auf.
    @State private var revealing = false
    @State private var hiddenGoalID: UUID?
    @State private var haloGoalID: UUID?
    @State private var goalMarksHidden = false
    @State private var weeklyQuestion: WeeklyGoalQuestion?
    @State private var flowPreset: GoalPreset?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingWorkouts = false
    @State private var showingDevelopment = false
    @State private var showingNewTemplate = false
    @State private var editingTemplates = false
    @State private var templatePendingDelete: WorkoutTemplate?
    @State private var detailEntry: WorkoutDisplayEntry?
    @Namespace private var zoom

    // MARK: Daten

    private var weekGoal: Int? { PauseCenter.weeklyGoal(base: goalsStore.targetWeeklyWorkouts) }

    private var weekCaption: String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        let done = store.doneCount()
        guard let goal = weekGoal, !PauseCenter.trainingGoalPausedNow else {
            return "Woche \(week) · \(done) Einheit\(done == 1 ? "" : "en") · Ziel pausiert"
        }
        return "Woche \(week) · \(done) von \(goal) Einheiten"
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

    private var recentRows: [WorkoutDisplayEntry] {
        Array(WorkoutDisplayEntry.rows(store: store).prefix(3))
    }

    private var isSick: Bool {
        guard let pause = PauseCenter.pauseAt(), pause.type == .sick else { return false }
        return pause.effects.trainingGoal
    }

    // MARK: Ansicht

    var body: some View {
        VelaScreen(compactTitle: "Training", bottomInset: VelaSpace.s6, scrollToTopToken: scrollToTopToken) {
            header
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s4)
        } content: {
            VStack(alignment: .leading, spacing: VelaLayout.gutter) {
                goalRows
                    .velaCascade(1)
                todayCard
                    .velaCascade(2)
                if let candidate = detection.openCandidates.first {
                    detectedRow(candidate, more: detection.openCandidates.count - 1)
                }
                weekCard
                    .velaCascade(3)
                templatesSection
                    .padding(.top, VelaSpace.s3)
                recentSection
                    .padding(.top, VelaSpace.s3)
            }
            .padding(.horizontal, VelaLayout.margin)
        }
        .scaleEffect(revealing ? 0.93 : 1)
        .opacity(revealing ? 0.5 : 1)
        .fullScreenCover(isPresented: $showingGoalFlow) {
            GoalFlowView(store: store, maxHeartRate: maxHeartRate, preset: flowPreset, onAdopt: { goal in
                // Gespeichert wird beim Übernehmen (hinter dem Blatt); die Zeile erscheint erst beim Aufklappen.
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
                        withAnimation(.premium(0.5)) { GoalSchedule.remove(goal) }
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
        .sheet(isPresented: $showingNewTemplate) {
            NewTemplateSheet { name, type, exercises in
                store.addTemplate(name: name, type: type, exerciseNames: exercises)
            }
        }
        .confirmationDialog(
            "Vorlage „\(templatePendingDelete?.name ?? "")“ löschen?",
            isPresented: Binding(get: { templatePendingDelete != nil }, set: { if !$0 { templatePendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                if let template = templatePendingDelete {
                    withAnimation(.premium(0.3)) { store.deleteTemplate(template) }
                    Feedback.play(.tick)
                }
                templatePendingDelete = nil
            }
            Button("Abbrechen", role: .cancel) { templatePendingDelete = nil }
        } message: {
            Text("Bisherige Workouts bleiben erhalten.")
        }
    }

    // MARK: Kopf

    /// Vela-Kopf: Woche und Einheiten als Untertitel, „Neues Ziel“, AyriAI und Profil.
    private var header: some View {
        VelaTabHeader(subtitle: weekCaption, title: "Training", extras: [
            VelaHeaderExtra(icon: .goal, label: "Neues Ziel") {
                Feedback.play(.press)
                flowPreset = nil
                showingGoalFlow = true
            }
        ])
    }

    // MARK: Ziel (Teil 20)

    /// Aktive Ziele (Lauf zuerst) als Ziel-Kopf, sonst "Ziel setzen".
    @ViewBuilder
    private var goalRows: some View {
        let active = goals.active
            .filter { $0.id != hiddenGoalID }
            .sorted { ($0.kind == .run ? 0 : 1) < ($1.kind == .run ? 0 : 1) }
        if active.isEmpty {
            setGoalRow
                .transition(.opacity)
        } else {
            ForEach(active) { goal in
                goalRow(goal)
                    .overlay {
                        if haloGoalID == goal.id { GoalRowHalo() }
                    }
                    .transition(.asymmetric(insertion: .scale(scale: 0.6, anchor: .top).combined(with: .opacity), removal: .opacity))
            }
        }
    }

    /// Ziel-Kopf: Event mit Datum, Titel, Countdown rechts, Phasenleiste, Plan-Woche und Prognose.
    private func goalRow(_ goal: TrainingGoal) -> some View {
        let days = Self.daysUntil(goal.date)
        let week = goal.planWeek(for: Date())
        let phase = week.flatMap { n in goal.plan?.weeks.first { $0.n == n }?.phase }
        return VelaCard(accessibilityHint: "Ziel-Plan öffnen", action: {
            Feedback.play(.press)
            viewingGoal = goal
        }) {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                HStack(alignment: .top, spacing: VelaSpace.s3) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.eventName + " · " + Self.goalDate(goal.date))
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineLimit(1)
                        Text(goal.title)
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: VelaSpace.s2)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(days > 0 ? "\(days)" : (days == 0 ? "Heute" : "–"))
                            .font(days > 0 ? VelaFont.displayS : VelaFont.titleM)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                        if days > 0 {
                            Text(days == 1 ? "Tag" : "Tage")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                    }
                }
                if let plan = goal.plan, !plan.weeks.isEmpty {
                    TrainingGoalPhaseBar(weeks: plan.weeks, currentWeek: week)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(Self.goalWeekText(goal, week: week, phase: phase))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: VelaSpace.s2)
                    Text(GoalText.forecastLabel(goal.kind))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(goal.prediction.map(goal.formatted) ?? "– –")
                        .font(VelaFont.label)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textPrimary)
                }
            }
        }
        .accessibilityLabel("\(goal.eventName), \(goal.title), \(GoalText.countdown(goal.date))")
    }

    private var setGoalRow: some View {
        Button {
            Feedback.play(.press)
            flowPreset = nil
            showingGoalFlow = true
        } label: {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .goal, size: 22)
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(width: 44, height: 44)
                    .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ziel setzen")
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("Lauf-Event oder Kraft-Ziel – AyriAI plant bis dahin")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: VelaSpace.s2)
                VelaIcon(name: .chevronRight, size: 16)
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(VelaSpace.s4)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                    .strokeBorder(VelaColor.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaPlainPressStyle())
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

    // MARK: Heute

    private var todayCard: some View {
        VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                if let running = training.workout {
                    runningContent(running)
                } else if isSick {
                    sickContent
                } else if let session = plannedToday {
                    plannedContent(session)
                } else {
                    freeContent
                }
            }
        }
    }

    /// Kopf der Heute-Karte: Zeile (secondary), Titel (title.l), Details.
    private func todayHead(label: String, title: String, detail: String?, info: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                Text(title)
                    .font(VelaFont.titleL)
                    .tracking(VelaFont.tracking(forSize: 30))
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if let info {
                    Spacer(minLength: 0)
                    PlanTermInfoButton(text: info)
                }
            }
            if let detail {
                Text(detail)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// AyriAI-Hinweis zur Erholung (Orbit + Satz).
    @ViewBuilder
    private func recoveryHint(swapFor session: WeekPlan.Session? = nil) -> some View {
        if let text = hintText(swapFor: session) {
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                VelaIcon(name: .orbit, size: 18)
                    .foregroundStyle(VelaColor.accentRecovery)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                Text(text)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func hintText(swapFor session: WeekPlan.Session?) -> String? {
        guard let recoveryToday else { return nil }
        let percent = Int(recoveryToday.rounded())
        if let session {
            return "Erholung \(percent) % – heute lieber locker laufen und \(session.template) morgen?"
        }
        if recoveryToday >= 67 { return "Erholung hoch (\(percent) %), die Intensität passt." }
        if recoveryToday >= 34 { return "Erholung mittel (\(percent) %) – hör beim Training auf deinen Körper." }
        return "Erholung niedrig (\(percent) %) – heute lieber locker."
    }

    @ViewBuilder
    private func plannedContent(_ session: WeekPlan.Session) -> some View {
        if let link = session.goal {
            goalPlannedContent(session, link: link, next: plannedTodaySessions.dropFirst().first)
        } else {
            templatePlannedContent(session)
        }
    }

    /// Teil 20: Ziel-Einheit zuerst, eine weitere Einheit des Tages (meist Kraft) folgt als zweite Zeile.
    /// Erholung unter 50 % am Tag einer Schlüssel-Einheit → "Tauschen" (heute locker, Schlüssel-Einheit morgen).
    private func goalPlannedContent(_ session: WeekPlan.Session, link: WeekPlan.GoalLink, next: WeekPlan.Session?) -> some View {
        var parts = ["\(session.startText)", "ca. \(session.durationMin) min"]
        if !link.detail.isEmpty { parts.append(link.detail) }
        if link.key { parts.append(link.kind == "race" ? "Ziel-Lauf" : "Schlüssel-Einheit") }
        let canSwap = (recoveryToday ?? 100) < 50 && GoalSchedule.canSwap(session)
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            todayHead(label: "Heute laut Plan · Woche \(link.week)", title: session.template,
                      detail: parts.joined(separator: " · "), info: "\(session.template) · \(link.detail)")
            recoveryHint(swapFor: canSwap ? session : nil)
            if canSwap {
                startButtons(primary: Self.startTitle(link.kind), secondary: "Tauschen", start: { start(session) }) {
                    if GoalSchedule.swapKeyToTomorrow(session) { Feedback.play(.success) } else { Feedback.play(.error) }
                }
                otherButton
            } else {
                startButtons(primary: Self.startTitle(link.kind), secondary: "Anderes", start: { start(session) }) {
                    training.open()
                }
            }
            if let next {
                secondPlannedRow(next)
            }
        }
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

    private func secondPlannedRow(_ session: WeekPlan.Session) -> some View {
        Button {
            Feedback.play(.press)
            start(session)
        } label: {
            HStack(spacing: VelaSpace.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Danach · \(session.template)")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(1)
                    Text("\(session.startText) · ca. \(session.durationMin) min")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s2)
                VelaIcon(name: .play, size: 14)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 32, height: 32)
                    .background(VelaColor.bgOverlay, in: Circle())
            }
            .padding(.horizontal, VelaSpace.s3)
            .frame(minHeight: 56)
            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel("Danach \(session.template) starten")
    }

    private func templatePlannedContent(_ session: WeekPlan.Session) -> some View {
        let planTemplate = template(named: session.template)
        let detail = planTemplate.map { $0.type.isStrength ? "\($0.exerciseNames.count) Übungen" : $0.type.label } ?? session.type.label
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            todayHead(label: "Heute laut Plan", title: session.template,
                      detail: "\(session.startText) · \(detail) · ca. \(session.durationMin) min")
            recoveryHint()
            startButtons(primary: "Starten", secondary: "Anderes", start: { start(session) }) { training.open() }
        }
    }

    @ViewBuilder
    private var freeContent: some View {
        if let template = lastTemplate {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                todayHead(label: "Training starten", title: template.name, detail: templateSubtitle(template))
                recoveryHint()
                startButtons(primary: "Starten", secondary: "Anderes", start: { start(template) }) { training.open() }
            }
        } else {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                todayHead(label: "Training starten", title: "Bereit für heute?",
                          detail: "Kraft aus einer Vorlage oder Cardio mit Live-Puls.")
                recoveryHint()
                Button {
                    Feedback.play(.press)
                    training.open()
                } label: {
                    HStack(spacing: VelaSpace.s2) {
                        VelaIcon(name: .play, size: 14)
                        Text("Training starten")
                    }
                }
                .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            }
        }
    }

    private var sickContent: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            todayHead(label: "Krank · Pause", title: "Erholung geht vor",
                      detail: "Heute kein Training geplant – gute Besserung.")
            Button("Trotzdem trainieren") { training.open() }
                .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
        }
    }

    private func runningContent(_ running: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            HStack(spacing: VelaSpace.s2) {
                VelaPulseDot(bpm: nil)
                Text(running.isPaused ? "Pausiert" : "Läuft gerade")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            Text(running.title)
                .font(VelaFont.titleL)
                .tracking(VelaFont.tracking(forSize: 30))
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Button { training.open() } label: {
                TimelineView(.periodic(from: running.startedAt, by: 1)) { context in
                    Text("Fortsetzen · \(TrainingMath.clock(running.activeTime(at: context.date)))")
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
        }
    }

    /// Primary „… starten“ (mit Play) und Secondary rechts daneben.
    private func startButtons(primary: String, secondary: String, start: @escaping () -> Void,
                              onSecondary: @escaping () -> Void) -> some View {
        HStack(spacing: VelaSpace.s3) {
            Button {
                Feedback.play(.press)
                start()
            } label: {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .play, size: 14)
                    Text(primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            .layoutPriority(1)
            Button(secondary) {
                Feedback.play(.press)
                onSecondary()
            }
            .buttonStyle(VelaButtonStyle(.secondary))
        }
    }

    private var otherButton: some View {
        Button("Anderes Training") {
            Feedback.play(.press)
            training.open()
        }
        .buttonStyle(VelaButtonStyle(.tertiary, size: .medium))
    }

    // MARK: Erkannt

    private func detectedRow(_ candidate: DetectedWorkout, more: Int) -> some View {
        VelaCard(compact: true, accessibilityHint: "Übernehmen oder verwerfen", action: { onOpenDetected(candidate) }) {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .pulse, size: 20)
                    .foregroundStyle(VelaColor.accentRecovery)
                    .frame(width: 40, height: 40)
                    .background(VelaColor.stateHighTint, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Training erkannt · \(Self.dayLabel(candidate.start))")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(detectedSubtitle(candidate, more: more))
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: VelaSpace.s2)
                VelaBadge(.highlight("Neu"))
                VelaIcon(name: .chevronRight, size: 16)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
    }

    private func detectedSubtitle(_ candidate: DetectedWorkout, more: Int) -> String {
        let minutes = max(1, Int(candidate.end.timeIntervalSince(candidate.start) / 60))
        var parts = ["\(PremiumFormat.time(candidate.start)) · \(minutes) min", candidate.type.label]
        if let place = candidate.placeName { parts[1] = place }
        if more > 0 { parts.append("+\(more) weitere") }
        return parts.joined(separator: " · ")
    }

    // MARK: Woche

    private var weekCard: some View {
        VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                HStack {
                    Text("Diese Woche")
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    Button("Planen", action: onOpenWeekPlan)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(minHeight: VelaLayout.hitTarget)
                        .contentShape(Rectangle())
                        .buttonStyle(.plain)
                }
                .padding(.vertical, -VelaSpace.s2)
                TrainingWeekDays(store: store, hidesGoalMarks: goalMarksHidden)
            }
        }
    }

    // MARK: Vorlagen

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(
                title: "Vorlagen",
                trailing: store.templates.isEmpty ? nil : (editingTemplates ? "Fertig" : "Bearbeiten"),
                trailingAction: store.templates.isEmpty ? nil : {
                    withAnimation(VelaMotion.standard) { editingTemplates.toggle() }
                    Feedback.play(.select)
                }
            )
            ScrollView(.horizontal) {
                HStack(spacing: VelaSpace.s3) {
                    ForEach(store.templates) { template in
                        templateTile(template)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                    newTemplateTile
                }
                .padding(.vertical, VelaSpace.s3)
                .padding(.horizontal, VelaLayout.margin)
            }
            .scrollIndicators(.hidden)
            .padding(.vertical, -VelaSpace.s3)
            .padding(.horizontal, -VelaLayout.margin)
        }
    }

    private func templateTile(_ template: WorkoutTemplate) -> some View {
        Button {
            guard !editingTemplates else { return }
            start(template)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                Text(templateSubtitle(template))
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(minWidth: 132, alignment: .leading)
        }
        .buttonStyle(VelaCardButtonStyle(compact: true))
        .overlay(alignment: .topLeading) {
            if editingTemplates {
                Button { templatePendingDelete = template } label: {
                    VelaIcon(name: .minus, size: 14)
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 26, height: 26)
                        .background(VelaColor.bgPressed, in: Circle())
                        .overlay(Circle().strokeBorder(VelaColor.bgBase, lineWidth: 2))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .offset(x: -12, y: -12)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("\(template.name) löschen")
            }
        }
        .accessibilityLabel(editingTemplates ? template.name : "\(template.name) starten")
    }

    private var newTemplateTile: some View {
        Button { showingNewTemplate = true } label: {
            HStack(spacing: VelaSpace.s2) {
                VelaIcon(name: .add, size: 18)
                Text("Neue Vorlage").font(VelaFont.bodyM)
            }
            .foregroundStyle(VelaColor.textSecondary)
            .padding(.horizontal, VelaSpace.s4)
            .frame(minHeight: 68)
            .overlay(
                RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                    .strokeBorder(VelaColor.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaPlainPressStyle())
    }

    private func templateSubtitle(_ template: WorkoutTemplate) -> String {
        let what = template.type.isStrength ? "\(template.exerciseNames.count) Übungen" : template.type.label
        guard let last = template.lastUsedAt else { return what }
        return "\(what) · \(Self.relative(last))"
    }

    // MARK: Zuletzt

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text("Zuletzt")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Alle") { showingWorkouts = true }
                    .buttonStyle(.plain)
                    .cardSource("workouts", in: zoom)
                Text("·").accessibilityHidden(true)
                Button("Entwicklung") { showingDevelopment = true }
                    .buttonStyle(.plain)
                    .cardSource("development", in: zoom)
            }
            .font(VelaFont.label)
            .foregroundStyle(VelaColor.textSecondary)
            .frame(minHeight: VelaLayout.hitTarget)
            .padding(.vertical, -VelaSpace.s2)
            let rows = recentRows
            if rows.isEmpty {
                VelaEmptyState(title: "Noch keine Workouts", message: "Starte oben dein erstes Training.")
                    .frame(maxWidth: .infinity)
                    .velaSurface()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { VelaListDivider() }
                        Button { detailEntry = row } label: {
                            WorkoutHistoryRow(entry: row)
                        }
                        .buttonStyle(VelaRowButtonStyle())
                        .cardSource("workout-\(row.id)", in: zoom)
                    }
                }
                .velaSurface()
            }
        }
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

    /// "Woche 2 · Aufbau", ohne Plan-Woche der Countdown.
    private static func goalWeekText(_ goal: TrainingGoal, week: Int?, phase: GoalPhase?) -> String {
        guard let week else { return GoalText.countdown(goal.date) }
        guard let phase else { return "Woche \(week)" }
        return "Woche \(week) · " + phase.title
    }

    /// "So., 22. Nov."
    private static func goalDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }

    /// "heute", "gestern", "Mo".
    private static func dayLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        return weekdayFormatter.string(from: date)
    }

    /// "heute", "gestern", "Mo", "vor 8 T.".
    private static func relative(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: Date())).day ?? 0
        return days < 7 ? weekdayFormatter.string(from: date) : "vor \(days) T."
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

/// Halo um den neuen Ziel-Kopf (1,6 s).
private struct GoalRowHalo: View {
    @State private var faded = false

    var body: some View {
        RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
            .strokeBorder(VelaColor.accentStrain.opacity(faded ? 0 : 0.9), lineWidth: 2)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 1.6)) { faded = true }
            }
    }
}

// MARK: - Vela · Ziel-Kopf

/// Phasenleiste des Ziel-Plans: ein Segment je Phase (Breite nach Wochen). Vergangene Phasen Chalk, die laufende
/// bis zur aktuellen Woche Ember, Rest leer.
private struct TrainingGoalPhaseBar: View {
    let weeks: [GoalPlanWeek]
    let currentWeek: Int?

    private struct Segment: Identifiable {
        let id: Int
        let phase: GoalPhase
        let first: Int
        let count: Int
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        for week in weeks.sorted(by: { $0.n < $1.n }) {
            if let last = result.last, last.phase == week.phase {
                result[result.count - 1] = Segment(id: last.id, phase: last.phase, first: last.first, count: last.count + 1)
            } else {
                result.append(Segment(id: result.count, phase: week.phase, first: week.n, count: 1))
            }
        }
        return result
    }

    private func progress(_ segment: Segment) -> Double {
        guard let currentWeek else { return 0 }
        if currentWeek >= segment.first + segment.count { return 1 }
        if currentWeek < segment.first { return 0 }
        return (Double(currentWeek - segment.first) + 0.5) / Double(segment.count)
    }

    var body: some View {
        let list = segments
        let total = max(list.reduce(0) { $0 + $1.count }, 1)
        GeometryReader { proxy in
            let gap: CGFloat = 4
            let usable = max(proxy.size.width - gap * CGFloat(max(list.count - 1, 0)), 0)
            HStack(spacing: gap) {
                ForEach(list) { segment in
                    let width = usable * CGFloat(segment.count) / CGFloat(total)
                    let share = progress(segment)
                    ZStack(alignment: .leading) {
                        Capsule().fill(VelaColor.bgPressed)
                        Capsule()
                            .fill(share >= 1 ? VelaColor.textPrimary : VelaColor.accentStrain)
                            .frame(width: width * CGFloat(share))
                    }
                    .frame(width: width)
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

// MARK: - Vela · Diese Woche

/// Sieben Tage Mo–So: erledigt (Chalk mit Haken), heute (Rahmen), geplant (Rahmen, Ziel-Einheit mit Ember-Punkt),
/// verpasst (Ember-Tint mit ×), sonst „–“. Darunter die Woche in Worten.
struct TrainingWeekDays: View {
    @ObservedObject var store: TrainingAvatarStore
    /// Teil 20: Ziel-Einheiten noch verbergen (sie ploppen nach dem Übernehmen auf).
    var hidesGoalMarks = false
    @ObservedObject private var weekPlans = WeekPlanStore.shared

    private static let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    private struct DayState: Identifiable {
        let id: Int
        let label: String
        let done: WorkoutType?
        let planned: WeekPlan.Session?
        let isToday: Bool
        let isPast: Bool

        var missed: Bool { done == nil && isPast && planned != nil }
    }

    private var days: [DayState] {
        let calendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: Date())
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let sessions = store.sessions(inWeekOf: today).filter(\.countsTowardGoal)
        let plan = weekPlans.plan(containing: today).flatMap { $0.adoptedAt == nil ? nil : $0 }
        return (0..<7).compactMap { offset -> DayState? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let done = sessions.first { calendar.isDate($0.date, inSameDayAs: day) }?.type
            let planned = (plan?.sessions(on: day) ?? []).filter { $0.status != .moved && (!hidesGoalMarks || $0.goal == nil) }
            let first = planned.first { $0.goal != nil } ?? planned.first
            return DayState(id: offset, label: Self.weekdaySymbols[offset], done: done, planned: first,
                            isToday: calendar.isDate(day, inSameDayAs: today), isPast: day < today)
        }
    }

    var body: some View {
        let list = days
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(spacing: VelaSpace.s1) {
                ForEach(list) { day in
                    VStack(spacing: VelaSpace.s2) {
                        tile(day)
                            .frame(width: 40, height: 40)
                        Text(day.label)
                            .font(day.isToday ? VelaFont.label : VelaFont.labelRegular)
                            .foregroundStyle(day.isToday ? VelaColor.textPrimary : VelaColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibility(day))
                }
            }
            let line = summary(list)
            if !line.isEmpty {
                Text(line)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private func tile(_ day: DayState) -> some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous)
        if day.done != nil {
            VelaIcon(name: .check, size: 16)
                .foregroundStyle(VelaColor.textInverse)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(VelaColor.actionPrimary, in: shape)
        } else if day.missed {
            Text("×")
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.stateLowText)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(VelaColor.stateLowTint, in: shape)
        } else if day.planned != nil || day.isToday {
            shape
                .fill(VelaColor.bgRaised)
                .overlay(shape.strokeBorder(day.isToday ? VelaColor.textPrimary : VelaColor.borderStrong, lineWidth: day.isToday ? 1.5 : 1))
                .overlay(alignment: .bottom) {
                    if day.planned?.goal != nil {
                        Circle().fill(VelaColor.accentStrain).frame(width: 5, height: 5).padding(.bottom, 5)
                    }
                }
                .transition(.scale(scale: 0.5).combined(with: .opacity))
        } else {
            Text("–")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// "Mo Kraft ✓ · Mi Dauerlauf ✓ · Di Kraft verpasst · heute Intervalle · Sa Lange Runde".
    private func summary(_ list: [DayState]) -> String {
        var parts: [String] = []
        for day in list {
            let name = day.isToday ? "heute" : day.label
            if let done = day.done {
                parts.append("\(name) \(day.planned?.template ?? done.label) ✓")
            } else if day.missed, let planned = day.planned {
                parts.append("\(name) \(planned.template) verpasst")
            } else if let planned = day.planned {
                parts.append("\(name) \(planned.template)")
            }
        }
        return parts.joined(separator: " · ")
    }

    private func accessibility(_ day: DayState) -> String {
        if let done = day.done { return "\(day.label), erledigt, \(done.label)" }
        if day.missed, let planned = day.planned { return "\(day.label), verpasst, \(planned.template)" }
        if let planned = day.planned { return "\(day.label), geplant, \(planned.template)" + (day.isToday ? ", heute" : "") }
        return "\(day.label), " + (day.isToday ? "heute, nichts geplant" : "nichts geplant")
    }
}
