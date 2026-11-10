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

    /// Ton der Tageszeit: morgens dawn, tagsüber gold, abends und nachts moon.
    var dayPhaseTone: NGTone {
        switch plannerPhase.phase {
        case .morning: return .dawn
        case .day: return .gold
        case .evening, .night: return .moon
        }
    }

    func plasmaTone(for screen: PremiumScreen) -> NGTone {
        switch screen {
        case .recovery: return .jade
        case .sleep: return .moon
        case .strain, .stress, .steps, .goal: return .copper
        case .nutritionGoals, .nutritionTrends, .weight: return .leaf
        case .journal, .journalEntry, .routines, .checkIn: return dayPhaseTone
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

    // MARK: - Frühere Inhalte von „Körper“ (bis Phase 3 auf Heute)

    /// Übergang bis Phase 3: Was bisher im Tab „Körper“ stand und auf Heute noch keinen Platz hat – Stress, AyriAge,
    /// Vitalwerte, Körperdaten und Rückblick. Reihenfolge aus der Layout-Seite „body“.
    var homeBodySections: some View {
        VStack(alignment: .leading, spacing: VelaLayout.gutter) {
            ForEach(layouts.order(.body), id: \.self) { id in
                bodySection(id)
            }
        }
        .padding(.top, VelaSpace.s5)
        .disabled(layoutEditing)
    }

    @ViewBuilder
    private func bodySection(_ id: String) -> some View {
        switch id {
        case "tagesform":
            bodyStressGroup
        case "ayriage":
            BodyAgeCard(dataStore: dataStore, strengthDates: strengthDates, onOpen: { openScreen(.age) })
                .cardFrame("today/screen-age")
        case "vital":
            BodyVitalsSection(recoveryHistory: dataStore.recoveryHistory, onOpen: { openScreen(.vital($0)) })
                .padding(.top, VelaSpace.s3)
        case "koerperdaten":
            BodyDataSection(
                recoveryHistory: dataStore.recoveryHistory,
                strainHistory: dataStore.strainHistory,
                userProfile: dataStore.userProfile,
                goalsStore: fitnessGoalsStore,
                onSaveWeight: { kg in await viewModel.saveWeight(kg) },
                onOpen: openScreen
            )
            .padding(.top, VelaSpace.s3)
        case "rueckblick":
            bodyReviewGroup
                .padding(.top, VelaSpace.s3)
        default:
            EmptyView()
        }
    }

    /// Stress als Zeile (Erholung, Schlaf und Belastung stehen auf Heute schon oben).
    private var bodyStressGroup: some View {
        let average = dataStore.todayStress?.average
        let subtitle = average.map { VelaFormat.decimal($0, 1) + " / 3 · " + StressLevel(value: $0).label + " bisher" }
            ?? "Ab 06:00 aus deinem Puls in Ruhe"
        return VelaListGroup(title: "Anspannung") {
            VelaListRow("Stress", subtitle: subtitle, icon: .pulse, accessory: .chevron) {
                openScreen(.stress)
            }
        }
        .cardFrame("today/screen-stress")
    }

    private var bodyReviewGroup: some View {
        VelaListGroup(title: "Rückblick") {
            VelaListRow("Wochenrückblick", subtitle: reviewRowSubtitle, icon: .trends, accessory: .chevron) {
                openScreen(.review)
            }
            VelaListDivider(inset: 52)
            VelaListRow("Frühere Wochen", subtitle: archiveWeeks.isEmpty ? "Noch keine" : "\(archiveWeeks.count) Wochen",
                        icon: .calendar, accessory: .chevron) {
                openScreen(.reviewArchive)
            }
        }
        .cardFrame("today/screen-review")
    }

    private var reviewRowSubtitle: String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now))
        return "Woche \(week)" + (showsReviewHint ? " · neu" : "")
    }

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

    /// Der Planer als Tab (bisher Sheet über Heute). Er folgt weiter den Phasen Morgen/Tag/Abend/Nacht.
    var dayTab: some View {
        PlannerView(
            planner: plannerStore,
            calendar: calendarService,
            weather: weatherService,
            dataStore: dataStore,
            preferences: preferences,
            trainingNames: trainingStore.templates.map(\.name),
            scrollToTopToken: plannerResetToken + (scrollTokens[.day] ?? 0),
            onToast: { toast.show($0) },
            onOpen: openScreen,
            onToggleReminder: setReminder,
            onRefresh: pullRefresh,
            onOpenSleepSettings: { openSettings(.sleep) },
            onPlanWeek: openWeekPlan,
            weekPlanSubtitle: weekPlanSubtitle,
            showsHeader: true,
            onCloseDay: startEveningIntro,
            // Tag schon geplant → "Neu planen" startet "Tag planen" ab Schritt 2.
            onReplan: dayPlans.plan(for: now).planned ? { openDayPlan(step: 2) } : nil
        )
        // Langes Drücken → Bereiche der Phase anpassen; "Geführt beantworten" → Tagesrückblick.
        .environment(\.layoutEditRequest, canEditLayout ? openLayoutEditor : nil)
        .environment(\.dayReviewRequest, { day, origin in openDayReview(day: day, origin: origin) })
    }
}
