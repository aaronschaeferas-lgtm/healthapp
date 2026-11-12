import SwiftUI

// Nachtgold-Shell (Phase 2): Tab-Leiste mit vier Tabs, Live-Leiste bzw. Studio-Hinweis darüber, Plasma-Stimmung,
// die früheren Inhalte von „Körper“ (bis Phase 3 auf Heute) und Tab „Tag“.
extension DashboardView {
    /// Die neue Tour erscheint nach dem Vela-Update einmal automatisch (auch für bestehende Nutzer).
    static let velaTourShownKey = "hm.vela.tourShown"

    // MARK: - Tab-Leiste & Live-Leiste

    /// Tab-Leiste und Schnellzugriff gleiten weg, solange eine Seite, der Bearbeiten-Modus oder der AyriAI-Chat offen ist.
    var tabBarVisible: Bool { screen == nil && !layoutEditing && !showingAyriChat }

    var liveBarVisible: Bool {
        guard let workout = workoutController.workout else { return false }
        return !workoutController.isPresented && hiddenLiveWorkoutID != workout.id
    }

    var studioPromptVisible: Bool { liveDetection.studioPrompt != nil && launch == .idle }

    /// Platz über der sicheren Fläche unten, über dem Scroll-Inhalte enden: Tab-Leiste und – falls sichtbar –
    /// Live-Leiste bzw. Studio-Hinweis.
    var bottomChromeHeight: CGFloat {
        var height = NGLayout.tabBarHeight + NGSpace.xs
        if studioPromptVisible {
            height += 168
        } else if liveBarVisible {
            height += NGLayout.liveBarHeight + NGSpace.xs
        }
        return height
    }

    var ngTabItems: [NGTabBarItem] {
        RootTab.allCases.map { item in
            NGTabBarItem(
                tab: item,
                // Training: erkannte, noch nicht übernommene Einheit (Teil 18).
                hasDot: item == .training && !detection.openCandidates.isEmpty,
                dotHint: item == .training ? "Training erkannt" : nil
            )
        }
    }

    /// Unten: Studio-Hinweis bzw. Live-Leiste, darunter die Tab-Leiste (26 pt über dem Rand). Leisten eines Bereichs
    /// (laufendes Training) bleiben beim Bereichswechsel stehen.
    var bottomChrome: some View {
        VStack(spacing: NGSpace.xs) {
            Spacer(minLength: 0)
            if let prompt = liveDetection.studioPrompt, launch == .idle {
                // Teil 18: "Im Studio angekommen" – ersetzt die Studio-Insel.
                NGStudioPromptBar(
                    prompt: prompt,
                    onStart: { liveDetection.startStrength(templateName: prompt.templateName) },
                    onOther: {
                        liveDetection.studioPrompt = nil
                        ActiveWorkoutController.shared.open()
                    },
                    onDismiss: { liveDetection.studioPrompt = nil }
                )
                .id(prompt.id)
                .padding(.horizontal, NGLayout.margin)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if tabBarVisible {
                NGLiveBarHost(controller: workoutController, hiddenWorkoutID: $hiddenLiveWorkoutID)
                    .padding(.horizontal, NGLayout.margin)
            }
            NGTabBar(items: ngTabItems, selection: tab, onSelect: selectTab)
                .overlay(tabTourAnchors)
                .padding(.horizontal, NGLayout.margin)
                .offset(y: tabBarVisible ? 0 : 130)
                .opacity(tabBarVisible ? 1 : 0)
                .allowsHitTesting(tabBarVisible)
                .accessibilityHidden(!tabBarVisible)
        }
        .padding(.bottom, NGLayout.tabBarBottom)
        .ignoresSafeArea(edges: .bottom)
        .animation(NGMotion.luxe(0.62), value: tabBarVisible)
        .animation(NGMotion.luxe(0.52), value: liveBarVisible)
        .animation(NGMotion.luxe(0.52), value: studioPromptVisible)
    }

    /// Unsichtbare Anker je Tab für die App-Tour (gleiche Aufteilung wie die Tab-Leiste).
    private var tabTourAnchors: some View {
        HStack(spacing: 0) {
            ForEach(RootTab.allCases) { item in
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tourTarget(item.tourTarget)
            }
        }
        .padding(.horizontal, NGSpace.xxs)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Plasma

    /// Ton, Tempo und Helligkeit des Plasmas (Bewegung.md „Bereich wechseln“ und „Kontext“): Heute im Ton der
    /// Erholung, Training kupfern, Ernährung grün, Tag im Ton der Tageszeit. Eine offene Seite nimmt den Ton ihrer
    /// Messgröße an und wird ruhiger; ein laufendes Training macht es kupfern, schneller und pulsierend.
    var plasmaMood: NGPlasmaMood {
        // Auftakt: Plasma auf 0,6 gedimmt (das Band ist das Hellste), Ton folgt dem Satz.
        if launch == .splash && !homeRevealed {
            return NGPlasmaMood(tone: launchTone ?? .gold, dim: 0.6)
        }
        if let screen {
            return NGPlasmaMood(tone: plasmaTone(for: screen), speed: 0.55, intensity: 1.12)
        }
        if showingAyriChat {
            return NGPlasmaMood(tone: .gold, speed: 0.55, intensity: 0.9, dim: 0.7, scrollKey: tab.rawValue)
        }
        if let workout = workoutController.workout, !workout.isPaused, tab == .home || tab == .training {
            let bpm = workout.heartRate.last.map { Double($0.bpm) }
            return NGPlasmaMood(tone: .copper, speed: 2.3, intensity: tab == .training ? 0.9 : 1, pulse: true, bpm: bpm,
                                scrollKey: tab.rawValue)
        }
        switch tab {
        case .home:
            return NGPlasmaMood(tone: recoveryTone, scrollKey: tab.rawValue)
        case .training:
            return NGPlasmaMood(tone: .copper, intensity: 0.62, scrollKey: tab.rawValue)
        case .food:
            return NGPlasmaMood(tone: .leaf, intensity: 0.6, scrollKey: tab.rawValue)
        case .day:
            return NGPlasmaMood(tone: dayPhaseTone, intensity: 0.62, scrollKey: tab.rawValue)
        }
    }

    /// Erholungston: ab 67 jade, 34–66 gold, darunter kupfern; ohne Wert gold.
    var recoveryTone: NGTone {
        guard let score = dataStore.todayRecovery.flatMap({ Calendar.current.isDateInToday($0.date) ? $0.recoveryScore : nil }) else {
            return .gold
        }
        if score >= 67 { return .jade }
        if score >= 34 { return .gold }
        return .copper
    }

    /// Ton der Tageszeit (Tag.md): morgens dawn bis zum Losgehen, tagsüber gold, abends und nachts moon.
    var dayPhaseTone: NGTone { dayFlow.phase.tone }

    /// Nachtgold · Rechnung des Tabs „Tag“: Phase nach Losgehen und Terminen, Listen, die große Zeit.
    var dayFlow: NGDayFlow {
        let info = plannerPhase
        let plan = sleepPlan
        let routines = plannerStore.routines
        let calendar = Calendar.current
        func minutes(_ date: Date) -> Int {
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        let tomorrowDate = calendar.date(byAdding: .day, value: 1, to: info.logicalDay) ?? info.logicalDay
        return NGDayFlow(
            now: now,
            info: info,
            wakeMinutes: minutes(plan.wake),
            bedMinutes: routines.bedMinutes ?? minutes(plan.bedtime),
            context: PlannerDayContext(date: info.logicalDay, events: calendarService.today, weather: weatherService.today, routines: routines),
            tomorrow: PlannerDayContext(date: tomorrowDate, events: calendarService.tomorrow, weather: weatherService.tomorrow, routines: routines),
            state: plannerStore.state(for: info.logicalDay),
            alarmAt: WakeAlarm.scheduledAt,
            travel: TravelTimes.shared.minutes
        )
    }

    func plasmaTone(for screen: PremiumScreen) -> NGTone {
        switch screen {
        case .recovery: return .jade
        case .sleep: return .moon
        case .strain, .stress, .steps, .goal: return .copper
        case .nutritionGoals, .nutritionTrends, .weight, .nutritionMeal, .nutrients: return .leaf
        case .journal, .journalEntry, .routines, .checkIn, .event, .calendar: return dayPhaseTone
        case .age, .review, .reviewArchive, .reviewWeek: return .gold
        case .vital(let key):
            switch key {
            case .respiratoryRate, .bloodOxygen: return .moon
            case .rhr: return .jade
            case .hrv: return .gold
            case .vo2max, .skinTemperature: return .copper
            }
        }
    }

    // MARK: - Wochenrückblick-Archiv

    /// Wochen vor der aktuellen Rückblicks-Woche, für die es Schlaf- oder Erholungswerte gibt (max. 26, neueste zuerst).
    var archiveWeeks: [Date] {
        let calendar = DateHelpers.mondayFirstCalendar
        let current = WeeklyReview.reviewWeekStart(now: now)
        let dates = dataStore.sleepHistory.map(\.date) + dataStore.recoveryHistory.map(\.date)
        var starts = Set<Date>()
        for date in dates {
            guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { continue }
            let day = Calendar.current.startOfDay(for: start)
            if day < current { starts.insert(day) }
        }
        return Array(starts.sorted(by: >).prefix(26))
    }

    // MARK: - Tab „Tag“

    /// Nachtgold · Tab „Tag“: führt durch den Tag (morgens bis zur Tür, tagsüber von Termin zu Termin, abends bis ins Bett).
    var dayTab: some View {
        NGDayTab(
            planner: plannerStore,
            calendar: calendarService,
            weather: weatherService,
            dayFlow: dayFlow,
            bottomInset: Self.tabBarClearance,
            scrollToTopToken: plannerResetToken + (scrollTokens[.day] ?? 0),
            trainingNames: trainingStore.templates.map(\.name),
            onOpenTraining: { selectTab(.training) },
            onOpenScreen: openScreen,
            onToast: { toast.show($0) }
        )
    }
}
