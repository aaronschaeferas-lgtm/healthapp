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
    @StateObject private var googleHealthAuth: GoogleHealthAuthManager
    @State private var isRefreshing = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAPIKeySettings = false
    /// Aktuell geöffnete Premium-Unterseite (Schlaf, Erholung, Belastung, Stress, Rückblick, Check-in).
    @State private var screen: PremiumScreen?
    /// Minütlich aktualisierte Uhrzeit für Abendmodus, Banner und Rückblick-Hinweis.
    @State private var now = Date()

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil, googleHealthAuth: GoogleHealthAuthManager? = nil) {
        let auth = googleHealthAuth ?? GoogleHealthAuthManager()
        _googleHealthAuth = StateObject(wrappedValue: auth)
        _viewModel = StateObject(wrappedValue: viewModel ?? DashboardViewModel(googleHealthAuth: auth))
    }

    private var dataStore: HealthKitDataStore { viewModel.dataStore }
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
            ScreenGlow(style: isEvening ? .homeEvening : .home)

            homeScroll
                .scaleEffect(screen == nil ? 1 : 0.96)
                .opacity(screen == nil ? 1 : 0.6)
                .allowsHitTesting(screen == nil)

            if viewModel.isLoading && dataStore.today == nil {
                ProgressView("Lade Health-Daten…")
                    .tint(AppPalette.textPrimary)
                    .foregroundStyle(AppPalette.textPrimary)
            }

            if let screen {
                premiumScreen(screen)
                    .transition(.move(edge: .bottom))
                    .zIndex(2)
            }

            ToastOverlay(center: toast)
                .zIndex(3)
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
        }
        .onAppear { promptCheckInIfNeeded() }
        .onReceive(minuteTimer) { date in now = date }
        // Live-Krafttrainings warten auf den Puls der Uhr (siehe `exportPendingLiveWorkouts`) – bei jedem
        // Zurückkehren in die App erneut prüfen, ohne gleich die ganze Historie neu zu laden.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            now = Date()
            promptCheckInIfNeeded()
            Task { await viewModel.exportPendingLiveWorkouts(store: trainingStore) }
        }
    }

    // MARK: - Startseite

    private var homeScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                    .fadeUp(0)

                if isEvening {
                    EveningCard(
                        plan: sleepPlan,
                        todayStrain: sleepPlan.strainReference,
                        stressAverage: eveningStressAverage,
                        reminderOn: preferences.windDownReminder,
                        onDetails: { openScreen(.sleep) },
                        onToggleReminder: setReminder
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
            .padding(.bottom, 32)
        }
        // Rein optisch: der Scroll-Indikator am rechten Rand wurde als störend empfunden.
        .scrollIndicators(.hidden)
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
                onClose: close
            )
        case .checkIn:
            CheckInFlowView(
                store: checkInStore,
                sleep: dataStore.today,
                onClose: close,
                onOpenRecovery: { withAnimation(PremiumMotion.push) { screen = .recovery } }
            )
        }
    }

    // MARK: - Check-in, Erinnerung, Wochenziel

    /// Beim ersten Öffnen pro Kalendertag zwischen 04:00 und 12:00 startet der Check-in automatisch
    /// (600 ms nach dem Start). Danach bleibt bis 12:00 nur das Banner.
    private func promptCheckInIfNeeded() {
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

    private func setWeekFocus() {
        let review = makeReview()
        preferences.weekFocus = review.focus.title
        toast.show("Wochenziel gesetzt")
    }
}

#Preview {
    DashboardView()
}
