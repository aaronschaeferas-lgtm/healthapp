import ActivityKit
import WidgetKit
import SwiftUI

/// Sperrbildschirm/Dynamic Island für ein laufendes Live-Krafttraining: hochzählende Trainingsdauer und,
/// während einer Satzpause, der Pausen-Countdown (siehe `LiveWorkoutAttributes`). Beide Anzeigen rendert
/// das System selbst (`Text(_:style: .timer)`, `Text(timerInterval:)`), sie laufen also ohne App-Prozess
/// weiter.
struct LiveWorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiveWorkoutAttributes.self) { context in
            LockScreenLiveWorkoutView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(AppPalette.surface)
                .activitySystemActionForegroundColor(AppPalette.textPrimary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Training", systemImage: "dumbbell.fill")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.fillSuccess)
                        Text(context.attributes.startDate, style: .timer)
                            .font(AppPalette.display(20, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if isResting(context.state) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Pause")
                                .font(AppPalette.body(12, weight: .semibold))
                                .foregroundStyle(AppPalette.accentCoral)
                            restCountdown(context.state, size: 20)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.workoutName)
                        .font(AppPalette.body(12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(AppPalette.fillSuccess)
            } compactTrailing: {
                if isResting(context.state) {
                    restCountdown(context.state, size: 13)
                        .frame(width: 44)
                } else {
                    Text(context.attributes.startDate, style: .timer)
                        .font(AppPalette.body(13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(width: 52)
                }
            } minimal: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(AppPalette.fillSuccess)
            }
        }
    }
}

private func isResting(_ state: LiveWorkoutAttributes.ContentState) -> Bool {
    guard let end = state.restEndDate else { return false }
    return end > Date()
}

@ViewBuilder
private func restCountdown(_ state: LiveWorkoutAttributes.ContentState, size: CGFloat) -> some View {
    if let end = state.restEndDate, end > Date() {
        Text(timerInterval: Date()...end, countsDown: true)
            .font(AppPalette.body(size, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(AppPalette.accentCoral)
            .multilineTextAlignment(.trailing)
    }
}

private struct LockScreenLiveWorkoutView: View {
    let attributes: LiveWorkoutAttributes
    let state: LiveWorkoutAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label(attributes.workoutName, systemImage: "dumbbell.fill")
                    .font(AppPalette.body(12, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .lineLimit(1)
                Text(attributes.startDate, style: .timer)
                    .font(AppPalette.display(30, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text("Trainingsdauer")
                    .font(AppPalette.body(11))
                    .foregroundStyle(.white.opacity(0.6))
            }

            Spacer(minLength: 8)

            if isResting(state), let end = state.restEndDate {
                VStack(alignment: .trailing, spacing: 6) {
                    Text(state.exerciseName.map { "Pause · \($0)" } ?? "Pause")
                        .font(AppPalette.body(12, weight: .semibold))
                        .foregroundStyle(AppPalette.accentCoral)
                        .lineLimit(1)
                    restCountdown(state, size: 26)
                    ProgressView(timerInterval: Date()...end, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                        .progressViewStyle(.linear)
                        .tint(AppPalette.accentCoral)
                        .frame(width: 110)
                }
            } else {
                Text("Läuft")
                    .font(AppPalette.body(12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(16)
    }
}
