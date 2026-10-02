import ActivityKit
import WidgetKit
import SwiftUI

/// Sperrbildschirm/Dynamic Island für ein laufendes Training (Teil 14): aktive Zeit (ohne Pausen), Puls
/// und je nach Art Distanz bzw. aktuelle Übung und Satz, dazu während einer Satzpause der Countdown (siehe
/// `LiveWorkoutAttributes`). Die Zeiten rendert das System selbst (`Text(_:style: .timer)`,
/// `Text(timerInterval:)`), sie laufen also ohne App-Prozess weiter.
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
                        Label("Training", systemImage: "figure.mixed.cardio")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.fillSuccess)
                        activeTime(context.attributes, context.state, size: 20)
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
                    } else if let bpm = context.state.heartRate {
                        heartRateLabel(bpm, size: 20)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.detail ?? context.attributes.workoutName)
                        .font(AppPalette.body(12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
            } compactLeading: {
                if let bpm = context.state.heartRate {
                    HStack(spacing: 3) {
                        Image(systemName: "heart.fill").foregroundStyle(AppPalette.accentRed)
                        Text("\(bpm)").monospacedDigit().foregroundStyle(.white)
                    }
                    .font(AppPalette.body(13, weight: .semibold))
                } else {
                    Image(systemName: "figure.mixed.cardio")
                        .foregroundStyle(AppPalette.fillSuccess)
                }
            } compactTrailing: {
                if isResting(context.state) {
                    restCountdown(context.state, size: 13)
                        .frame(width: 44)
                } else {
                    activeTime(context.attributes, context.state, size: 13)
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(width: 52)
                }
            } minimal: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(AppPalette.accentRed)
            }
        }
    }
}

private func isResting(_ state: LiveWorkoutAttributes.ContentState) -> Bool {
    guard let end = state.restEndDate else { return false }
    return end > Date()
}

/// Aktive Zeit: läuft ab `timerStart` (Start + Pausen), pausiert als feste Zahl.
@ViewBuilder
private func activeTime(_ attributes: LiveWorkoutAttributes, _ state: LiveWorkoutAttributes.ContentState, size: CGFloat) -> some View {
    if let paused = state.pausedSeconds {
        Text(clockText(paused))
            .font(AppPalette.display(size, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.7))
    } else {
        Text(state.timerStart ?? attributes.startDate, style: .timer)
            .font(AppPalette.display(size, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)
    }
}

private func clockText(_ seconds: Double) -> String {
    let total = max(0, Int(seconds))
    let h = total / 3600, m = (total % 3600) / 60, s = total % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

private func heartRateLabel(_ bpm: Int, size: CGFloat) -> some View {
    HStack(spacing: 4) {
        Image(systemName: "heart.fill")
            .font(.system(size: size * 0.7))
            .foregroundStyle(AppPalette.accentRed)
        Text("\(bpm)")
            .font(AppPalette.display(size, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)
    }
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
                Label(attributes.workoutName, systemImage: "figure.mixed.cardio")
                    .font(AppPalette.body(12, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .lineLimit(1)
                activeTime(attributes, state, size: 30)
                Text(state.pausedSeconds != nil ? "Pausiert" : (state.detail ?? "Trainingszeit"))
                    .font(AppPalette.body(11))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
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
            } else if let bpm = state.heartRate {
                VStack(alignment: .trailing, spacing: 2) {
                    heartRateLabel(bpm, size: 28)
                    Text("bpm")
                        .font(AppPalette.body(11))
                        .foregroundStyle(.white.opacity(0.6))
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
