import SwiftUI

// Teil 22: Der Planer begleitet durch den Tag – Leiste "Als Nächstes" auf Heute, Planer als Sheet über Heute,
// Abend-Intro auf Abruf. Kein eigener Tab mehr.
extension DashboardView {
    // MARK: - Leiste "Als Nächstes"

    var nextUpState: NextUpState {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        return NextUpState.make(
            now: now,
            phase: plannerPhase,
            pause: activePause,
            dayState: plannerStore.state(for: plannerPhase.logicalDay),
            todayState: plannerStore.state(for: now),
            context: PlannerDayContext(date: now, events: calendarService.today, weather: weatherService.today, routines: plannerStore.routines),
            tomorrow: PlannerDayContext(date: tomorrow, events: calendarService.tomorrow, weather: nil, routines: plannerStore.routines),
            sleepPlan: sleepPlan,
            planned: dayPlans.plan(for: now).planned
        )
    }

    /// Fest unter der Begrüßung (scrollt nicht mit).
    var nextUpStrip: some View {
        let state = nextUpState
        return NextUpStrip(state: state, pauseColor: activePause?.type.color ?? AppPalette.accentBlue) {
            handleNextUp(state.action)
        }
        .padding(.horizontal, 20)
        .tourTarget(.nextStrip)
        .task { await refreshDayContext() }
    }

    func handleNextUp(_ action: NextUpState.Action) {
        switch action {
        case .sheet:
            openPlanner()
        case .planDay:
            openDayPlan()
        case .closeDay:
            startEveningIntro()
        case .pause:
            if let pause = activePause { openPauseDetails(pause) }
        }
    }

    /// Termine und Wetter für Leiste und "Dein Tag" – nur mit schon erteilten Freigaben (Heute fragt nicht).
    func refreshDayContext() async {
        await calendarService.refreshIfAuthorized(trainingNames: trainingStore.templates.map(\.name))
        await weatherService.refreshIfAuthorized()
    }

    // MARK: - Planer als Sheet

    var plannerSheetAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.6)
    }

    /// Öffnet Heute mit dem Planer-Sheet (Leiste, Mitteilungen, Routine-Kästen, "Dein Tag", Morgen-Tour …).
    /// Er zeigt immer die Phase, die zur Uhrzeit passt (Teil 13).
    func openPlanner() {
        if screen != nil { close() }
        if tab != .today { selectTab(.today) }
        plannerSheetDetent = .large
        guard !plannerSheetOpen else { return }
        withAnimation(plannerSheetAnimation) { plannerSheetOpen = true }
    }

    func closePlannerSheet() {
        guard plannerSheetOpen else { return }
        withAnimation(plannerSheetAnimation) { plannerSheetOpen = false }
    }

    /// "Tag abschließen" (Leiste, Aktion im Sheet): das Abend-Intro auf Abruf.
    func startEveningIntro() {
        closePlannerSheet()
        dataLoaded = true
        withAnimation(.easeOut(duration: 0.3)) { launch = .evening }
    }

    /// Heute tritt hinter dem Sheet zurück (93 %, runde Ecken, abgedunkelt).
    var plannerRecedeClip: RecedeClip {
        let insets = RecedeClip.windowInsets
        return RecedeClip(radius: plannerSheetOpen ? 30 : 0, top: insets.top, bottom: insets.bottom)
    }

    @ViewBuilder
    var plannerSheetLayer: some View {
        if plannerSheetOpen {
            PlannerSheetLayer(
                detent: $plannerSheetDetent,
                now: now,
                phase: plannerPhase,
                // Tag schon geplant → "Neu planen" startet "Tag planen" ab Schritt 2.
                onReplan: dayPlans.plan(for: now).planned ? { openDayPlan(step: 2) } : nil,
                onClose: closePlannerSheet
            ) {
                PlannerView(
                    planner: plannerStore,
                    calendar: calendarService,
                    weather: weatherService,
                    dataStore: dataStore,
                    preferences: preferences,
                    trainingNames: trainingStore.templates.map(\.name),
                    scrollToTopToken: plannerResetToken,
                    onToast: { toast.show($0) },
                    onOpen: openScreen,
                    onToggleReminder: setReminder,
                    onRefresh: pullRefresh,
                    onOpenSleepSettings: { openSettings(.sleep) },
                    onPlanWeek: openWeekPlan,
                    weekPlanSubtitle: weekPlanSubtitle,
                    showsHeader: false,
                    onCloseDay: startEveningIntro
                )
                // Langes Drücken → Bereiche der Phase anpassen; "Geführt beantworten" → Tagesrückblick.
                .environment(\.layoutEditRequest, canEditLayout ? openLayoutEditor : nil)
                .environment(\.dayReviewRequest, { day, origin in openDayReview(day: day, origin: origin) })
            }
            .transition(.move(edge: .bottom))
            .allowsHitTesting(screen == nil && !layoutEditing)
        }
    }

    // MARK: - Tag planen

    /// Öffnet "Tag planen" (Leiste, Ende der Morgen-Tour, "Neu planen" ab Schritt 2). Nach "Später" geht es am
    /// gemerkten Schritt weiter.
    func openDayPlan(step: Int? = nil) {
        closePlannerSheet()
        if screen != nil { close() }
        if tab != .today { selectTab(.today) }
        guard dayPlanModel == nil else { return }
        let calendar = Calendar.current
        let night = dataStore.today.flatMap { calendar.isDateInToday($0.date) ? $0 : nil }
        let recovery = dataStore.todayRecovery.flatMap { calendar.isDateInToday($0.date) ? $0.recoveryScore : nil }
        let scores = [night?.sleepPerformanceScore, recovery].compactMap { $0 }
        let plannedWake = calendar.date(byAdding: .day, value: -1, to: sleepPlan.wake) ?? sleepPlan.wake
        let inputs = DayPlanFlowModel.Inputs(
            now: now,
            wake: night?.wakeTime ?? plannedWake,
            bed: sleepPlan.bedtime,
            recovery: recovery,
            asleep: night?.timeAsleep,
            dayForm: scores.isEmpty ? nil : Int((scores.reduce(0, +) / Double(scores.count)).rounded()),
            weather: weatherService.today
        )
        let model = DayPlanFlowModel(
            inputs: inputs, planner: plannerStore, calendar: calendarService,
            trainingNames: trainingStore.templates.map(\.name), startStep: step
        )
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.45)) { dayPlanModel = model }
    }

    func closeDayPlan() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.4)) { dayPlanModel = nil }
        homeResetToken += 1
    }

    @ViewBuilder
    var dayPlanLayer: some View {
        if let dayPlanModel {
            DayPlanFlowView(
                model: dayPlanModel,
                onLater: closeDayPlan,
                onFinish: {
                    Feedback.play(.success)
                    closeDayPlan()
                }
            )
            .transition(.opacity)
        }
    }
}
