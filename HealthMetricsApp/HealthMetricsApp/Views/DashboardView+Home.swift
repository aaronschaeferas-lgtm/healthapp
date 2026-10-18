import SwiftUI

// Startseite: Bereiche, Kopfzeile, Routine-Kästen, Unterseiten und Bereichswechsel.
extension DashboardView {
    /// Teil 21: Wechsel mit gleitender Markierung (350 ms), Inhalt blendet mit leichtem Zoom über, Haptik
    /// `selection`. Erneutes Tippen auf den aktiven Tab → nach oben bzw. erster Bereich im Fokus.
    func selectTab(_ target: RootTab) {
        // Teil 22: Das Planer-Sheet gehört zu Heute.
        if target != .today { closePlannerSheet() }
        if target == tab {
            scrollTokens[target, default: 0] += 1
            return
        }
        visitedTabs.insert(target)
        // Ernährungsziele mit aktuellen Daten (Trainingstag, Verbrauch) – wie früher beim Öffnen der Seite.
        if target == .nutrition { refreshNutritionGoals() }
        Feedback.play(.select)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.35)) {
            tabRaw = target.rawValue
        }
    }

    /// Ernährung ist ein Tab (Teil 21) – Verweise wechseln dorthin statt eine Unterseite zu öffnen.
    func openNutritionTab() {
        if screen != nil { close() }
        selectTab(.nutrition)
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
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
                .fadeUp(0)

            // Teil 22: Leiste "Als Nächstes" – fest unter der Begrüßung, die Bereiche rücken darunter.
            nextUpStrip
                .padding(.bottom, 10)
                .fadeUp(1)

            // Pulse: eine durchgehende Scroll-Seite statt der Fokus-Spur.
            PulseSectionScroll(sections: homeSections, resetToken: homeResetToken, jump: homeJump, labelTourTarget: .homeRail, showsLabels: false, onRefresh: pullRefresh)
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
        .animation(.easeInOut(duration: 0.5), value: activePause?.type)
    }

    /// Bereiche in der gespeicherten Reihenfolge (Teil 15). Die Kontext-Karten (Woche planen, Routine-Kästen,
    /// Rückblick, Check-in) hängen immer über dem ersten sichtbaren Bereich.
    var homeSections: [FocusSection] {
        // Teil 20: "Mein Ziel" nur mit aktivem Ziel.
        let filtered = layouts.homeOrder.filter { $0 != .ziel || !goalStore.active.isEmpty }
        let order = filtered.isEmpty ? [HomeSectionID.tagesform] : filtered
        return order.enumerated().map { index, id -> FocusSection in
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
                    onOpenNutrition: openNutritionTab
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
                maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate(),
                onOpenTraining: { selectTab(.training) }
            )
        case .ayriage:
            // Teil 21: AyriAge ist ein Bereich der Startseite; "Details" öffnet die AyriAge-Seite (Karte wird Seite).
            HomeAgeCard(dataStore: dataStore, strengthDates: strengthDates, onOpen: { openScreen(.age) })
                .cardFrame("today/screen-age")
                .tourTarget(.ageSection)
        case .ziel:
            VStack(spacing: 12) {
                ForEach(goalStore.active.sorted { ($0.kind == .run ? 0 : 1) < ($1.kind == .run ? 0 : 1) }) { goal in
                    GoalHomeCard(goal: goal, onOpen: { openScreen(.goal(goal.id)) }, onStart: startGoalSession)
                        .cardFrame("today/screen-goal-" + goal.id.uuidString)
                }
            }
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
            onOpenNutrition: openNutritionTab
        )
    }

    /// Teil 20 · Event-Tag: Lauf mit Pace-Plan bzw. Testtag mit Aufwärmschema.
    func startEventDay(_ goal: TrainingGoal) {
        let training = ActiveWorkoutController.shared
        if goal.kind == .run {
            training.startEventRun(goal)
        } else if let session = weekPlans.plan(containing: now)?.sessions(on: now).first(where: { $0.goal?.goalID == goal.id })
                    ?? GoalSchedule.upcoming(for: goal, now: now) {
            training.startGoalSession(session, store: trainingStore)
        } else {
            training.open()
        }
    }

    /// Teil 20: Ziel-Einheit von heute starten (Cardio-Setup bzw. Training starten).
    func startGoalSession(_ session: WeekPlan.Session) {
        ActiveWorkoutController.shared.startGoalSession(session, store: trainingStore)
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
        // Teil 19: Pausen-Band ganz oben, vor allen anderen Kontext-Karten. Das Wochenende steht nur klein im
        // Kopf (siehe `header`).
        if let pause = activePause, pause.type != .weekend {
            PauseBand(
                pause: pause,
                now: now,
                onOpen: { openPauseDetails(pause) },
                onEnd: { withAnimation(PremiumMotion.ease(0.6)) { endPause(pause) } }
            )
            .transition(.opacity)
        }

        // Teil 20: Ergebnis nach dem Event bzw. Testtag, am Event-Tag selbst die Event-Karte.
        if let goal = goalStore.unseenResult, let result = goal.result {
            GoalResultCard(
                goal: goal, result: result,
                onNext: {
                    goalStore.markResultSeen(goal.id)
                    goalStore.request = .create(nil)
                },
                onDismiss: { withAnimation(PremiumMotion.ease(0.5)) { goalStore.markResultSeen(goal.id) } }
            )
            .transition(.opacity)
        }
        if let goal = GoalLifecycle.eventToday(now: now) {
            GoalEventCard(
                goal: goal,
                recovery: dataStore.todayRecovery.flatMap { Calendar.current.isDateInToday($0.date) ? $0.recoveryScore : nil },
                weather: weatherService.today,
                onStart: { startEventDay(goal) }
            )
            .transition(.opacity)
            .task { await weatherService.refreshIfAuthorized() }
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
        (screen == nil || screen == .age) && onboarding == nil && launch == .idle && !layoutEditing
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
        case .age: ageResetToken += 1
        case .planMorning, .planDay, .planEvening: plannerResetToken += 1
        }
    }

    /// Einstellungen → "Startseite/AyriAge/Planer anpassen": zur Seite wechseln, dann bearbeiten. AyriAge ist
    /// seit Teil 21 eine Unterseite von "Heute", der Planer seit Teil 22 ein Sheet über Heute.
    func customizeFromSettings(_ page: LayoutPage) {
        closeSettings()
        if screen != nil, !(page == .age && screen == .age) { close() }
        if tab != .today { selectTab(.today) }
        var delay = 0.45
        switch page {
        case .home:
            closePlannerSheet()
        case .age:
            closePlannerSheet()
            if screen != .age {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openScreen(.age) }
            }
            delay = 0.85
        case .planMorning, .planDay, .planEvening:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { openPlanner() }
            delay = 0.95
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { openLayoutEditor(page) }
    }

    var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Heute")
                    .font(AppPalette.headline(32, .bold))
                    .pulseHeadline(32)
                    .foregroundStyle(AppPalette.textPrimary)
                if let pause = activePause, pause.type == .weekend {
                    // Wochenend-Modus platzsparend in der Datumszeile; antippen öffnet die Details.
                    Button { openPauseDetails(pause) } label: {
                        HStack(spacing: 6) {
                            Text(dateText)
                                .foregroundStyle(AppPalette.textSecondary)
                            Text("·")
                                .foregroundStyle(AppPalette.textMuted)
                            Image(systemName: pause.type.icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(pause.type.color)
                            Text(pause.end.map { "\(pause.title) bis \(WeekPlan.weekdayShort($0)) \(PremiumFormat.time($0))" } ?? pause.title)
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        .font(AppPalette.font(14, .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(PauseText.weekendBand(pause)) – Details öffnen")
                } else {
                    Text("\(dateText) · \(greeting)")
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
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

            // Teil 21: Einstellungen und Frag AyriAI (Aurora-Kugel); aktualisiert wird per Pull-to-Refresh.
            HStack(spacing: 10) {
                IconCircleButton(systemImage: "slider.horizontal.3", accessibilityLabel: "Einstellungen") {
                    openSettings(nil)
                }
                .tourTarget(.settingsButton)

                AskAyriButton()
            }
        }
        .padding(.top, 12)
    }

    /// Teil 12: Zug nach unten auf dem ersten Bereich (Startseite, AyriAge, Planer).
    func pullRefresh() async {
        pullRefreshing = true
        await viewModel.refresh()
        await rescheduleReminderIfNeeded()
        if plannerSheetOpen {
            await calendarService.refresh(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refresh()
        } else {
            await refreshDayContext()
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
        screenFromTrailing = false
        let frames = CardFrames.shared
        // Ausgangselemente melden sich je Bereich an ("today/…", "plan/…") – ausgeblendete Bereiche zählen nicht.
        let prefix = (plannerSheetOpen ? "plan" : tab.rawValue) + "/"
        let source = target == .checkIn || reduceMotion ? nil : frames.visibleFrame(prefix + "screen-" + target.id, in: frames.screen)
        screenSource = source

        let animation: Animation = reduceMotion ? .easeInOut(duration: 0.15) : (source == nil ? PremiumMotion.push : CardMotion.open)
        withAnimation(animation) { screen = target }
    }

    /// Übergang der Unterseiten-Ebene: Karte wird Seite, mit "Bewegung reduzieren" nur Überblenden, sonst von unten.
    var screenTransition: AnyTransition {
        if reduceMotion { return .opacity }
        if screenFromTrailing { return .move(edge: .trailing) }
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
        case .nutritionGoals:
            NutritionGoalsView(
                goals: NutritionGoals.shared, store: NutritionStore.shared, targetWeightKg: fitnessGoalsStore.targetWeightKg,
                onClose: close
            )
        case .nutritionTrends:
            NutritionTrendsView(
                store: NutritionStore.shared, goals: NutritionGoals.shared, recoveryHistory: dataStore.recoveryHistory,
                onClose: close
            )
        case .goal(let id):
            if let goal = goalStore.goals.first(where: { $0.id == id }), let plan = goal.plan {
                GoalPlanView(
                    goal: goal, plan: plan, strengthDays: GoalMath.strengthDays(history: trainingStore.history),
                    onBack: close,
                    onDelete: {
                        close()
                        withAnimation(.premium(0.5)) { GoalSchedule.remove(goal) }
                    },
                    closeSymbol: "chevron.left",
                    history: trainingStore.history
                )
            }
        case .age:
            // Teil 21: AyriAge-Seite als Unterseite von "Heute" (bisher eigener Tab).
            BodyAgeView(
                dataStore: dataStore,
                preferences: preferences,
                strengthDates: strengthDates,
                scrollToTopToken: ageResetToken,
                isActive: homeRevealed,
                onRevealChange: { ageRevealActive = $0 },
                onToast: { toast.show($0) },
                onRefresh: pullRefresh,
                onClose: close
            )
            // Langes Drücken → "AyriAge anpassen" (wie bisher im Tab).
            .environment(\.layoutEditRequest, canEditLayout ? openLayoutEditor : nil)
        }
    }

    /// Teil 21: Ernährung als Tab – Tagesansicht ohne Zurück-Pfeil, Erfassen-Leiste über der Tab-Leiste.
    var nutritionTab: some View {
        NutritionView(
            store: NutritionStore.shared,
            goals: NutritionGoals.shared,
            profile: dataStore.userProfile,
            weightKg: dataStore.recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
            strainHistory: dataStore.strainHistory,
            training: PlannerDayContext(date: now, events: calendarService.today, weather: nil, routines: plannerStore.routines).training,
            onOpenTrends: { openNutritionSubpage(.nutritionTrends) },
            onOpenGoals: { openNutritionSubpage(.nutritionGoals) },
            onClose: nil,
            bottomInset: Self.tabBarClearance,
            scrollToTopToken: scrollTokens[.nutrition] ?? 0
        )
        .onAppear(perform: refreshNutritionGoals)
    }

    /// Platz, den die Tab-Leiste über der unteren sicheren Kante belegt (64 + 10 Abstand + 4 Luft).
    static let tabBarClearance: CGFloat = 78

    /// Trends/Ziele schieben sich von rechts über die Ernährung.
    func openNutritionSubpage(_ target: PremiumScreen) {
        Feedback.play(.press)
        screenEdgeProgress = 0
        screenSource = nil
        screenFromTrailing = true
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : PremiumMotion.push) { screen = target }
    }

    /// Wischen vom linken Rand schließt die Unterseite.
    func dismissScreen() {
        close()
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
