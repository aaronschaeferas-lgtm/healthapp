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
                    MetricSummaryCard(
                        sleepMetrics: viewModel.dataStore.today,
                        recoveryMetrics: viewModel.dataStore.todayRecovery,
                        strainMetrics: viewModel.dataStore.todayStrain
                    )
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
