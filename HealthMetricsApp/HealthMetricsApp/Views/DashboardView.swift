import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel
    // Hier statt in TrainingAvatarCard selbst gehalten, damit DailyOverviewCard dieselbe Historie
    // sieht (z.B. sofort nach dem Speichern einer Krafttraining-Einheit).
    @StateObject private var trainingStore = TrainingAvatarStore()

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
        NavigationStack {
            // Hintergrund als eigene, den ganzen Bildschirm füllende Ebene ganz unten im ZStack –
            // zuvor hing die Farbe nur am ScrollView, wodurch der eigentliche NavigationStack-
            // Hintergrund (leicht anderer Ton) an den Rändern/im Nav-Bar-Bereich als Rahmen
            // durchschien. So ist garantiert alles inkl. Safe-Area-Bereiche einheitlich gefüllt.
            ZStack {
                AppPalette.bgApp.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dateText)
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textMuted)
                            Text(greeting)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        .padding(.top, 8)

                        MetricSummaryCard(
                            sleepMetrics: viewModel.dataStore.today,
                            recoveryMetrics: viewModel.dataStore.todayRecovery,
                            strainMetrics: viewModel.dataStore.todayStrain
                        )

                        TrainingAvatarCard(store: trainingStore)

                        DailyOverviewCard(
                            sleepMetrics: viewModel.dataStore.today,
                            activities: viewModel.dataStore.todayStrain?.workouts ?? [],
                            strengthSessions: trainingStore.history.filter { Calendar.current.isDateInToday($0.date) }
                        )
                    }
                    .padding()
                }
                .refreshable {
                    await viewModel.refresh()
                }

                if viewModel.isLoading && viewModel.dataStore.today == nil {
                    ProgressView("Lade Health-Daten…")
                        .tint(AppPalette.textPrimary)
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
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
}

#Preview {
    DashboardView()
}
