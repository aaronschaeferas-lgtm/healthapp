import SwiftUI

/// Eine Trainings-Zeile in der `TrainingAvatarCard`: Icon-Kreis (Kategorie-Icon, nach Erledigung
/// ein Häkchen), Label + Status, Chevron. Tippen öffnet das Eintragungs-Sheet – außer bei Cardio, das
/// automatisch erledigt wird (siehe `TrainingAvatarCard.handleTap`) und "Automatisch" statt "Noch offen"
/// anzeigt, solange es noch nicht erledigt ist.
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
                        .id(isDone)
                        .transition(.playfulPop)
                }
                .animation(.playfulQuick, value: isDone)

                VStack(alignment: .leading, spacing: 1) {
                    Text(category.label)
                        .font(AppPalette.body(14, weight: .medium))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(isDone ? "Erledigt" : (category == .cardio ? "Automatisch" : "Noch offen"))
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
        .buttonStyle(PlayfulPressStyle(scale: 0.97))
    }
}
