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
            HStack(spacing: 14) {
                let badge = RankBadgeView(doneCount: store.completed.count)
                badge
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dein Rang · diese Woche")
                        .font(AppPalette.body(10.5, weight: .semibold))
                        .tracking(0.4)
                        .textCase(.uppercase)
                        .foregroundStyle(AppPalette.textMuted)
                    Text(badge.rankName)
                        .font(AppPalette.display(19, weight: .heavy))
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            .padding(.bottom, 16)

            VStack(spacing: 9) {
                ForEach(WorkoutCategory.allCases) { category in
                    WorkoutItemRow(category: category, isDone: store.isDone(category)) {
                        handleTap(category)
                    }
                }
            }
            .frame(maxWidth: .infinity)

            if store.allDone {
                VStack(spacing: 14) {
                    DashedDivider()
                    Text("Starke Woche! Alle Einheiten abgeschlossen – gönn dir die Erholung.")
                        .font(AppPalette.body(13))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 18)
                .transition(.opacity.combined(with: .move(edge: .top)).combined(with: .scale(scale: 0.92)))
            }

            DashedDivider()
                .padding(.top, 18)
                .padding(.bottom, 18)

            TrainingProgressCard(store: store)
        }
        .playfulCard()
        .sheet(item: $sheetCategory) { category in
            WorkoutSheetView(category: category, store: store) { title, exercises in
                withAnimation(.playful) {
                    store.logSession(category: category, customTitle: title, exercises: exercises)
                }
            }
        }
    }

    private func handleTap(_ category: WorkoutCategory) {
        guard category.exercises != nil else {
            // Cardio: keine Übungsliste, direkter Toggle wie zuvor.
            withAnimation(.playful) {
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
