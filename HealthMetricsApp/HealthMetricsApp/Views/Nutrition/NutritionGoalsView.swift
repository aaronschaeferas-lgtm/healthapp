import SwiftUI

/// Teil 16 · Ernährungsziele (`6_ziele.png`): Ziel und Tempo, "So entsteht dein Ziel", Makros (g/kg mit
/// Reglern), Automatik und Mahlzeiten.
struct NutritionGoalsView: View {
    @ObservedObject var goals: NutritionGoals
    @ObservedObject var store: NutritionStore
    let targetWeightKg: Double?
    let onClose: () -> Void

    @State private var editingMacros = false
    @State private var editingMeal: MealConfig?
    @State private var addingMeal = false

    private var settings: NutritionSettings { goals.settings }

    var body: some View {
        ZStack {
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    goalPicker
                    if settings.goal != .maintain { paceSection }
                    if let plan = goals.plan {
                        breakdownCard(plan)
                        macrosCard(plan)
                    } else {
                        Text("Sobald deine Gesundheitsdaten geladen sind, wird dein Ziel hier berechnet.")
                            .font(AppPalette.font(14))
                            .foregroundStyle(AppPalette.textSecondary)
                            .nutritionCard(padding: 18)
                    }
                    PremiumLabel(text: "Automatik").padding(.top, 6)
                    automationCard
                    PremiumLabel(text: "Mahlzeiten").padding(.top, 6)
                    mealsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $editingMeal) { meal in
            MealEditView(
                meal: meal,
                canDelete: store.meals.count > 3 && store.meals.contains { $0.id == meal.id },
                kcalPerPercent: goals.baseTarget / 100,
                onSave: { saveMeal($0) },
                onDelete: { deleteMeal(meal.id) },
                onClose: { editingMeal = nil }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: Kopf, Ziel, Tempo

    private var header: some View {
        ZStack {
            Text("Ernährungsziele")
                .font(AppPalette.headline(19, .bold))
                .pulseHeadline(19)
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onClose)
                Spacer()
            }
        }
    }

    private var goalPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Dein Ziel")
            HStack(spacing: 4) {
                ForEach(NutritionSettings.Goal.allCases, id: \.self) { goal in
                    Button {
                        withAnimation(.premium(0.3)) { goals.settings.goal = goal }
                        Feedback.play(.select)
                    } label: {
                        Text(goal.title)
                            .font(AppPalette.font(15.5, .bold))
                            .foregroundStyle(settings.goal == goal ? AppPalette.textPrimary : AppPalette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(settings.goal == goal ? Color.white.opacity(0.1) : .clear, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color.white.opacity(0.04), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
    }

    private var paceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Tempo pro Woche")
                Spacer()
                if let target = targetWeightKg, let plan = goals.plan {
                    Text("\(PremiumFormat.fix(plan.weightKg)) → \(PremiumFormat.fix(target)) kg")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .monospacedDigit()
                }
            }
            HStack(spacing: 8) {
                ForEach(Array(NutritionSettings.paceOptions(settings.goal).enumerated()), id: \.offset) { index, value in
                    let selected = settings.pace == index
                    Button {
                        withAnimation(.premium(0.3)) { goals.settings.pace = index }
                        Feedback.play(.select)
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(NutritionFormat.amount(value)) kg")
                                .font(AppPalette.font(17, .heavy))
                                .foregroundStyle(selected ? NutritionPalette.accent : AppPalette.textPrimary)
                            Text(NutritionSettings.paceLabels[index])
                                .font(AppPalette.font(12))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 64)
                        .background(selected ? NutritionPalette.accent.opacity(0.1) : Color.white.opacity(0.04),
                                    in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous)
                            .strokeBorder(selected ? NutritionPalette.accent.opacity(0.5) : Color.white.opacity(0.07), lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
            if let plan = goals.plan {
                if let eta = plan.eta {
                    (Text("Ziel voraussichtlich erreicht: ").foregroundColor(AppPalette.textSecondary)
                     + Text(Self.etaText(eta)).foregroundColor(AppPalette.textPrimary).bold())
                        .font(AppPalette.font(13.5))
                } else if let note = plan.etaNote {
                    Text(note).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary)
                } else if targetWeightKg == nil {
                    Text("Setz ein Zielgewicht in den Einstellungen, dann siehst du, wann du es erreichst.")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                if let warning = plan.paceWarning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(AppPalette.font(13))
                        .foregroundStyle(NutritionPalette.estimate)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// "Anfang November", "Mitte März 2027".
    static func etaText(_ date: Date) -> String {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: date)
        let part = day <= 10 ? "Anfang" : (day <= 20 ? "Mitte" : "Ende")
        var text = "\(part) \(PremiumFormat.monthName(date))"
        if calendar.component(.year, from: date) != calendar.component(.year, from: Date()) {
            text += " \(calendar.component(.year, from: date))"
        }
        return text
    }

    // MARK: So entsteht dein Ziel

    private func breakdownCard(_ plan: NutritionPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("So entsteht dein Ziel")
                .font(AppPalette.headline(19, .bold))
                .pulseHeadline(19)
                .foregroundStyle(AppPalette.textPrimary)
            breakdownRow("Grundumsatz", detail: "Mifflin-St Jeor", value: PremiumFormat.num(plan.bmr))
            breakdownRow(
                "Alltag & Schritte",
                detail: plan.avgSteps.map { "Ø \(PremiumFormat.num(($0 / 100).rounded() * 100)) Schritte" },
                value: "+ \(PremiumFormat.num(plan.activity))"
            )
            if settings.creditTraining {
                breakdownRow("Training", detail: "wird täglich gutgeschrieben", value: "–")
            } else {
                breakdownRow("Training", detail: "Ø aus deinen Einheiten", value: "+ \(PremiumFormat.num(plan.training))")
            }
            divider
            if plan.learned {
                breakdownRow("Verbrauch", detail: "gelernt · berechnet \(PremiumFormat.num(plan.computedExpenditure))", value: PremiumFormat.num(plan.expenditure))
            } else {
                breakdownRow("Verbrauch", detail: nil, value: PremiumFormat.num(plan.expenditure))
            }
            if plan.delta != 0 {
                let lose = plan.delta < 0
                breakdownRow(
                    lose ? "Defizit für \(NutritionFormat.amount(settings.paceKg)) kg/Woche" : "Überschuss für \(NutritionFormat.amount(settings.paceKg)) kg/Woche",
                    detail: nil,
                    value: (lose ? "− " : "+ ") + PremiumFormat.num(abs(plan.delta)),
                    valueColor: lose ? NutritionPalette.over : AppPalette.fillSuccess
                )
            }
            divider
            HStack(alignment: .firstTextBaseline) {
                Text("Tagesziel")
                    .font(AppPalette.font(16, .heavy))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("\(PremiumFormat.num(plan.target)) kcal")
                    .font(AppPalette.font(22, .heavy))
                    .foregroundStyle(NutritionPalette.accent)
                    .monospacedDigit()
                    .rollingNumber(Int(plan.target))
            }
            VStack(alignment: .leading, spacing: 6) {
                if let note = plan.safetyNote { footnote(note, icon: "shield.lefthalf.filled") }
                if settings.trainingDaysHigher { footnote("An Trainingstagen aus dem Wochenplan +250 kcal, an Ruhetagen etwas weniger.", icon: "dumbbell") }
                if plan.missingProfile { footnote("Größe oder Geburtsdatum fehlen in Apple Health – es gelten Standardwerte.", icon: "info.circle") }
            }
        }
        .nutritionCard(padding: 20)
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
    }

    private func breakdownRow(_ title: String, detail: String?, value: String, valueColor: Color = AppPalette.textPrimary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            (Text(title).foregroundColor(AppPalette.textSecondary).font(AppPalette.font(15))
             + Text(detail.map { " · \($0)" } ?? "").foregroundColor(AppPalette.textMuted).font(AppPalette.font(12.5)))
                .lineLimit(2)
            Spacer(minLength: 8)
            Text(value)
                .font(AppPalette.font(16, .heavy))
                .foregroundStyle(valueColor)
                .monospacedDigit()
        }
    }

    private func footnote(_ text: String, icon: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon)
        }
        .font(AppPalette.font(12.5))
        .foregroundStyle(AppPalette.textMuted)
    }

    // MARK: Makros

    private func macrosCard(_ plan: NutritionPlan) -> some View {
        let targets = NutritionTargets.make(kcal: plan.target, weightKg: plan.weightKg, proteinPerKg: settings.proteinPerKg, fatPerKg: settings.fatPerKg)
        let total = max(1, targets.protein * 4 + targets.carbs * 4 + targets.fat * 9)
        let proteinShare = targets.protein * 4 / total
        let carbShare = targets.carbs * 4 / total
        let fatShare = targets.fat * 9 / total
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Makros")
                    .font(AppPalette.headline(19, .bold))
                    .pulseHeadline(19)
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button(editingMacros ? "Fertig" : "Anpassen") {
                    withAnimation(.premium(0.35)) { editingMacros.toggle() }
                }
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(NutritionPalette.accent)
                .frame(minHeight: 44)
            }
            GeometryReader { proxy in
                HStack(spacing: 3) {
                    Capsule().fill(NutritionPalette.protein).frame(width: max(0, proxy.size.width * proteinShare - 2))
                    Capsule().fill(NutritionPalette.carbs).frame(width: max(0, proxy.size.width * carbShare - 2))
                    Capsule().fill(NutritionPalette.fat)
                }
            }
            .frame(height: 8)
            .animation(.premium(0.4), value: proteinShare)

            macroRow(
                "Protein", color: NutritionPalette.protein,
                detail: "\(PremiumFormat.fix(settings.proteinPerKg)) g/kg · \(proteinPurpose)",
                grams: targets.protein, kcal: targets.protein * 4, share: proteinShare
            )
            if editingMacros {
                slider(value: Binding(get: { goals.settings.proteinPerKg }, set: { goals.settings.proteinPerKg = ($0 * 10).rounded() / 10 }),
                       range: 1.6...2.4, step: 0.1, color: NutritionPalette.protein, label: "Protein g pro kg")
            }
            macroRow(
                "Kohlenhydrate", color: NutritionPalette.carbs, detail: "der Rest deines Ziels",
                grams: targets.carbs, kcal: targets.carbs * 4, share: carbShare
            )
            macroRow(
                "Fett", color: NutritionPalette.fat,
                detail: "\(NutritionFormat.amount(settings.fatPerKg)) g pro kg",
                grams: targets.fat, kcal: targets.fat * 9, share: fatShare
            )
            if editingMacros {
                slider(value: Binding(get: { goals.settings.fatPerKg }, set: { goals.settings.fatPerKg = ($0 * 20).rounded() / 20 }),
                       range: 0.6...1.5, step: 0.05, color: NutritionPalette.fat, label: "Fett g pro kg")
            }
        }
        .nutritionCard(padding: 20)
    }

    private var proteinPurpose: String {
        switch settings.goal {
        case .lose: return "für Muskelerhalt"
        case .maintain: return "für Regeneration"
        case .gain: return "für Muskelaufbau"
        }
    }

    private func macroRow(_ title: String, color: Color, detail: String, grams: Double, kcal: Double, share: Double) -> some View {
        HStack(spacing: 12) {
            Capsule().fill(color).frame(width: 6, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text(detail).font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(PremiumFormat.num(grams)) g")
                    .font(AppPalette.font(19, .heavy))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                    .rollingNumber(Int(grams))
                Text("\(PremiumFormat.num(kcal)) kcal · \(Int((share * 100).rounded())) %")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .monospacedDigit()
            }
        }
    }

    private func slider(value: Binding<Double>, range: ClosedRange<Double>, step: Double, color: Color, label: String) -> some View {
        HStack(spacing: 12) {
            Text(PremiumFormat.fix(range.lowerBound)).font(AppPalette.font(12)).foregroundStyle(AppPalette.textMuted)
            Slider(value: value, in: range, step: step)
                .tint(color)
                .accessibilityLabel(label)
            Text(PremiumFormat.fix(range.upperBound)).font(AppPalette.font(12)).foregroundStyle(AppPalette.textMuted)
        }
        .padding(.leading, 18)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: Automatik

    private var automationCard: some View {
        VStack(spacing: 0) {
            toggleRow(
                icon: "sparkles", tint: AppPalette.fillSuccess, title: "Smarte Anpassung",
                text: "AyriAI vergleicht jeden Montag Gewichtstrend und Essen und passt deinen Verbrauch an.",
                isOn: Binding(get: { goals.settings.smartAdjust }, set: { goals.settings.smartAdjust = $0 })
            )
            if settings.smartAdjust, let note = settings.adjustmentNote {
                Text(PremiumFormat.markdown(note))
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 58)
                    .padding(.trailing, 18)
                    .padding(.bottom, 14)
            }
            rowDivider
            toggleRow(
                icon: "dumbbell", tint: AppPalette.fillSuccess, title: "Trainingstage höher",
                text: "+250 kcal an Trainingstagen (aus dem Wochenplan), an Ruhetagen weniger – die Woche bleibt gleich.",
                isOn: Binding(get: { goals.settings.trainingDaysHigher }, set: { goals.settings.trainingDaysHigher = $0 })
            )
            rowDivider
            toggleRow(
                icon: "flame", tint: NutritionPalette.accent, title: "Trainingskalorien gutschreiben",
                text: settings.creditTraining
                    ? "An: Trainings des Tages zählen zum Budget dazu, der Verbrauch rechnet ohne Training."
                    : "Aus: Training ist im Verbrauch schon eingerechnet. Sonst wird doppelt gezählt.",
                isOn: Binding(get: { goals.settings.creditTraining }, set: { goals.settings.creditTraining = $0 })
            )
        }
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.075), lineWidth: 1))
    }

    private var rowDivider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 58)
    }

    private func toggleRow(icon: String, tint: Color, title: String, text: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text(text)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(NutritionPalette.accent)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: Mahlzeiten

    private var mealsCard: some View {
        let shareSum = max(1, store.meals.reduce(0) { $0 + $1.share })
        return VStack(spacing: 0) {
            ForEach(Array(store.meals.enumerated()), id: \.element.id) { index, meal in
                if index > 0 { rowDivider }
                Button {
                    editingMeal = meal
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: meal.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(meal.color)
                            .frame(width: 26)
                        Text(meal.name)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Text("\(PremiumFormat.num(meal.share)) % · \(PremiumFormat.num(goals.baseTarget * meal.share / shareSum)) kcal")
                            .font(AppPalette.font(14))
                            .foregroundStyle(AppPalette.textSecondary)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 58)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if store.meals.count < 6 {
                rowDivider
                Button {
                    editingMeal = MealConfig(id: 1000 + store.meals.count, name: "", icon: "fork.knife", share: 10)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(NutritionPalette.accent)
                            .frame(width: 26)
                        Text("Mahlzeit hinzufügen")
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(NutritionPalette.accent)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if Int(shareSum) != 100 {
                Text("Summe \(PremiumFormat.num(shareSum)) % – die Verteilung wird anteilig umgerechnet.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
            }
        }
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.075), lineWidth: 1))
    }

    private func saveMeal(_ meal: MealConfig) {
        var meals = store.meals
        if let index = meals.firstIndex(where: { $0.id == meal.id }) {
            meals[index] = meal
        } else {
            meals.append(meal)
        }
        store.setMeals(meals)
        editingMeal = nil
    }

    private func deleteMeal(_ id: Int) {
        store.setMeals(store.meals.filter { $0.id != id })
        editingMeal = nil
    }
}

/// Eine Mahlzeit bearbeiten: Name, Symbol, Anteil am Tagesziel.
private struct MealEditView: View {
    let meal: MealConfig
    let canDelete: Bool
    let kcalPerPercent: Double
    let onSave: (MealConfig) -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var name = ""
    @State private var icon = "fork.knife"
    @State private var share = 25.0
    @State private var loaded = false

    private static let icons = [
        "cup.and.saucer", "takeoutbag.and.cup.and.straw", "fork.knife", "carrot",
        "birthday.cake", "leaf", "mug", "wineglass", "popcorn", "frying.pan", "fish", "sun.max",
    ]

    var body: some View {
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button("Abbrechen", action: onClose)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                        Spacer()
                        Button("Sichern") {
                            var updated = meal
                            updated.name = name.trimmed
                            updated.icon = icon
                            updated.share = share
                            onSave(updated)
                        }
                        .font(AppPalette.font(16, .heavy))
                        .foregroundStyle(NutritionPalette.accent)
                        .disabled(name.trimmed.isEmpty)
                        .opacity(name.trimmed.isEmpty ? 0.45 : 1)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    TextField("", text: $name, prompt: Text("Name der Mahlzeit").foregroundColor(AppPalette.textMuted))
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(Self.icons, id: \.self) { symbol in
                            Button {
                                icon = symbol
                                Feedback.play(.tick)
                            } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(icon == symbol ? meal.color : AppPalette.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(Color.white.opacity(icon == symbol ? 0.12 : 0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Anteil am Tagesziel")
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("≈ \(PremiumFormat.num(kcalPerPercent * share)) kcal")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        Stepper("\(PremiumFormat.num(share)) %", value: $share, in: 5...60, step: 5)
                            .font(AppPalette.font(16, .heavy))
                            .foregroundStyle(AppPalette.textPrimary)
                            .fixedSize()
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))

                    if canDelete {
                        Button(role: .destructive, action: onDelete) {
                            Text("Mahlzeit entfernen")
                                .font(AppPalette.font(15.5, .bold))
                                .foregroundStyle(AppPalette.accentRed)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        Text("Einträge dieser Mahlzeit wandern in die letzte Mahlzeit.")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = meal.name
            icon = meal.icon
            share = meal.share
        }
    }
}
