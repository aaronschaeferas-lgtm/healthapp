import SwiftUI

// App-Tour (Teil 11) und Einstellungen: Ebenen über der Oberfläche und ihre Abläufe.
extension DashboardView {
    // MARK: - App-Tour & Einstellungen (Teil 11)

    @ViewBuilder
    func onboardingLayer(_ anchors: [TourTarget: Anchor<CGRect>]) -> some View {
        if let onboarding {
            GeometryReader { safe in
                GeometryReader { full in
                    OnboardingOverlay(
                        stage: onboarding,
                        targets: anchors.mapValues { full[$0] },
                        safeArea: safe.safeAreaInsets,
                        setup: OnboardingSetupState(goals: goalsSet, sleep: sleepSet, calendar: calendarService.access == .granted),
                        onStartTour: { goToStation(0) },
                        onSkip: skipOnboarding,
                        onNext: nextStation,
                        onBack: previousStation,
                        onEndTour: { setOnboarding(.ready) },
                        onFinish: finishOnboarding,
                        onOpenSetting: { section in openSettings(section) }
                    )
                }
                .ignoresSafeArea()
            }
            .transition(.opacity)
        }
    }

    @ViewBuilder
    var settingsLayer: some View {
        if showingSettings {
            AppSettingsView(
                focus: settingsFocus,
                goalsStore: fitnessGoalsStore,
                apiKeySettings: apiKeySettings,
                googleHealthAuth: googleHealthAuth,
                planner: plannerStore,
                preferences: preferences,
                calendar: calendarService,
                typicalWakeMinutes: SleepPlan.typicalWakeMinutes(sleepHistory: dataStore.sleepHistory),
                onSetWindDownReminder: setReminder,
                onRemindersChanged: rescheduleAllReminders,
                onProfileChanged: { viewModel.applySettingsToProfile() },
                onStartTour: startTourFromSettings,
                plannerLayout: LayoutPage.planner(plannerPhase.phase),
                onCustomize: customizeFromSettings,
                onPause: { openPauseSheet($0) },
                onClose: closeSettings
            )
            .transition(.move(edge: .bottom))
        }
    }

    func setOnboarding(_ stage: OnboardingStage?) {
        withAnimation(.easeOut(duration: 0.35)) { onboarding = stage }
    }

    /// Station öffnen: Startseite sichtbar, die Tagesform-Stationen scrollen zur Tagesform (wo auch immer sie in
    /// der eigenen Reihenfolge steht), die Bereichs-Station springt kurz zum nächsten Bereich und zurück, die
    /// AyriAge-Station zum AyriAge-Bereich; danach die Tabs und (Teil 22) die Leiste "Als Nächstes".
    func goToStation(_ index: Int) {
        if tab != .today { tabRaw = RootTab.today.rawValue }
        if screen != nil { withAnimation(PremiumMotion.pop) { screen = nil } }
        closePlannerSheet()
        if layoutEditing { withAnimation(.easeOut(duration: 0.2)) { editingLayout = nil } }
        let order = layouts.homeOrder
        let home = order.firstIndex(of: .tagesform) ?? 0
        let target = TourStation.all.indices.contains(index) ? TourStation.all[index].target : nil
        if target == .tagesformHead || target == .tagesformGauges {
            if home == 0 { homeResetToken += 1 } else { homeJump.go(to: home) }
        }
        // Teil 21: Station 5 zeigt den AyriAge-Bereich der Startseite (falls eingeblendet).
        if TourStation.all.indices.contains(index), TourStation.all[index].target == .ageSection,
           let age = order.firstIndex(of: .ayriage) {
            if age == 0 { homeResetToken += 1 } else { homeJump.go(to: age) }
        }
        setOnboarding(.station(index))
        guard target == .homeRail, order.count > 1 else { return }
        let other = home + 1 < order.count ? home + 1 : home - 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            guard onboarding == .station(index) else { return }
            homeJump.go(to: other)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                guard onboarding == .station(index) else { return }
                homeJump.go(to: home)
            }
        }
    }

    func nextStation() {
        guard case .station(let index) = onboarding else { return }
        if index + 1 < TourStation.all.count {
            goToStation(index + 1)
        } else {
            setOnboarding(.ready)
        }
    }

    func previousStation() {
        guard case .station(let index) = onboarding else { return }
        goToStation(max(0, index - 1))
    }

    func skipOnboarding() {
        setOnboarding(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            toast.show("Die Tour findest du jederzeit in den Einstellungen")
        }
    }

    /// "Los geht's": Schleier weg, die Startseite baut sich mit der gewohnten Staffelung neu auf.
    func finishOnboarding() {
        setOnboarding(nil)
        homeResetToken += 1
        homeRevealed = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { homeRevealed = true }
    }

    func openSettings(_ section: AppSettingsView.Section?) {
        settingsFocus = section
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) { showingSettings = true }
    }

    func closeSettings() {
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) { showingSettings = false }
    }

    /// "App-Tour ansehen": Einstellungen schließen, Tour ab Station 1.
    func startTourFromSettings() {
        closeSettings()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { goToStation(0) }
    }

    func rescheduleAllReminders() {
        Task {
            await PlannerReminders.reschedule(routines: plannerStore.routines, windDown: sleepPlan.windDown)
            await rescheduleReminderIfNeeded()
        }
    }

    /// Teil 19: Nach Änderungen an Pausen alle Erinnerungen neu planen, die eine Pause dämpft (Los-Check,
    /// Abendroutine, Runterfahren, Trainings der laufenden und kommenden Woche, Sonntags-Planung).
    func reschedulePauseDependentReminders() {
        rescheduleAllReminders()
        let thisWeek = WeekPlan.weekStart(of: now)
        let plans = [thisWeek, Calendar.current.date(byAdding: .day, value: 7, to: thisWeek)]
            .compactMap { $0 }
            .compactMap { weekPlans.plan(weekStart: $0) }
            .filter { $0.adoptedAt != nil && $0.reminds }
        let sundayPrompt = UserDefaults.standard.object(forKey: AppSettings.weekPlanReminderKey) as? Bool ?? true
        Task {
            await WeekPlanReminders.schedule(plans)
            await WeekPlanReminders.scheduleSundayPrompt(enabled: sundayPrompt, requestPermission: false)
        }
    }

    /// "Pause einlegen" öffnen (Startseite, Einstellungen, Band).
    func openPauseSheet(_ request: PauseSheetRequest = PauseSheetRequest()) {
        Feedback.play(.press)
        pauseSheet = request
    }

    /// Antippen des Bands: laufende Pause bearbeiten bzw. Wochenend-Modus.
    func openPauseDetails(_ pause: ActivePause) {
        if let id = pause.pauseID, let stored = pauseStore.pause(id) {
            openPauseSheet(PauseSheetRequest(type: stored.type, editing: stored))
        } else {
            openPauseSheet(PauseSheetRequest(type: .weekend))
        }
    }

    /// "Beenden" auf dem Band.
    func endPause(_ pause: ActivePause) {
        if let id = pause.pauseID {
            pauseStore.end(id)
        } else if let end = pause.end {
            pauseStore.skipWeekend(until: end)
        }
        Feedback.play(.success)
        toast.show(pause.type == .sick ? "Schön, dass du wieder fit bist." : "\(pause.title) beendet – willkommen zurück.")
    }
}
