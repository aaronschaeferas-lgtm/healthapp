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

    /// Heute immer der echte Wert (auch unter 1.000 kcal, der Tag läuft noch) – vergangene Tage unter der
    /// Schwelle fallen über `reliableDietaryEnergyConsumed` aus dem 7-Tage-Verlauf.
    private var todayCalories: Double? { strainHistory.last?.reliableDietaryEnergyConsumed }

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
        guard let current = todayCalories else { return VelaColor.accentRecovery }
        return current > goalStore.calorieGoal ? VelaColor.stateMid : VelaColor.accentRecovery
    }

    private func fmt(_ value: Double) -> String { "\(Int(value.rounded()))" }

    private var headerSubtitle: String {
        if let todayCalories {
            return "\(fmt(todayCalories)) / \(fmt(goalStore.calorieGoal)) kcal heute"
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
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                        Text("Ernährung")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())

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
                .font(VelaFont.caption)
                .tracking(0.3)
                .foregroundStyle(VelaColor.textTertiary)

            // Großer Blickfang für den heutigen Wert – das war der eigentliche Kern der Anfrage
            // ("höhere Präsenz"), das Tagesziel tritt bewusst optisch dahinter zurück.
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(todayCalories.map(fmt) ?? "–")
                        .font(VelaFont.titleL)
                        .foregroundStyle(calorieColor)
                    Text("KCAL HEUTE")
                        .font(VelaFont.caption)
                        .tracking(0.4)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                Spacer()
                if let todayCalories {
                    let delta = todayCalories - goalStore.calorieGoal
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(delta > 0 ? "+\(fmt(delta)) kcal" : "\(fmt(-delta)) kcal")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(delta > 0 ? VelaColor.stateMid : VelaColor.actionPrimary)
                        Text(delta > 0 ? "ÜBER ZIEL" : "UNTER ZIEL")
                            .font(VelaFont.micro)
                            .tracking(0.3)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }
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
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
    }

    // MARK: - Rezepte

    private var recipesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("REZEPTE")
                    .font(VelaFont.caption)
                    .tracking(0.3)
                    .foregroundStyle(VelaColor.textTertiary)
                Spacer()
                Button {
                    store.addRecipe()
                    if let newRecipe = store.recipes.last {
                        editingRecipe = newRecipe
                    }
                } label: {
                    Text("+ Rezept")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.accentRecovery)
                }
                .buttonStyle(VelaPlainPressStyle())
            }

            if store.recipes.isEmpty {
                Text("Noch keine Rezepte angelegt. Leg Mahlzeiten mit Zutaten an – ausgewählte Rezepte landen direkt auf deiner Einkaufsliste.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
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
                    .font(VelaFont.label)
                    .foregroundStyle(color)
                Text("Tagesziel")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Text("\(targetText) kcal")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    Capsule().fill(VelaColor.borderDefault)
                    Capsule().fill(color)
                        .scaleEffect(x: Statistics.clamp(progress, 0, 1), y: 1, anchor: .leading)
                }
                .frame(height: 6)

                Button(action: onDecrement) { stepIcon("minus") }
                    .buttonStyle(VelaPlainPressStyle())
                Button(action: onIncrement) { stepIcon("plus") }
                    .buttonStyle(VelaPlainPressStyle())
            }
        }
    }

    private func stepIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(VelaFont.micro)
            .foregroundStyle(VelaColor.textTertiary)
            .frame(width: 22, height: 22)
            .background(VelaColor.bgRaised, in: Circle())
            .overlay(Circle().stroke(VelaColor.dataBaseline, lineWidth: 0.75))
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
                            .fill(point.value > goal ? VelaColor.stateMid : VelaColor.accentRecovery)
                            .frame(height: max(3, CGFloat(point.value / maxValue) * 70))
                        Text(Self.dayFormatter.string(from: point.date))
                            .font(VelaFont.micro)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 92, alignment: .bottom)

            Text("Blau: im Rahmen des Tagesziels · Gold: Tagesziel überschritten")
                .font(VelaFont.micro)
                .foregroundStyle(VelaColor.textTertiary)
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
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("\(recipe.ingredients.count) Zutat\(recipe.ingredients.count == 1 ? "" : "en")")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                Spacer()
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(VelaPlainPressStyle())
                Button {
                    withAnimation(.playful) {
                        store.deleteRecipe(recipe)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 26, height: 26)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Rezept löschen")
                .buttonStyle(VelaPlainPressStyle())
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
                    .font(VelaFont.label)
                    .foregroundStyle(justAdded ? VelaColor.actionPrimary : VelaColor.accentRecovery)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))
            }
            .buttonStyle(VelaPlainPressStyle())
            .disabled(recipe.ingredients.isEmpty)
        }
        .padding(12)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).stroke(VelaColor.dataBaseline, lineWidth: 1))
    }
}

#Preview {
    NutritionCard(store: BudgetStore(), goalStore: NutritionGoalStore(), strainHistory: [])
        .padding()
        .background(VelaColor.bgBase)
}
