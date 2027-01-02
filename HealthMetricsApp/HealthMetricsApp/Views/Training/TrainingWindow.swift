import Combine
import SwiftUI
import UIKit

/// Zeigt den Trainings-Ablauf (Teil 14) in einem eigenen Fenster über der ganzen App – so öffnet sich
/// "Training starten/fortsetzen" von jeder Stelle aus, auch wenn gerade eine andere Vollbild-Seite (z. B.
/// Workouts) offen ist, und ein wiederhergestelltes Training erscheint direkt beim App-Start.
@MainActor
final class TrainingWindowPresenter {
    static let shared = TrainingWindowPresenter()
    private init() {}

    private var window: UIWindow?
    private var subscription: AnyCancellable?
    private var hideTask: Task<Void, Never>?

    func install(store: TrainingAvatarStore, goalsStore: FitnessGoalsStore) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: TrainingWindowRoot(controller: .shared, store: store, goalsStore: goalsStore))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.isHidden = true
        self.window = window
        subscription = ActiveWorkoutController.shared.$isPresented
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] presented in
                MainActor.assumeIsolated { self?.setVisible(presented) }
            }
    }

    private func setVisible(_ visible: Bool) {
        hideTask?.cancel()
        guard let window else { return }
        if visible {
            window.isHidden = false
            window.makeKey()
        } else {
            // Erst nach der Ausblend-Animation verstecken.
            hideTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled, let window = self?.window else { return }
                window.isHidden = true
                window.windowScene?.windows.first { $0 !== window && !$0.isHidden }?.makeKey()
            }
        }
    }
}

/// Inhalt des Trainingsfensters: der Ablauf gleitet von unten herein und wieder hinaus.
private struct TrainingWindowRoot: View {
    @ObservedObject var controller: ActiveWorkoutController
    let store: TrainingAvatarStore
    let goalsStore: FitnessGoalsStore

    var body: some View {
        ZStack {
            if controller.isPresented {
                TrainingFlowView(controller: controller, store: store, goalsStore: goalsStore, recoveryScore: controller.recoveryScore)
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.45), value: controller.isPresented)
    }
}
