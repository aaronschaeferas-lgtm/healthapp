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
    @StateObject private var plannerStore: PlannerStore
    @StateObject private var calendarService = CalendarService()
    @StateObject private var weatherService = WeatherService()
    @StateObject private var googleHealthAuth: GoogleHealthAuthManager
    @State private var isRefreshing = false
    @Environment(\.scenePhase) private var scenePhase
    /// Einstellungen (Teil 11) als Vollbild-Ebene; `settingsFocus` springt direkt zu einer Gruppe.
    @State private var showingSettings = false
    @State private var settingsFocus: AppSettingsView.Section?
    /// App-Tour (Teil 11): beim allerersten Start nach der Start-Animation, danach nur über die Einstellungen.
    @State private var onboarding: OnboardingStage?
    @State private var onboardingPending: Bool
    @AppStorage(AppSettings.goalsSetKey) private var goalsSet = false
    @AppStorage(AppSettings.sleepSetKey) private var sleepSet = false
    /// Sprung der Startseite (Tour-Demo der Bereichs-Leiste).
    @State private var homeJump = FocusJump()
    /// Aktuell geöffnete Premium-Unterseite (Schlaf, Erholung, Belastung, Stress, Rückblick, Check-in).
    @State private var screen: PremiumScreen?
    /// Minütlich aktualisierte Uhrzeit für Abendmodus, Banner und Rückblick-Hinweis.
    @State private var now = Date()
    /// Aktiver Bereich (Heute / AyriAge / Planer), zuletzt gewählter bleibt gemerkt.
    @AppStorage("hm.tab") private var tabRaw = RootTab.today.rawValue
    /// Bereiche, die schon einmal geöffnet wurden – erst dann werden sie aufgebaut (sonst fragte z.B. der
    /// Planer schon beim App-Start nach Kalender und Standort).
    @State private var visitedTabs: Set<RootTab> = []
    /// Erneutes Tippen auf den aktiven Bereich scrollt nach oben.
    @State private var scrollTokens: [RootTab: Int] = [:]
    /// Bereich im Fokus auf der Startseite (bleibt beim Öffnen von Unterseiten erhalten).
    /// Erhöhen → Startseite zurück auf den ersten Bereich (Fokus selbst lebt in `FocusStackView`).
    @State private var homeResetToken = 0

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    /// Start-Animation & Morgen-Tour (Teil 7): Bei jedem Kaltstart und nach mehr als 30 Min. im
    /// Hintergrund läuft der Splash (`StartSplashView`), bis die Daten da sind; am ersten Start des Tages
    /// vor 14 Uhr stattdessen die Morgen-Tour (`MorningTourView`).
    private enum Launch: Equatable { case idle, splash, tour, evening }
    private static let tourDayKey = "hm.tourDate"
    /// Abend ("yyyy-MM-dd", nach Mitternacht der Vortag), an dem das Abend-Intro (Teil 8) zuletzt lief.
    private static let eveningDayKey = "hm.eveningDate"
    @State private var launch: Launch
    @State private var splashSince = Date()
    @State private var splashReadyAt: Date?
    @State private var splashExitAt: Date?
    /// Startseite sichtbar – während Splash/Tour erst ab deren Ende, damit ihre Einblendungen danach laufen.
    @State private var homeRevealed: Bool
    /// Zählt hoch, damit geplante Splash-Schritte nach einem Neustart des Ablaufs verfallen.
    @State private var launchToken = 0
    /// Daten seit dem letzten Start/Neuladen fertig geladen (Tour-Schritt 1 wartet darauf).
    @State private var dataLoaded = false
    @State private var backgroundedAt: Date?
    /// Check-in wurde aus der Tour heraus geöffnet (Tour ist so lange ausgeblendet).
    @State private var tourCheckInActive = false
    @State private var tourCheckInReturn = 0
    /// AyriAge-Enthüllung läuft (Navigationsleiste blendet erst danach ein).
    @State private var ageRevealActive = false
    @AppStorage("hm.tourDate") private var tourDate = ""
    @AppStorage("hm.eveningDate") private var eveningDate = ""
    /// Bildschirmposition des Mond-Symbols im Abendroutine-Kasten (Ziel der Mond-Animation).
    @State private var eveningMoonTarget: CGRect = .zero
    @AppStorage("hm.userName") private var userName = ""

    // Wochenplanung (Teil 10)
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    @ObservedObject private var notifications = NotificationRouter.shared
    /// Offener Wochenplanungs-Ablauf (Vollbild-Ebene, fährt von unten ein).
    @State private var weekPlanModel: WeekPlanFlowModel?
    /// Termine der kommenden Woche für den Untertitel der Karte (nur bei erteiltem Kalenderzugriff).
    @State private var nextWeekEventCount: Int?
    /// Vorlage aus einer angetippten Trainings-Erinnerung → "Workout hinzufügen" mit dieser Vorlage.
    @State private var reminderTemplate: WorkoutTemplate?
    @AppStorage("hm.ai.sendEventTitles") private var sendEventTitles = false

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil, googleHealthAuth: GoogleHealthAuthManager? = nil) {
        let auth = googleHealthAuth ?? GoogleHealthAuthManager()
        _googleHealthAuth = StateObject(wrappedValue: auth)
        let planner = PlannerStore()
        _plannerStore = StateObject(wrappedValue: planner)
        // Erster Start: Das Onboarding ersetzt heute Morgen-Tour und Abend-Intro.
        let onboardingDue = AppSettings.onboardingDue
        if onboardingDue {
            UserDefaults.standard.set(CheckInDay.key(Date()), forKey: Self.tourDayKey)
            UserDefaults.standard.set(CheckInDay.key(Self.eveningDay(Date())), forKey: Self.eveningDayKey)
        }
        _onboardingPending = State(initialValue: onboardingDue)
        _launch = State(initialValue: Self.initialLaunch(planner: planner))
        _homeRevealed = State(initialValue: false)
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
            .opacity(homeRevealed && !ageRevealActive ? 1 : 0)
            .animation(PremiumMotion.ease(0.8).delay(0.3), value: homeRevealed)
            .zIndex(1)


            if let screen {
                premiumScreen(screen)
                    .transition(.move(edge: .bottom))
                    .zIndex(2)
            }

            if let weekPlanModel {
                WeekPlanFlowView(model: weekPlanModel, onClose: closeWeekPlan)
                    .transition(.move(edge: .bottom))
                    .zIndex(2.5)
            }

            ToastOverlay(center: toast, bottomPadding: screen == nil ? 100 : 28)
                .zIndex(3)

            if launch == .splash {
                StartSplashView(loadingSince: splashSince, readyAt: splashReadyAt, exitAt: splashExitAt)
                    .zIndex(3.5)
            }

            if launch == .tour {
                MorningTourView(
                    data: tourData,
                    dataReady: dataLoaded,
                    canCheckIn: checkInStore.todayEntry == nil,
                    isHidden: tourCheckInActive,
                    checkInReturnToken: tourCheckInReturn,
                    generate: generateAyriBriefing,
                    onCheckIn: {
                        tourCheckInActive = true
                        openScreen(.checkIn)
                    },
                    routineDone: morningRoutineProgress.done,
                    routineTotal: morningRoutineProgress.total,
                    onOpenPlanner: {
                        plannerStore.setMode(morning: true)
                        visitedTabs.insert(.plan)
                        tabRaw = RootTab.plan.rawValue
                    },
                    onCloseStart: {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { homeRevealed = true }
                    },
                    onFinished: finishTour
                )
                .transition(.opacity)
                .zIndex(3.6)
            }

            if launch == .evening {
                EveningIntroView(
                    content: eveningIntroContent,
                    dataReady: dataLoaded,
                    dashboardTarget: eveningMoonTarget,
                    weekPlan: eveningWeekPlanOption,
                    onChoose: chooseEvening,
                    onFinished: { launch = .idle }
                )
                .transition(.opacity)
                .zIndex(3.6)
            }

            // Lade-Anzeige: Farbring um die Dynamic Island, solange Health-Daten laden.
            // Beim Kaltstart läuft nur die Start-Animation; der Ring übernimmt danach (Aktualisieren,
            // Briefing, Weiterladen nach Zeitüberschreitung des Splashs).
            IslandRing(isLoading: viewModel.isLoading && launch == .idle)
                .zIndex(4)
        }
        // App-Tour über allem (misst ihre Ziele per Anker), darüber nur noch die Einstellungen.
        .overlayPreferenceValue(TourTargetKey.self) { anchors in
            onboardingLayer(anchors)
        }
        .overlay { settingsLayer }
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
        .task {
            await viewModel.requestAuthorizationAndLoad()
            await viewModel.exportPendingLiveWorkouts(store: trainingStore)
            await rescheduleReminderIfNeeded()
            await PlannerReminders.reschedule(routines: plannerStore.routines, windDown: sleepPlan.windDown)
            let sundayPrompt = UserDefaults.standard.object(forKey: AppSettings.weekPlanReminderKey) as? Bool ?? true
            await WeekPlanReminders.scheduleSundayPrompt(enabled: sundayPrompt, requestPermission: false)
        }
        .onAppear {
            visitedTabs.insert(tab)
            if launch == .splash { armSplashTimeout() }
            if launch == .tour { refreshTourContext() }
        }
        .onChange(of: viewModel.isLoading) { _, loading in
            guard !loading else { return }
            dataLoaded = true
            if launch == .splash { splashReady() }
            // Tour ohne Werte ergibt keinen Sinn – dann direkt zur Startseite (Tour später über die Zeile).
            if launch == .tour, dataStore.today == nil, dataStore.todayRecovery == nil { abortTour() }
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            guard message != nil else { return }
            dataLoaded = true
            if launch == .splash { splashReady() }
            if launch == .tour { abortTour() }
        }
        .onReceive(minuteTimer) { date in
            now = date
            fitnessBriefingStore.expireIfStale(now: date)
        }
        // Live-Krafttrainings warten auf den Puls der Uhr (siehe `exportPendingLiveWorkouts`) – bei jedem
        // Zurückkehren in die App erneut prüfen, ohne gleich die ganze Historie neu zu laden.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { backgroundedAt = Date() }
            guard phase == .active else { return }
            now = Date()
            fitnessBriefingStore.expireIfStale()
            // Mehr als 30 Min. im Hintergrund: wie ein Kaltstart (Splash bzw. am neuen Tag die Tour) + Neuladen.
            if launch == .idle, let backgroundedAt, now.timeIntervalSince(backgroundedAt) > 30 * 60 {
                beginLaunch(Self.launchMode(planner: plannerStore, now: now))
                Task { await viewModel.refresh() }
            }
            backgroundedAt = nil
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
                    isActive: tab == .age && homeRevealed,
                    onRevealChange: { ageRevealActive = $0 },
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
                    onOpen: openScreen,
                    onToggleReminder: setReminder
                )
                .modifier(RootVisibility(isActive: tab == .plan))
            }
        }
        // Erster Start: nach der Start-Animation das Onboarding (danach nie wieder automatisch).
        .onChange(of: launch) { _, mode in
            guard mode == .idle, onboardingPending else { return }
            onboardingPending = false
            UserDefaults.standard.set(true, forKey: AppSettings.onboardingDoneKey)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { setOnboarding(.welcome) }
        }
        // Wochenplan: Status der Einheiten aus den absolvierten Workouts.
        .onAppear { weekPlans.refreshStatuses(workouts: workoutRows) }
        .onChange(of: workoutRows.count) { _, _ in weekPlans.refreshStatuses(workouts: workoutRows) }
        // Angetippte Trainings-Erinnerung → "Workout hinzufügen" mit der Vorlage.
        .onReceive(notifications.$pendingTemplate) { name in
            guard let name else { return }
            notifications.pendingTemplate = nil
            if let template = trainingStore.templates.first(where: { $0.name == name }) {
                reminderTemplate = template
            }
        }
        .fullScreenCover(item: $reminderTemplate) { template in
            WorkoutEntryView(store: trainingStore, goalsStore: fitnessGoalsStore, initialTemplate: template)
        }
    }

    // MARK: - App-Tour & Einstellungen (Teil 11)

    @ViewBuilder
    private func onboardingLayer(_ anchors: [TourTarget: Anchor<CGRect>]) -> some View {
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

    @ViewBuilder
    private var settingsLayer: some View {
        if showingSettings {
            AppSettingsView(
                focus: settingsFocus,
                goalsStore: fitnessGoalsStore,
                nutritionGoalStore: nutritionGoalStore,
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
                onClose: closeSettings
            )
            .transition(.move(edge: .bottom))
        }
    }

    private func setOnboarding(_ stage: OnboardingStage?) {
        withAnimation(.easeOut(duration: 0.35)) { onboarding = stage }
    }

    /// Station öffnen: Startseite sichtbar, Stationen 1–3 setzen den Fokus auf die Tagesform, Station 4
    /// zeigt kurz das Prinzip der Leiste (springt zu "Ziele" und zurück).
    private func goToStation(_ index: Int) {
        if tab != .today { tabRaw = RootTab.today.rawValue }
        if screen != nil { withAnimation(PremiumMotion.pop) { screen = nil } }
        if index <= 2 { homeResetToken += 1 }
        setOnboarding(.station(index))
        guard index == 3 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            guard onboarding == .station(3) else { return }
            homeJump.go(to: 1)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                guard onboarding == .station(3) else { return }
                homeJump.go(to: 0)
            }
        }
    }

    private func nextStation() {
        guard case .station(let index) = onboarding else { return }
        if index + 1 < TourStation.all.count {
            goToStation(index + 1)
        } else {
            setOnboarding(.ready)
        }
    }

    private func previousStation() {
        guard case .station(let index) = onboarding else { return }
        goToStation(max(0, index - 1))
    }

    private func skipOnboarding() {
        setOnboarding(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            toast.show("Die Tour findest du jederzeit in den Einstellungen")
        }
    }

    /// "Los geht's": Schleier weg, die Startseite baut sich mit der gewohnten Staffelung neu auf.
    private func finishOnboarding() {
        setOnboarding(nil)
        homeResetToken += 1
        homeRevealed = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { homeRevealed = true }
    }

    private func openSettings(_ section: AppSettingsView.Section?) {
        settingsFocus = section
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) { showingSettings = true }
    }

    private func closeSettings() {
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) { showingSettings = false }
    }

    /// "App-Tour ansehen": Einstellungen schließen, Tour ab Station 1.
    private func startTourFromSettings() {
        closeSettings()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { goToStation(0) }
    }

    private func rescheduleAllReminders() {
        Task {
            await PlannerReminders.reschedule(routines: plannerStore.routines, windDown: sleepPlan.windDown)
            await rescheduleReminderIfNeeded()
        }
    }

    // MARK: - Wochenplanung (Teil 10)

    private var weekPlanSubtitle: String {
        let goal = fitnessGoalsStore.targetWeeklyWorkouts
        if let count = nextWeekEventCount, count > 0 {
            return "\(goal) Einheiten um \(count) Termine"
        }
        return "\(goal) Einheiten um deinen Kalender"
    }

    /// Dritter Button im Abend-Intro: sonntags ab 19 Uhr, solange die Woche nicht geplant ist.
    private var eveningWeekPlanOption: EveningIntroView.WeekPlanOption? {
        let sundayEvening = Calendar.current.component(.weekday, from: now) == 1 && Calendar.current.component(.hour, from: now) >= 19
        guard sundayEvening || ProcessInfo.processInfo.arguments.contains("-forceWeekPlan"),
              let weekStart = weekPlans.needsPlanning(now: now) else { return nil }
        return EveningIntroView.WeekPlanOption(
            weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart),
            subtitle: weekPlanSubtitle
        )
    }

    private func openWeekPlan() {
        guard weekPlanModel == nil else { return }
        let weekStart = WeekPlanStore.planningWeekStart(now: now) ?? WeekPlan.weekStart(of: now)
        let model = WeekPlanFlowModel(
            input: weekPlanInput(weekStart: weekStart),
            calendar: calendarService,
            planner: plannerStore,
            apiKey: apiKeySettings.geminiApiKey
        )
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.5)) { weekPlanModel = model }
    }

    private func closeWeekPlan() {
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) { weekPlanModel = nil }
        homeResetToken += 1
    }

    /// Kontext für AyriAI und den Fallback-Planer.
    private func weekPlanInput(weekStart: Date) -> WeekPlanInput {
        let recovery = dataStore.recoveryHistory
        let strain = dataStore.strainHistory
        func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : Statistics.mean(values) }
        func trend(_ recent: [Double], _ before: [Double], threshold: Double) -> String {
            guard let a = mean(recent), let b = mean(before) else { return "flat" }
            if a - b > threshold { return "up" }
            if b - a > threshold { return "down" }
            return "flat"
        }
        let last7 = Array(recovery.suffix(7))
        let previous7 = Array(recovery.dropLast(7).suffix(7))

        // Bevorzugte Zeiten aus den bisherigen Einheiten (morgens zuerst, wenn meist morgens trainiert).
        let hours = trainingStore.history.suffix(30).map { Calendar.current.component(.hour, from: $0.date) }
        let morningCount = hours.filter { $0 < 11 }.count
        let eveningCount = hours.filter { $0 >= 16 }.count
        let morning: ClosedRange<Int> = 7 * 60...8 * 60
        let evening: ClosedRange<Int> = 18 * 60...20 * 60
        let preferred = morningCount > eveningCount ? [morning, evening] : [evening, morning]

        let stagnating = ExerciseProgress.build(history: trainingStore.history, templates: trainingStore.templates)
            .filter { $0.status == .stagnant }
            .map(\.name)
        let target = fitnessGoalsStore.targetWeightKg

        return WeekPlanInput(
            weekStart: weekStart,
            sessionsPerWeek: fitnessGoalsStore.targetWeeklyWorkouts,
            targetWeightKg: target > 0 ? target : nil,
            currentWeightKg: recovery.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
            stepsPerDay: fitnessGoalsStore.targetSteps,
            averageSteps: mean(strain.suffix(7).compactMap(\.steps)),
            templates: trainingStore.templates.map { WeekPlanInput.Template(name: $0.name, type: $0.type, exerciseNames: $0.exerciseNames) },
            history: workoutRows.map { WeekPlanInput.HistoryItem(date: $0.date, type: $0.type, title: $0.title, minutes: $0.durationMinutes, rpe: $0.rpe) },
            recoveryAverage7: mean(last7.map(\.recoveryScore)),
            recoveryTrend: trend(last7.map(\.recoveryScore), previous7.map(\.recoveryScore), threshold: 3),
            hrvTrend: trend(last7.compactMap(\.heartRateVariability), previous7.compactMap(\.heartRateVariability), threshold: 2),
            stagnating: stagnating,
            busy: nil,
            preferredTimes: preferred,
            lastWeekLoad: strain.isEmpty ? nil : strain.suffix(7).reduce(0) { $0 + $1.strainScore },
            sendTitles: sendEventTitles
        )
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

    /// Startseite im Fokus-Modus (Teil 9): Kopfzeile fest oben, darunter vier Bereiche, von denen immer
    /// einer im Fokus ist (`FocusStackView`).
    private var homeScroll: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .fadeUp(0)

            FocusStackView(sections: homeSections, resetToken: homeResetToken, jump: homeJump, railTourTarget: .homeRail)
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
        }
        .animation(.easeInOut(duration: 0.4), value: showsEveningBox)
        .animation(.easeInOut(duration: 0.4), value: showsMorningBox)
    }

    private var homeSections: [FocusSection] {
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
    private var dayFormSection: some View {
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

    // MARK: - Unterseiten

    private func openScreen(_ target: PremiumScreen) {
        if target == .review {
            preferences.reviewSeenWeek = WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
        }
        withAnimation(PremiumMotion.push) { screen = target }
    }

    private func close() {
        withAnimation(PremiumMotion.pop) { screen = nil }
        // Check-in aus der Tour heraus beendet → zurück in die Tour, Einschätzung startet automatisch.
        if tourCheckInActive {
            tourCheckInActive = false
            tourCheckInReturn += 1
        }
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

    // MARK: - Start-Animation & Morgen-Tour

    /// Tour fällig: heute noch nicht gesehen und vor 14 Uhr (Startargument `-forceTour` erzwingt sie).
    private static func tourDue(_ stored: String?, now: Date = Date()) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-forceTour") { return true }
        return stored != CheckInDay.key(now) && Calendar.current.component(.hour, from: now) < 14
    }

    /// Welche Start-Ebene: Morgen-Tour (vor 14 Uhr, erster Start), Abend-Intro (ab 20 Uhr, erster Start am
    /// Abend) oder die normale Start-Animation.
    private static func launchMode(planner: PlannerStore, now: Date = Date()) -> Launch {
        if tourDue(UserDefaults.standard.string(forKey: tourDayKey), now: now) { return .tour }
        if eveningDue(planner: planner, now: now) { return .evening }
        return .splash
    }

    private static func initialLaunch(planner: PlannerStore) -> Launch { launchMode(planner: planner) }

    /// Der Kalendertag, zu dem der Abend gehört (bis 03:59 der Vortag).
    private static func eveningDay(_ now: Date = Date()) -> Date {
        let calendar = Calendar.current
        return calendar.component(.hour, from: now) < 4 ? (calendar.date(byAdding: .day, value: -1, to: now) ?? now) : now
    }

    /// Abend-Intro fällig: 20:00–03:59, an diesem Abend noch nicht gezeigt, Tag nicht abgeschlossen und
    /// Abendroutine nicht komplett (Startargument `-forceEvening` erzwingt es).
    private static func eveningDue(planner: PlannerStore, now: Date = Date()) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-forceEvening") { return true }
        guard SleepPlan.isEvening(now) else { return false }
        let day = eveningDay(now)
        guard UserDefaults.standard.string(forKey: eveningDayKey) != CheckInDay.key(day) else { return false }
        let state = planner.state(for: day)
        let steps = planner.routines.evening
        let complete = !steps.isEmpty && steps.allSatisfy { state.checks["e:" + $0.id.uuidString] == true }
        return !state.closed && !complete
    }

    private var eveningIntroContent: EveningIntroView.Content {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        let name = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        let plan = sleepPlan
        let state = plannerStore.state(for: Self.eveningDay(now))
        let strain = dataStore.todayStrain
        let progress = eveningRoutineProgress
        return EveningIntroView.Content(
            dateText: formatter.string(from: now),
            greeting: name.isEmpty ? "Guten Abend" : "Guten Abend, \(name)",
            bedtime: plan.bedtime,
            windDown: plan.windDown,
            wake: plan.wake,
            steps: strain?.steps.map { PremiumFormat.num($0) } ?? "–",
            strain: strain.map { PremiumFormat.fix($0.strainScore) } ?? "–",
            top3: state.top3.isEmpty ? "–" : "\(state.top3.filter(\.done).count)/\(state.top3.count)",
            routineDone: progress.done,
            routineTotal: progress.total
        )
    }

    private func chooseEvening(_ choice: EveningIntroView.Choice) {
        eveningDate = CheckInDay.key(Self.eveningDay(now))
        homeResetToken += 1
        switch choice {
        case .planner:
            plannerStore.setMode(morning: false)
            visitedTabs.insert(.plan)
            tabRaw = RootTab.plan.rawValue
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { homeRevealed = true }
        case .dashboard:
            tabRaw = RootTab.today.rawValue
            homeRevealed = true
        case .weekPlan:
            tabRaw = RootTab.today.rawValue
            homeRevealed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { openWeekPlan() }
        }
    }

    /// Abendroutine-Kasten: ab 20 Uhr, solange die Routine offen und der Tag nicht abgeschlossen ist.
    private var showsEveningBox: Bool {
        guard isEvening else { return false }
        // Sonntagabend ersetzt die Wochenplanungs-Karte den Kasten, bis die Woche geplant ist.
        if Calendar.current.component(.weekday, from: now) == 1, weekPlans.needsPlanning(now: now) != nil { return false }
        let progress = eveningRoutineProgress
        guard progress.total > 0, progress.done < progress.total else { return false }
        return !plannerStore.state(for: Self.eveningDay(now)).closed
    }

    /// Morgenroutine = Los-Check des Planers (immer dabei + heute automatisch ergänzt) und die Abfahrtszeit.
    private var morningRoutineProgress: (done: Int, total: Int, departure: Date, departed: Bool) {
        let context = PlannerDayContext(date: now, events: calendarService.today, weather: weatherService.today, routines: plannerStore.routines)
        let state = plannerStore.state(for: now)
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        return (done, entries.count, context.departure, state.departedAt != nil)
    }

    /// Morgenroutine-Kasten: 04:00–13:59, solange der Los-Check offen ist und "Los" noch nicht gedrückt wurde.
    private var showsMorningBox: Bool {
        let hour = Calendar.current.component(.hour, from: now)
        guard hour >= 4, hour < 14 else { return false }
        let progress = morningRoutineProgress
        return progress.total > 0 && progress.done < progress.total && !progress.departed
    }

    /// Splash bzw. Tour neu starten (Rückkehr nach mehr als 30 Min. im Hintergrund).
    private func beginLaunch(_ mode: Launch) {
        launchToken += 1
        screen = nil
        homeRevealed = false
        dataLoaded = false
        splashSince = Date()
        splashReadyAt = nil
        splashExitAt = nil
        launch = mode
        if mode == .tour { refreshTourContext() }
        if mode == .splash { armSplashTimeout() }
    }

    /// Nach 8 s ohne Daten trotzdem zur Startseite; der Island-Ring übernimmt das Weiterladen.
    private func armSplashTimeout() {
        let token = launchToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            guard token == launchToken, launch == .splash, splashReadyAt == nil else { return }
            splashReady()
        }
    }

    /// Daten da: mindestens 700 ms Ladeanimation, dann Bögen schließen (ready), 450 ms später Ausflug (exit).
    private func splashReady() {
        guard launch == .splash, splashReadyAt == nil else { return }
        let token = launchToken
        let wait = max(0, 0.7 - Date().timeIntervalSince(splashSince))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard token == launchToken, launch == .splash, splashReadyAt == nil else { return }
            splashReadyAt = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                guard token == launchToken else { return }
                splashExitAt = Date()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    guard token == launchToken else { return }
                    homeRevealed = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    guard token == launchToken else { return }
                    launch = .idle
                }
            }
        }
    }

    /// Kalender und Wetter für "Dein Tag" laden – nur, wenn die Freigaben schon erteilt sind.
    private func refreshTourContext() {
        Task {
            await calendarService.refreshIfAuthorized(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refreshIfAuthorized()
        }
    }

    private var tourData: MorningTourData {
        MorningTourData.make(
            name: userName,
            dataStore: dataStore,
            sleepPlan: sleepPlan,
            events: calendarService.today,
            calendarGranted: calendarService.access == .granted,
            weather: weatherService.today,
            planner: plannerStore,
            now: now
        )
    }

    /// Tour manuell starten ("Deine Tagesübersicht ansehen").
    private func startTourManually() {
        dataLoaded = true
        refreshTourContext()
        withAnimation(.easeOut(duration: 0.3)) { launch = .tour }
    }

    private func finishTour(_ completed: Bool) {
        if completed { tourDate = CheckInDay.key(Date()) }
        homeResetToken += 1
        tourCheckInActive = false
        homeRevealed = true
        launch = .idle
    }

    /// Ohne Daten (Fehler oder leer) direkt zur Startseite – die Tour bleibt für heute offen.
    private func abortTour() {
        homeRevealed = true
        withAnimation(.easeOut(duration: 0.4)) { launch = .idle }
    }

    /// AyriAI: dieselbe Anfrage wie "Neu erstellen" im Fitness-Briefing; das Ergebnis wird heutiges Briefing.
    private func generateAyriBriefing() async throws -> String {
        let text = try await FitnessBriefingService.generateForNow(
            sleep: dataStore.today,
            recovery: dataStore.todayRecovery,
            todayStrain: dataStore.todayStrain,
            yesterdayStrain: dataStore.strainHistory.dropLast().last,
            recentRecovery: Array(dataStore.recoveryHistory.suffix(7)),
            recentStrain: Array(dataStore.strainHistory.suffix(7)),
            checkIn: checkInStore.todayEntry,
            apiKey: apiKeySettings.geminiApiKey
        )
        fitnessBriefingStore.save(text)
        return text
    }

    // MARK: - Check-in, Erinnerung, Wochenziel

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
