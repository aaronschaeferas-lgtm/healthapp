import SwiftUI
import Combine

/// App-Fokus ist rein gesundheitsbezogen – Budget & Einkauf sowie Journal sind bewusst ausgebaut (sollen
/// später eine eigene, separate App werden) und deshalb nicht mehr verdrahtet: nur noch der frühere
/// "Fitness"-Tab, daher auch kein Tab-Switcher mehr. Die zugehörigen Views/Stores/Models (u.a.
/// `BudgetStore`, `TodoStore`, `HouseholdSyncStore`, `MonthlyBudgetCard`, `NutritionCard`, `TodoCard`)
/// bleiben unverändert im Projekt, damit sich die separate App später ohne Verlust daraus aufbauen lässt.
///
/// Premium-Update: Startseite mit Tagesform-Karte (Hero B), Abendmodus (20:00–03:59, Abend-Karte oben),
/// Morgen-Check-in (Banner + automatischer Start), Wochenrückblick-Hinweis und neuen Unterseiten, die sich
/// als eigene Ebene über die Startseite legen (die dahinter auf 96 % schrumpft – iOS-Sheet-Gefühl).
struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel
    // Hier statt in TrainingAvatarCard selbst gehalten, damit auch die Unterseiten (WorkoutsView,
    // WorkoutEntryView, TrainingDevelopmentView) dieselbe Historie sehen (z.B. sofort nach dem Speichern
    // einer Trainingseinheit).
    @StateObject private var trainingStore = TrainingAvatarStore()
    @StateObject private var apiKeySettings = APIKeySettingsStore()
    @StateObject private var fitnessBriefingStore = FitnessBriefingStore()
    @StateObject private var fitnessGoalsStore = FitnessGoalsStore()
    @StateObject private var nutritionGoalStore = NutritionGoalStore()
    @StateObject private var checkInStore = CheckInStore()
    @StateObject private var preferences = PremiumPreferences()
    @StateObject private var toast = ToastCenter()
    @StateObject private var plannerStore = PlannerStore()
    @StateObject private var calendarService = CalendarService()
    @StateObject private var weatherService = WeatherService()
    @StateObject private var googleHealthAuth: GoogleHealthAuthManager
    @State private var isRefreshing = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAPIKeySettings = false
    /// Aktuell geöffnete Premium-Unterseite (Schlaf, Erholung, Belastung, Stress, Rückblick, Check-in).
    @State private var screen: PremiumScreen?
    /// Minütlich aktualisierte Uhrzeit für Abendmodus, Banner und Rückblick-Hinweis.
    @State private var now = Date()
    /// Aktiver Bereich (Heute / Körperalter / Planer), zuletzt gewählter bleibt gemerkt.
    @AppStorage("hm.tab") private var tabRaw = RootTab.today.rawValue
    /// Bereiche, die schon einmal geöffnet wurden – erst dann werden sie aufgebaut (sonst fragte z.B. der
    /// Planer schon beim App-Start nach Kalender und Standort).
    @State private var visitedTabs: Set<RootTab> = []
    /// Erneutes Tippen auf den aktiven Bereich scrollt nach oben.
    @State private var scrollTokens: [RootTab: Int] = [:]

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    /// Tages-Intro (`DailyIntroView`): beim ersten Öffnen eines Tages zuerst der dunkle Hintergrund mit
    /// Lade-Ring (`waiting`), erst nach erfolgreich geladenen Werten das eigentliche Intro (`playing`).
    private enum IntroPhase: Equatable {
        case off
        case waiting
        case playing(start: Date)

        var start: Date? {
            if case .playing(let start) = self { return start }
            return nil
        }
    }
    private static let introDayKey = "hm.introDay"
    @State private var intro: IntroPhase
    /// Startseite sichtbar – während des Intros erst ab dessen Ende, damit ihre Einblend-Animationen
    /// danach laufen.
    @State private var homeRevealed: Bool
    /// Zählt hoch, damit geplante Intro-Schritte nach Überspringen/Abbruch verfallen.
    @State private var introToken = 0

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil, googleHealthAuth: GoogleHealthAuthManager? = nil) {
        let auth = googleHealthAuth ?? GoogleHealthAuthManager()
        _googleHealthAuth = StateObject(wrappedValue: auth)
        let introPending = UserDefaults.standard.string(forKey: Self.introDayKey) != CheckInDay.key(Date())
        _intro = State(initialValue: introPending ? .waiting : .off)
        _homeRevealed = State(initialValue: !introPending)
        _viewModel = StateObject(wrappedValue: viewModel ?? DashboardViewModel(googleHealthAuth: auth))
    }

    private var dataStore: HealthKitDataStore { viewModel.dataStore }
    private var tab: RootTab { RootTab(rawValue: tabRaw) ?? .today }

    private var glowStyle: ScreenGlowStyle {
        switch tab {
        case .today: return isEvening ? .homeEvening : .home
        case .age: return .age
        case .plan: return plannerStore.isMorningMode(now: now) ? .plannerMorning : .plannerEvening
        }
    }

    private var workoutRows: [WorkoutDisplayEntry] {
        WorkoutDisplayEntry.combined(history: trainingStore.history, activities: dataStore.strainHistory.flatMap(\.workouts))
    }

    private var journalTags: JournalTagSource {
        JournalTagSource(workoutRows: workoutRows, checkIns: checkInStore.entries)
    }
    private var isEvening: Bool { SleepPlan.isEvening(now) }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter.string(from: now)
    }

    /// Zeitabhängige Begrüßung (ohne die frühere leichte Drehung).
    private var greeting: String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: return "Guten Morgen"
        case 12..<18: return "Guten Mittag"
        case 18..<22: return "Guten Abend"
        default: return "Gute Nacht"
        }
    }

    private var sleepPlan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory, now: now)
    }

    /// Stress-Durchschnitt des Tages, zu dem der Abend gehört (nach Mitternacht: der Vortag).
    private var eveningStressAverage: Double? {
        let calendar = Calendar.current
        let reference = calendar.component(.hour, from: now) < 4 ? calendar.date(byAdding: .day, value: -1, to: now) ?? now : now
        return dataStore.stressHistory.last { calendar.isDate($0.date, inSameDayAs: reference) }?.average
    }

    private var showsReviewHint: Bool {
        guard WeeklyReview.isHintWindow(now) else { return false }
        return preferences.reviewSeenWeek != WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
    }

    private func makeReview() -> WeeklyReview {
        let start = WeeklyReview.reviewWeekStart(now: now)
        return WeeklyReview.build(
            now: now,
            sleepHistory: dataStore.sleepHistory,
            recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory,
            stressHistory: dataStore.stressHistory,
            workoutRows: WorkoutDisplayEntry.combined(history: trainingStore.history, activities: dataStore.strainHistory.flatMap(\.workouts)),
            trainingDone: trainingStore.doneCount(inWeekOf: start),
            trainingGoal: fitnessGoalsStore.targetWeeklyWorkouts,
            checkIns: checkInStore.entries
        )
    }

    var body: some View {
        // Bewusst kein NavigationStack: Detailansichten laufen über .fullScreenCover() bzw. (Premium-
        // Unterseiten) als eigene Ebene in diesem ZStack.
        ZStack {
            ScreenGlow(style: glowStyle)
                .animation(.easeInOut(duration: 0.3), value: tab)

            if homeRevealed {
                rootScreens
                    .scaleEffect(screen == nil ? 1 : 0.96)
                    .opacity(screen == nil ? 1 : 0.6)
                    .allowsHitTesting(screen == nil)
            }

            VStack {
                Spacer()
                RootTabBar(selection: tab, onSelect: selectTab)
                    .padding(.bottom, 10)
                    .offset(y: screen == nil ? 0 : 140)
                    .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.3), value: screen == nil)
            }
            .ignoresSafeArea(.keyboard)
            .opacity(homeRevealed ? 1 : 0)
            .animation(PremiumMotion.ease(0.8).delay(0.3), value: homeRevealed)
            .zIndex(1)


            if let screen {
                premiumScreen(screen)
                    .transition(.move(edge: .bottom))
                    .zIndex(2)
            }

            ToastOverlay(center: toast, bottomPadding: screen == nil ? 100 : 28)
                .zIndex(3)

            if intro != .off {
                DailyIntroView(
                    start: intro.start,
                    dateText: dateText,
                    greeting: greeting,
                    score: dayFormScore,
                    headline: PremiumInsights.dayHeadline(recovery: dataStore.todayRecovery?.recoveryScore),
                    onSkip: skipIntro
                )
                .transition(.opacity)
                .zIndex(3.5)
            }

            // Lade-Anzeige: Farbring um die Dynamic Island, solange Health-Daten laden.
            IslandRing(isLoading: viewModel.isLoading)
                .zIndex(4)
        }
        .alert("Fehler", isPresented: .constant(viewModel.errorMessage != nil), actions: {
            Button("OK") { viewModel.errorMessage = nil }
        }, message: {
            Text(viewModel.errorMessage ?? "")
        })
        // EINE einzige zentrale "Fertig"-Taste über der Tastatur für die ganze App. Mehrere Karten, die
        // jede für sich eine eigene `.toolbar(placement: .keyboard)` registrieren, lässt SwiftUI zu einer
        // mehrfach angezeigten, dabei nicht mehr zuverlässig funktionierenden Tastenreihe verschmelzen,
        // sobald mehr als eine dieser Karten gleichzeitig eingehängt ist. Mit genau einer Registrierung
        // hier und `KeyboardDismiss.now()` (löst den First Responder, unabhängig von dessen konkretem
        // FocusState) als Aktion gibt es nur noch diesen einen Button, der zuverlässig das jeweils aktive
        // Feld schließt.
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { KeyboardDismiss.now() }
            }
        }
        .sheet(isPresented: $showingAPIKeySettings) {
            APIKeySettingsSheet(settings: apiKeySettings, goalsStore: fitnessGoalsStore, nutritionGoalStore: nutritionGoalStore, googleHealthAuth: googleHealthAuth)
        }
        .task {
            await viewModel.requestAuthorizationAndLoad()
            await viewModel.exportPendingLiveWorkouts(store: trainingStore)
            await rescheduleReminderIfNeeded()
            await PlannerReminders.reschedule(routines: plannerStore.routines, windDown: sleepPlan.windDown)
        }
        .onAppear {
            visitedTabs.insert(tab)
            if intro == .waiting { armIntroTimeout() }
            promptCheckInIfNeeded()
        }
        // Tages-Intro: erst abspielen, wenn die Werte erfolgreich geladen wurden.
        .onChange(of: viewModel.isLoading) { _, loading in
            guard !loading, intro == .waiting else { return }
            if viewModel.errorMessage != nil {
                endIntro(markPlayed: false)
            } else if dataStore.today != nil || dataStore.todayRecovery != nil {
                startIntro()
            } else {
                endIntro(markPlayed: true)
            }
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            if message != nil, intro == .waiting { endIntro(markPlayed: false) }
        }
        .onReceive(minuteTimer) { date in
            now = date
            fitnessBriefingStore.expireIfStale(now: date)
        }
        // Live-Krafttrainings warten auf den Puls der Uhr (siehe `exportPendingLiveWorkouts`) – bei jedem
        // Zurückkehren in die App erneut prüfen, ohne gleich die ganze Historie neu zu laden.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            now = Date()
            fitnessBriefingStore.expireIfStale()
            // App lief über Nacht im Hintergrund weiter: erstes Öffnen des neuen Tages → Intro + Neuladen.
            if intro == .off, UserDefaults.standard.string(forKey: Self.introDayKey) != CheckInDay.key(now) {
                screen = nil
                homeRevealed = false
                intro = .waiting
                armIntroTimeout()
                Task { await viewModel.refresh() }
            }
            promptCheckInIfNeeded()
            Task { await viewModel.exportPendingLiveWorkouts(store: trainingStore) }
            // Planer: Termine/Wetter können sich seit dem letzten Öffnen geändert haben.
            if visitedTabs.contains(.plan) {
                Task {
                    await calendarService.refresh(trainingNames: trainingStore.templates.map(\.name))
                    await weatherService.refresh()
                }
            }
        }
    }

    // MARK: - Bereiche

    @ViewBuilder
    private var rootScreens: some View {
        ZStack {
            homeScroll
                .modifier(RootVisibility(isActive: tab == .today))
            if visitedTabs.contains(.age) {
                BodyAgeView(
                    dataStore: dataStore,
                    preferences: preferences,
                    strengthDates: workoutRows.filter { $0.type == .kraft }.map(\.date),
                    scrollToTopToken: scrollTokens[.age] ?? 0,
                    onToast: { toast.show($0) }
                )
                .modifier(RootVisibility(isActive: tab == .age))
            }
            if visitedTabs.contains(.plan) {
                PlannerView(
                    planner: plannerStore,
                    calendar: calendarService,
                    weather: weatherService,
                    dataStore: dataStore,
                    preferences: preferences,
                    trainingNames: trainingStore.templates.map(\.name),
                    scrollToTopToken: scrollTokens[.plan] ?? 0,
                    onToast: { toast.show($0) },
                    onOpen: openScreen
                )
                .modifier(RootVisibility(isActive: tab == .plan))
            }
        }
    }

    private func selectTab(_ target: RootTab) {
        if target == tab {
            scrollTokens[target, default: 0] += 1
            return
        }
        visitedTabs.insert(target)
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)) { tabRaw = target.rawValue }
    }

    /// In den Planer wechseln (z.B. von der Abend-Karte oder nach dem Check-in) und den Modus setzen.
    private func openPlanner(morning: Bool) {
        plannerStore.setMode(morning: morning)
        if screen != nil { close() }
        selectTab(.plan)
    }

    private var eveningRoutineProgress: (done: Int, total: Int) {
        let calendar = Calendar.current
        let day = calendar.component(.hour, from: now) < 4 ? (calendar.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let state = plannerStore.state(for: day)
        let steps = plannerStore.routines.evening
        return (steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count, steps.count)
    }

    // MARK: - Startseite

    private var homeScroll: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                    .id("top")
                    .fadeUp(0)

                if isEvening {
                    EveningCard(
                        plan: sleepPlan,
                        todayStrain: sleepPlan.strainReference,
                        stressAverage: eveningStressAverage,
                        reminderOn: preferences.windDownReminder,
                        onDetails: { openScreen(.sleep) },
                        onToggleReminder: setReminder,
                        routineDone: eveningRoutineProgress.done,
                        routineTotal: eveningRoutineProgress.total,
                        onRoutine: { openPlanner(morning: false) }
                    )
                    .fadeUp(1)
                }

                if showsReviewHint {
                    WeeklyReviewHintCard(
                        weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: WeeklyReview.reviewWeekStart(now: now)),
                        subtitle: makeReview().headline.trimmingCharacters(in: CharacterSet(charactersIn: ".")),
                        action: { openScreen(.review) }
                    )
                    .fadeUp(1)
                }

                if !isEvening && checkInStore.showsBanner(now: now) && screen != .checkIn {
                    CheckInBanner { openScreen(.checkIn) }
                        .fadeUp(1)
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
                .fadeUp(2)

                TrendCard(
                    recoveryHistory: dataStore.recoveryHistory,
                    strainHistory: dataStore.strainHistory,
                    userProfile: dataStore.userProfile,
                    goalsStore: fitnessGoalsStore,
                    nutritionGoalStore: nutritionGoalStore,
                    onSaveWeight: { kg in await viewModel.saveWeight(kg) }
                )
                .fadeUp(3)

                VitalzeichenCard(recoveryHistory: dataStore.recoveryHistory)
                    .fadeUp(4)

                TrainingAvatarCard(
                    store: trainingStore,
                    goalsStore: fitnessGoalsStore,
                    strainHistory: dataStore.strainHistory,
                    recoveryHistory: dataStore.recoveryHistory,
                    maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate()
                )
                .fadeUp(5)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 120)
        }
        // Rein optisch: der Scroll-Indikator am rechten Rand wurde als störend empfunden.
        .scrollIndicators(.hidden)
        .onChange(of: scrollTokens[.today] ?? 0) { _, _ in
            withAnimation(.premium(0.6)) { proxy.scrollTo("top", anchor: .top) }
        }
        }
    }

    private var header: some View {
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
                    showingAPIKeySettings = true
                }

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

    // MARK: - Unterseiten

    private func openScreen(_ target: PremiumScreen) {
        if target == .review {
            preferences.reviewSeenWeek = WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
        }
        withAnimation(PremiumMotion.push) { screen = target }
    }

    private func close() {
        withAnimation(PremiumMotion.pop) { screen = nil }
    }

    @ViewBuilder
    private func premiumScreen(_ target: PremiumScreen) -> some View {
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
                onPlanDay: { openPlanner(morning: true) }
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

    // MARK: - Tages-Intro

    /// Mittelwert aus Schlaf und Erholung (wie in der Tagesform-Karte).
    private var dayFormScore: Int? {
        let values = [dataStore.today?.sleepPerformanceScore, dataStore.todayRecovery?.recoveryScore].compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return Int((values.reduce(0, +) / Double(values.count)).rounded())
    }

    private func startIntro() {
        introToken += 1
        let token = introToken
        // Kurz nach dem Aufleuchten des Lade-Rings starten.
        let start = Date().addingTimeInterval(0.35)
        intro = .playing(start: start)
        UserDefaults.standard.set(CheckInDay.key(Date()), forKey: Self.introDayKey)
        let reveal = 0.35 + DailyIntroView.revealTime
        DispatchQueue.main.asyncAfter(deadline: .now() + reveal) {
            guard token == introToken else { return }
            homeRevealed = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35 + DailyIntroView.totalDuration) {
            guard token == introToken else { return }
            intro = .off
            promptCheckInIfNeeded()
        }
    }

    /// Tippen: Intro sofort beenden (während des Ladens ebenso – der Ring oben läuft dann weiter).
    private func skipIntro() {
        endIntro(markPlayed: true)
    }

    private func endIntro(markPlayed: Bool) {
        guard intro != .off else { return }
        introToken += 1
        if markPlayed {
            UserDefaults.standard.set(CheckInDay.key(Date()), forKey: Self.introDayKey)
        }
        homeRevealed = true
        withAnimation(.easeOut(duration: 0.4)) { intro = .off }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { promptCheckInIfNeeded() }
    }

    /// Sicherheitsnetz: Dauert das Laden ungewöhnlich lange, nach 25 s ohne Intro zur Startseite.
    private func armIntroTimeout() {
        let token = introToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) {
            guard token == introToken, intro == .waiting else { return }
            endIntro(markPlayed: false)
        }
    }

    // MARK: - Check-in, Erinnerung, Wochenziel

    /// Beim ersten Öffnen pro Kalendertag zwischen 04:00 und 12:00 startet der Check-in automatisch
    /// (600 ms nach dem Start). Danach bleibt bis 12:00 nur das Banner.
    private func promptCheckInIfNeeded() {
        // Während des Tages-Intros nicht – es fragt nach dessen Ende erneut.
        guard intro == .off else { return }
        guard checkInStore.shouldAutoPrompt(now: Date()) else { return }
        checkInStore.markPrompted(now: Date())
        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard screen == nil else { return }
            openScreen(.checkIn)
        }
    }

    private func setReminder(_ isOn: Bool) {
        preferences.windDownReminder = isOn
        let plan = sleepPlan
        guard isOn else {
            BedtimeReminder.cancel()
            toast.show("Erinnerung entfernt")
            return
        }
        Task {
            let scheduled = await BedtimeReminder.schedule(windDown: plan.windDown, bedtime: plan.bedtime)
            if scheduled {
                toast.show("Erinnerung um \(PremiumFormat.time(plan.windDown)) gesetzt")
            } else {
                preferences.windDownReminder = false
                toast.show("Mitteilungen sind für die App ausgeschaltet")
            }
        }
    }

    /// Die Runterfahr-Zeit ändert sich täglich (Belastung, Schlafschuld) – nach jedem Laden neu planen.
    private func rescheduleReminderIfNeeded() async {
        guard preferences.windDownReminder else { return }
        let plan = sleepPlan
        await BedtimeReminder.schedule(windDown: plan.windDown, bedtime: plan.bedtime)
    }

    /// Tage der Rückblick-Woche mit Journal-Eintrag.
    private var journalDaysInReviewWeek: Int {
        let start = WeeklyReview.reviewWeekStart(now: now)
        return (0..<7).filter { offset in
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: start) else { return false }
            return plannerStore.state(for: day).hasJournalContent
        }.count
    }

    private func setWeekFocus() {
        let review = makeReview()
        preferences.weekFocus = review.focus.title
        toast.show("Wochenziel gesetzt")
    }
}

#Preview {
    DashboardView()
}

/// Blendet einen Bereich weich ein/aus (Deckkraft + 6 pt Versatz), ohne ihn abzubauen – so bleibt die
/// Scroll-Position je Bereich erhalten.
private struct RootVisibility: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isActive ? 1 : 0)
            .offset(y: isActive ? 0 : 6)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }
}
