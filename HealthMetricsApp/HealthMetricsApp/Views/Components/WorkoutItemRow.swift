import SwiftUI

/// Eine Trainings-Zeile in der `TrainingAvatarCard`: Icon-Kreis (Kategorie-Icon, nach Erledigung
/// ein Häkchen), Label + Status, Chevron. Tippen schaltet den Erledigt-Status um (MVP – ein
/// künftiges Detail-Logging öffnet hier stattdessen ein eigenes Eintragungs-Fenster).
struct WorkoutItemRow: View {
    let category: WorkoutCategory
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(isDone ? AppPalette.fillSuccess : AppPalette.fillControl)
                        .frame(width: 30, height: 30)
                    Image(systemName: isDone ? "checkmark" : category.systemImage)
                        .font(AppPalette.body(13, weight: .semibold))
                        .foregroundStyle(isDone ? AppPalette.surface : AppPalette.textSecondary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(category.label)
                        .font(AppPalette.body(14, weight: .medium))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(isDone ? "Erledigt" : "Noch offen")
                        .font(AppPalette.body(12))
                        .foregroundStyle(isDone ? AppPalette.fillSuccess : AppPalette.textMuted)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(AppPalette.body(12, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 10)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusItem))
        }
        .buttonStyle(WorkoutItemButtonStyle())
    }
}

/// Leichte Press-Skalierung analog zu `:active { transform: scale(0.97) }` im Mockup.
private struct WorkoutItemButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
