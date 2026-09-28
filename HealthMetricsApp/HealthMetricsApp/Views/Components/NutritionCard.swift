import SwiftUI

/// "Ernährung"-Karte im Budget-&-Einkauf-Tab, unterhalb des Kühlschranks: Kalorien-Tracking mit
/// Health-Daten (`StrainMetrics.dietaryEnergyConsumed`) inkl. editierbarem Tagesziel und
/// 7-Tage-Verlauf, sowie eine Rezepte-/Mahlzeiten-Verwaltung (`BudgetStore.recipes`). Ausgewählte
/// Rezepte lassen sich mit einem Tap komplett auf die Einkaufsliste setzen. Im Grundzustand
/// eingeklappt, analog zu `MonthlyBudgetCard`.
struct NutritionCard: View {
    @ObservedObject var store: BudgetStore
    @ObservedObject var goalStore: NutritionGoalStore
    let strainHistory: [StrainMetrics]

    @State private var isExpanded = false
    @State private var editingRecipe: Recipe?

    private var todayCalories: Double? { strainHistory.last?.reliableDietaryEnergyConsumed }
    /// Es liegt zwar ein Rohwert vor, der aber unter 1.000 kcal liegt – gilt als nicht vollständig
    /// getrackter Tag (siehe `StrainMetrics.isDietaryEnergyTrackedReliably`), nicht als "kein Wert".
    private var isTodayUntracked: Bool {
        guard let raw = strainHistory.last?.dietaryEnergyConsumed else { return false }
        return raw < StrainMetrics.minimumReliableDietaryEnergyKcal
    }

    private var last7Days: [(date: Date, value: Double)] {
        strainHistory.suffix(7).compactMap { entry in
            guard let calories = entry.reliableDietaryEnergyConsumed else { return nil }
            return (entry.date, calories)
        }
    }

    private var calorieProgress: Double {
        guard let current = todayCalories, goalStore.calorieGoal > 0 else { return 0 }
        return current / goalStore.calorieGoal
    }

    private var calorieColor: Color {
        guard let current = todayCalories else { return AppPalette.accentBlue }
        return current > goalStore.calorieGoal ? AppPalette.gold : AppPalette.accentBlue
    }

    private func fmt(_ value: Double) -> String { "\(Int(value.rounded()))" }

    private var headerSubtitle: String {
        if let todayCalories {
            return "\(fmt(todayCalories)) / \(fmt(goalStore.calorieGoal)) kcal heute"
        }
        if isTodayUntracked {
            return "Heute nicht vollständig getrackt"
        }
        return store.recipes.isEmpty ? "Kalorien & Rezepte" : "\(store.recipes.count) Rezept\(store.recipes.count == 1 ? "" : "e")"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.playful) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(headerSubtitle)
                            .font(AppPalette.body(13))
                            .foregroundStyle(AppPalette.textMuted)
                        Text("Ernährung")
                            .font(AppPalette.display(20, weight: .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(AppPalette.display(15, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlayfulPressStyle())

            if isExpanded {
                VStack(alignment: .leading, spacing: 20) {
                    calorieSection
                    DashedDivider()
                    recipesSection
                }
                .padding(.top, 18)
                .transition(.playfulExpand)
            }
        }
        .playfulCard()
        .sheet(item: $editingRecipe) { recipe in
            RecipeSheetView(store: store, recipeID: recipe.id)
        }
    }

    // MARK: - Kalorien

    private var calorieSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("KALORIEN")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            // Großer Blickfang für den heutigen Wert – das war der eigentliche Kern der Anfrage
            // ("höhere Präsenz"), das Tagesziel tritt bewusst optisch dahinter zurück.
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(todayCalories.map(fmt) ?? "–")
                        .font(AppPalette.display(40, weight: .bold))
                        .foregroundStyle(calorieColor)
                    Text("KCAL HEUTE")
                        .font(AppPalette.body(11))
                        .tracking(0.4)
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                if let todayCalories {
                    let delta = todayCalories - goalStore.calorieGoal
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(delta > 0 ? "+\(fmt(delta)) kcal" : "\(fmt(-delta)) kcal")
                            .font(AppPalette.body(15, weight: .semibold))
                            .foregroundStyle(delta > 0 ? AppPalette.gold : AppPalette.fillSuccess)
                        Text(delta > 0 ? "ÜBER ZIEL" : "UNTER ZIEL")
                            .font(AppPalette.body(10.5))
                            .tracking(0.3)
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
            }

            if isTodayUntracked {
                Text("Unter 1.000 kcal erfasst – wirkt wie ein nicht vollständig getrackter Tag (z.B. vergessene Mahlzeiten) und wird deshalb nicht als Wert gewertet.")
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.gold)
                    .lineSpacing(2)
            }

            CalorieGoalRow(
                targetText: fmt(goalStore.calorieGoal),
                progress: calorieProgress,
                color: calorieColor,
                onDecrement: { goalStore.adjustGoal(by: -50) },
                onIncrement: { goalStore.adjustGoal(by: 50) }
            )

            if last7Days.count >= 2 {
                CalorieWeekChart(points: last7Days, goal: goalStore.calorieGoal)
            } else {
                Text("Noch nicht genug Kalorien-Daten aus Health für einen Wochenverlauf – trag Mahlzeiten in der Health-App oder einer verbundenen Ernährungs-App ein.")
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
    }

    // MARK: - Rezepte

    private var recipesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("REZEPTE")
                    .font(AppPalette.body(11, weight: .semibold))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)
                Spacer()
                Button {
                    store.addRecipe()
                    if let newRecipe = store.recipes.last {
                        editingRecipe = newRecipe
                    }
                } label: {
                    Text("+ Rezept")
                        .font(AppPalette.body(12.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                }
                .buttonStyle(PlayfulPressStyle())
            }

            if store.recipes.isEmpty {
                Text("Noch keine Rezepte angelegt. Leg Mahlzeiten mit Zutaten an – ausgewählte Rezepte landen direkt auf deiner Einkaufsliste.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(store.recipes) { recipe in
                        RecipeRow(store: store, recipe: recipe) {
                            editingRecipe = recipe
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }
        }
    }
}

/// Editierbare Zielzeile fürs Kalorienziel – der heutige Wert wird separat als großer Blickfang
/// darüber angezeigt (siehe `calorieSection`), hier nur noch Ziel + Fortschrittsbalken + Stepper.
private struct CalorieGoalRow: View {
    let targetText: String
    let progress: Double
    let color: Color
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(AppPalette.body(13, weight: .semibold))
                    .foregroundStyle(color)
                Text("Tagesziel")
                    .font(AppPalette.body(13, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("\(targetText) kcal")
                    .font(AppPalette.body(12.5, weight: .medium))
                    .foregroundStyle(AppPalette.textMuted)
            }

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    Capsule().fill(AppPalette.fillControl)
                    Capsule().fill(color)
                        .scaleEffect(x: Statistics.clamp(progress, 0, 1), y: 1, anchor: .leading)
                }
                .frame(height: 6)

                Button(action: onDecrement) { stepIcon("minus") }
                    .buttonStyle(PlayfulPressStyle())
                Button(action: onIncrement) { stepIcon("plus") }
                    .buttonStyle(PlayfulPressStyle())
            }
        }
    }

    private func stepIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(AppPalette.body(10, weight: .bold))
            .foregroundStyle(AppPalette.textMuted)
            .frame(width: 22, height: 22)
            .background(AppPalette.surfaceAlt, in: Circle())
            .overlay(Circle().stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthThin))
    }
}

/// Balken je Tag der letzten 7 Tage mit Kalorien-Daten – Gold statt Blau, sobald der Tag über dem
/// Ziel lag. Gleiche geometriefreie Balken-Technik wie die Wochen-Balken in `TrainingDevelopmentView`.
private struct CalorieWeekChart: View {
    let points: [(date: Date, value: Double)]
    let goal: Double

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    var body: some View {
        let maxValue = max(goal, points.map(\.value).max() ?? goal, 1)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(point.value > goal ? AppPalette.gold : AppPalette.accentBlue)
                            .frame(height: max(3, CGFloat(point.value / maxValue) * 70))
                        Text(Self.dayFormatter.string(from: point.date))
                            .font(AppPalette.body(10))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 92, alignment: .bottom)

            Text("Blau: im Rahmen des Tagesziels · Gold: Tagesziel überschritten")
                .font(AppPalette.body(10.5))
                .foregroundStyle(AppPalette.textMuted)
        }
    }
}

/// Eine Rezept-Zeile: Name, Zutatenanzahl, Bearbeiten/Löschen sowie der Haupt-Aktionsbutton, der die
/// Zutaten gesammelt auf die Einkaufsliste setzt (siehe `BudgetStore.addRecipeIngredientsToShoppingList`).
private struct RecipeRow: View {
    @ObservedObject var store: BudgetStore
    let recipe: Recipe
    let onEdit: () -> Void

    @State private var justAdded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(recipe.name)
                        .font(AppPalette.body(13.5, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(recipe.ingredients.count) Zutat\(recipe.ingredients.count == 1 ? "" : "en")")
                        .font(AppPalette.body(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(AppPalette.body(12, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(PlayfulPressStyle())
                Button {
                    withAnimation(.playful) {
                        store.deleteRecipe(recipe)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(AppPalette.body(11, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(PlayfulPressStyle())
            }

            Button {
                store.addRecipeIngredientsToShoppingList(recipe)
                Task {
                    withAnimation(.playfulQuick) { justAdded = true }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    withAnimation(.playfulQuick) { justAdded = false }
                }
            } label: {
                Text(justAdded ? "Zur Einkaufsliste hinzugefügt ✓" : "🛒 Zutaten auf Einkaufsliste")
                    .font(AppPalette.body(12.5, weight: .semibold))
                    .foregroundStyle(justAdded ? AppPalette.fillSuccess : AppPalette.accentBlue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(recipe.ingredients.isEmpty)
        }
        .padding(12)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
    }
}

#Preview {
    NutritionCard(store: BudgetStore(), goalStore: NutritionGoalStore(), strainHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
