import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel
    // Hier statt in TrainingAvatarCard selbst gehalten, damit DailyOverviewCard/TrainingProgressCard
    // dieselbe Historie sehen (z.B. sofort nach dem Speichern einer Krafttraining-Einheit).
    @StateObject private var trainingStore = TrainingAvatarStore()
    @StateObject private var todoStore = TodoStore()
    @StateObject private var budgetStore = BudgetStore()
    @StateObject private var apiKeySettings = APIKeySettingsStore()
    @StateObject private var householdSyncStore = HouseholdSyncStore()
    @StateObject private var fitnessBriefingStore = FitnessBriefingStore()
    @StateObject private var fitnessGoalsStore = FitnessGoalsStore()
    @StateObject private var nutritionGoalStore = NutritionGoalStore()
    @StateObject private var themeStore = ThemeStore()
    @StateObject private var googleHealthAuth = GoogleHealthAuthManager()
    @State private var isRefreshing = false
    @State private var tab: DashboardTab = .fitness
    @State private var showingAPIKeySettings = false

    enum DashboardTab: String, CaseIterable, Identifiable {
        case fitness, budget, personal
        var id: String { rawValue }
        var label: String {
            switch self {
            case .fitness: return "Fitness"
            case .budget: return "Budget & Einkauf"
            case .personal: return "Journal"
            }
        }
    }

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? DashboardViewModel())
    }

    /// Untere Grenze für die "Woche"-Ansicht der Tagesübersicht: heute plus die vorangegangenen 6 Tage.
    private var weekAgo: Date {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        return calendar.date(byAdding: .day, value: -6, to: startOfToday)!
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMM."
        return formatter.string(from: Date())
    }

    /// Zeitabhängige Begrüßung statt des statischen "Heute" – ersetzt zugleich die große System-
    /// Navigationsleiste (siehe unten), die vorher viel ungenutzten Platz oben reserviert hat.
    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Guten Morgen"
        case 12..<18: return "Guten Mittag"
        case 18..<22: return "Guten Abend"
        default: return "Gute Nacht"
        }
    }

    var body: some View {
        // Bewusst kein NavigationStack: die App braucht keine Navigations-Push/Pop-Funktionalität
        // (Detailansichten laufen über .sheet()), und NavigationStack + versteckter Toolbar reservierte
        // trotzdem sichtbar Platz oben, wie im Screenshot zu sehen ("Inhalt startet in der Bildschirmmitte").
        // Radius für den Tab-Switcher: bei "Liquid Glass" eine volle Pille wie `.lg-pill` in der
        // Vorlage, bei "Verspielt" der bisherige, nur leicht gerundete Rechteck-Look.
        let tabTrackRadius: CGFloat = AppPalette.theme == .liquidGlass ? AppPalette.radiusPill : 20
        let tabRadius: CGFloat = AppPalette.theme == .liquidGlass ? AppPalette.radiusPill : 15

        ZStack {
            AppPalette.bgApp.ignoresSafeArea()

            // Nur im Liquid-Glass-Theme: vier verschwommene Farbflächen in den Ecken, die den
            // `.ultraThinMaterial`-Karten (siehe PlayfulCardStyle) ihren typischen, leicht farbig
            // getönten Blur-Schimmer geben – ohne sie wäre der Blur nur ein flaches Grau.
            if AppPalette.theme == .liquidGlass {
                LiquidGlassBackdrop().ignoresSafeArea()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dateText)
                                .font(AppPalette.body(13))
                                .foregroundStyle(AppPalette.textMuted)
                            Text(greeting)
                                .font(AppPalette.display(28, weight: .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .rotationEffect(.degrees(-1))
                        }

                        Spacer()

                        Button {
                            showingAPIKeySettings = true
                        } label: {
                            Image(systemName: "gearshape")
                                .font(AppPalette.display(15, weight: .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(10)
                                .background(AppPalette.surface, in: Circle())
                                .overlay(Circle().stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                                .playfulShadow()
                        }
                        .buttonStyle(PlayfulPressStyle())
                        .padding(.trailing, 8)

                        Button {
                            guard !isRefreshing else { return }
                            // Rotation läuft imperativ über withAnimation (repeatForever), damit sie sich
                            // nicht mit der deklarativen Spring-Animation für den Tap-Skalierungseffekt
                            // unten überschneidet (zwei .animation()-Modifier auf demselben State-Wert
                            // würden sich sonst gegenseitig überschreiben).
                            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) {
                                isRefreshing = true
                            }
                            Task {
                                // Unabhängige Vorgänge (HealthKit-Reload, Haushalts-Sync) parallel statt
                                // nacheinander, damit der Button nicht unnötig lange dreht.
                                async let healthRefresh: Void = viewModel.refresh()
                                async let householdSync: Void = householdSyncStore.sync(with: budgetStore)
                                _ = await (healthRefresh, householdSync)
                                withAnimation(.default) {
                                    isRefreshing = false
                                }
                            }
                        } label: {
                            // "Verspielt": kräftiges Gelb als Sticker-Akzent. "Liquid Glass": derselbe
                            // neutrale Frosted-Kreis wie der Einstellungen-Button daneben – ein
                            // farbiger Kreis passte optisch nicht zum ruhigeren Glas-Look (wirkte "orange").
                            Image(systemName: "arrow.clockwise")
                                .font(AppPalette.display(15, weight: .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(10)
                                .background(AppPalette.theme == .liquidGlass ? AppPalette.surface : AppPalette.yellow, in: Circle())
                                .overlay(Circle().stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                                .playfulShadow()
                                .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                        }
                        .buttonStyle(PlayfulPressStyle())
                        // .plain unterdrückt die System-Highlight-Optik komplett – ohne eigenes
                        // Press-Feedback (Skalierung) wirkt ein Tap sonst wie "nichts passiert".
                        .scaleEffect(isRefreshing ? 0.9 : 1.0)
                        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isRefreshing)
                    }
                    .padding(.top, 8)

                    HStack(spacing: 8) {
                        ForEach(DashboardTab.allCases) { t in
                            Button {
                                tab = t
                            } label: {
                                Text(t.label)
                                    .font(AppPalette.display(13, weight: .bold))
                                    .foregroundStyle(t == tab ? Color.white : AppPalette.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(t == tab ? AppPalette.ink : .clear, in: RoundedRectangle(cornerRadius: tabRadius, style: .continuous))
                                    .compositingGroup()
                                    .shadow(color: t == tab ? .black.opacity(0.15) : .clear, radius: 0, x: 0, y: 2)
                            }
                            .buttonStyle(PlayfulPressStyle())
                        }
                    }
                    .padding(6)
                    .background {
                        if AppPalette.theme == .liquidGlass {
                            RoundedRectangle(cornerRadius: tabTrackRadius, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .environment(\.colorScheme, .dark)
                                .overlay(RoundedRectangle(cornerRadius: tabTrackRadius, style: .continuous).fill(AppPalette.tabTrackBg.opacity(0.4)))
                        } else {
                            RoundedRectangle(cornerRadius: tabTrackRadius, style: .continuous).fill(AppPalette.tabTrackBg)
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: tabTrackRadius, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthCard))

                    if tab == .fitness {
                        MetricSummaryCard(
                            sleepMetrics: viewModel.dataStore.today,
                            recoveryMetrics: viewModel.dataStore.todayRecovery,
                            strainMetrics: viewModel.dataStore.todayStrain,
                            briefingTodayStrain: viewModel.dataStore.todayStrain,
                            briefingYesterdayStrain: viewModel.dataStore.strainHistory.dropLast().last,
                            briefingRecentRecovery: Array(viewModel.dataStore.recoveryHistory.suffix(7)),
                            briefingRecentStrain: Array(viewModel.dataStore.strainHistory.suffix(7)),
                            briefingStore: fitnessBriefingStore,
                            apiKeySettings: apiKeySettings,
                            recoveryHistory: viewModel.dataStore.recoveryHistory,
                            sleepHistory: viewModel.dataStore.sleepHistory,
                            weeklyWorkoutsDone: trainingStore.completed.count,
                            goalsStore: fitnessGoalsStore
                        )

                        VitalzeichenCard(recoveryHistory: viewModel.dataStore.recoveryHistory)

                        TrainingAvatarCard(store: trainingStore)

                        DailyOverviewCard(
                            sleepHistory: Array(viewModel.dataStore.sleepHistory.suffix(7)),
                            activities: viewModel.dataStore.strainHistory.suffix(7).flatMap { $0.workouts },
                            heartRateSamples: viewModel.dataStore.strainHistory.suffix(7).flatMap { $0.heartRateSamples },
                            strengthSessions: trainingStore.history.filter { $0.date >= weekAgo },
                            store: trainingStore,
                            maxHeartRate: viewModel.dataStore.userProfile.estimatedMaxHeartRate(),
                            onDeleteSession: { session in
                                withAnimation(.playful) {
                                    trainingStore.deleteSession(session)
                                }
                            }
                        )
                    } else if tab == .budget {
                        MonthlyBudgetCard(store: budgetStore)
                        BudgetGaugeCard(store: budgetStore, syncStore: householdSyncStore)
                        ShoppingListsCard(store: budgetStore)
                        FridgeCard(store: budgetStore, apiKeySettings: apiKeySettings)
                        NutritionCard(store: budgetStore, goalStore: nutritionGoalStore, strainHistory: viewModel.dataStore.strainHistory)
                    } else {
                        TodoCard(store: todoStore)
                    }
                }
                .padding()
            }
            // Rein optisch: der Scroll-Indikator am rechten Rand wurde als störend empfunden.
            .scrollIndicators(.hidden)

            if viewModel.isLoading && viewModel.dataStore.today == nil {
                ProgressView("Lade Health-Daten…")
                    .tint(AppPalette.textPrimary)
                    .foregroundStyle(AppPalette.textPrimary)
            }
        }
        // `AppPalette.xxx` sind statische Werte, keine `@Published`-Bindings – eine View liest ihren
        // aktuellen Wert nur einmal beim (Neu-)Aufbau ihres body. `.id(themeStore.current)` zwingt
        // SwiftUI bei einem Designwechsel, den kompletten Inhalt als "neue" View zu behandeln und von
        // Grund auf neu zu bauen, wodurch jede `AppPalette.xxx`-Abfrage den frisch gesetzten Wert
        // sieht. `.transition` + das `withAnimation` in der Einstellungen-Karte (siehe
        // `APIKeySettingsSheet`) sorgen für ein weiches Über-/Ausblenden statt eines harten Sprungs.
        .id(themeStore.current)
        .transition(.opacity)
        .alert("Fehler", isPresented: .constant(viewModel.errorMessage != nil), actions: {
            Button("OK") { viewModel.errorMessage = nil }
        }, message: {
            Text(viewModel.errorMessage ?? "")
        })
        // EINE einzige zentrale "Fertig"-Taste über der Tastatur für die ganze App (z.B. für die
        // .decimalPad-Zahlenfelder in BudgetGaugeCard/MonthlyBudgetCard). Mehrere Karten, die jede für
        // sich eine eigene `.toolbar(placement: .keyboard)` registrieren, lässt SwiftUI zu einer
        // mehrfach angezeigten, dabei nicht mehr zuverlässig funktionierenden Tastenreihe verschmelzen,
        // sobald mehr als eine dieser Karten gleichzeitig eingehängt ist (hier: der ganze Budget-Tab).
        // Mit genau einer Registrierung hier und `KeyboardDismiss.now()` (löst den First Responder,
        // unabhängig von dessen konkretem FocusState) als Aktion gibt es nur noch diesen einen Button,
        // der zuverlässig das jeweils aktive Feld schließt.
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { KeyboardDismiss.now() }
            }
        }
        .sheet(isPresented: $showingAPIKeySettings) {
            APIKeySettingsSheet(settings: apiKeySettings, themeStore: themeStore, goalsStore: fitnessGoalsStore, googleHealthAuth: googleHealthAuth)
        }
        .task {
            await viewModel.requestAuthorizationAndLoad()
        }
        // Lädt sofort neu, sobald HealthKit im Hintergrund (siehe AppDelegate) neue Daten gemeldet hat –
        // funktioniert nur, während der App-Prozess läuft (aktiv oder im Hintergrund), nicht nach einem
        // vollständigen Neustart; dafür lädt requestAuthorizationAndLoad oben ohnehin beim Start neu.
        .onReceive(NotificationCenter.default.publisher(for: .healthDataDidUpdateInBackground)) { _ in
            Task {
                await viewModel.refresh()
            }
        }
    }
}

#Preview {
    DashboardView()
}
