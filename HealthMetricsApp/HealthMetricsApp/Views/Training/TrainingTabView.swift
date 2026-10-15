import SwiftUI

/// Teil 21 · Tab "Training" (`3_training.png`): Kopf mit Wochenstand, "Heute laut Plan" (bzw. Training
/// starten mit der zuletzt genutzten Vorlage), erkanntes Training (Teil 18), Wochenstreifen mit Wochenplan,
/// Vorlagen zum Wischen, die letzten zwei Workouts und die Trainingsentwicklung. "Alle Workouts" öffnet die
/// bisherige Workouts-Seite mit Filter. Teil 20: Flaggen-Button im Kopf und Ziel-Zeile (bzw. "Ziel setzen")
/// über "Heute" öffnen "Ziel anlegen" als Vollbild-Ablauf bzw. den gespeicherten Plan.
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

    private static let green = AppPalette.fillSuccess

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
        Array(WorkoutDisplayEntry.rows(store: store).prefix(2))
    }

    /// Einheiten je Woche der letzten vier Wochen (älteste zuerst).
    private var lastFourWeeks: [Int] {
        let calendar = DateHelpers.mondayFirstCalendar
        return (0..<4).reversed().map { offset in
            let reference = calendar.date(byAdding: .weekOfYear, value: -offset, to: Date()) ?? Date()
            return store.doneCount(inWeekOf: reference)
        }
    }

    private var isSick: Bool {
        guard let pause = PauseCenter.pauseAt(), pause.type == .sick else { return false }
        return pause.effects.trainingGoal
    }

    // MARK: Ansicht

    var body: some View {
        ZStack {
            ScreenGlow(colors: (Self.green.opacity(0.16), AppPalette.accentCoral.opacity(0.08)))
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                // Pulse: durchgehende Scroll-Seite; die Karten bringen ihren eigenen Kopf mit.
                PulseSectionScroll(sections: [
                    FocusSection("Heute", color: Self.green) {
                        VStack(alignment: .leading, spacing: 12) {
                            goalRows
                            todayCard
                            if let candidate = detection.openCandidates.first {
                                detectedRow(candidate, more: detection.openCandidates.count - 1)
                            }
                        }
                    },
                    FocusSection("Woche", color: Self.green) { weekCard },
                    FocusSection("Vorlagen", color: Self.green) { templatesSection },
                    FocusSection("Zuletzt", color: Self.green) {
                        VStack(alignment: .leading, spacing: 14) {
                            recentSection
                            developmentRow
                        }
                    },
                ], resetToken: scrollToTopToken, showsLabels: false)
            }
            .scaleEffect(revealing ? 0.93 : 1)
            .opacity(revealing ? 0.5 : 1)
        }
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

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text(weekCaption)
                    .font(AppPalette.font(13, .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text("Training")
                    .font(AppPalette.headline(32, .bold))
                    .pulseHeadline(32)
                    .foregroundStyle(AppPalette.textPrimary)
            }
            Spacer()
            IconCircleButton(systemImage: "flag", accessibilityLabel: "Neues Ziel") {
                Feedback.play(.press)
                flowPreset = nil
                showingGoalFlow = true
            }
        }
        .padding(.top, 12)
    }

    // MARK: Ziel (Teil 20)

    /// Aktive Ziele (Lauf zuerst), sonst "Ziel setzen".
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

    private func goalRow(_ goal: TrainingGoal) -> some View {
        let peach = AppPalette.accentCoral
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        return Button {
            Feedback.play(.press)
            viewingGoal = goal
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "flag")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(peach)
                    .frame(width: 46, height: 46)
                    .background(peach.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(peach.opacity(0.22), lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.title)
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(goal.eventName) · \(GoalText.countdown(goal.date))")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 2) {
                    PremiumLabel(text: GoalText.forecastLabel(goal.kind), size: 9.5)
                    Text(goal.prediction.map(goal.formatted) ?? "–")
                        .font(AppPalette.number(24, .bold))
                        .monospacedDigit()
                        .foregroundStyle(peach)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 76)
            .background(AppPalette.surface, in: shape)
            .overlay(shape.strokeBorder(AppPalette.line, lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private var setGoalRow: some View {
        Button {
            Feedback.play(.press)
            flowPreset = nil
            showingGoalFlow = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "flag")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppPalette.accentCoral)
                    .frame(width: 46, height: 46)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ziel setzen")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Lauf-Event oder Kraft-Ziel – AyriAI plant bis dahin")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 76)
            .overlay(
                RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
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
    /// Ziel-Zeile klappt mit Halo auf (Haptik `selection`), danach die Pfirsich-Punkte im Wochenstreifen.
    private func finishGoalFlow() {
        let goalID = hiddenGoalID
        showingGoalFlow = false
        withAnimation(reduceMotion ? nil : .timingCurve(0.65, 0, 0.35, 1, duration: 0.65)) { revealing = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 550_000_000)
            Feedback.play(.select)
            withAnimation(reduceMotion ? nil : .premium(0.6)) {
                hiddenGoalID = nil
                haloGoalID = reduceMotion ? nil : goalID
            }
            try? await Task.sleep(nanoseconds: 550_000_000)
            withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) { goalMarksHidden = false }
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

    @ViewBuilder
    private var todayCard: some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        VStack(alignment: .leading, spacing: 16) {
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
        .padding(20)
        .background(AppPalette.surface, in: shape)
        .overlay(shape.strokeBorder(AppPalette.line, lineWidth: 1))
    }

    private func cardHead(_ label: String) -> some View {
        HStack {
            PremiumLabel(text: label, color: Self.green)
            Spacer()
            if let recoveryToday {
                Text("Erholung \(Int(recoveryToday.rounded())) %")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
    }

    private func titleRow(icon: String, color: Color, title: String, subtitle: String, info: String? = nil) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 50, height: 50)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(color.opacity(0.2), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(2)
            }
            if let info {
                Spacer(minLength: 0)
                PlanTermInfoButton(text: info)
            }
        }
    }

    @ViewBuilder
    private func plannedContent(_ session: WeekPlan.Session) -> some View {
        if let link = session.goal {
            goalPlannedContent(session, link: link, next: plannedTodaySessions.dropFirst().first)
        } else {
            templatePlannedContent(session)
        }
    }

    /// Teil 20: Ziel-Einheit zuerst ("4 × 1.000 m", "Intervalle starten"), eine weitere Einheit des Tages
    /// (meist Kraft) folgt als zweite Zeile.
    private func goalPlannedContent(_ session: WeekPlan.Session, link: WeekPlan.GoalLink, next: WeekPlan.Session?) -> some View {
        var parts: [String] = []
        if !link.detail.isEmpty { parts.append(link.detail) }
        if link.key { parts.append(link.kind == "race" ? "Ziel-Lauf" : "Schlüssel-Einheit") }
        parts.append("Woche \(link.week)")
        return VStack(alignment: .leading, spacing: 16) {
            cardHead("Heute laut Plan")
            titleRow(icon: GoalPlanSession.icon(kind: link.kind), color: GoalPlanSession.color(kind: link.kind),
                     title: "\(session.template) · \(session.startText)", subtitle: parts.joined(separator: " · "),
                     info: "\(session.template) · \(link.detail)")
            if let recoveryToday, recoveryToday < 50, GoalSchedule.canSwap(session) {
                swapBanner(session, recovery: recoveryToday)
            }
            buttons(primary: Self.startTitle(link.kind)) { start(session) }
            if let next {
                secondPlannedRow(next)
            }
        }
    }

    /// Teil 20: Erholung unter 50 % am Tag einer Schlüssel-Einheit → heute locker, Schlüssel-Einheit morgen.
    private func swapBanner(_ session: WeekPlan.Session, recovery: Double) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkle")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(AppPalette.lilac)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 8) {
                Text("Erholung \(Int(recovery.rounded())) % – heute lieber locker laufen und \(session.template) morgen?")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    if GoalSchedule.swapKeyToTomorrow(session) { Feedback.play(.success) } else { Feedback.play(.error) }
                } label: {
                    Text("Tauschen")
                        .font(AppPalette.font(13.5, .bold))
                        .foregroundStyle(AppPalette.lilac)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(AppPalette.lilac.opacity(0.14), in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(AppPalette.lilac.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(AppPalette.lilac.opacity(0.18), lineWidth: 1))
    }

    private static func startTitle(_ kind: String) -> String {
        switch kind {
        case "interval": return "Intervalle starten"
        case "tempo": return "Tempolauf starten"
        case "test": return "Testlauf starten"
        case "race": return "Ziel-Lauf starten"
        case "strength": return "Training starten"
        default: return "Lauf starten"
        }
    }

    private func secondPlannedRow(_ session: WeekPlan.Session) -> some View {
        Button {
            Feedback.play(.press)
            start(session)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: session.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(session.type.color)
                    .frame(width: 34, height: 34)
                    .background(session.type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Danach · \(session.template)")
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text("\(session.startText) · ca. \(session.durationMin) Min.")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "play.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Self.green)
                    .frame(width: 30, height: 30)
                    .background(Self.green.opacity(0.14), in: Circle())
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private func templatePlannedContent(_ session: WeekPlan.Session) -> some View {
        let planTemplate = template(named: session.template)
        let detail = planTemplate.map { $0.type.isStrength ? "\($0.exerciseNames.count) Übungen" : $0.type.label } ?? session.type.label
        return VStack(alignment: .leading, spacing: 16) {
            cardHead("Heute laut Plan")
            titleRow(icon: session.icon, color: session.type.color, title: "\(session.template) · \(session.startText)",
                     subtitle: "\(detail) · ca. \(session.durationMin) Min.")
            buttons(primary: "\(session.template) starten") { start(session) }
        }
    }

    @ViewBuilder
    private var freeContent: some View {
        if let template = lastTemplate {
            VStack(alignment: .leading, spacing: 16) {
                cardHead("Training starten")
                titleRow(icon: template.type.systemImage, color: template.type.color, title: template.name,
                         subtitle: templateSubtitle(template))
                buttons(primary: "\(template.name) starten") { start(template) }
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                cardHead("Training starten")
                titleRow(icon: "figure.strengthtraining.traditional", color: Self.green, title: "Bereit für heute?",
                         subtitle: "Kraft aus einer Vorlage oder Cardio mit Live-Puls.")
                primaryButton("Training starten") { training.open() }
            }
        }
    }

    private var sickContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            cardHead("Krank · Pause")
            titleRow(icon: PauseType.sick.icon, color: PauseType.sick.color, title: "Erholung geht vor",
                     subtitle: "Heute kein Training geplant – gute Besserung.")
            Button { training.open() } label: {
                Text("Trotzdem trainieren")
                    .font(AppPalette.headline(13, .bold))
                    .pulseHeadline(13)
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
                    .contentShape(Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    private func runningContent(_ running: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Circle().fill(AppPalette.accentRed).frame(width: 8, height: 8)
                PremiumLabel(text: "Läuft gerade", color: AppPalette.accentRed)
                Spacer()
            }
            titleRow(icon: running.type.systemImage, color: running.type.color, title: running.title,
                     subtitle: running.isPaused ? "Pausiert" : "Aufzeichnung läuft")
            Button { training.open() } label: {
                TimelineView(.periodic(from: running.startedAt, by: 1)) { context in
                    Text("Training fortsetzen · \(TrainingMath.clock(running.activeTime(at: context.date)))")
                        .font(AppPalette.headline(14, .bold))
                        .pulseHeadline(14)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(AppPalette.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(AppPalette.fillSuccess, in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    /// Weiß "… starten" und Glas "Anderes" (Training starten, Teil 14).
    private func buttons(primary: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            primaryButton(primary, action: action)
            Button {
                Feedback.play(.press)
                training.open()
            } label: {
                Text("Anderes")
                    .font(AppPalette.headline(13, .bold))
                    .pulseHeadline(13)
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
                    .contentShape(Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.press)
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "play.fill").font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(AppPalette.headline(14, .bold))
                    .pulseHeadline(14)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(AppPalette.onAccent)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(AppPalette.fillSuccess, in: Capsule())
        }
        .buttonStyle(PlayfulPressStyle())
    }

    // MARK: Erkannt

    private func detectedRow(_ candidate: DetectedWorkout, more: Int) -> some View {
        Button { onOpenDetected(candidate) } label: {
            HStack(spacing: 12) {
                Image(systemName: "scope")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Self.green)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Training erkannt · \(Self.dayLabel(candidate.start))")
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(detectedSubtitle(candidate, more: more))
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Circle().fill(AppPalette.accentRed).frame(width: 8, height: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .frame(minHeight: 60)
            .background(Self.green.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Self.green.opacity(0.2), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private func detectedSubtitle(_ candidate: DetectedWorkout, more: Int) -> String {
        let minutes = max(1, Int(candidate.end.timeIntervalSince(candidate.start) / 60))
        var parts = ["\(PremiumFormat.time(candidate.start)) · \(minutes) Min.", candidate.type.label]
        if let place = candidate.placeName { parts[1] = place }
        if more > 0 { parts.append("+\(more) weitere") }
        return parts.joined(separator: " · ")
    }

    // MARK: Woche

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PremiumLabel(text: "Diese Woche")
                Spacer()
                Button("Wochenplan", action: onOpenWeekPlan)
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(Self.green)
                    .frame(minHeight: 32)
                    .buttonStyle(.plain)
            }
            TrainingWeekStrip(store: store, tileHeight: 44, hidesGoalMarks: goalMarksHidden)
        }
        .playfulCard(padding: 18)
    }

    // MARK: Vorlagen

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Vorlagen")
                Spacer()
                if !store.templates.isEmpty {
                    Button(editingTemplates ? "Fertig" : "Bearbeiten") {
                        withAnimation(.premium(0.3)) { editingTemplates.toggle() }
                        Feedback.play(.select)
                    }
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(Self.green)
                    .frame(minHeight: 32)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(store.templates) { template in
                        templateTile(template)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                    newTemplateTile
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
            .padding(.vertical, -12)
        }
    }

    private func templateTile(_ template: WorkoutTemplate) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        return Button {
            guard !editingTemplates else { return }
            start(template)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: template.type.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(template.type.color)
                        .frame(width: 34, height: 34)
                        .background(template.type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Self.green)
                        .frame(width: 30, height: 30)
                        .background(Self.green.opacity(0.14), in: Circle())
                        .opacity(editingTemplates ? 0.3 : 1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(templateSubtitle(template))
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(width: 140, alignment: .leading)
            .background(Color.white.opacity(0.04), in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(PlayfulPressStyle())
        .overlay(alignment: .topLeading) {
            if editingTemplates {
                Button { templatePendingDelete = template } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(AppPalette.textPrimary)
                        .frame(width: 26, height: 26)
                        .background(Color(hex: "#3A3A42"), in: Circle())
                        .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 2))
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
            VStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 20, weight: .medium))
                Text("Neue Vorlage").font(AppPalette.font(13, .semibold))
            }
            .foregroundStyle(AppPalette.textSecondary)
            .frame(width: 140, height: 112)
            .overlay(
                RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private func templateSubtitle(_ template: WorkoutTemplate) -> String {
        let what = template.type.isStrength ? "\(template.exerciseNames.count) Übungen" : template.type.label
        guard let last = template.lastUsedAt else { return what }
        return "\(what) · \(Self.relative(last))"
    }

    // MARK: Zuletzt

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Zuletzt")
                Spacer()
                Button("Alle Workouts") { showingWorkouts = true }
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(Self.green)
                    .frame(minHeight: 32)
                    .buttonStyle(.plain)
                    .cardSource("workouts", in: zoom)
            }
            .padding(.horizontal, 4)
            let rows = recentRows
            if rows.isEmpty {
                Text("Noch keine Workouts – starte oben dein erstes Training.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 66)
                        }
                        Button { detailEntry = row } label: {
                            WorkoutHistoryRow(entry: row)
                        }
                        .buttonStyle(PlayfulPressStyle(scale: 0.99))
                        .cardSource("workout-\(row.id)", in: zoom)
                    }
                }
                .padding(.horizontal, 4)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
            }
        }
    }

    private var developmentRow: some View {
        let weeks = lastFourWeeks
        let total = weeks.reduce(0, +)
        let peak = max(weeks.max() ?? 0, 1)
        return Button { showingDevelopment = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Self.green)
                    .frame(width: 40, height: 40)
                    .background(Self.green.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Trainingsentwicklung")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(total) Einheit\(total == 1 ? "" : "en") · letzte 4 Wochen")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 6)
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { index, count in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(index == weeks.count - 1 ? Self.green : Color.white.opacity(0.14))
                            .frame(width: 8, height: 6 + 24 * CGFloat(count) / CGFloat(peak))
                    }
                }
                .frame(height: 30, alignment: .bottom)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(14)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .cardSource("development", in: zoom)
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

/// Pfirsich-Halo um die neue Ziel-Zeile (1,6 s).
private struct GoalRowHalo: View {
    @State private var faded = false

    var body: some View {
        RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
            .strokeBorder(AppPalette.accentCoral.opacity(faded ? 0 : 0.9), lineWidth: 2)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 1.6)) { faded = true }
            }
    }
}
