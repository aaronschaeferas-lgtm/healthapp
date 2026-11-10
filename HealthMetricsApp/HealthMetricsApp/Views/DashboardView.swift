import SwiftUI
import Combine

/// App-Fokus ist rein gesundheitsbezogen – Budget & Einkauf sowie Journal sind bewusst ausgebaut (sollen
/// später eine eigene, separate App werden) und deshalb nicht mehr verdrahtet: nur noch der frühere
/// "Fitness"-Tab, daher auch kein Tab-Switcher mehr. Die zugehörigen Views/Stores/Models (u.a.
/// `BudgetStore`, `TodoStore`, `HouseholdSyncStore`, `MonthlyBudgetCard`, `NutritionCard`, `TodoCard`)
/// bleiben unverändert im Ordner, damit sich die separate App später ohne Verlust daraus aufbauen lässt –
/// sind aber per `excludes` in project.yml aus dem Build genommen.
///
/// Premium-Update: Startseite mit Tagesform-Karte (Hero B), Abendmodus (20:00–03:59, Abend-Karte oben),
/// Morgen-Check-in (Banner + automatischer Start), Wochenrückblick-Hinweis und neuen Unterseiten, die sich
/// als eigene Ebene über die Startseite legen (die dahinter auf 96 % schrumpft – iOS-Sheet-Gefühl).
///
/// Aufgeteilt in Extensions: `+Home` (Startseite, Kopf, Unterseiten), `+Launch` (Start-Animation,
/// Morgen-Tour, Abend-Intro), `+WeekPlan` (Wochenplanung) und `+Onboarding` (App-Tour, Einstellungen).
/// Zustand und `body` bleiben hier.
struct DashboardView: View {
    @StateObject var viewModel: DashboardViewModel
    // Hier statt in TrainingAvatarCard selbst gehalten, damit auch die Unterseiten (WorkoutsView,
    // Trainingsablauf, TrainingDevelopmentView) dieselbe Historie sehen (z.B. sofort nach dem Speichern
    // einer Trainingseinheit).
    @StateObject var trainingStore = TrainingAvatarStore()
    @StateObject var apiKeySettings = APIKeySettingsStore()
    @StateObject var fitnessBriefingStore = FitnessBriefingStore()
    @StateObject var fitnessGoalsStore = FitnessGoalsStore()
    @StateObject var checkInStore = CheckInStore()
    @StateObject var preferences = PremiumPreferences()
    @StateObject var toast = ToastCenter()
    @StateObject var plannerStore: PlannerStore
    @StateObject var calendarService = CalendarService()
    @StateObject var weatherService = WeatherService()
    @StateObject var googleHealthAuth: GoogleHealthAuthManager
    /// Teil 12: Frag AyriAI (Unterhaltung bleibt für die Sitzung erhalten).
    @StateObject var askModel = AskAyriModel()
    /// Pull-to-Refresh läuft (Teil 12) – dann zeigt nur die Tropfen-Kugel das Laden, nicht der Island-Ring.
    @State var pullRefreshing = false
    @Environment(\.scenePhase) var scenePhase
    /// Einstellungen (Teil 11) als Vollbild-Ebene; `settingsFocus` springt direkt zu einer Gruppe.
    @State var showingSettings = false
    @State var settingsFocus: AppSettingsView.Section?
    /// App-Tour (Teil 11): beim allerersten Start nach der Start-Animation, danach nur über die Einstellungen.
    @State var onboarding: OnboardingStage?
    @State var onboardingPending: Bool
    @AppStorage(AppSettings.goalsSetKey) var goalsSet = false
    @AppStorage(AppSettings.sleepSetKey) var sleepSet = false
    /// Sprung der Startseite (Tour-Demo der Bereichs-Leiste).
    @State var homeJump = FocusJump()
    /// Teil 15: Reihenfolge der Bereiche (Startseite, AyriAge, Planer) und der offene Bearbeiten-Modus.
    @ObservedObject var layouts = LayoutStore.shared
    @State var editingLayout: LayoutPage?
    /// AyriAge-Wert für die Zahlen-Vorschau im Bearbeiten-Modus (beim Öffnen berechnet).
    @State var layoutEditNumber: String?
    /// Teil 17: offener Tagesrückblick (aus Abend-Intro, Planer oder Nacht).
    @State var reviewRequest: DayReviewRequest?
    /// Teil 18: erkannte Trainings (Karte auf der Startseite) und das offene "Training übernehmen".
    @ObservedObject var detection = TrainingDetectionStore.shared
    @ObservedObject var liveDetection = LiveTrainingDetection.shared
    @State var detectedSheet: DetectedSheetRequest?
    /// Teil 19: Pausenmodus (Wochenende, Urlaub, Krank) und das offene "Pause einlegen".
    @ObservedObject var pauseStore = PauseStore.shared
    @State var pauseSheet: PauseSheetRequest?
    var layoutEditing: Bool { editingLayout != nil }
    /// Nachtgold: Stapel der offenen Seiten (Schlaf, Erholung, Belastung, Rückblick …), oberste zuletzt.
    @State var screenStack: [ScreenRoute] = []
    /// Zeitpunkt des letzten Tab-Wechsels (Blöcke des neuen Bereichs steigen nacheinander auf).
    @State var tabSwitchAt: Date?
    /// Richtung des letzten Bereichswechsels (nach rechts +1, nach links −1).
    @State var stageDirection: CGFloat = 1
    /// Teil 21: AyriAge-Seite (Unterseite von Heute) nach dem Anpassen wieder auf den ersten Bereich.
    @State var ageResetToken = 0
    /// Fortschritt der Wischgeste der obersten Seite (0…1) – die Ansicht dahinter kommt dabei näher.
    @State var screenEdgeProgress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    /// Zwischenspeicher für `dayValues`.
    @State var dayMemo = DayValuesMemo()
    /// Minütlich aktualisierte Uhrzeit für Abendmodus, Banner und Rückblick-Hinweis.
    @State var now = Date()
    /// Aktiver Tab (Heute · Training · Ernährung · Tag), zuletzt gewählter bleibt gemerkt. Alte Werte
    /// ("today", "nutrition", "body" …) liest `RootTab` tolerant und schreibt sie beim Start neu.
    @AppStorage("hm.tab") var tabRaw = RootTab.home.rawValue
    /// Bereiche, die schon einmal geöffnet wurden – erst dann werden sie aufgebaut (sonst fragte z.B. der
    /// Planer schon beim App-Start nach Kalender und Standort).
    @State var visitedTabs: Set<RootTab> = []
    /// Erneutes Tippen auf den aktiven Bereich scrollt nach oben.
    @State var scrollTokens: [RootTab: Int] = [:]
    /// Bereich im Fokus auf der Startseite (bleibt beim Öffnen von Unterseiten erhalten).
    /// Erhöhen → Startseite zurück auf den ersten Bereich (Fokus selbst lebt in `FocusStackView`).
    @State var homeResetToken = 0

    /// Toleranz erlaubt iOS, das Aufwecken mit anderen Timern zu bündeln (spart Energie).
    let minuteTimer = Timer.publish(every: 60, tolerance: 5, on: .main, in: .common).autoconnect()

    /// Start-Animation & Morgen-Tour (Teil 7): Bei jedem Kaltstart und nach mehr als 30 Min. im
    /// Hintergrund läuft der Splash (`StartSplashView`), bis alles geladen ist; am ersten Start des Tages
    /// vor 14 Uhr stattdessen die Morgen-Tour (`MorningTourView`).
    enum Launch: Equatable { case idle, splash, tour, evening }
    static let tourDayKey = "hm.tourDate"
    /// Abend ("yyyy-MM-dd", nach Mitternacht der Vortag), an dem das Abend-Intro (Teil 8) zuletzt lief.
    static let eveningDayKey = "hm.eveningDate"
    @State var launch: Launch
    @State var splashSince = Date()
    @State var splashReadyAt: Date?
    @State var splashExitAt: Date?
    /// Startseite sichtbar – während Splash/Tour erst ab deren Ende, damit ihre Einblendungen danach laufen.
    @State var homeRevealed: Bool
    /// Zählt hoch, damit geplante Splash-Schritte nach einem Neustart des Ablaufs verfallen.
    @State var launchToken = 0
    /// Daten seit dem letzten Start/Neuladen fertig geladen (Tour-Schritt 1 wartet darauf).
    @State var dataLoaded = false
    /// Start-Arbeiten seit dem letzten Start fertig (frisches Laden, Ernährung, Erinnerungen, Ziele,
    /// Trainings-Erkennung) – erst dann endet der Splash, damit danach nichts mehr nachlädt und ruckelt.
    @State var startupDone = false
    /// Im Hintergrund gestartet (Ortsereignis, Hintergrund-Prüfung): beim ersten Öffnen wie ein Kaltstart.
    @State var startedHidden = false
    @State var backgroundedAt: Date?
    /// AyriAge-Enthüllung läuft (Navigationsleiste blendet erst danach ein).
    @State var ageRevealActive = false
    @AppStorage("hm.tourDate") var tourDate = ""
    @AppStorage("hm.eveningDate") var eveningDate = ""
    /// Bildschirmposition des Mond-Symbols im Abendroutine-Kasten (Ziel der Mond-Animation).
    @State var eveningMoonTarget: CGRect = .zero
    @AppStorage("hm.userName") var userName = ""

    // Wochenplanung (Teil 10)
    @ObservedObject var weekPlans = WeekPlanStore.shared
    /// Teil 20: Ziele (Bereich "Mein Ziel", Ziel-Detail).
    @ObservedObject var goalStore = GoalStore.shared
    /// Vela: Der Planer ist der Tab „Tag“. Erhöhen → Planer zurück auf den ersten Bereich (nach dem Anpassen).
    @State var plannerResetToken = 0
    @ObservedObject var dayPlans = DayPlanStore.shared
    /// Teil 22: offener Ablauf "Tag planen".
    @State var dayPlanModel: DayPlanFlowModel?
    @ObservedObject var notifications = NotificationRouter.shared
    /// Vela: laufendes Training für die Live-Leiste über der Tab Bar.
    @ObservedObject var workoutController = ActiveWorkoutController.shared
    /// Live-Leiste für dieses Training weggewischt.
    @State var hiddenLiveWorkoutID: UUID?
    // Vela · Heute
    @AppStorage(TodayMainMetric.storageKey) var todayMainRaw = TodayMainMetric.recovery.rawValue
    @State var showingBriefing = false
    /// Nachtgold: AyriAI-Chat offen (Tab-Leiste und Schnellzugriff gleiten weg, das Plasma wird ruhig).
    @State var showingAyriChat = false
    /// Seiten-Kontext, mit dem der Chat geöffnet wurde („Frag AyriAI zu …“).
    @State var ayriChatTopic: AskTopic?
    /// Die Einschätzung war beim Öffnen neu: Sie trägt im Chat „Neu“, bis er schließt.
    @State var ayriShowNewMark = false
    /// Zeitpunkt (Sekunden seit 1970) der zuletzt im Chat gesehenen Einschätzung – Neues zeigt den Punkt am Orb.
    @AppStorage("hm.ayri.seenBriefing") var ayriSeenBriefing: Double = 0
    @State var showingNowSlotList = false
    @State var todayBriefingLoading = false
    @State var todayBriefingFailed = false
    /// Skala füllt sich nur beim ersten Öffnen am Tag.
    @State var todayReveal = VelaDialReveal.shouldReveal("today")
    /// Offener Wochenplanungs-Ablauf (Vollbild-Ebene, fährt von unten ein).
    @State var weekPlanModel: WeekPlanFlowModel?
    /// Termine der kommenden Woche für den Untertitel der Karte (nur bei erteiltem Kalenderzugriff).
    @State var nextWeekEventCount: Int?
    @AppStorage("hm.ai.sendEventTitles") var sendEventTitles = false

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

    var dataStore: HealthKitDataStore { viewModel.dataStore }
    var tab: RootTab { RootTab(rawValue: tabRaw) ?? .home }

    var workoutRows: [WorkoutDisplayEntry] {
        WorkoutDisplayEntry.rows(store: trainingStore)
    }

    var journalTags: JournalTagSource {
        JournalTagSource(workoutRows: workoutRows, checkIns: checkInStore.entries)
    }
    /// Teil 13: Phase des Planers (Morgen/Tag/Abend/Nacht) aus Weck- und Bettzeit – auch die Startseite
    /// richtet Abendmodus, Abendroutine-Kasten und Atmosphäre danach.
    var plannerPhase: PlannerPhaseInfo { dayValues.phase }
    var isEvening: Bool { plannerPhase.phase == .evening || plannerPhase.phase == .night }
    var atmosphereKey: String {
        Atmosphere.key(now: now, recovery: dataStore.todayRecovery?.recoveryScore, phase: plannerPhase.phase)
            + (activePause.map { "|" + $0.type.rawValue } ?? "")
    }

    /// Teil 19: laufende Pause (Urlaub/Krank/Eigene vor Wochenende) – alle Module fragen über `PauseCenter`.
    var activePause: ActivePause? { PauseCenter.pauseAt(now) }

    var dateText: String { PremiumFormat.headerDate(now) }

    /// Zeitabhängige Begrüßung (ohne die frühere leichte Drehung).
    var greeting: String {
        if activePause?.type == .sick { return "Gute Besserung" }
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: return "Guten Morgen"
        case 12..<18: return "Guten Mittag"
        case 18..<22: return "Guten Abend"
        default: return "Gute Nacht"
        }
    }

    var sleepPlan: SleepPlan { dayValues.plan }

    /// Schlafplan und Planer-Phase werden pro Zeichnen an vielen Stellen gebraucht (Abendmodus,
    /// Atmosphäre, Kästen, Erinnerungen) – einmal je Minute bzw. Datenstand berechnet statt jedes Mal neu.
    var dayValues: (plan: SleepPlan, phase: PlannerPhaseInfo) {
        let key = DayValuesMemo.Key(
            now: now, revision: dataStore.historyRevision, profile: dataStore.userProfile,
            wake: AppSettings.wakeMinutes, need: AppSettings.sleepNeed, pause: pauseStore.revision
        )
        if let cached = dayMemo.values, dayMemo.key == key { return cached }
        let plan = SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory, now: now)
        let values = (plan: plan, phase: PlannerPhaseCalculator.current(now: now, plan: plan))
        dayMemo.key = key
        dayMemo.values = values
        return values
    }

    /// Stress-Durchschnitt des Tages, zu dem der Abend gehört (nach Mitternacht: der Vortag).
    var eveningStressAverage: Double? {
        let calendar = Calendar.current
        let reference = plannerPhase.logicalDay
        return dataStore.stressHistory.last { calendar.isDate($0.date, inSameDayAs: reference) }?.average
    }

    var showsReviewHint: Bool {
        guard WeeklyReview.isHintWindow(now) else { return false }
        return preferences.reviewSeenWeek != WeeklyReview.weekKey(for: WeeklyReview.reviewWeekStart(now: now))
    }

    /// Rückblick der jüngsten abgeschlossenen Woche bzw. – mit `weekStart` – einer früheren Woche (Archiv).
    func makeReview(weekStart: Date? = nil) -> WeeklyReview {
        // Ein Dienstag der Folgewoche ergibt genau diese Woche als Rückblicks-Woche.
        let reference = weekStart.flatMap { Calendar.current.date(byAdding: .day, value: 8, to: $0) } ?? now
        let start = WeeklyReview.reviewWeekStart(now: reference)
        return WeeklyReview.build(
            now: reference,
            sleepHistory: dataStore.sleepHistory,
            recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory,
            stressHistory: dataStore.stressHistory,
            workoutRows: WorkoutDisplayEntry.rows(store: trainingStore),
            trainingDone: trainingStore.doneCount(inWeekOf: start),
            trainingGoal: PauseCenter.weeklyGoal(base: fitnessGoalsStore.targetWeeklyWorkouts, weekContaining: start)
                ?? fitnessGoalsStore.targetWeeklyWorkouts,
            checkIns: checkInStore.entries
        )
    }

    var body: some View {
        // Bewusst kein NavigationStack: Detailansichten laufen über .fullScreenCover() bzw. (Premium-
        // Unterseiten) als eigene Ebene in diesem ZStack.
        ZStack {
            // Nachtgold: warmer Grund, darüber das Plasma im Ton des Bereichs, oben ein dunkler Verlauf für den Kopf.
            NGColor.ground
                .ignoresSafeArea()
            NGShellPlasma(mood: plasmaMood)
                .opacity(homeRevealed ? 1 : 0)
                .animation(.easeOut(duration: 1.8), value: homeRevealed)
            NGTopScrim()

            if homeRevealed {
                rootScreens
                    // Teil 15: Langes Drücken auf eine Karte öffnet den Bearbeiten-Modus der Seite.
                    .environment(\.layoutEditRequest, canEditLayout ? openLayoutEditor : nil)
                    // Teil 17: "Geführt beantworten" (Planer) und "Kurz nachtragen" (Nacht).
                    .environment(\.dayReviewRequest, { day, origin in openDayReview(day: day, origin: origin) })
                    // Platz für Tab Bar und Live-Leiste: Scroll-Inhalte enden darüber.
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Color.clear.frame(height: bottomChromeHeight)
                    }
                    // Im Bearbeiten-Modus tritt die Seite zurück (88 %, abgedunkelt).
                    .scaleEffect(layoutEditing && !reduceMotion && screen == nil ? 0.88 : 1)
                    .overlay {
                        VelaColor.scrim.opacity(layoutEditing ? 1 : 0)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                    }
                    // Nachtgold: hinter einer Seite weicht die Ansicht zurück (0,95, gerundet) und vereist.
                    .ngRecede(screen != nil, progress: screenStack.count == 1 ? screenEdgeProgress : 0)
                    .allowsHitTesting(screen == nil && !layoutEditing)
                    // Verdeckt (Unterseite, Bearbeiten, Einstellungen) → Dauer-Animationen anhalten.
                    .environment(\.decorativeMotion, screen == nil && !layoutEditing && !showingSettings)
            }

            if homeRevealed {
                // Eingeklappter Titel mit Scroll-Kante (folgt der Scroll-Lage des aktiven Bereichs).
                NGScrollEdge(title: tab.title, scrollKey: tab.rawValue, enabled: screen == nil && !layoutEditing)
                    .zIndex(0.9)
            }

            // Schnellzugriff oben rechts: AyriAI (Punkt bei Neuem) und Profil.
            NGQuickAccess(unread: ayriUnread, initials: profileInitials,
                          onAyri: { openAyriChat() }, onProfile: { openSettings(nil) })
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.trailing, NGLayout.margin)
                .opacity(quickAccessVisible ? 1 : 0)
                .scaleEffect(quickAccessVisible ? 1 : 0.92, anchor: .topTrailing)
                .allowsHitTesting(quickAccessVisible)
                .accessibilityHidden(!quickAccessVisible)
                .animation(.easeOut(duration: 0.42), value: quickAccessVisible)
                .zIndex(1)

            // Nachtgold: Tab-Leiste (4 Tabs) mit Live-Leiste bzw. Studio-Hinweis darüber.
            bottomChrome
                .ignoresSafeArea(.keyboard)
                .opacity(homeRevealed && !ageRevealActive ? 1 : 0)
                .animation(VelaMotion.enter(VelaMotion.slow), value: homeRevealed)
                .zIndex(1)

            // Nachtgold: Seiten stapeln sich; jede zoomt aus ihrer Zeile, Zurück schließt nur die oberste.
            ForEach(Array(screenStack.enumerated()), id: \.element.id) { index, route in
                let isTop = index == screenStack.count - 1
                premiumScreen(route.screen)
                    .modifier(NGZoomSwipe(progress: isTop ? $screenEdgeProgress : .constant(0), onDismiss: dismissScreen))
                    // Seite unter der obersten weicht zurück wie die Startseite.
                    .ngRecede(!isTop, progress: index == screenStack.count - 2 ? screenEdgeProgress : 0)
                    // AyriAge-Seite anpassen: die Seite tritt zurück wie die Startseite.
                    .overlay {
                        VelaColor.scrim.opacity(layoutEditing ? 1 : 0)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                    }
                    .allowsHitTesting(isTop && !layoutEditing)
                    .accessibilityHidden(!isTop)
                    .transition(.ngRoute(route, reduceMotion: reduceMotion))
                    .zIndex(2 + Double(index) * 0.01)
            }

            if let editingLayout {
                LayoutEditView(page: editingLayout, initialOrder: layouts.order(editingLayout), numberText: layoutEditNumber, onDone: closeLayoutEditor)
                    .id(editingLayout)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.04)))
                    .zIndex(2.4)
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
                    initialCheckIn: checkInStore.todayEntry,
                    onSaveCheckIn: { checkInStore.save($0) },
                    onQuestionsSeen: { checkInStore.markAsked() },
                    generate: generateAyriBriefing,
                    routineDone: morningRoutineProgress.done,
                    routineTotal: morningRoutineProgress.total,
                    onOpenPlanner: { openPlanner() },
                    onPlanDay: { openDayPlan() },
                    skipsQuestions: activePause.map { $0.effects.tour && $0.type != .weekend } ?? false,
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
                    onChoose: chooseEvening,
                    onFinished: { launch = .idle }
                )
                .transition(.opacity)
                .zIndex(3.6)
            }

            // Teil 22: "Tag planen" – über Heute und der ausklingenden Morgen-Tour.
            dayPlanLayer
                .zIndex(3.65)

            // Teil 17: Tagesrückblick als eigener Ablauf über allem (auch über dem ausklingenden Abend-Intro).
            if let reviewRequest {
                DayReviewFlowView(
                    planner: plannerStore,
                    calendar: calendarService,
                    request: reviewRequest,
                    context: dayReviewContext(for: reviewRequest.day),
                    onStartRoutine: {
                        closeDayReview()
                        openPlanner()
                    },
                    onPlanWeek: {
                        closeDayReview()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openWeekPlan() }
                    },
                    onClose: {
                        closeDayReview()
                        if tab != .home && tab != .day { selectTab(.home) }
                    }
                )
                .id(reviewRequest.id)
                .transition(.opacity)
                .zIndex(3.7)
            }

            // Vela: Laden zeigt Heute als Skeleton mit Tick-Spinner (statt Ring an der Dynamic Island).
        }
        // Profil im Schnellzugriff (und frühere Einstiege) öffnet die Einstellungen.
        .environment(\.velaOpenProfile, { openSettings(nil) })
        // Nachtgold: Alle Einstiege in AyriAI öffnen denselben Chat (Tab-Leiste und Schnellzugriff gleiten weg).
        .environment(\.askAyri, AskAyriAction { topic in openAyriChat(topic) })
        .environment(\.askAyriModel, askModel)
        .sheet(isPresented: $showingAyriChat, onDismiss: closeAyriChat) {
            AskAyriView(model: askModel, topic: ayriChatTopic)
                .environment(\.ayriBriefing, ayriBriefingMessage)
        }
        .background(
            GeometryReader { proxy in
                // Sichtbarer Bereich nur für "Karte wird Seite" – bewusst kein @State (jede Änderung, z.B. durch
                // die Tastatur, hätte die ganze Oberfläche neu gezeichnet).
                let _ = CardFrames.shared.setScreen(proxy.frame(in: .global))
                Color.clear
            }
            .ignoresSafeArea()
        )
        // App-Tour über allem (misst ihre Ziele per Anker), darüber nur noch die Einstellungen.
        .overlayPreferenceValue(TourTargetKey.self) { anchors in
            onboardingLayer(anchors)
        }
        // Vela: Einstellungen als großes Sheet aus dem Profil-Knopf.
        .sheet(isPresented: $showingSettings) {
            settingsContent
                .velaSheetStyle(detents: [.large])
                // Sheets erben die Tastatur-Leiste nicht – eigene "Fertig"-Taste für die Schlüssel-Felder.
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Fertig") { KeyboardDismiss.now() }
                    }
                }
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
        .sheet(item: $pauseSheet) { request in
            PauseSheet(request: request, onClose: { pauseSheet = nil }, onDone: { text in
                pauseSheet = nil
                toast.show(text)
            })
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
        // Pausen geändert → Erinnerungen (Los-Check, Abend, Training, Sonntag) neu planen.
        .onChange(of: pauseStore.revision) { _, _ in
            // Teil 20: An Pausen-Tagen stehen keine Ziel-Einheiten.
            GoalSchedule.syncCurrentWeek(history: trainingStore.history)
            reschedulePauseDependentReminders()
        }
        .sheet(item: $detectedSheet) { request in
            DetectedWorkoutSheet(
                candidate: request.candidate, initialType: request.type, store: trainingStore,
                onClose: { detectedSheet = nil },
                onContinue: { workout in continueDetected(request.candidate, workout: workout) }
            )
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
        .task {
            let token = launchToken
            let hidden = UIApplication.shared.applicationState == .background
            startedHidden = hidden
            // Früher zwei Abendroutine-Erinnerungen (Planer + Runterfahren) – jetzt nur noch eine.
            if plannerStore.routines.remindEvening {
                plannerStore.routines.remindEvening = false
                preferences.windDownReminder = true
            }
            await viewModel.requestAuthorizationAndLoad()
            // Teil 16: bisherige Kalorien aus Apple Health einmalig ins Ernährungstagebuch übernehmen.
            if dataStore.isAuthorized { await NutritionStore.shared.importFromHealthIfNeeded() }
            refreshNutritionGoals()
            await rescheduleReminderIfNeeded()
            await PlannerReminders.reschedule(routines: plannerStore.routines, windDown: sleepPlan.windDown)
            let sundayPrompt = UserDefaults.standard.object(forKey: AppSettings.weekPlanReminderKey) as? Bool ?? true
            await WeekPlanReminders.scheduleSundayPrompt(enabled: sundayPrompt, requestPermission: false)
            // Teil 20: abgelaufene Ziele ins Archiv, Ziel-Einheiten der laufenden Woche in den Wochenplan.
            GoalLifecycle.expireOverdue()
            GoalSchedule.syncCurrentWeek(history: trainingStore.history)
            // Im Hintergrund (Gerät meist gesperrt) fände die Suche nichts – das holt `relaunch` beim Öffnen nach.
            if !hidden { await catchUpTrainings() }
            if token == launchToken { completeStartup() }
        }
        .onAppear {
            askModel.configure(
                dataStore: dataStore, training: trainingStore, goals: fitnessGoalsStore,
                checkIns: checkInStore, apiKeys: apiKeySettings
            )
            // Vela: alten gespeicherten Tab-Wert ("today", "nutrition" …) in die neue ID übersetzen.
            if tabRaw != tab.rawValue { tabRaw = tab.rawValue }
            visitedTabs.insert(tab)
            if launch == .splash { armSplashTimeout() }
            if launch == .tour { refreshTourContext() }
        }
        .onChange(of: viewModel.isLoading) { _, loading in
            guard !loading else { return }
            dataLoaded = true
            finishSplashIfReady()
            // Tour ohne Werte ergibt keinen Sinn – dann direkt zur Startseite (Tour später über die Zeile).
            if launch == .tour, dataStore.today == nil, dataStore.todayRecovery == nil { abortTour() }
        }
        // Gesicherter Verlauf reicht bis heute: das Abend-Intro nicht auf das frische Laden warten lassen. Die
        // Start-Animation wartet dagegen auf alles (`completeStartup`), die Morgen-Tour auf das frische Laden –
        // sie erklärt die Werte der letzten Nacht.
        .onChange(of: viewModel.hasCurrentCachedData) { _, current in
            guard current, launch == .evening else { return }
            dataLoaded = true
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            guard message != nil else { return }
            Feedback.play(.error)
            dataLoaded = true
            finishSplashIfReady()
            if launch == .tour { abortTour() }
        }
        .onReceive(minuteTimer) { date in
            now = date
            fitnessBriefingStore.expireIfStale(now: date)
        }
        // Bei jedem
        // Zurückkehren in die App erneut prüfen, ohne gleich die ganze Historie neu zu laden.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { backgroundedAt = Date() }
            // Teil 18: Live-Prüfung jede Minute nur bei offener App, sonst Hintergrund-Prüfung planen.
            if phase != .inactive { LiveTrainingDetection.shared.setActive(phase == .active) }
            guard phase == .active else { return }
            now = Date()
            fitnessBriefingStore.expireIfStale()
            GoalLifecycle.expireOverdue(now: now)
            GoalSchedule.syncCurrentWeek(now: now, history: trainingStore.history)
            // Mehr als 30 Min. im Hintergrund oder im Hintergrund gestartet: wie ein Kaltstart (Splash bzw. am
            // neuen Tag die Tour) – der Splash bleibt, bis frisch geladen und alles nachgeholt ist.
            let longAway = backgroundedAt.map { now.timeIntervalSince($0) > 30 * 60 } ?? false
            if startedHidden || (launch == .idle && longAway) {
                relaunch()
            } else {
                // Letztes Laden gescheitert oder älter als 10 Min.: still nachladen, damit heutige Puls-/
                // Belastungswerte aktuell sind; danach Trainings nachholen (beim Start macht das der Start-Ablauf).
                let catchUp = startupDone
                Task {
                    await viewModel.resumeIfNeeded()
                    if catchUp { await catchUpTrainings() }
                }
            }
            startedHidden = false
            backgroundedAt = nil
            // Leiste "Als Nächstes" und Planer: Termine/Wetter können sich geändert haben (ohne Nachfrage).
            Task { await refreshDayContext() }
        }
    }

    // MARK: - Bereiche

    @ViewBuilder
    var rootScreens: some View {
        ZStack {
            // Nachtgold `TabStage`: jede Ebene bleibt aufgebaut, der Wechsel gleitet aus der Richtung des Tabs.
            homeScroll
                .ngTabPane(isActive: tab == .home, direction: stageDirection, scrollKey: RootTab.home.rawValue)
            // Teil 21: Tabs werden erst beim ersten Öffnen aufgebaut und behalten danach ihren Zustand.
            if visitedTabs.contains(.training) {
                TrainingTabView(
                    store: trainingStore,
                    goalsStore: fitnessGoalsStore,
                    strainHistory: dataStore.strainHistory,
                    recoveryHistory: dataStore.recoveryHistory,
                    recoveryToday: dataStore.todayRecovery.flatMap { Calendar.current.isDateInToday($0.date) ? $0.recoveryScore : nil },
                    maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate(),
                    scrollToTopToken: scrollTokens[.training] ?? 0,
                    onOpenDetected: { candidate in detectedSheet = DetectedSheetRequest(candidate: candidate, type: candidate.type) },
                    onOpenWeekPlan: openWeekPlan
                )
                .ngTabPane(isActive: tab == .training, direction: stageDirection, scrollKey: RootTab.training.rawValue)
            }
            if visitedTabs.contains(.food) {
                nutritionTab
                    .velaCascade(0)
                    .ngTabPane(isActive: tab == .food, direction: stageDirection, scrollKey: RootTab.food.rawValue)
            }
            if visitedTabs.contains(.day) {
                dayTab
                    .velaCascade(0)
                    .ngTabPane(isActive: tab == .day, direction: stageDirection, scrollKey: RootTab.day.rawValue)
            }
        }
        .environment(\.velaCascadeAt, tabSwitchAt)
        // Erster Start: nach der Start-Animation das Onboarding (danach nie wieder automatisch). Vela: Wer die App
        // schon kennt, sieht die neue Tour einmal nach dem Update.
        .onChange(of: launch) { _, mode in
            guard mode == .idle else { return }
            if onboardingPending {
                onboardingPending = false
                UserDefaults.standard.set(true, forKey: AppSettings.onboardingDoneKey)
                UserDefaults.standard.set(true, forKey: Self.velaTourShownKey)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { setOnboarding(.welcome) }
            } else if !UserDefaults.standard.bool(forKey: Self.velaTourShownKey) {
                UserDefaults.standard.set(true, forKey: Self.velaTourShownKey)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { goToStation(0) }
            }
        }
        // Wochenplan: Status der Einheiten aus den absolvierten Workouts.
        .onAppear { weekPlans.refreshStatuses(workouts: workoutRows) }
        .onChange(of: workoutRows.count) { _, _ in weekPlans.refreshStatuses(workouts: workoutRows) }
        // Teil 21: Mitteilung mit Ziel-Tab → dorthin wechseln (Unterseiten schließen).
        .onReceive(notifications.$pendingTab) { target in
            guard let target else { return }
            notifications.pendingTab = nil
            closeAllScreens()
            selectTab(target)
        }
        // Planer-Mitteilungen (Los-Check, Routinen, Rückblick) → Tab „Tag“.
        .onReceive(notifications.$pendingPlanner) { pending in
            guard pending else { return }
            notifications.pendingPlanner = false
            openPlanner()
        }
        // Sonntags-Erinnerung "Nächste Woche planen" → Heute, Wochenplanung.
        .onReceive(notifications.$pendingWeekPlan) { pending in
            guard pending else { return }
            notifications.pendingWeekPlan = false
            closeAllScreens()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openWeekPlan() }
        }
        // Teil 20: Anpassungsvorschlag → Tab Training → Ziel-Detail.
        .onReceive(notifications.$pendingGoalID) { id in
            guard let id else { return }
            notifications.pendingGoalID = nil
            goalStore.request = .open(id)
        }
        // Teil 20: Ziel anlegen/öffnen (Einstellungen, Frag AyriAI, Ergebnis-Karte) → Tab Training.
        .onChange(of: goalStore.request) { _, request in
            guard request != nil else { return }
            if showingSettings { closeSettings() }
            closeAllScreens()
            visitedTabs.insert(.training)
            if tab != .training { selectTab(.training) }
        }
        // Teil 18/21: angetippte Erkennung → Tab Training mit "Training übernehmen".
        .onReceive(notifications.$pendingDetectedID) { id in
            guard let id else { return }
            notifications.pendingDetectedID = nil
            guard let candidate = detection.openCandidates.first(where: { $0.id == id }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                detectedSheet = DetectedSheetRequest(candidate: candidate, type: candidate.type)
            }
        }
        // Angetippte Trainings-Erinnerung → Training mit der Vorlage starten (Teil 14); im Tab Training.
        .onReceive(notifications.$pendingTemplate) { name in
            guard let name else { return }
            notifications.pendingTemplate = nil
            if tab != .training { selectTab(.training) }
            let training = ActiveWorkoutController.shared
            guard training.workout == nil else { return training.open() }
            if let template = trainingStore.templates.first(where: { $0.name == name }) {
                if template.type.isStrength {
                    training.startStrength(template: template, store: trainingStore)
                } else {
                    training.open()
                    training.showSetup(template.type)
                }
            } else if let session = weekPlans.plan(containing: now)?.sessions(on: now).first(where: { $0.goal != nil && $0.template == name }) {
                // Teil 20: Erinnerung an eine Ziel-Einheit → mit Vorgaben starten.
                training.startGoalSession(session, store: trainingStore)
            } else {
                training.open()
            }
        }
        // Teil 14: Trainingsfenster, laufendes Training wiederherstellen, alte Historie einmalig übernehmen.
        .modifier(TrainingLifecycle(viewModel: viewModel, dataStore: dataStore, store: trainingStore, goalsStore: fitnessGoalsStore))
    }

    // MARK: - Check-in, Erinnerung, Wochenziel

    func setReminder(_ isOn: Bool) {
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
    func rescheduleReminderIfNeeded() async {
        guard preferences.windDownReminder else { return }
        let plan = sleepPlan
        await BedtimeReminder.schedule(windDown: plan.windDown, bedtime: plan.bedtime)
    }

    /// Tage der Rückblick-Woche mit Journal-Eintrag.
    var journalDaysInReviewWeek: Int {
        journalDays(weekStart: WeeklyReview.reviewWeekStart(now: now))
    }

    func journalDays(weekStart start: Date) -> Int {
        (0..<7).filter { offset in
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: start) else { return false }
            return plannerStore.state(for: day).hasJournalContent
        }.count
    }

    func setWeekFocus() {
        let review = makeReview()
        let replaced = preferences.setWeekFocus(review.focus.title)
        toast.show(replaced == nil ? "Wochenfokus gesetzt" : "Wochenfokus ersetzt (vorher: \(replaced ?? ""))")
    }
}

#Preview {
    DashboardView()
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
final class DayValuesMemo {
    struct Key: Equatable {
        let now: Date
        let revision: Int
        let profile: UserProfile
        let wake: Int?
        let need: TimeInterval
        /// Teil 19: Pausen ändern Weckzeit/Bettzeit.
        let pause: Int
    }

    var key: Key?
    var values: (plan: SleepPlan, phase: PlannerPhaseInfo)?
}

/// Teil 14: Trainingsfenster einrichten, ein laufendes Training wiederherstellen, die alte Historie einmalig
/// übernehmen und Profil/Gewicht/Ruhepuls/Erholung an die Aufzeichnung weitergeben.
private struct TrainingLifecycle: ViewModifier {
    let viewModel: DashboardViewModel
    @ObservedObject var dataStore: HealthKitDataStore
    let store: TrainingAvatarStore
    let goalsStore: FitnessGoalsStore

    func body(content: Content) -> some View {
        content
            .onAppear {
                configure()
                // Teil 18: Daten für die Live-Erkennung (auch bei Ortsereignissen im Hintergrund).
                let store = self.store
                let dataStore = self.dataStore
                let model = self.viewModel
                LiveTrainingDetection.shared.contextProvider = {
                    TrainingDetector.Context(
                        sessions: store.history,
                        templates: store.templates,
                        restingHeartRate: dataStore.recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate,
                        heartRateLookup: ActiveWorkoutController.shared.heartRateLookup
                    )
                }
                LiveTrainingDetection.shared.setActive(true)
                // Teil 14b: Puls für nachgetragene Trainings (Google Health, sonst Apple Health).
                ActiveWorkoutController.shared.heartRateLookup = { [weak model] start, end in
                    await model?.heartRateSamples(from: start, to: end) ?? (samples: [], fromGoogle: false)
                }
                TrainingWindowPresenter.shared.install(store: store, goalsStore: goalsStore)
                ActiveWorkoutController.shared.restore()
                TrainingImportMigration.runIfNeeded(store: store, strainHistory: dataStore.strainHistory)
            }
            .onChange(of: dataStore.strainHistory.count) { _, _ in
                TrainingImportMigration.runIfNeeded(store: store, strainHistory: dataStore.strainHistory)
            }
            .onChange(of: dataStore.recoveryHistory.count) { _, _ in configure() }
            // Fehlende Pulswerte und vergessene Trainings holt `catchUpTrainings` nach dem Laden nach.
            .onChange(of: dataStore.userProfile) { _, _ in configure() }
    }

    private func configure() {
        let recovery = dataStore.recoveryHistory
        ActiveWorkoutController.shared.configure(
            profile: dataStore.userProfile,
            weightKg: recovery.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
            restingHeartRate: recovery.last(where: { $0.restingHeartRate != nil })?.restingHeartRate,
            recoveryScore: dataStore.todayRecovery.flatMap { Calendar.current.isDateInToday($0.date) ? $0.recoveryScore : nil }
        )
    }
}
