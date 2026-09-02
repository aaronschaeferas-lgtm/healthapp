import SwiftUI

/// "Trainingsavatar"-Karte für den Home-Screen: MVP-Version mit vier festen Kategorien
/// (Push/Pull/Beine+Bauch/Cardio), die per Antippen als erledigt markiert werden – persistiert für
/// die laufende Kalenderwoche. Sind alle vier erledigt, wechselt die Avatar-Pose zu "Laufen" und
/// ein Belohnungstext erscheint. Detail-Logging einzelner Übungen ist bewusst nicht Teil dieses
/// Schritts (siehe `WorkoutItemRow`).
struct TrainingAvatarCard: View {
    @StateObject private var store = TrainingAvatarStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Diese Woche")
                .font(.system(size: 13))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.bottom, 2)

            Text("Trainingsavatar")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.bottom, 18)

            HStack(alignment: .center, spacing: 12) {
                TrainingAvatarFigure(pose: store.allDone ? .running : .standing)
                    .frame(width: 100, height: 178)
                    .animation(.easeInOut(duration: 0.3), value: store.allDone)

                VStack(spacing: 8) {
                    ForEach(WorkoutCategory.allCases) { category in
                        WorkoutItemRow(category: category, isDone: store.isDone(category)) {
                            withAnimation(.easeOut(duration: 0.25)) {
                                store.toggle(category)
                            }
                        }
                    }
                }
            }

            if store.allDone {
                VStack(spacing: 14) {
                    Rectangle().fill(AppPalette.border).frame(height: 0.5)
                    Text("Starke Woche! Alle Einheiten abgeschlossen – gönn dir die Erholung.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 18)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }
}

#Preview {
    TrainingAvatarCard()
        .padding()
        .background(AppPalette.bgApp)
}
