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

    /// Vela: Inhalt des Einstellungen-Sheets (aus dem Profil-Knopf).
    var settingsContent: some View {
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
            onCustomize: customizeFromSettings,
            // Sheets werden nie gestapelt: erst die Einstellungen schließen, dann „Pause einlegen“.
            onPause: { request in
                closeSettings()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openPauseSheet(request) }
            },
            onClose: closeSettings
        )
    }

    func setOnboarding(_ stage: OnboardingStage?) {
        withAnimation(.easeOut(duration: 0.35)) { onboarding = stage }
    }

    /// Station öffnen (Vela): Heute sichtbar, Unterseiten und Bearbeiten geschlossen. Die Stationen zeigen den
    /// Fokus und den Jetzt-Slot auf Heute, die fünf Tabs und die globalen Knöpfe im Header.
    /// Station ohne Ziel auf dem Schirm (heute keine Einheit → kein „Was jetzt dran ist“).
    func stationAvailable(_ index: Int) -> Bool {
        guard TourStation.all.indices.contains(index) else { return false }
        return TourStation.all[index].target != .nowSlot || todaySessionCard != nil
    }

    func goToStation(_ index: Int) {
        if tab != .home { tabRaw = RootTab.home.rawValue }
        closeAllScreens()
        if layoutEditing { withAnimation(.easeOut(duration: 0.2)) { editingLayout = nil } }
        if TourStation.all.indices.contains(index), TourStation.all[index].target == .todayFocus {
            homeResetToken += 1
        }
        setOnboarding(.station(index))
    }

    func nextStation() {
        guard case .station(let index) = onboarding else { return }
        var next = index + 1
        while next < TourStation.all.count && !stationAvailable(next) { next += 1 }
        if next < TourStation.all.count {
            goToStation(next)
        } else {
            setOnboarding(.ready)
        }
    }

    func previousStation() {
        guard case .station(let index) = onboarding else { return }
        var previous = index - 1
        while previous > 0 && !stationAvailable(previous) { previous -= 1 }
        goToStation(max(0, previous))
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
        withAnimation(VelaMotion.standard(VelaMotion.slow)) { showingSettings = true }
    }

    func closeSettings() {
        withAnimation(VelaMotion.standard(VelaMotion.slow)) { showingSettings = false }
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
