import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel

    // Gleicher Grund wie in DashboardViewModel.init: ein Default-Parameter-Ausdruck darf in Swift 6
    // keinen @MainActor-Initializer aufrufen, daher `nil`-Default + Konstruktion im Init-Body.
    init(viewModel: DashboardViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? DashboardViewModel())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    MetricRingsHeaderView(
                        sleepScore: viewModel.sleepScore,
                        recoveryScore: viewModel.recoveryScore,
                        strainScore: viewModel.strainScore
                    )

                    if let sleep = viewModel.dataStore.today {
                        SleepDetailCard(metrics: sleep)
                    }
                    if let recovery = viewModel.dataStore.todayRecovery {
                        RecoveryDetailCard(metrics: recovery)
                    }
                    if let strain = viewModel.dataStore.todayStrain {
                        StrainDetailCard(metrics: strain)
                    }
                }
                .padding()
            }
            .navigationTitle("Heute")
            .refreshable {
                await viewModel.refresh()
            }
            .overlay {
                if viewModel.isLoading && viewModel.dataStore.today == nil {
                    ProgressView("Lade Health-Daten…")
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
}

#Preview {
    DashboardView()
}
