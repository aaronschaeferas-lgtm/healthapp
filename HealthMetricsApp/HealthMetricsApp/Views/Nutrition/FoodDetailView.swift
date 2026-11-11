import SwiftUI

/// Nachtgold · Portion (bundle.js `FoodDetail`): Kopf mit Name und Favorit, Kalorien groß mit Menge und dem, was danach
/// frei ist, Einheit (Gramm, Becher, Stück …) und Menge mit Halten, Makro-Anteile, „Nährwerte je 100 g“ aufklappbar mit
/// Quelle. Neu: goldenes „Zu Abendessen hinzufügen“. Bestehender Eintrag: Mahlzeit wählbar, „Entfernen“ und „Sichern“.
struct FoodDetailView: View {
    @ObservedObject var store: NutritionStore
    let food: FoodItem
    let day: String
    let targets: NutritionTargets
    /// Bestehender Eintrag (Bearbeiten).
    var entry: FoodEntry? = nil
    let initialMeal: Int
    /// Fertig (hinzugefügt, gespeichert oder gelöscht) – `true`, wenn etwas hinzugefügt wurde.
    let onDone: (_ added: Bool) -> Void
    let onBack: () -> Void

    @State private var amount: Double = 100
    @State private var unit = FoodUnit(name: "g", grams: 1)
    @State private var meal = 0
    @State private var loaded = false
    @State private var editingAmount = false
    @State private var amountText = ""
    @FocusState private var amountFocused: Bool

    private var grams: Double { amount * unit.grams }
    private var nutrients: NutritionTotals { food.nutrients(grams: grams) }
    private var isRecipe: Bool { food.source == .recipe }

    var body: some View {
        ZStack(alignment: .bottom) {
            NGTrainingBackdrop(tone: .leaf)
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    NGWindowHead(kicker: food.brand, title: food.name, small: true, onBack: onBack) {
                        NGGlassButton(label: store.isFavorite(food.id) ? "Aus Favoriten entfernen" : "Zu Favoriten",
                                      icon: store.isFavorite(food.id) ? .starFill : .star, size: 44) {
                            store.toggleFavorite(food)
                            Feedback.ng(.veryLight)
                        }
                    }
                    hero
                    portionCard
                    NGNutritionCard(title: "Makros") {
                        NGMacroSplit(protein: nutrients.protein, carbs: nutrients.carbs, fat: nutrients.fat)
                    }
                    per100Card
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.l)
                .padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            dock
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        meal = entry?.meal ?? initialMeal
        if let entry, let match = food.allUnits.first(where: { $0.name == entry.unit }) {
            amount = entry.amount
            unit = match
        } else {
            let last = store.lastAmount(for: food)
            amount = last.amount
            unit = last.unit
        }
    }

    // MARK: Kopfzahl

    private var amountText100: String {
        if unit.isBase { return NutritionFormat.amount(amount) + " " + unit.name }
        return NutritionFormat.amount(amount) + " " + unit.name + " · " + NutritionFormat.amount(grams) + (food.isLiquid ? " ml" : " g")
    }

    private var hero: some View {
        let others = NutritionTotals.sum(store.entries(on: day).filter { $0.id != entry?.id })
        let left = targets.kcal - others.kcal - nutrients.kcal
        var lead = amountText100
        if targets.kcal > 0 {
            lead += left >= 0 ? " · danach \(PremiumFormat.num(left)) kcal frei" : " · danach \(PremiumFormat.num(-left)) kcal über dem Ziel"
        }
        return NGNutritionHero(value: PremiumFormat.num(nutrients.kcal), unit: "kcal", lead: lead, style: .numeralL)
            .animation(NGMotion.luxe(0.5), value: grams)
    }

    // MARK: Portion

    private var minimum: Double { unit.isBase ? 5 : 0.5 }

    private func step(_ direction: Int) {
        let size: Double
        if unit.isBase {
            size = amount >= 100 ? 10 : 5
        } else {
            size = 0.5
        }
        let next = ((amount + Double(direction) * size) / size).rounded() * size
        withAnimation(NGMotion.luxe(0.3)) { amount = max(minimum, min(next, unit.isBase ? 5000 : 50)) }
        Feedback.ng(.veryLight)
    }

    private func unitLabel(_ option: FoodUnit) -> String {
        if option.isBase { return option.name == "ml" ? "Milliliter" : "Gramm" }
        return option.name + " · " + NutritionFormat.amount(option.grams) + (food.isLiquid ? " ml" : " g")
    }

    private var portionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if food.allUnits.count > 1 {
                NGChipRow(options: food.allUnits.map { (value: $0, label: unitLabel($0), icon: NGIconName?.none) },
                          isOn: { $0 == unit }, wrap: true) { option in
                    switchUnit(to: option)
                }
            }
            NGOptionRow(label: isRecipe ? "Portionen" : "Menge") {
                NGStepper(accessibilityName: "Menge", canDecrement: amount > minimum, compact: true, onStep: step) {
                    amountLabel
                }
            }
            if entry != nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mahlzeit")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    NGSegmented(options: store.meals.map { (value: $0.id, label: FoodCaptureView.shortName($0.name)) },
                                selection: $meal, small: true, accessibilityLabel: "Mahlzeit")
                }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    /// Menge; Tippen öffnet ein Zahlenfeld.
    @ViewBuilder
    private var amountLabel: some View {
        if editingAmount {
            TextField("", text: $amountText)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .focused($amountFocused)
                .font(NGFont.fixed(17, weight: 600))
                .foregroundStyle(NGColor.ink)
                .frame(width: 80)
                .onSubmit(commitAmount)
                .onChange(of: amountFocused) { _, focused in if !focused { commitAmount() } }
        } else {
            Button {
                amountText = NutritionFormat.amount(amount)
                editingAmount = true
                DispatchQueue.main.async { amountFocused = true }
            } label: {
                Text(unit.isBase ? NutritionFormat.amount(amount) + " " + unit.name : NutritionFormat.amount(amount))
                    .font(NGFont.fixed(17, weight: 600))
                    .foregroundStyle(NGColor.ink)
                    .contentTransition(.numericText())
                    .frame(minWidth: 64, minHeight: NGLayout.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Menge \(NutritionFormat.amount(amount)) \(unit.name), eintippen")
        }
    }

    private func switchUnit(to option: FoodUnit) {
        guard option != unit else { return }
        withAnimation(NGMotion.luxe(0.3)) {
            // Gleiche Menge in der neuen Einheit, gerundet auf sinnvolle Schritte.
            if option.isBase {
                amount = max(5, (grams / 5).rounded() * 5)
            } else {
                amount = max(0.5, ((grams / option.grams) * 2).rounded() / 2)
            }
            unit = option
        }
        Feedback.ng(.veryLight)
    }

    private func commitAmount() {
        let value = Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? amount
        amount = max(unit.isBase ? 1 : 0.25, min(value, unit.isBase ? 5000 : 50))
        editingAmount = false
    }

    // MARK: Nährwerte je 100 g

    private var sourceText: String {
        switch food.source {
        case .off: return (food.barcode.map { "Barcode \($0) · " } ?? "") + "Werte vom Hersteller (Open Food Facts), nicht geprüft"
        case .base: return "Durchschnittswerte für \(food.name)\(food.note.map { ", \($0)" } ?? ""), geprüft"
        case .ai: return "Schätzung von AyriAI · bitte prüfen"
        case .recipe: return "Eigenes Gericht"
        case .custom: return "Eigenes Lebensmittel"
        case .quick: return "Schnell erfasst"
        }
    }

    private var per100Card: some View {
        let base = food.isLiquid ? "100 ml" : "100 g"
        var rows: [(label: String, value: String, sub: Bool)] = [
            (label: "Energie", value: PremiumFormat.num(food.kcal) + " kcal", sub: false),
            (label: "Eiweiß", value: Self.grams(food.protein), sub: false),
            (label: "Kohlenhydrate", value: Self.grams(food.carbs), sub: false),
            (label: "davon Zucker", value: food.sugar.map { Self.grams($0) } ?? "–", sub: true),
            (label: "Fett", value: Self.grams(food.fat), sub: false),
            (label: "davon gesättigt", value: food.satFat.map { Self.grams($0) } ?? "–", sub: true),
            (label: "Ballaststoffe", value: food.fiber.map { Self.grams($0) } ?? "–", sub: false),
            (label: "Salz", value: food.salt.map { VelaFormat.decimal($0, 2) + " g" } ?? "–", sub: false)
        ]
        for micro in food.micros ?? [] {
            let percent = micro.reference.map { " · \(Int((micro.amount / $0 * 100).rounded())) %" } ?? ""
            rows.append((label: micro.name, value: NutritionFormat.amount(micro.amount) + " " + micro.unit + percent, sub: false))
        }
        let list = rows
        return NGDisclosure("Nährwerte je \(base)") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.offset) { item in
                    HStack {
                        Text(item.element.label)
                            .foregroundStyle(item.element.sub ? NGColor.inkMuted : NGColor.inkSoft)
                            .padding(.leading, item.element.sub ? 14 : 0)
                        Spacer()
                        Text(item.element.value)
                            .monospacedDigit()
                            .foregroundStyle(NGColor.ink)
                    }
                    .ngFont(.body)
                    .padding(.vertical, 8)
                    .overlay(alignment: .top) {
                        if item.offset > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(sourceText)
                    .ngFont(.meta)
                    .foregroundStyle(food.source == .ai ? NGColor.copperLight : NGColor.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            .padding(.top, 6)
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 6)
        .ngMaterial()
    }

    private static func grams(_ value: Double) -> String {
        NutritionFormat.grams(value) + " g"
    }

    // MARK: Aktionen

    private var dock: some View {
        Group {
            if let entry {
                HStack(spacing: NGSpace.s) {
                    NGTextButton("Entfernen", role: .danger, icon: .trash) {
                        _ = store.delete(entry.id)
                        Feedback.ng(.snap)
                        onDone(false)
                    }
                    NGGoldButton(title: "Sichern") {
                        store.update(entry, food: food, amount: amount, unit: unit, meal: meal)
                        Feedback.ng(.success)
                        onDone(false)
                    }
                }
            } else {
                NGGoldButton(title: "Zu \(store.meal(meal).name) hinzufügen", icon: .plus) {
                    _ = store.add(food: food, amount: amount, unit: unit, meal: meal, day: day)
                    Feedback.ng(.snap)
                    onDone(true)
                }
            }
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, 28)
        .padding(.bottom, NGSpace.s)
        .background(
            LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.92), NGColor.ground],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}
