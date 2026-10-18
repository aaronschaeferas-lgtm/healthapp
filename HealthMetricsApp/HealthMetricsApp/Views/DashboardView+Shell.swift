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

    /// Vela, Phase 3: Der neue Tab sammelt vorerst die bestehenden Karten (Tagesform, AyriAge, Vitalwerte,
    /// Gewicht/Ziele, Wochenrückblick). Das eigentliche Körper-Layout (2 × 2-Skalen, Vitalwert-Liste, Archiv)
    /// folgt in Phase 4.
    var bodyTab: some View {
        VelaScreen(compactTitle: "Körper", bottomInset: VelaSpace.s6, onRefresh: pullRefresh,
                   scrollToTopToken: scrollTokens[.body] ?? 0) {
            VelaTabHeader(subtitle: bodySubtitle, title: "Körper")
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s4)
        } content: {
            VStack(alignment: .leading, spacing: VelaLayout.gutter) {
                homeCard(.tagesform)
                homeCard(.ayriage)
                homeCard(.vital)
                goalsCard
                VelaListGroup(title: "Rückblick") {
                    VelaListRow("Wochenrückblick", subtitle: reviewRowSubtitle, icon: .trends, accessory: .chevron) {
                        openScreen(.review)
                    }
                }
                .padding(.top, VelaSpace.s3)
            }
            .padding(.horizontal, VelaLayout.margin)
        }
    }

    private var bodySubtitle: String {
        guard let night = dataStore.today else { return "Noch keine Werte der letzten Nacht" }
        return "Letzte Nacht · aktualisiert " + PremiumFormat.time(night.wakeTime ?? now)
    }

    private var reviewRowSubtitle: String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now))
        return "Woche \(week)" + (showsReviewHint ? " · neu" : "")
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
