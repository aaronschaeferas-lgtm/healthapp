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
        .padding(.horizontal, 16)
        .tourTarget(.nextStrip)
        .task { await refreshDayContext() }
    }

    func handleNextUp(_ action: NextUpState.Action) {
        switch action {
        case .sheet:
            openPlanner()
        case .planDay:
            // Der geführte Ablauf "Tag planen" folgt in Etappe 2 – bis dahin der Planer.
            openPlanner()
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
}
