import SwiftUI

// Vela-Shell (Phase 3): Tab Bar mit fünf Tabs, Live-Leiste bzw. Studio-Hinweis darüber, Tab „Körper“ und Tab
// „Tag“ (bisher Planer-Sheet).
extension DashboardView {
    /// Die neue Tour erscheint nach dem Vela-Update einmal automatisch (auch für bestehende Nutzer).
    static let velaTourShownKey = "hm.vela.tourShown"

    // MARK: - Tab Bar & Live-Leiste

    var tabBarVisible: Bool { screen == nil && !layoutEditing }

    var liveBarVisible: Bool {
        guard let workout = workoutController.workout else { return false }
        return !workoutController.isPresented && hiddenLiveWorkoutID != workout.id
    }

    var studioPromptVisible: Bool { liveDetection.studioPrompt != nil && launch == .idle }

    /// Platz unter den Tab-Inhalten: Tab Bar und – falls sichtbar – Live-Leiste bzw. Studio-Hinweis.
    var bottomChromeHeight: CGFloat {
        var height = VelaLayout.tabBarHeight
        if studioPromptVisible {
            height += 148
        } else if liveBarVisible {
            height += 68
        }
        return height
    }

    var velaTabItems: [VelaTabItem<RootTab>] {
        RootTab.allCases.map { item in
            VelaTabItem(
                id: item,
                title: item.title,
                icon: item.icon,
                // Training: erkannte, noch nicht übernommene Einheit (Teil 18).
                hasDot: item == .training && !detection.openCandidates.isEmpty,
                dotHint: item == .training ? "Training erkannt" : nil
            )
        }
    }

    var bottomChrome: some View {
        VStack(spacing: VelaSpace.s2) {
            Spacer(minLength: 0)
            if let prompt = liveDetection.studioPrompt, launch == .idle {
                // Teil 18: "Im Studio angekommen" – ersetzt die Studio-Insel.
                VelaStudioPromptBar(
                    prompt: prompt,
                    onStart: { liveDetection.startStrength(templateName: prompt.templateName) },
                    onOther: {
                        liveDetection.studioPrompt = nil
                        ActiveWorkoutController.shared.open()
                    },
                    onDismiss: { liveDetection.studioPrompt = nil }
                )
                .id(prompt.id)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if tabBarVisible {
                VelaLiveBarHost(controller: workoutController, hiddenWorkoutID: $hiddenLiveWorkoutID)
            }
            if tabBarVisible {
                VelaTabBar(
                    items: velaTabItems,
                    selection: Binding(get: { tab }, set: { selectTab($0) }),
                    onReselect: { selectTab($0) }
                )
                .overlay(tabTourAnchors)
                .transition(.move(edge: .bottom))
            }
        }
        .animation(VelaMotion.standard, value: tabBarVisible)
        .animation(VelaMotion.standard, value: liveBarVisible)
        .animation(VelaMotion.standard, value: studioPromptVisible)
    }

    /// Unsichtbare Anker je Tab für die App-Tour (gleiche Aufteilung wie die Tab Bar).
    private var tabTourAnchors: some View {
        HStack(spacing: 0) {
            ForEach(RootTab.allCases) { item in
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tourTarget(item.tourTarget)
            }
        }
        .padding(.horizontal, VelaSpace.s2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Tab „Körper“

    /// Vela · Körper: Tagesform 2 × 2, AyriAge, Vitalwerte, Körperdaten und Rückblick – Reihenfolge und Auswahl
    /// aus der Layout-Seite „body“ (Langdruck → anpassen).
    var bodyTab: some View {
        VelaScreen(compactTitle: "Körper", bottomInset: VelaSpace.s6, onRefresh: pullRefresh,
                   scrollToTopToken: scrollTokens[.body] ?? 0) {
            VelaTabHeader(subtitle: bodySubtitle, title: "Körper")
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s4)
        } content: {
            VStack(alignment: .leading, spacing: VelaLayout.gutter) {
                ForEach(Array(layouts.order(.body).enumerated()), id: \.element) { index, id in
                    bodySection(id)
                        .velaCascade(index + 1)
                }
            }
            .padding(.horizontal, VelaLayout.margin)
            .disabled(layoutEditing)
        }
        // Langdruck → Körper anpassen. Außen um die Scroll-Fläche: der Modifier misst mit einem GeometryReader,
        // der innerhalb der Scroll-Fläche nur eine Mindesthöhe bekäme (dann scrollt nichts).
        .modifier(LayoutEditPress(page: .body))
    }

    @ViewBuilder
    private func bodySection(_ id: String) -> some View {
        switch id {
        case "tagesform":
            bodyScoreGrid
        case "ayriage":
            BodyAgeCard(dataStore: dataStore, strengthDates: strengthDates, onOpen: { openScreen(.age) })
                .cardFrame("body/screen-age")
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

    private var bodyScoreGrid: some View {
        let recovery = todayValue(.recovery, focus: false)
        let sleep = todayValue(.sleep, focus: false)
        let strain = todayValue(.strain, focus: false)
        let stress = dataStore.todayStress
        let stressAverage = stress?.average
        let stressLevel = stressAverage.map { StressLevel(value: $0) }
        let stressDeviation = VelaDeviation.evaluate(stressAverage, history: dataStore.stressHistory.dropLast().compactMap(\.average),
                                                     higherIsBetter: false)
        let strainOver = (strain.dialValue ?? 0) > (strain.target?.upperBound ?? 21)
        let columns = [GridItem(.flexible(), spacing: VelaLayout.gutter), GridItem(.flexible(), spacing: VelaLayout.gutter)]
        return LazyVGrid(columns: columns, spacing: VelaLayout.gutter) {
            BodyScoreCard(
                title: "Erholung", dialValue: recovery.dialValue, valueText: recovery.valueText,
                context: recovery.state?.word ?? "Keine Daten",
                contextColor: recovery.state?.textColor ?? VelaColor.textTertiary,
                deviation: recovery.deviation,
                accessibility: recovery.accessibility, onOpen: { openScreen(.recovery) }
            )
            .cardFrame("body/screen-recovery")
            BodyScoreCard(
                title: "Schlaf", dialValue: sleep.dialValue, valueText: sleep.valueText, unit: "h",
                context: dataStore.today.map { "Score \(Int($0.sleepPerformanceScore.rounded()))" } ?? "Keine Daten",
                deviation: sleep.deviation,
                accessibility: sleep.accessibility, onOpen: { openScreen(.sleep) }
            )
            .cardFrame("body/screen-sleep")
            BodyScoreCard(
                title: "Belastung", dialValue: strain.dialValue, scale: .strain, color: VelaColor.accentStrain,
                target: strain.target, valueText: strain.valueText,
                context: (strainOver ? "über Ziel · " : "Ziel ") + (strain.target.map { VelaFormat.range($0) } ?? ""),
                contextColor: strainOver ? VelaColor.stateLowText : VelaColor.textTertiary,
                accessibility: strain.accessibility, onOpen: { openScreen(.strain) }
            )
            .cardFrame("body/screen-strain")
            BodyScoreCard(
                title: "Stress", dialValue: stressAverage.map { $0 / 3 }, scale: .fraction, color: VelaColor.accentStrain,
                valueText: stressAverage.map { VelaFormat.decimal($0, 1) }, unit: stressAverage == nil ? nil : "/ 3",
                context: stressLevel.map { $0.label + " bisher" } ?? "Ab 06:00 aus deinem Puls in Ruhe",
                deviation: stressDeviation,
                accessibility: stressAverage.map { "Stress \(VelaFormat.decimal($0, 1)) von 3, \(StressLevel(value: $0).label)" } ?? "Stress, noch keine Werte",
                onOpen: { openScreen(.stress) }
            )
            .cardFrame("body/screen-stress")
        }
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
        .cardFrame("body/screen-review")
    }

    private var bodySubtitle: String {
        guard let night = dataStore.today else { return "Noch keine Werte der letzten Nacht" }
        return "Letzte Nacht · aktualisiert " + PremiumFormat.time(night.wakeTime ?? now)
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
