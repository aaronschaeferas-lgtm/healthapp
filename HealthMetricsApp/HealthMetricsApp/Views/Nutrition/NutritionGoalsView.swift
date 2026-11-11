import SwiftUI

/// Nachtgold · Ernährungsziele (bundle.js `GoalsForm`): Abnehmen, Halten, Aufbauen; Kalorien groß mit Tempo und
/// „Training einrechnen“ (die Hälfte des geplanten Verbrauchs, E11); aufklappbar, wie gerechnet wird; Makros mit
/// Vorlagen (Ausgewogen, Sportlich, Eiweißreich, Low Carb, Eigene); Wasser; Automatik; Intervallfasten (E12);
/// Mahlzeiten. Änderungen gelten sofort.
struct NutritionGoalsView: View {
    @ObservedObject var goals: NutritionGoals
    @ObservedObject var store: NutritionStore
    let targetWeightKg: Double?
    let onClose: () -> Void

    @ObservedObject private var water = WaterStore.shared
    @ObservedObject private var fasting = FastingStore.shared
    @State private var editingMeal: MealConfig?
    @State private var fastingSetup = false

    private var settings: NutritionSettings { goals.settings }

    private var preset: MacroPreset {
        settings.macroPreset.flatMap { MacroPreset(rawValue: $0) } ?? .custom
    }

    var body: some View {
        NGAreaPage(kicker: "Ernährung", title: "Ziele", foot: "Grundumsatz nach Mifflin-St Jeor · Alltag aus Apple Health",
                   onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGSegmented(options: NutritionSettings.Goal.allCases.map { (value: $0, label: $0.title) },
                            selection: Binding(get: { goals.settings.goal }, set: { goals.settings.goal = $0 }),
                            accessibilityLabel: "Ziel")
                if let plan = goals.plan {
                    kcalCard(plan)
                    breakdown(plan)
                    macrosCard(plan)
                } else {
                    Text("Sobald deine Gesundheitsdaten geladen sind, wird dein Ziel hier berechnet.")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkSoft)
                        .padding(NGSpace.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .ngMaterial()
                }
                waterCard
                automationCard
                fastingCard
                mealsCard
            }
        } rest: {
            EmptyView()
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
        .sheet(isPresented: $fastingSetup) {
            FastingSetupView(fasting: fasting) { fastingSetup = false }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Kalorien

    /// Höchster Trainingsaufschlag dieser Woche (für „An Trainingstagen bis …“).
    private var maxTrainingExtra: Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let sinceMonday = (calendar.component(.weekday, from: today) + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: today) else { return 0 }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
            .map { goals.trainingDayAdjustment(CheckInDay.key($0)) }
            .max() ?? 0
    }

    private func kcalCard(_ plan: NutritionPlan) -> some View {
        let extra = maxTrainingExtra
        var sentence = "Jeden Tag gleich, Training nicht eingerechnet."
        if settings.trainingDaysHigher {
            sentence = extra > 0
                ? "Am Ruhetag. An Trainingstagen bis \(PremiumFormat.num(plan.target + extra)) kcal."
                : "Am Ruhetag. Geplante Einheiten aus dem Wochenplan kommen zur Hälfte dazu."
        }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(PremiumFormat.num(plan.target))
                    .ngFont(.numeralL)
                    .foregroundStyle(NGColor.ink)
                    .contentTransition(.numericText())
                Text("kcal")
                    .font(NGFont.fixed(26, weight: 400, tabular: false))
                    .foregroundStyle(NGColor.inkMuted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .animation(NGMotion.luxe(0.5), value: plan.target)
            Text(sentence)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if settings.goal != .maintain {
                paceRow(plan)
            }
            NGOptionRow(label: "Training einrechnen", sub: "Die Hälfte des geplanten Verbrauchs kommt dazu") {
                Toggle("Training einrechnen", isOn: Binding(get: { goals.settings.trainingDaysHigher },
                                                            set: { goals.settings.trainingDaysHigher = $0 }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    private func paceRow(_ plan: NutritionPlan) -> some View {
        let options = NutritionSettings.paceOptions(settings.goal)
        return VStack(alignment: .leading, spacing: 10) {
            NGOptionRow(label: "Tempo je Woche",
                        sub: settings.goal == .lose ? "Langsamer schont die Muskeln" : "Langsamer baut weniger Fett auf") {
                EmptyView()
            }
            NGSegmented(options: options.indices.map { (value: $0, label: NutritionFormat.amount(options[$0]) + " kg") },
                        selection: Binding(get: { goals.settings.pace }, set: { goals.settings.pace = $0 }),
                        small: true, accessibilityLabel: "Tempo je Woche")
            if let eta = plan.eta {
                Text("Ziel voraussichtlich erreicht: " + Self.etaText(eta)
                     + (targetWeightKg.map { " (\(PremiumFormat.fix(plan.weightKg)) → \(PremiumFormat.fix($0)) kg)" } ?? ""))
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            } else if let note = plan.etaNote {
                Text(note)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            } else if targetWeightKg == nil {
                Text("Setz ein Zielgewicht in den Einstellungen, dann siehst du, wann du es erreichst.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            if let warning = plan.paceWarning {
                Text(warning)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.copperLight)
                    .fixedSize(horizontal: false, vertical: true)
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

    // MARK: So wird gerechnet

    private func breakdown(_ plan: NutritionPlan) -> some View {
        NGDisclosure("So wird gerechnet") {
            VStack(alignment: .leading, spacing: 0) {
                calcRow("Grundumsatz", PremiumFormat.num(plan.bmr) + " kcal")
                calcRow("Alltag" + (plan.avgSteps.map { " · Ø \(PremiumFormat.num(($0 / 100).rounded() * 100)) Schritte" } ?? ""),
                        "+" + PremiumFormat.num(plan.activity) + " kcal")
                if settings.creditTraining {
                    calcRow("Training", "täglich gutgeschrieben")
                } else {
                    calcRow("Training · Ø deiner Einheiten", "+" + PremiumFormat.num(plan.training) + " kcal")
                }
                if plan.learned {
                    calcRow("Verbrauch · gelernt (berechnet \(PremiumFormat.num(plan.computedExpenditure)))",
                            PremiumFormat.num(plan.expenditure) + " kcal")
                }
                if plan.delta != 0 {
                    let lose = plan.delta < 0
                    calcRow((lose ? "Defizit" : "Überschuss") + " für \(NutritionFormat.amount(settings.paceKg)) kg/Woche",
                            (lose ? "−" : "+") + PremiumFormat.num(abs(plan.delta)) + " kcal")
                }
                calcRow("Ruhetag", PremiumFormat.num(plan.target) + " kcal", sum: true)
                VStack(alignment: .leading, spacing: 6) {
                    if let note = plan.safetyNote { footnote(note) }
                    if settings.trainingDaysHigher {
                        footnote("An Trainingstagen aus dem Wochenplan kommt die Hälfte des geplanten Verbrauchs dazu, an Ruhetagen etwas weniger – die Woche bleibt gleich.")
                    }
                    if plan.missingProfile { footnote("Größe oder Geburtsdatum fehlen in Apple Health – es gelten Standardwerte.") }
                    footnote("Grundumsatz aus Alter, Größe und Gewicht, Alltag aus deiner aktiven Energie der letzten 14 Tage.")
                }
                .padding(.top, 10)
            }
            .padding(.top, 6)
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 6)
        .ngMaterial()
    }

    private func calcRow(_ title: String, _ value: String, sum: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(sum ? NGColor.ink : NGColor.inkSoft)
                .lineLimit(2)
            Spacer(minLength: 8)
            Text(value)
                .monospacedDigit()
                .foregroundStyle(NGColor.ink)
                .fontWeight(sum ? .semibold : .regular)
        }
        .ngFont(.body)
        .padding(.vertical, 8)
        .overlay(alignment: .top) {
            if sum { Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5) }
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Makros

    private func macrosCard(_ plan: NutritionPlan) -> some View {
        let targets = NutritionTargets.make(kcal: plan.target, weightKg: plan.weightKg,
                                            proteinPerKg: settings.proteinPerKg, fatPerKg: settings.fatPerKg)
        return NGNutritionCard(title: "Makros") {
            NGChipRow(options: MacroPreset.allCases.map { (value: $0, label: $0.title, icon: NGIconName?.none) },
                      isOn: { $0 == preset }, wrap: true) { option in
                Feedback.ng(.veryLight)
                withAnimation(NGMotion.luxe(0.4)) { goals.applyMacroPreset(option) }
            }
            if preset == .custom {
                VStack(spacing: 4) {
                    perKgRow("Eiweiß", value: settings.proteinPerKg, grams: targets.protein, range: 1.2...3.0, step: 0.1) {
                        goals.settings.proteinPerKg = $0
                    }
                    perKgRow("Fett", value: settings.fatPerKg, grams: targets.fat, range: 0.5...1.5, step: 0.05) {
                        goals.settings.fatPerKg = $0
                    }
                }
                let kcal = targets.protein * 4 + targets.carbs * 4 + targets.fat * 9
                Text("Kohlenhydrate füllen den Rest: \(PremiumFormat.num(targets.carbs)) g · zusammen \(PremiumFormat.num(kcal)) kcal")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            } else {
                Text(preset.detail + " · am Ruhetag \(PremiumFormat.num(targets.protein)) g Eiweiß, "
                     + "\(PremiumFormat.num(targets.carbs)) g Kohlenhydrate, \(PremiumFormat.num(targets.fat)) g Fett")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            NGMacroSplit(protein: targets.protein, carbs: targets.carbs, fat: targets.fat)
                .padding(.top, 4)
        }
    }

    private func perKgRow(_ label: String, value: Double, grams: Double, range: ClosedRange<Double>, step: Double,
                          set: @escaping (Double) -> Void) -> some View {
        NGOptionRow(label: label, sub: "\(PremiumFormat.num(grams)) g am Tag") {
            NGStepper(accessibilityName: label, canDecrement: value > range.lowerBound + 0.001,
                      canIncrement: value < range.upperBound - 0.001, compact: true, onStep: { direction in
                let next = ((value + Double(direction) * step) / step).rounded() * step
                set(min(range.upperBound, max(range.lowerBound, next)))
                Feedback.ng(.veryLight)
            }) {
                Text(VelaFormat.decimal(value, step < 0.1 ? 2 : 1) + " g/kg")
                    .font(NGFont.fixed(15, weight: 600))
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    // MARK: Wasser

    private var waterCard: some View {
        NGOptionRow(label: "Wasser am Tag", sub: "Ein Glas sind 250 ml") {
            NGStepper(accessibilityName: "Wasser", canDecrement: water.goalMl > 1000, canIncrement: water.goalMl < 5000,
                      compact: true, onStep: { direction in
                water.goalMl = min(5000, max(1000, water.goalMl + direction * 250))
                Feedback.ng(.veryLight)
            }) {
                Text(VelaFormat.decimal(Double(water.goalMl) / 1000, water.goalMl % 1000 == 0 ? 0 : 2)
                    .replacingOccurrences(of: ",50", with: ",5") + " l")
                    .font(NGFont.fixed(15, weight: 600))
                    .foregroundStyle(NGColor.ink)
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Automatik

    private var automationCard: some View {
        NGNutritionCard(title: "Automatik") {
            NGOptionRow(label: "Smarte Anpassung",
                        sub: "AyriAI vergleicht jeden Montag Gewichtstrend und Essen und passt deinen Verbrauch an.") {
                Toggle("Smarte Anpassung", isOn: Binding(get: { goals.settings.smartAdjust }, set: { goals.settings.smartAdjust = $0 }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
            if settings.smartAdjust, let note = settings.adjustmentNote {
                Text(note.replacingOccurrences(of: "**", with: ""))
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
            NGOptionRow(label: "Trainingskalorien gutschreiben",
                        sub: settings.creditTraining
                            ? "An: Trainings des Tages zählen zum Budget dazu, der Verbrauch rechnet ohne Training."
                            : "Aus: Training ist im Verbrauch schon eingerechnet. Sonst wird doppelt gezählt.") {
                Toggle("Trainingskalorien gutschreiben",
                       isOn: Binding(get: { goals.settings.creditTraining }, set: { goals.settings.creditTraining = $0 }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
        }
    }

    // MARK: Fasten

    private var fastingCard: some View {
        let fastingSettings = fasting.settings
        return NGNutritionLinkRow(title: fastingSettings.enabled ? "Intervallfasten · \(fastingSettings.planTitle)" : "Intervallfasten einrichten",
                                  icon: .chevron) {
            fastingSetup = true
        }
        .padding(.horizontal, NGSpace.l)
        .ngMaterial()
    }

    // MARK: Mahlzeiten

    private var mealsCard: some View {
        let shareSum = max(1, store.meals.reduce(0) { $0 + $1.share })
        return NGNutritionCard(title: "Mahlzeiten") {
            VStack(spacing: 0) {
                ForEach(Array(store.meals.enumerated()), id: \.element.id) { index, meal in
                    if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    Button {
                        Feedback.ng(.veryLight)
                        editingMeal = meal
                    } label: {
                        HStack(spacing: 12) {
                            NGRowIconTile(icon: meal.ngIcon)
                            Text(meal.name)
                                .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                                .foregroundStyle(NGColor.ink)
                            Spacer()
                            Text("\(PremiumFormat.num(meal.share)) % · \(PremiumFormat.num(goals.baseTarget * meal.share / shareSum)) kcal")
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                                .monospacedDigit()
                            NGIcon(name: .chevron, size: 14)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.ngRow)
                }
                if store.meals.count < 6 {
                    Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                    NGNutritionLinkRow(title: "Mahlzeit hinzufügen", icon: .plus) {
                        editingMeal = MealConfig(id: 1000 + store.meals.count, name: "", icon: "fork.knife", share: 10)
                    }
                }
            }
            if Int(shareSum) != 100 {
                Text("Summe \(PremiumFormat.num(shareSum)) % – die Verteilung wird anteilig umgerechnet.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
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
            NGColor.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button("Abbrechen", action: onClose)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(NGColor.inkSoft)
                        Spacer()
                        Button("Sichern") {
                            var updated = meal
                            updated.name = name.trimmed
                            updated.icon = icon
                            updated.share = share
                            onSave(updated)
                        }
                        .font(VelaFont.bodyM)
                        .foregroundStyle(NutritionPalette.accent)
                        .disabled(name.trimmed.isEmpty)
                        .opacity(name.trimmed.isEmpty ? 0.45 : 1)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    TextField("", text: $name, prompt: Text("Name der Mahlzeit").foregroundColor(NGColor.inkMuted))
                        .font(VelaFont.titleS)
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .background(NGColor.fill, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(Self.icons, id: \.self) { symbol in
                            Button {
                                icon = symbol
                                Feedback.ng(.veryLight)
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(icon == symbol ? meal.color : NGColor.inkSoft)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background((icon == symbol ? NGColor.fillStrong : NGColor.fillSoft), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                            }
                            .accessibilityLabel("Symbol \(symbol)")
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Anteil am Tagesziel")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(NGColor.ink)
                            Text("≈ \(PremiumFormat.num(kcalPerPercent * share)) kcal")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(NGColor.inkSoft)
                        }
                        Spacer()
                        Stepper("\(PremiumFormat.num(share)) %", value: $share, in: 5...60, step: 5)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(NGColor.ink)
                            .fixedSize()
                    }
                    .padding(16)
                    .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))

                    if canDelete {
                        Button(role: .destructive, action: onDelete) {
                            Text("Mahlzeit entfernen")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(NGColor.alertLight)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        Text("Einträge dieser Mahlzeit wandern in die letzte Mahlzeit.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(NGColor.inkMuted)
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
