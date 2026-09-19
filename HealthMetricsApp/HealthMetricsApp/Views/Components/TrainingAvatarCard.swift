import SwiftUI

/// "Trainingsavatar"-Karte für den Home-Screen: vier feste Kategorien (Push/Pull/Beine+Bauch/Cardio).
/// Push/Pull/Beine+Bauch öffnen per Antippen ein Sheet zum Eintragen der Übungen (Gewicht/Wdh.,
/// siehe `WorkoutSheetView`); Cardio hat keine Übungsliste und wird direkt umgeschaltet. Der
/// Erledigt-Status ist für die laufende Kalenderwoche persistiert, eingetragene Übungswerte dauerhaft
/// als Historie (siehe `TrainingAvatarStore`). "Verspielt": Rang-Abzeichen (Kreis+Emoji) oben, das mit
/// der Anzahl erledigter Einheiten wechselt. "Liquid Glass": kompakter Fortschritts-Ring ("Diese
/// Woche"-Header nach der hochgeladenen Vorlage), derselbe Rangname als kleiner Text-Tag statt Emoji.
/// Sind alle vier Einheiten erledigt, erscheint in beiden Themes zusätzlich ein Belohnungstext.
struct TrainingAvatarCard: View {
    @ObservedObject var store: TrainingAvatarStore
    @State private var sheetCategory: WorkoutCategory?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if AppPalette.theme == .liquidGlass {
                    LiquidGlassWeekHeader(doneCount: store.completed.count, total: WorkoutCategory.allCases.count)
                } else {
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
                }
            }
            .padding(.bottom, 16)

            VStack(spacing: 9) {
                ForEach(WorkoutCategory.allCases) { category in
                    if AppPalette.theme == .liquidGlass {
                        LiquidGlassWorkoutRow(category: category, isDone: store.isDone(category)) {
                            handleTap(category)
                        }
                    } else {
                        WorkoutItemRow(category: category, isDone: store.isDone(category)) {
                            handleTap(category)
                        }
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
            // Cardio lässt sich nicht manuell abhaken – der Erledigt-Status kommt ausschließlich
            // automatisch aus `TrainingAvatarStore.syncCardioCompletion`, ein Tap hier tut also nichts.
            return
        }
        sheetCategory = category
    }
}

/// Liquid-Glass-Kopfzeile: kompakter Fortschritts-Ring ("X/Y") + "DIESE WOCHE"-Label + dynamischer
/// Untertitel, rechts der Rangname (siehe `WorkoutCategory.TrainingRank`) als kleiner grüner Text-Tag
/// statt des Kreis-Abzeichens aus dem Verspielt-Theme – 1:1 nach der hochgeladenen Vorlage.
private struct LiquidGlassWeekHeader: View {
    let doneCount: Int
    let total: Int

    private var openCount: Int { max(0, total - doneCount) }
    private var subtitle: String {
        openCount == 0 ? "Alle Einheiten fertig!" : "\(openCount) Einheit\(openCount == 1 ? "" : "en") noch offen"
    }

    var body: some View {
        HStack(spacing: 14) {
            WeekRing(progress: total > 0 ? Double(doneCount) / Double(total) : 0, doneCount: doneCount, total: total)
            VStack(alignment: .leading, spacing: 3) {
                Text("DIESE WOCHE")
                    .font(AppPalette.body(10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(AppPalette.textMuted)
                Text(subtitle)
                    .font(AppPalette.display(18, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            Spacer()
            Text(WorkoutCategory.TrainingRank.name(doneCount: doneCount))
                .font(AppPalette.body(12.5, weight: .bold))
                .foregroundStyle(AppPalette.fillSuccess)
        }
    }
}

/// Einzelner Fortschritts-Ring für die Kopfzeile, gleiche `.trim()`-Animationstechnik wie
/// `MetricProgressRing`/`ConcentricRing` (siehe `MetricSummaryCard`).
private struct WeekRing: View {
    let progress: Double
    let doneCount: Int
    let total: Int

    @State private var animatedProgress: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 6)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(doneCount)/\(total)")
                .font(AppPalette.display(15, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .minimumScaleFactor(0.7)
        }
        .frame(width: 60, height: 60)
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) {
                animatedProgress = Statistics.clamp(progress, 0, 1)
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.7)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

/// Liquid-Glass-Zeile für eine Trainingskategorie: Icon in abgerundetem Quadrat (grün getönt sobald
/// erledigt) statt Kreis, Glas-Zeilenhintergrund (`.ultraThinMaterial`) statt fester Umrandung – 1:1
/// nach der hochgeladenen Vorlage. Gleiches Tap-Verhalten wie `WorkoutItemRow`.
private struct LiquidGlassWorkoutRow: View {
    let category: WorkoutCategory
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isDone ? AppPalette.fillSuccess.opacity(0.18) : Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isDone ? AppPalette.fillSuccess.opacity(0.4) : Color.white.opacity(0.12), lineWidth: 1)
                        )
                    Image(systemName: isDone ? "checkmark" : category.systemImage)
                        .font(AppPalette.body(16, weight: .semibold))
                        .foregroundStyle(isDone ? AppPalette.fillSuccess : AppPalette.textSecondary)
                        .id(isDone)
                        .transition(.playfulPop)
                }
                .frame(width: 48, height: 48)
                .animation(.playfulQuick, value: isDone)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.label)
                        .font(AppPalette.body(15, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(isDone ? "Fertig" : (category == .cardio ? "Automatisch" : "Offen"))
                        .font(AppPalette.body(12.5, weight: .medium))
                        .foregroundStyle(isDone ? AppPalette.fillSuccess : AppPalette.textMuted)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(AppPalette.body(13, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.03)))
            }
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.97))
    }
}

#Preview {
    TrainingAvatarCard(store: TrainingAvatarStore())
        .padding()
        .background(AppPalette.bgApp)
}
