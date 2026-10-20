import SwiftUI

/// Teil 22 · "Tag planen" – Vollbild wie die Touren: warmer Morgen-Hintergrund (Pfirsich/Gold von oben),
/// Fortschritt in 4 Segmenten (aktuelles in Pfirsich), oben rechts "Später", Kicker mit Sonne, Titel 30 pt,
/// Untertitel und Weiter-Taste unten. "Später" merkt sich den Stand – die Leiste bleibt auf "Tag planen".
struct DayPlanFlowView: View {
    @ObservedObject var model: DayPlanFlowModel
    let onLater: () -> Void
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let peach = VelaColor.accentRecovery

    var body: some View {
        ZStack {
            background
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                ZStack {
                    stepView
                        .id(model.step)
                        .transition(stepTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var stepView: some View {
        switch model.step {
        case 1: DayPlanEnergyStep(model: model, onNext: advance)
        case 2: DayPlanTop3Step(model: model, onNext: advance)
        case 3: DayPlanTimelineStep(model: model, onNext: advance)
        default: DayPlanDoneStep(model: model, onFinish: onFinish)
        }
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: 30)),
            removal: .opacity.combined(with: .offset(x: -20))
        )
    }

    private func advance() {
        Feedback.play(model.step == 3 ? .plan : .press)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.6)) {
            model.next()
        }
    }

    // MARK: Rahmen

    private var background: some View {
        ZStack {
            VelaColor.bgBase
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .fill(segmentColor(index))
                        .frame(height: 3)
                }
            }
            if model.step < 4 {
                Button {
                    Feedback.play(.press)
                    model.saveDraft()
                    onLater()
                } label: {
                    Text("Später")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Color.white.opacity(0.07), in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(VelaPlainPressStyle())
            }
        }
        .frame(minHeight: 44)
        .animation(.easeInOut(duration: 0.3), value: model.step)
    }

    private func segmentColor(_ index: Int) -> Color {
        if model.step >= 4 || index < model.step - 1 { return Color.white.opacity(0.9) }
        return index == model.step - 1 ? Self.peach : Color.white.opacity(0.18)
    }
}

// MARK: - Bausteine

/// Kicker "Tag planen · x von 4" mit Sonne, Titel 30 pt, Untertitel.
struct DayPlanHeader: View {
    let step: Int
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tag planen · Schritt \(step) von 4")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .dayAppear(0.1)
            Text(title)
                .font(VelaFont.titleL)
                .tracking(VelaFont.tracking(forSize: 30))
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .dayAppear(0.25)
            if let subtitle {
                Text(subtitle)
                    .font(VelaFont.labelRegular)
                    .lineSpacing(3)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .dayAppear(0.4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Haupttaste ("Los geht's") als Vela-Primary.
struct DayPlanPeachButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
    }
}

/// Einblenden von unten (0,7 s, versetzt) – mit "Bewegung reduzieren" sofort.
private struct DayPlanAppear: ViewModifier {
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.7).delay(delay)) { shown = true }
                }
            }
    }
}

extension View {
    /// Teil 22: Einblenden in "Tag planen" bzw. "Tag abschließen".
    func dayAppear(_ delay: Double) -> some View {
        modifier(DayPlanAppear(delay: delay))
    }
}
