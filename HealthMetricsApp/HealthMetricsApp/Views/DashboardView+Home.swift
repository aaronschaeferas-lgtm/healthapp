import SwiftUI

// Startseite: Bereiche, Kopfzeile, Routine-Kästen, Unterseiten und Bereichswechsel.
extension DashboardView {
    func selectTab(_ target: RootTab) {
        if target == tab {
            scrollTokens[target, default: 0] += 1
            return
        }
        visitedTabs.insert(target)
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)) { tabRaw = target.rawValue }
    }

    /// In den Planer wechseln (z.B. von der Abend-Karte oder nach dem Check-in) – er zeigt immer die Phase,
    /// die zur Uhrzeit passt (Teil 13).
    func openPlanner() {
        if screen != nil { close() }
        selectTab(.plan)
    }

    var eveningRoutineProgress: (done: Int, total: Int) {
        let state = plannerStore.state(for: plannerPhase.logicalDay)
        let steps = plannerStore.routines.evening
        return (steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count, steps.count)
    }

    // MARK: - Startseite

    /// Startseite im Fokus-Modus (Teil 9): Kopfzeile fest oben, darunter die Bereiche in der eigenen
    /// Reihenfolge (Teil 15), von denen immer einer im Fokus ist (`FocusStackView`). Langes Drücken auf eine
    /// Karte öffnet den Bearbeiten-Modus.
    var homeScroll: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .fadeUp(0)

            FocusStackView(sections: homeSections, resetToken: homeResetToken, jump: homeJump, railTourTarget: .homeRail, onRefresh: pullRefresh)
                .modifier(LayoutEditPress(page: .home))
                // Während des Bearbeitens (auch der Finger, der ihn gerade geöffnet hat) löst nichts aus.
                .disabled(layoutEditing)
                .allowsHitTesting(!layoutEditing)
        }
        .onChange(of: scrollTokens[.today] ?? 0) { _, _ in
            // Tab "Heute" erneut tippen → Bereich 1.
            homeResetToken += 1
        }
        .onPreferenceChange(EveningMoonAnchorKey.self) { frame in
            if frame != .zero { eveningMoonTarget = frame }
        }
        // Abendroutine komplett: Kasten schrumpft weg, kurz ein Toast.
        .onChange(of: eveningRoutineProgress.done) { old, new in
            let total = eveningRoutineProgress.total
            guard isEvening, total > 0, new == total, old < total else { return }
            toast.show("Abendroutine erledigt – gute Nacht")
            Feedback.play(.success)
        }
        .animation(.easeInOut(duration: 0.4), value: showsEveningBox)
        .animation(.easeInOut(duration: 0.4), value: showsMorningBox)
        .animation(.easeInOut(duration: 0.5), value: activePause?.type)
    }

    /// Bereiche in der gespeicherten Reihenfolge (Teil 15). Die Kontext-Karten (Woche planen, Routine-Kästen,
    /// Rückblick, Check-in) hängen immer über dem ersten sichtbaren Bereich.
    var homeSections: [FocusSection] {
        layouts.homeOrder.enumerated().map { index, id -> FocusSection in
            FocusSection(id.title, color: id.color, standalone: id == .tagesform) {
                VStack(alignment: .leading, spacing: 16) {
                    if index == 0 {
                        homeContextCards
                    }
                    homeCard(id)
                }
            }
        }
    }

    @ViewBuilder
    func homeCard(_ id: HomeSectionID) -> some View {
        switch id {
        case .tagesform:
            MetricSummaryCard(
                sleepMetrics: dataStore.today,
                recoveryMetrics: dataStore.todayRecovery,
                strainMetrics: dataStore.todayStrain,
                yesterdaySleep: dataStore.sleepHistory.dropLast().last,
                yesterdayRecovery: dataStore.recoveryHistory.dropLast().last,
                yesterdayStrain: dataStore.strainHistory.dropLast().last,
                stressToday: dataStore.todayStress,
                briefingRecentRecovery: Array(dataStore.recoveryHistory.suffix(7)),
                briefingRecentStrain: Array(dataStore.strainHistory.suffix(7)),
                checkIn: checkInStore.todayEntry,
                briefingStore: fitnessBriefingStore,
                apiKeySettings: apiKeySettings,
                onOpen: openScreen,
                pauseLine: activePause.flatMap { PauseText.headline(recovery: dataStore.todayRecovery?.recoveryScore, pause: $0) }
            )
        case .ziele:
            if let pause = activePause, pause.type != .weekend, pause.effects.trainingGoal || pause.effects.calorieGoal {
                // Teil 19: "Heute · ohne Ziele" – nur Werte, keine Fortschrittsbalken.
                PauseTodayCard(
                    pause: pause,
                    strainHistory: dataStore.strainHistory,
                    recoveryHistory: dataStore.recoveryHistory,
                    training: trainingStore,
                    onOpenNutrition: { openScreen(.nutrition) }
                )
            } else {
                goalsCard
            }
        case .vital:
            VitalzeichenCard(recoveryHistory: dataStore.recoveryHistory)
        case .training:
            TrainingAvatarCard(
                store: trainingStore,
                goalsStore: fitnessGoalsStore,
                strainHistory: dataStore.strainHistory,
                recoveryHistory: dataStore.recoveryHistory,
                maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate()
            )
        case .ayriage:
            HomeAgeCard(dataStore: dataStore, strengthDates: strengthDates, onOpen: { selectTab(.age) })
        case .deintag:
            HomeDayCard(
                planner: plannerStore,
                calendar: calendarService,
                weather: weatherService,
                phase: plannerPhase,
                sleepPlan: sleepPlan,
                now: now,
                trainingNames: trainingStore.templates.map(\.name),
                onOpen: openPlanner
            )
        }
    }

    var goalsCard: some View {
        TrendCard(
            recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory,
            userProfile: dataStore.userProfile,
            goalsStore: fitnessGoalsStore,
            onSaveWeight: { kg in await viewModel.saveWeight(kg) },
            onOpenNutrition: { openScreen(.nutrition) }
        )
    }

    /// Sonntagsablauf: aus dem Wochenrückblick direkt in die Wochenplanung.
    func planWeekAfterReview() {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openWeekPlan() }
    }

    /// Zeile "Morgen-Tour starten": heute noch nicht gesehen (Krank-Pause: keine Tour).
    var showsTourHint: Bool {
        guard tourDate != CheckInDay.key(now), launch == .idle else { return false }
        if let pause = activePause, pause.type == .sick, pause.effects.tour { return false }
        return true
    }

    /// Krafttrainings-Tage (AyriAge-Faktor).
    var strengthDates: [Date] {
        workoutRows.filter { $0.type == .kraft }.map(\.date)
    }

    /// Kontext-Karten über dem ersten sichtbaren Bereich (Woche planen, Tour-Zeile, Routine, Wochenrückblick,
    /// Check-in) – egal, welcher Bereich das ist.
    @ViewBuilder
    var homeContextCards: some View {
        // Teil 19: Pausen-Band ganz oben, vor allen anderen Kontext-Karten.
        if let pause = activePause {
            PauseBand(
                pause: pause,
                now: now,
                onOpen: { openPauseDetails(pause) },
                onEnd: { withAnimation(PremiumMotion.ease(0.6)) { endPause(pause) } }
            )
            .transition(.opacity)
        }

        // Teil 18: rückwirkend erkannte Trainings (gestapelt).
        let detected = detection.openCandidates
        if !detected.isEmpty {
            DetectedWorkoutStack(
                candidates: detected,
                onAccept: { candidate, type in detectedSheet = DetectedSheetRequest(candidate: candidate, type: type) },
                onReject: { candidate in
                    TrainingDetectionStore.shared.reject(candidate)
                    toast.show("Gemerkt – so etwas schlage ich nicht mehr vor.")
                }
            )
            .transition(.opacity)
        }

        // Wochenplanung: sonntags ab 17 Uhr bis Montag 12 Uhr, solange die Woche nicht geplant ist. Steht der
        // Wochenrückblick noch aus, kommt erst er (mit "Nächste Woche planen" am Ende) – eine Karte statt zwei.
        if !showsReviewHint, let weekStart = weekPlans.needsPlanning(now: now) {
            WeekPlanCard(
                weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart),
                subtitle: weekPlanSubtitle,
                action: openWeekPlan
            )
            .transition(.opacity)
            .task(id: weekStart) {
                nextWeekEventCount = await calendarService.busyDays(weekStart: weekStart, requestAccess: false)
                    .map { days in days.reduce(0) { $0 + $1.slots.count + $1.allDayTitles.count } }
            }
        }

        // Tour heute noch nicht gesehen (z.B. erst nach 14 Uhr geöffnet): manuell starten.
        if showsTourHint {
            TourHintRow(action: startTourManually)
        }

        if showsEveningBox {
            RoutineBox(
                kind: .evening,
                done: eveningRoutineProgress.done,
                total: eveningRoutineProgress.total,
                time: sleepPlan.bedtime,
                now: now,
                action: { openPlanner() }
            )
            .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 0.9, anchor: .top))))
        }

        if showsMorningBox {
            let morning = morningRoutineProgress
            RoutineBox(
                kind: .morning,
                done: morning.done,
                total: morning.total,
                time: morning.departure,
                now: now,
                action: { openPlanner() }
            )
            .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 0.9, anchor: .top))))
        }

        if showsReviewHint {
            WeeklyReviewHintCard(
                weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now)),
                subtitle: makeReview().headline.trimmingCharacters(in: CharacterSet(charactersIn: ".")),
                action: { openScreen(.review) }
            )
            .cardFrame("today/screen-review")
        }

        // Die Tour enthält die Check-in-Fragen – steht ihre Zeile da, kein zweiter Hinweis.
        if !isEvening && !showsTourHint && checkInStore.showsBanner(now: now) && screen != .checkIn {
            CheckInBanner { openScreen(.checkIn) }
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
    }

    // MARK: - Seiten anpassen (Teil 15)

    /// Langes Drücken öffnet den Bearbeiten-Modus nur auf einer ruhigen Seite (Startseite, AyriAge, Planer).
    var canEditLayout: Bool {
        screen == nil && onboarding == nil && launch == .idle && !layoutEditing
            && weekPlanModel == nil && !showingSettings && homeRevealed && !ageRevealActive
    }

    func openLayoutEditor(_ page: LayoutPage) {
        guard !layoutEditing else { return }
        layoutEditNumber = page == .home || page == .age
            ? HomeAgeCard.bodyAgeText(dataStore: dataStore, strengthDates: strengthDates) : nil
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.6)) {
            editingLayout = page
        }
    }

    /// Speichern, die Seite wird wieder scharf, danach steht ihr erster Bereich im Fokus.
    func closeLayoutEditor(_ order: [String]) {
        guard let page = editingLayout else { return }
        layouts.save(page, order)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.55)) {
            editingLayout = nil
        }
        switch page {
        case .home: homeResetToken += 1
        case .age: scrollTokens[.age, default: 0] += 1
        case .planMorning, .planDay, .planEvening: scrollTokens[.plan, default: 0] += 1
        }
    }

    /// Einstellungen → "Startseite/AyriAge/Planer anpassen": zur Seite wechseln, dann bearbeiten.
    func customizeFromSettings(_ page: LayoutPage) {
        closeSettings()
        if screen != nil { close() }
        let target: RootTab = switch page {
        case .home: .today
        case .age: .age
        case .planMorning, .planDay, .planEvening: .plan
        }
        if tab != target { selectTab(target) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openLayoutEditor(page) }
    }

    var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dateText)
                    .font(AppPalette.font(13, .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(greeting)
                    .font(AppPalette.font(30, .bold))
                    .tracking(-0.75)
                    .foregroundStyle(AppPalette.textPrimary)
            }
            // Langes Drücken auf die Begrüßung → Wochenrückblick, Morgen-Tour (jederzeit) und "Pause einlegen" (Teil 19).
            .contentShape(Rectangle())
            .contextMenu {
                Button { openScreen(.review) } label: { Label("Wochenrückblick", systemImage: "calendar.badge.clock") }
                Button { startTourManually() } label: { Label("Morgen-Tour", systemImage: "sun.max") }
                Divider()
                Button { openPauseSheet() } label: { Label("Pause einlegen", systemImage: "pause.circle") }
                Button { openPauseSheet(PauseSheetRequest(type: .sick)) } label: { Label("Ich bin krank", systemImage: "thermometer.medium") }
                Button { openPauseSheet(PauseSheetRequest(type: .weekend)) } label: { Label("Wochenend-Modus", systemImage: "sofa") }
            }

            Spacer()

            HStack(spacing: 10) {
                // Teil 12: Frag AyriAI links neben den Einstellungen.
                AskAyriButton()

                IconCircleButton(systemImage: "slider.horizontal.3", accessibilityLabel: "Einstellungen") {
                    openSettings(nil)
                }
                .tourTarget(.settingsButton)

                // Rotation läuft imperativ über withAnimation (repeatForever), solange neu geladen wird.
                IconCircleButton(systemImage: "arrow.clockwise", accessibilityLabel: "Aktualisieren", rotation: isRefreshing ? 360 : 0) {
                    guard !isRefreshing else { return }
                    withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) {
                        isRefreshing = true
                    }
                    Task {
                        await viewModel.refresh()
                        await rescheduleReminderIfNeeded()
                        withAnimation(.default) {
                            isRefreshing = false
                        }
                    }
                }
            }
        }
        .padding(.top, 12)
    }

    /// Teil 12: Zug nach unten auf dem ersten Bereich (Startseite, AyriAge, Planer).
    func pullRefresh() async {
        pullRefreshing = true
        await viewModel.refresh()
        await rescheduleReminderIfNeeded()
        if tab == .plan {
            await calendarService.refresh(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refresh()
        }
        pullRefreshing = false
    }

    // MARK: - Unterseiten

    /// Öffnet eine Unterseite (Teil 12): Die angetippte Karte wächst zur Seite – auch bei den drei Bögen der
    /// Tagesform, wie überall sonst. Ohne bekannte Ausgangskarte (und für den Check-in als Blatt) fährt die
    /// Seite wie bisher von unten ein.
    func openScreen(_ target: PremiumScreen) {
        if target == .review {
            preferences.reviewSeenWeek = WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
        }
        screenEdgeProgress = 0
        let frames = CardFrames.shared
        // Ausgangselemente melden sich je Bereich an ("today/…", "plan/…") – ausgeblendete Bereiche zählen nicht.
        let prefix = tab.rawValue + "/"
        let source = target == .checkIn || reduceMotion ? nil : frames.visibleFrame(prefix + "screen-" + target.id, in: frames.screen)
        screenSource = source

        let animation: Animation = reduceMotion ? .easeInOut(duration: 0.15) : (source == nil ? PremiumMotion.push : CardMotion.open)
        withAnimation(animation) { screen = target }
    }

    /// Übergang der Unterseiten-Ebene: Karte wird Seite, mit "Bewegung reduzieren" nur Überblenden, sonst von unten.
    var screenTransition: AnyTransition {
        if reduceMotion { return .opacity }
        guard let source = screenSource else { return .move(edge: .bottom) }
        return .cardReveal(from: source)
    }

    /// Startseite tritt zurück (Karte: 92 %, sonst wie bisher 96 %) und kommt beim Wischen vom linken Rand
    /// wieder hervor.
    var rootRecede: (scale: CGFloat, opacity: Double) {
        let p = screenEdgeProgress
        if screenSource != nil {
            return (0.92 + 0.08 * p, Double(p))
        }
        return (0.96 + 0.04 * p, 0.6 + 0.4 * Double(p))
    }

    func close() {
        let animation: Animation = reduceMotion ? .easeInOut(duration: 0.15) : (screenSource != nil ? CardMotion.close : PremiumMotion.pop)
        withAnimation(animation) {
            screen = nil
            screenEdgeProgress = 0
        }
    }

    @ViewBuilder
    func premiumScreen(_ target: PremiumScreen) -> some View {
        switch target {
        case .sleep:
            SleepDetailScreen(dataStore: dataStore, onClose: close)
        case .recovery:
            RecoveryDetailScreen(dataStore: dataStore, checkIns: checkInStore, onClose: close)
        case .strain:
            StrainDetailScreen(dataStore: dataStore, onClose: close)
        case .stress:
            StressDetailScreen(dataStore: dataStore, onClose: close)
        case .review:
            WeeklyReviewScreen(
                review: makeReview(),
                preferences: preferences,
                onSetFocus: setWeekFocus,
                onClose: close,
                journalDays: journalDaysInReviewWeek,
                onPlanWeek: weekPlans.needsPlanning(now: now) == nil ? nil : planWeekAfterReview
            )
        case .checkIn:
            CheckInFlowView(store: checkInStore, onClose: close)
        case .journal:
            JournalScreen(
                planner: plannerStore, dataStore: dataStore, tagSource: journalTags,
                onOpenEntry: { key in withAnimation(PremiumMotion.push) { screen = .journalEntry(key) } },
                onClose: close
            )
        case .journalEntry(let key):
            JournalEntryScreen(
                planner: plannerStore, dataStore: dataStore, dayKey: key, tagSource: journalTags,
                onClose: { withAnimation(PremiumMotion.pop) { screen = .journal } }
            )
        case .routines:
            RoutinesScreen(
                planner: plannerStore, preferences: preferences, windDown: sleepPlan.windDown,
                onToggleEveningReminder: setReminder, onToast: { toast.show($0) }, onClose: close
            )
        case .nutrition, .nutritionGoals, .nutritionTrends:
            // Ein Zweig für alle drei: "Ernährung" bleibt darunter bestehen (Tag, Scrollposition), Trends und
            // Ziele schieben sich von rechts darüber.
            nutritionFlow(target)
        }
    }

    /// Ernährung mit den Unterseiten Trends/Ziele als Push-Übergang (rein von rechts, die Seite darunter
    /// rückt leicht nach links und dunkelt ab; zurück umgekehrt).
    @ViewBuilder
    func nutritionFlow(_ target: PremiumScreen) -> some View {
        let subpage = target != .nutrition
        ZStack {
            NutritionView(
                store: NutritionStore.shared,
                goals: NutritionGoals.shared,
                profile: dataStore.userProfile,
                weightKg: dataStore.recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
                strainHistory: dataStore.strainHistory,
                training: PlannerDayContext(date: now, events: calendarService.today, weather: nil, routines: plannerStore.routines).training,
                onOpenTrends: { openNutritionSubpage(.nutritionTrends) },
                onOpenGoals: { openNutritionSubpage(.nutritionGoals) },
                onClose: close
            )
            .onAppear(perform: refreshNutritionGoals)
            .offset(x: subpage && !reduceMotion ? -90 : 0)
            .scaleEffect(subpage && !reduceMotion ? 0.97 : 1)
            .overlay(Color.black.opacity(subpage ? 0.45 : 0).ignoresSafeArea().allowsHitTesting(false))
            .allowsHitTesting(!subpage)
            .accessibilityHidden(subpage)

            if target == .nutritionGoals {
                NutritionGoalsView(
                    goals: NutritionGoals.shared, store: NutritionStore.shared, targetWeightKg: fitnessGoalsStore.targetWeightKg,
                    onClose: closeNutritionSubpage
                )
                .transition(nutritionSubpageTransition)
                .zIndex(1)
            }
            if target == .nutritionTrends {
                NutritionTrendsView(
                    store: NutritionStore.shared, goals: NutritionGoals.shared, recoveryHistory: dataStore.recoveryHistory,
                    onClose: closeNutritionSubpage
                )
                .transition(nutritionSubpageTransition)
                .zIndex(1)
            }
        }
    }

    var nutritionSubpageTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing)
    }

    func openNutritionSubpage(_ target: PremiumScreen) {
        Feedback.play(.press)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : PremiumMotion.push) { screen = target }
    }

    func closeNutritionSubpage() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : PremiumMotion.pop) {
            screenEdgeProgress = 0
            screen = .nutrition
        }
    }

    /// Wischen vom linken Rand: auf Trends/Ziele zurück zu "Ernährung", sonst Ebene schließen.
    func dismissScreen() {
        switch screen {
        case .nutritionGoals?, .nutritionTrends?: closeNutritionSubpage()
        default: close()
        }
    }

    /// Teil 18: "Weiter zum Abschluss" – Karte erledigt, dann der Abschluss aus Teil 14.
    func continueDetected(_ candidate: DetectedWorkout, workout: ActiveWorkout) {
        TrainingDetectionStore.shared.accept(candidate, as: workout.type)
        detectedSheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            ActiveWorkoutController.shared.presentDetected(workout)
        }
    }

    /// Teil 16: Ernährungsziele mit aktuellen Daten neu berechnen (Start, Ernährung geöffnet).
    func refreshNutritionGoals() {
        NutritionGoals.shared.update(NutritionInputs(
            profile: dataStore.userProfile,
            recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory,
            trainings: trainingStore.history,
            targetWeightKg: fitnessGoalsStore.targetWeightKg
        ))
    }
}
