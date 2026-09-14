import ActivityKit
import WidgetKit
import SwiftUI

/// Zeigt den Pausentimer aus `WorkoutSheetView` auf Sperrbildschirm/Dynamic Island. Der Countdown wird
/// komplett systemgesteuert über `Text(timerInterval:)`/`ProgressView(timerInterval:)` gerendert –
/// läuft dadurch unabhängig vom App-Prozess weiter, wenn die App minimiert oder das Gerät gesperrt ist
/// (siehe `RestTimerActivityController` in der Haupt-App).
///
/// Bewusst vereinfacht gegenüber dem Mockup: der "Skip"-Button öffnet die App (über die reguläre
/// Tippen-öffnet-App-Interaktion einer Live Activity), statt die Pause direkt vom Sperrbildschirm aus
/// zu überspringen. Ein wirklich eigenständiger Skip-Button bräuchte eine `LiveActivityIntent`, die
/// den Zustand der laufenden App von außerhalb ändert – deutlich komplexer und ohne Gerät zum Testen
/// zu riskant für einen ersten Wurf.
struct RestTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestTimerAttributes.self) { context in
            LockScreenRestTimerView(state: context.state)
                .activityBackgroundTint(AppPalette.surface)
                .activitySystemActionForegroundColor(AppPalette.textPrimary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .font(AppPalette.body(18))
                        .foregroundStyle(AppPalette.fillSuccess)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdownText(state: context.state, size: 15)
                        .frame(width: 52)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Pause · \(context.state.exerciseName)")
                        .font(AppPalette.body(12, weight: .medium))
                        .foregroundStyle(.white)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(AppPalette.fillSuccess)
            } compactTrailing: {
                countdownText(state: context.state, size: 13)
                    .frame(width: 40)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(AppPalette.fillSuccess)
            }
        }
    }

    @ViewBuilder
    private func countdownText(state: RestTimerAttributes.ContentState, size: CGFloat) -> some View {
        if state.endDate > Date() {
            Text(timerInterval: Date()...state.endDate, countsDown: true)
                .font(AppPalette.body(size, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.fillSuccess)
        } else {
            Text("0:00")
                .font(AppPalette.body(size, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.fillSuccess)
        }
    }
}

private struct LockScreenRestTimerView: View {
    let state: RestTimerAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.1), lineWidth: 4)
                if state.endDate > Date() {
                    // ProgressView(timerInterval:) zeichnet die Restzeit bereits selbst als Text in die
                    // Ringmitte – ein zusätzlich darübergelegter eigener Text führte zu den überlagerten,
                    // ineinander verschwommenen Ziffern im Sperrbildschirm.
                    ProgressView(timerInterval: Date()...state.endDate, countsDown: true)
                        .progressViewStyle(.circular)
                        .tint(AppPalette.fillSuccess)
                        .font(AppPalette.display(9, weight: .semibold))
                } else {
                    Text("0:00")
                        .font(AppPalette.display(9, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.fillSuccess)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pause · \(state.exerciseName)")
                        .font(AppPalette.body(13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Läuft weiter, auch im Hintergrund")
                        .font(AppPalette.body(11))
                        .foregroundStyle(.white.opacity(0.6))
                }
                if state.endDate > Date() {
                    ProgressView(timerInterval: Date()...state.endDate, countsDown: true)
                        .progressViewStyle(.linear)
                        .tint(AppPalette.fillSuccess)
                }
            }
        }
        .padding(16)
    }
}
