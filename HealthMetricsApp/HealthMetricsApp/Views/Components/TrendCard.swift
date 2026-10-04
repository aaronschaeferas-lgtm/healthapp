import SwiftUI

// MARK: - TrendCard ("Ziele"-Karte: Gewicht/Schritte/Kalorien)

/// Eigenständige Karte für die drei Fitness-Ziele (Gewicht/Schritte/Kalorien, siehe `FitnessGoalsStore`/
/// `NutritionGoalStore`) – 1:1 im dunklen Karten-Look einer vom Nutzer bereitgestellten Referenzvorlage
/// umgesetzt (siehe `GoalCardPalette.swift`), bewusst unabhängig vom sonstigen `AppPalette.theme`. Rein
/// lesend mit Fortschrittsanzeige – die Zielwerte selbst bleiben in den Einstellungen editierbar
/// (`AppSettingsView`), ebenso wie Schlaf-/Workout-Ziel, die HIER bewusst keine eigene Zeile mehr
/// haben (nur noch in den Einstellungen sichtbar). Tippen auf eine Zeile öffnet die zugehörige
/// Vollbild-Detailansicht (`GoalDetailView`), die Zeile "Kalorien" seit Teil 16 die Seite "Ernährung".
struct TrendCard: View {
    let recoveryHistory: [RecoveryMetrics]
    let strainHistory: [StrainMetrics]
    /// Für Körperzusammensetzung/Grundumsatz in der Gewichts-/Kalorien-Detailansicht (siehe
    /// `GoalDetailView`) – nur dort gebraucht, hier nur durchgereicht.
    let userProfile: UserProfile
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    /// Schreibt ein manuell eingetragenes Gewicht nach Apple Health (siehe
    /// `HealthKitManager.saveBodyWeight`/`DashboardViewModel.saveWeight`) und lädt danach neu. Wird nur
    /// in der Vollbild-Detailansicht (`GoalDetailView`) benutzt, nicht direkt hier.
    let onSaveWeight: (Double) async -> Void
    /// Teil 16: öffnet "Ernährung".
    let onOpenNutrition: () -> Void

    @ObservedObject private var nutrition = NutritionStore.shared
    @ObservedObject private var nutritionGoals = NutritionGoals.shared
    @State private var activeDetail: GoalCardPalette.Accent?
    /// Teil 12: Zeile wächst zur Detailseite (Zoom-Übergang).
    @Namespace private var zoom

    private var currentWeightKg: Double? {
        recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
    }

    private var todaySteps: Double? { strainHistory.last?.steps }
    /// Tagesziel inkl. Trainingstag-Ausgleich (Teil 16, Ernährungsziele).
    private var todayCalorieGoal: Double {
        nutritionGoals.targets(on: NutritionStore.dayKey(for: Date())).kcal
    }

    /// Teil 19: Wochenende mit Kalorien-Schalter – Wochenschnitt zählt, das Tagesziel ist nur Richtwert.
    private var weekendGuide: Bool {
        guard let pause = PauseCenter.pauseAt(), pause.type == .weekend else { return false }
        return pause.effects.calorieGoal
    }

    /// Gegessen am logischen Tag (Ernährungstagebuch, Teil 16).
    private var todayCalories: Double? {
        let key = NutritionStore.dayKey(for: Date())
        return nutrition.entries(on: key).isEmpty ? nil : nutrition.totals(on: key).kcal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ziele")
                    .font(AppPalette.font(19, .bold))
                    .tracking(-0.2)
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                PremiumLabel(text: "Heute")
                InfoButton(info: .goals, size: 28)
                    .padding(.vertical, -8)
            }

            VStack(spacing: 22) {
                GoalRow(
                    accent: .weight,
                    currentText: currentWeightKg.map { trendFormat($0, decimals: 1) } ?? "–",
                    targetText: "/ \(trendFormat(goalsStore.targetWeightKg, decimals: 1)) kg",
                    progress: weightGoalProgress(current: currentWeightKg, target: goalsStore.targetWeightKg)
                )
                .contentShape(Rectangle())
                .onTapGesture { activeDetail = .weight }
                .cardSource("goal-weight", in: zoom)

                GoalRow(
                    accent: .steps,
                    currentText: todaySteps.map { PremiumFormat.num($0) } ?? "–",
                    targetText: "/ \(PremiumFormat.num(Double(goalsStore.targetSteps)))",
                    progress: ratioGoalProgress(current: todaySteps, target: Double(goalsStore.targetSteps))
                )
                .contentShape(Rectangle())
                .onTapGesture { activeDetail = .steps }
                .cardSource("goal-steps", in: zoom)

                GoalRow(
                    accent: .calories,
                    currentText: todayCalories.map { PremiumFormat.num($0) } ?? "–",
                    targetText: weekendGuide ? "≈ \(PremiumFormat.num(todayCalorieGoal)) Richtwert" : "/ \(PremiumFormat.num(todayCalorieGoal)) kcal",
                    progress: ratioGoalProgress(current: todayCalories, target: todayCalorieGoal)
                )
                .contentShape(Rectangle())
                .onTapGesture { onOpenNutrition() }
                .cardFrame("today/screen-nutrition")
            }
        }
        .goalGlassCard()
        .fullScreenCover(item: $activeDetail) { accent in
            GoalDetailView(
                accent: accent,
                recoveryHistory: recoveryHistory,
                strainHistory: strainHistory,
                userProfile: userProfile,
                goalsStore: goalsStore,
                onSaveWeight: onSaveWeight
            )
            .cardDestination("goal-\(accent)", in: zoom)
        }
    }
}


/// Eine Zeile in der "Ziele"-Karte: farbiges Icon-Badge, Label, aktueller Wert vs. Ziel, Verlaufsbalken.
/// Bearbeitet wird das Ziel selbst in den Einstellungen (`AppSettingsView`) – Tippen auf die Zeile
/// öffnet stattdessen die zugehörige Vollbild-Detailansicht (`GoalDetailView`), daher der immer
/// sichtbare Pfeil rechts.
private struct GoalRow: View {
    let accent: GoalCardPalette.Accent
    let currentText: String
    let targetText: String
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: accent.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent.bright)
                    .frame(width: 34, height: 34)
                    .background(accent.bright.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text(accent.title)
                    .font(AppPalette.font(15, .semibold))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                Spacer()

                Text(currentText)
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(accent.bright)
                    .monospacedDigit()
                    .rollingNumber(currentText)
                Text(targetText)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textMuted)
            }

            AccentProgressBar(fraction: progress, accent: accent)
        }
    }
}
