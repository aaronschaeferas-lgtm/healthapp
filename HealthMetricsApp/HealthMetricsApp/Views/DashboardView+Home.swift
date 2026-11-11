import SwiftUI

// Startseite: Bereiche, Kopfzeile, Routine-Kästen, Unterseiten und Bereichswechsel.
extension DashboardView {
    /// Nachtgold „Bereich wechseln“: Die Linse der Tab-Leiste gleitet, der alte Bereich gleitet gegen die Richtung
    /// hinaus, der neue kommt aus der Richtung des Tabs (`NGTabPane`), das Plasma nimmt seinen Ton an; Haptik leicht.
    /// Erneutes Tippen auf den aktiven Tab → nach oben.
    func selectTab(_ target: RootTab) {
        if target == tab {
            scrollTokens[target, default: 0] += 1
            return
        }
        visitedTabs.insert(target)
        // Ernährungsziele mit aktuellen Daten (Trainingstag, Verbrauch) – wie früher beim Öffnen der Seite.
        if target == .food { refreshNutritionGoals() }
        stageDirection = target.order >= tab.order ? 1 : -1
        tabSwitchAt = Date()
        Feedback.ng(.light)
        tabRaw = target.rawValue
    }

    /// Ernährung ist ein Tab (Teil 21) – Verweise wechseln dorthin statt eine Unterseite zu öffnen.
    func openNutritionTab() {
        closeAllScreens()
        selectTab(.food)
    }

    var eveningRoutineProgress: (done: Int, total: Int) {
        let state = plannerStore.state(for: plannerPhase.logicalDay)
        let steps = plannerStore.routines.evening
        return (steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count, steps.count)
    }

    // MARK: - Startseite

    /// Vela: Heute mit fester Struktur (siehe `DashboardView+Today`).
    var homeScroll: some View {
        todayScreen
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
        closeAllScreens()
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
        layoutEditNumber = page == .home || page == .age || page == .body
            ? HomeAgeCard.bodyAgeText(dataStore: dataStore, strengthDates: strengthDates) : nil
        withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.standard(VelaMotion.slow)) {
            editingLayout = page
        }
    }

    /// Speichern, die Seite wird wieder scharf, danach steht ihr erster Bereich im Fokus.
    func closeLayoutEditor(_ order: [String]) {
        guard let page = editingLayout else { return }
        layouts.save(page, order)
        withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.standard(VelaMotion.slow)) {
            editingLayout = nil
        }
        switch page {
        case .home: homeResetToken += 1
        case .age: ageResetToken += 1
        case .planMorning, .planDay, .planEvening: plannerResetToken += 1
        case .body: break
        }
    }

    /// Einstellungen → "Startseite/AyriAge/Planer anpassen": zur Seite wechseln, dann bearbeiten. AyriAge ist
    /// seit Teil 21 eine Unterseite von "Heute", der Planer seit Teil 22 ein Sheet über Heute.
    func customizeFromSettings(_ page: LayoutPage) {
        closeSettings()
        if screen != nil, !(page == .age && screen == .age) { closeAllScreens() }
        var delay = 0.45
        switch page {
        case .home:
            if tab != .home { selectTab(.home) }
        case .age:
            if tab != .home { selectTab(.home) }
            if screen != .age {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openScreen(.age) }
            }
            delay = 0.85
        case .planMorning, .planDay, .planEvening:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { openPlanner() }
            delay = 0.95
        case .body:
            if tab != .home { selectTab(.home) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { openLayoutEditor(page) }
    }

    /// Kopf von Heute: kleine Zeile mit dem Datum (am Wochenende mit „Wochenende bis …“), darunter „Heute“.
    var header: some View {
        VelaTabHeader(title: "Heute", aside: todayNoteAside) {
            if let pause = activePause, pause.type == .weekend {
                // Wochenend-Modus platzsparend in der Datumszeile; antippen öffnet die Details.
                Button { openPauseDetails(pause) } label: {
                    Text(dateText + " · " + (pause.end.map { "\(pause.title) bis \(WeekPlan.weekdayShort($0)) \(PremiumFormat.time($0))" } ?? pause.title))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(minHeight: 22, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(PauseText.weekendBand(pause)) – Details öffnen")
            } else {
                Text(dateText)
                    .lineLimit(1)
            }
        }
        // Langes Drücken auf den Kopf → Wochenrückblick, Morgen-Tour (jederzeit) und "Pause einlegen" (Teil 19).
        .contentShape(Rectangle())
        .contextMenu {
            Button { openScreen(.review) } label: { Label("Wochenrückblick", systemImage: "calendar.badge.clock") }
            Button { openScreen(.reviewArchive) } label: { Label("Frühere Wochen", systemImage: "clock.arrow.circlepath") }
            Button { startTourManually() } label: { Label("Morgen-Tour", systemImage: "sun.max") }
            Divider()
            Button { openPauseSheet() } label: { Label("Pause einlegen", systemImage: "pause.circle") }
            Button { openPauseSheet(PauseSheetRequest(type: .sick)) } label: { Label("Ich bin krank", systemImage: "thermometer.medium") }
            Button { openPauseSheet(PauseSheetRequest(type: .weekend)) } label: { Label("Wochenend-Modus", systemImage: "sofa") }
        }
    }

    /// Teil 12: Zug nach unten auf dem ersten Bereich (Startseite, AyriAge, Planer).
    func pullRefresh() async {
        pullRefreshing = true
        await viewModel.refresh()
        await rescheduleReminderIfNeeded()
        if tab == .day {
            await calendarService.refresh(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refresh()
        } else {
            await refreshDayContext()
        }
        pullRefreshing = false
    }

    // MARK: - Unterseiten

    /// Oberste offene Seite. Setzen ersetzt den ganzen Stapel (`nil` schließt alle Seiten ohne Übergang der Mitte).
    var screen: PremiumScreen? {
        get { screenStack.last?.screen }
        nonmutating set {
            if let newValue {
                screenStack = [ScreenRoute(screen: newValue, origin: .bottom)]
            } else {
                screenStack = []
                screenEdgeProgress = 0
            }
        }
    }

    /// Öffnet eine Seite. Von Heute, Training, Ernährung oder Tag aus zoomt sie aus dem angetippten Element (aus einem
    /// Zifferblatt als Kreis); aus einer offenen Seite heraus kommt die nächste seitlich und legt sich darüber.
    /// Ohne bekannte Ausgangskarte (und für den Check-in) kommt sie von unten.
    func openScreen(_ target: PremiumScreen) {
        if target == .review {
            preferences.reviewSeenWeek = WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
        }
        guard screen != target else { return }
        let origin: ScreenRoute.Origin
        if !screenStack.isEmpty {
            origin = .trailing
        } else {
            let frames = CardFrames.shared
            // Ausgangselemente melden sich je Bereich an ("today/…", "plan/…") – ausgeblendete Bereiche zählen nicht.
            let id = tab.cardPrefix + "/screen-" + target.id
            if target != .checkIn, let source = frames.visibleFrame(id, in: frames.screen) {
                origin = .zoom(source, circle: frames.circles.contains(id))
            } else {
                origin = .bottom
            }
        }
        pushScreen(target, origin: origin)
    }

    func pushScreen(_ target: PremiumScreen, origin: ScreenRoute.Origin) {
        screenEdgeProgress = 0
        let animation: Animation
        if reduceMotion {
            animation = .easeInOut(duration: NGMotion.fade)
        } else if case .zoom = origin {
            animation = NGZoomMotion.open
        } else {
            animation = NGZoomMotion.slide
        }
        if case .zoom = origin { Feedback.ng(.veryLight) }
        withAnimation(animation) { screenStack.append(ScreenRoute(screen: target, origin: origin)) }
    }

    /// Schließt die oberste Seite – zurück in ihr Ausgangselement bzw. dorthin, woher sie kam.
    func close() {
        guard let top = screenStack.last else { return }
        let animation: Animation
        if reduceMotion {
            animation = .easeInOut(duration: NGMotion.fade)
        } else if case .zoom = top.origin {
            animation = NGZoomMotion.close
        } else {
            animation = NGZoomMotion.slide
        }
        withAnimation(animation) {
            screenStack.removeLast()
            screenEdgeProgress = 0
        }
    }

    /// Schließt alle Seiten (Mitteilungen, Tab-Wechsel von außen, Einstellungen).
    func closeAllScreens() {
        guard !screenStack.isEmpty else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: NGMotion.fade) : NGZoomMotion.close) {
            screenStack.removeAll()
            screenEdgeProgress = 0
        }
    }

    @ViewBuilder
    func premiumScreen(_ target: PremiumScreen) -> some View {
        switch target {
        case .sleep:
            NGSleepPage(dataStore: dataStore, googleConnected: googleHealthAuth.isConnected, onClose: close)
        case .recovery:
            NGRecoveryPage(dataStore: dataStore, googleConnected: googleHealthAuth.isConnected, onClose: close)
        case .strain:
            NGLoadPage(dataStore: dataStore, googleConnected: googleHealthAuth.isConnected, onClose: close,
                       onOpenStress: { pushScreen(.stress, origin: .trailing) })
        case .stress:
            StressDetailScreen(dataStore: dataStore, parentTitle: tab.title, onClose: close)
        case .review:
            WeeklyReviewScreen(
                review: makeReview(),
                preferences: preferences,
                onSetFocus: setWeekFocus,
                onClose: close,
                journalDays: journalDaysInReviewWeek,
                onPlanWeek: weekPlans.needsPlanning(now: now) == nil ? nil : planWeekAfterReview,
                parentTitle: tab.title
            )
        case .reviewArchive:
            WeeklyReviewArchiveScreen(
                weeks: archiveWeeks,
                summary: { start in makeReview(weekStart: start).headline },
                onOpen: { start in pushScreen(.reviewWeek(start), origin: .trailing) },
                onClose: close
            )
        case .reviewWeek(let start):
            WeeklyReviewScreen(
                review: makeReview(weekStart: start),
                preferences: preferences,
                onSetFocus: setWeekFocus,
                onClose: close,
                journalDays: journalDays(weekStart: start),
                onPlanWeek: nil,
                parentTitle: "Frühere Wochen"
            )
        case .weight:
            WeightDetailView(
                recoveryHistory: dataStore.recoveryHistory,
                goalsStore: fitnessGoalsStore,
                nutritionGoals: NutritionGoals.shared,
                parentTitle: tab.title,
                onSaveWeight: { kg in await viewModel.saveWeight(kg) },
                onOpenNutritionGoals: { openNutritionSubpage(.nutritionGoals) },
                onClose: close
            )
        case .steps:
            StepsDetailView(
                strainHistory: dataStore.strainHistory,
                goalsStore: fitnessGoalsStore,
                parentTitle: tab.title,
                onClose: close
            )
        case .vital(let key):
            VitalDetailView(metric: key, recoveryHistory: dataStore.recoveryHistory, parentTitle: tab.title, onClose: close)
        case .checkIn:
            CheckInFlowView(store: checkInStore, onClose: close)
        case .journal:
            JournalScreen(
                planner: plannerStore, dataStore: dataStore, tagSource: journalTags,
                onOpenEntry: { key in pushScreen(.journalEntry(key), origin: .trailing) },
                onClose: close
            )
        case .journalEntry(let key):
            JournalEntryScreen(
                planner: plannerStore, dataStore: dataStore, dayKey: key, tagSource: journalTags,
                onClose: close
            )
        case .routines:
            NGRoutinesPage(
                planner: plannerStore, preferences: preferences, sleepPlan: sleepPlan, windDown: sleepPlan.windDown,
                startEvening: dayFlow.phase == .evening || dayFlow.phase == .night,
                onToggleEveningReminder: setReminder, onToast: { toast.show($0) }, onClose: close
            )
        case .event(let event):
            NGEventPage(
                event: event, calendar: calendarService, planner: plannerStore, flow: dayFlow,
                onOpenTraining: {
                    closeAllScreens()
                    selectTab(.training)
                },
                onDeleted: { snapshot in
                    close()
                    toast.show("„\(snapshot.title)“ gelöscht", actionTitle: "Rückgängig") {
                        Task { await calendarService.create(snapshot) }
                    }
                },
                onClose: close
            )
        case .calendar(let start):
            NGCalendarPage(
                calendar: calendarService, planner: plannerStore, start: start, now: now,
                onOpenEvent: { pushScreen(.event($0), origin: .trailing) },
                onToast: { text, undo in
                    if let undo {
                        toast.show(text, actionTitle: "Rückgängig", action: undo)
                    } else {
                        toast.show(text)
                    }
                },
                onClose: close
            )
        case .nutritionGoals:
            NutritionGoalsView(
                goals: NutritionGoals.shared, store: NutritionStore.shared, targetWeightKg: fitnessGoalsStore.targetWeightKg,
                onClose: close
            )
        case .nutritionTrends:
            NGNutritionHistoryPage(
                store: NutritionStore.shared, goals: NutritionGoals.shared, water: WaterStore.shared,
                recoveryHistory: dataStore.recoveryHistory,
                lastWeightKg: dataStore.recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
                onSaveWeight: { kg, date in await viewModel.saveWeight(kg, date: date) },
                onClose: close
            )
        case .nutritionMeal(let day, let meal):
            NGMealPage(store: NutritionStore.shared, goals: NutritionGoals.shared, day: day, mealID: meal, onClose: close)
        case .nutrients(let day):
            NGNutrientsPage(store: NutritionStore.shared, goals: NutritionGoals.shared, water: WaterStore.shared, day: day,
                            onGoals: { pushScreen(.nutritionGoals, origin: .trailing) }, onClose: close)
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
                onClose: close,
                parentTitle: tab.title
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
            onOpenTrends: { openScreen(.nutritionTrends) },
            onOpenGoals: { openScreen(.nutritionGoals) },
            onClose: nil,
            bottomInset: Self.tabBarClearance,
            scrollToTopToken: scrollTokens[.food] ?? 0,
            recoveryHistory: dataStore.recoveryHistory,
            onOpenScreen: { openScreen($0) },
            onSaveWeight: { kg, date in await viewModel.saveWeight(kg, date: date) }
        )
        .onAppear(perform: refreshNutritionGoals)
    }

    /// Zusätzliche Luft unter Tab-Inhalten. Tab Bar und Live-Leiste reservieren ihren Platz selbst über
    /// `safeAreaInset` (siehe `bottomChromeHeight`).
    static let tabBarClearance: CGFloat = 8

    /// Trends/Ziele schieben sich von rechts über die Ernährung (bis Phase 5 die Seiten aus ihrer Zeile zoomen).
    func openNutritionSubpage(_ target: PremiumScreen) {
        Feedback.play(.press)
        guard screen != target else { return }
        pushScreen(target, origin: .trailing)
    }

    /// Wischen schließt die oberste Seite.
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
