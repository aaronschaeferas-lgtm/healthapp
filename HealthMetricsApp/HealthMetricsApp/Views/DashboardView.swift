import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel
    // Hier statt in TrainingAvatarCard selbst gehalten, damit DailyOverviewCard/TrainingProgressCard
    // dieselbe Historie sehen (z.B. sofort nach dem Speichern einer Krafttraining-Einheit).
    @StateObject private var trainingStore = TrainingAvatarStore()
    @StateObject private var todoStore = TodoStore()

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? DashboardViewModel())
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
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dateText)
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textMuted)
                            Text(greeting)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }

                        Spacer()

                        Button {
                            Task { await viewModel.refresh() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppPalette.textMuted)
                                .padding(10)
                                .background(AppPalette.surface, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)

                    MetricSummaryCard(
                        sleepMetrics: viewModel.dataStore.today,
                        recoveryMetrics: viewModel.dataStore.todayRecovery,
                        strainMetrics: viewModel.dataStore.todayStrain
                    )

                    TrainingAvatarCard(store: trainingStore)

                    TrendCard(recoveryHistory: viewModel.dataStore.recoveryHistory)

                    TrainingProgressCard(store: trainingStore)

                    TodoCard(store: todoStore)

                    DailyOverviewCard(
                        sleepMetrics: viewModel.dataStore.today,
                        activities: viewModel.dataStore.todayStrain?.workouts ?? [],
                        heartRateSamples: viewModel.dataStore.todayStrain?.heartRateSamples ?? [],
                        strengthSessions: trainingStore.history.filter { Calendar.current.isDateInToday($0.date) },
                        store: trainingStore,
                        maxHeartRate: viewModel.dataStore.userProfile.estimatedMaxHeartRate(),
                        onDeleteSession: { session in
                            withAnimation(.easeOut(duration: 0.25)) {
                                trainingStore.deleteSession(session)
                            }
                        }
                    )
                }
                .padding()
            }

            if viewModel.isLoading && viewModel.dataStore.today == nil {
                ProgressView("Lade Health-Daten…")
                    .tint(AppPalette.textPrimary)
                    .foregroundStyle(AppPalette.textPrimary)
            }
        }
        .alert("Fehler", isPresented: .constant(viewModel.errorMessage != nil), actions: {
            Button("OK") { viewModel.errorMessage = nil }
        }, message: {
            Text(viewModel.errorMessage ?? "")
        })
        .task {
            await viewModel.requestAuthorizationAndLoad()
        }
    }
}

#Preview {
    DashboardView()
}
