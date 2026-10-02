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

    /// In den Planer wechseln (z.B. von der Abend-Karte oder nach dem Check-in) und den Modus setzen.
    func openPlanner(morning: Bool) {
        plannerStore.setMode(morning: morning)
        if screen != nil { close() }
        selectTab(.plan)
    }

    var eveningRoutineProgress: (done: Int, total: Int) {
        let calendar = Calendar.current
        let day = calendar.component(.hour, from: now) < 4 ? (calendar.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let state = plannerStore.state(for: day)
        let steps = plannerStore.routines.evening
        return (steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count, steps.count)
    }

    // MARK: - Startseite

    /// Startseite im Fokus-Modus (Teil 9): Kopfzeile fest oben, darunter vier Bereiche, von denen immer
    /// einer im Fokus ist (`FocusStackView`).
    var homeScroll: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .fadeUp(0)

            FocusStackView(sections: homeSections, resetToken: homeResetToken, jump: homeJump, railTourTarget: .homeRail, onRefresh: pullRefresh)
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
    }

    var homeSections: [FocusSection] {
        [
            FocusSection("Tagesform", color: AppPalette.fillSuccess) { dayFormSection },
            FocusSection("Ziele", color: AppPalette.accentCoral) {
                TrendCard(
                    recoveryHistory: dataStore.recoveryHistory,
                    strainHistory: dataStore.strainHistory,
                    userProfile: dataStore.userProfile,
                    goalsStore: fitnessGoalsStore,
                    nutritionGoalStore: nutritionGoalStore,
                    onSaveWeight: { kg in await viewModel.saveWeight(kg) }
                )
            },
            FocusSection("Vitalzeichen", color: AppPalette.accentBlue) {
                VitalzeichenCard(recoveryHistory: dataStore.recoveryHistory)
            },
            FocusSection("Training", color: AppPalette.age) {
                TrainingAvatarCard(
                    store: trainingStore,
                    goalsStore: fitnessGoalsStore,
                    strainHistory: dataStore.strainHistory,
                    recoveryHistory: dataStore.recoveryHistory,
                    maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate()
                )
            },
        ]
    }

    /// Bereich 1: Tagesform samt der Kästen darüber (Tour-Zeile, Routine, Wochenrückblick, Check-in).
    var dayFormSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Wochenplanung: sonntags ab 17 Uhr bis Montag 12 Uhr, solange die Woche nicht geplant ist.
            if let weekStart = weekPlans.needsPlanning(now: now) {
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
            if tourDate != CheckInDay.key(now) && launch == .idle {
                TourHintRow(action: startTourManually)
            }

            if showsEveningBox {
                RoutineBox(
                    kind: .evening,
                    done: eveningRoutineProgress.done,
                    total: eveningRoutineProgress.total,
                    time: sleepPlan.bedtime,
                    now: now,
                    action: { openPlanner(morning: false) }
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
                    action: { openPlanner(morning: true) }
                )
                .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 0.9, anchor: .top))))
            }

            if showsReviewHint {
                WeeklyReviewHintCard(
                    weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now)),
                    subtitle: makeReview().headline.trimmingCharacters(in: CharacterSet(charactersIn: ".")),
                    action: { openScreen(.review) }
                )
            }

            if !isEvening && checkInStore.showsBanner(now: now) && screen != .checkIn {
                CheckInBanner { openScreen(.checkIn) }
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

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
                onOpen: openScreen
            )
        }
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

            Spacer()

            HStack(spacing: 10) {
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
                        await viewModel.exportPendingLiveWorkouts(store: trainingStore)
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
        await viewModel.exportPendingLiveWorkouts(store: trainingStore)
        await rescheduleReminderIfNeeded()
        if tab == .plan {
            await calendarService.refresh(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refresh()
        }
        pullRefreshing = false
    }

    // MARK: - Unterseiten

    func openScreen(_ target: PremiumScreen) {
        if target == .review {
            preferences.reviewSeenWeek = WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
        }
        withAnimation(PremiumMotion.push) { screen = target }
    }

    func close() {
        withAnimation(PremiumMotion.pop) { screen = nil }
        // Check-in aus der Tour heraus beendet → zurück in die Tour, Einschätzung startet automatisch.
        if tourCheckInActive {
            tourCheckInActive = false
            tourCheckInReturn += 1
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
                journalDays: journalDaysInReviewWeek
            )
        case .checkIn:
            CheckInFlowView(
                store: checkInStore,
                sleep: dataStore.today,
                onClose: close,
                onOpenRecovery: { withAnimation(PremiumMotion.push) { screen = .recovery } },
                onPlanDay: {
                    if tourCheckInActive {
                        tourCheckInActive = false
                        finishTour(true)
                        homeRevealed = true
                    }
                    openPlanner(morning: true)
                }
            )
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
            RoutinesScreen(planner: plannerStore, windDown: sleepPlan.windDown, onToast: { toast.show($0) }, onClose: close)
        }
    }
}
