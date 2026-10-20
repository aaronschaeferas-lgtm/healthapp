import SwiftUI

// Der Planer begleitet durch den Tag – Leiste "Als Nächstes" auf Heute, Planer als Tab „Tag“ (Vela),
// Abend-Intro auf Abruf.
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
        return NextUpStrip(state: state, pauseColor: activePause?.type.color ?? VelaColor.accentRecovery) {
            handleNextUp(state.action)
        }
        .padding(.horizontal, 20)
        .tourTarget(.nowSlot)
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

    // MARK: - Planer (Tab „Tag“)

    /// Öffnet den Tab „Tag“ (Leiste, Mitteilungen, Routine-Kästen, „Dein Tag“, Morgen-Tour …). Er zeigt immer die
    /// Phase, die zur Uhrzeit passt (Teil 13).
    func openPlanner() {
        if screen != nil { close() }
        if tab != .day { selectTab(.day) }
    }

    /// "Tag abschließen" (Leiste, Aktion im Planer): das Abend-Intro auf Abruf.
    func startEveningIntro() {
        dataLoaded = true
        withAnimation(.easeOut(duration: 0.3)) { launch = .evening }
    }

    // MARK: - Tag planen

    /// Öffnet "Tag planen" (Leiste, Ende der Morgen-Tour, "Neu planen" ab Schritt 2). Nach "Später" geht es am
    /// gemerkten Schritt weiter.
    func openDayPlan(step: Int? = nil) {
        if screen != nil { close() }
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
        withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.sheet) { dayPlanModel = model }
    }

    func closeDayPlan() {
        withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.standard(VelaMotion.slow)) { dayPlanModel = nil }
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
