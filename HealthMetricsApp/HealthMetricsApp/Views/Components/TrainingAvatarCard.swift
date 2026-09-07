import SwiftUI

/// "Trainingsavatar"-Karte für den Home-Screen: vier feste Kategorien (Push/Pull/Beine+Bauch/Cardio).
/// Push/Pull/Beine+Bauch öffnen per Antippen ein Sheet zum Eintragen der Übungen (Gewicht/Wdh.,
/// siehe `WorkoutSheetView`); Cardio hat keine Übungsliste und wird direkt umgeschaltet. Der
/// Erledigt-Status ist für die laufende Kalenderwoche persistiert, eingetragene Übungswerte dauerhaft
/// als Historie (siehe `TrainingAvatarStore`). Ein Rang-Abzeichen oben wechselt Farbe und Rangname mit
/// der Anzahl erledigter Einheiten; sind alle vier erledigt, erscheint zusätzlich ein Belohnungstext.
struct TrainingAvatarCard: View {
    @ObservedObject var store: TrainingAvatarStore
    @State private var sheetCategory: WorkoutCategory?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Diese Woche")
                .font(.system(size: 13))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.bottom, 2)

            Text("Dein Rang")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.bottom, 18)

            VStack(spacing: 18) {
                RankBadgeView(doneCount: store.completed.count)

                VStack(spacing: 8) {
                    ForEach(WorkoutCategory.allCases) { category in
                        WorkoutItemRow(category: category, isDone: store.isDone(category)) {
                            handleTap(category)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)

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
        .sheet(item: $sheetCategory) { category in
            WorkoutSheetView(category: category, store: store) { exercises in
                withAnimation(.easeOut(duration: 0.25)) {
                    store.logSession(category: category, exercises: exercises)
                }
            }
        }
    }

    private func handleTap(_ category: WorkoutCategory) {
        guard category.exercises != nil else {
            // Cardio: keine Übungsliste, direkter Toggle wie zuvor.
            withAnimation(.easeOut(duration: 0.25)) {
                store.toggle(category)
            }
            return
        }
        sheetCategory = category
    }
}

#Preview {
    TrainingAvatarCard(store: TrainingAvatarStore())
        .padding()
        .background(AppPalette.bgApp)
}
