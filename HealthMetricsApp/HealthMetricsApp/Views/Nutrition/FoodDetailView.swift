import SwiftUI

/// Teil 16 · Lebensmittel-Detail (`3_lebensmittel.png`): Energieverteilung als Donut, Quelle, Menge mit
/// Einheit/±/Zahlenfeld/Schnellwahl (rechnet live), Mahlzeit, "So passt es in deinen Tag" und die
/// Nährwerttabelle nach EU-Kennzeichnung. Neu hinzufügen oder – für einen bestehenden Eintrag – speichern
/// bzw. löschen.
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

    var body: some View {
        ZStack(alignment: .bottom) {
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    energyCard
                    amountCard
                    mealPicker
                    fitCard
                    nutrientsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            actions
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

    // MARK: Kopf

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onBack)
            VStack(spacing: 3) {
                if let brand = food.brand, !brand.isEmpty {
                    PremiumLabel(text: brand, size: 10.5)
                }
                Text(food.name)
                    .font(AppPalette.font(18, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            NutritionHeaderButton(
                icon: store.isFavorite(food.id) ? "star.fill" : "star", label: "Favorit",
                tint: store.isFavorite(food.id) ? AppPalette.gold : AppPalette.textPrimary
            ) {
                store.toggleFavorite(food)
                Feedback.play(.tick)
            }
        }
        .padding(.top, 6)
    }

    // MARK: Energie

    private var energyCard: some View {
        let n = nutrients
        let parts = [(n.protein * 4, NutritionPalette.protein), (n.carbs * 4, NutritionPalette.carbs), (n.fat * 9, NutritionPalette.fat)]
        let total = max(parts.reduce(0) { $0 + $1.0 }, 0.0001)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 22) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.07), lineWidth: 14)
                    ForEach(0..<3, id: \.self) { index in
                        let start = parts.prefix(index).reduce(0) { $0 + $1.0 } / total
                        let end = start + parts[index].0 / total
                        Circle()
                            .trim(from: start + (end - start > 0.02 ? 0.006 : 0), to: max(start, end - (end - start > 0.02 ? 0.006 : 0)))
                            .stroke(parts[index].1, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                            .rotationEffect(.degrees(-90))
                    }
                    VStack(spacing: 0) {
                        Text(NutritionFormat.kcal(n.kcal))
                            .font(AppPalette.font(30, .light))
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.textPrimary)
                            .contentTransition(.numericText())
                        Text("kcal").font(AppPalette.font(12, .bold)).foregroundStyle(AppPalette.textSecondary)
                    }
                }
                .frame(width: 112, height: 112)
                .animation(.premium(0.3), value: grams)

                VStack(spacing: 10) {
                    legend("Protein", n.protein, parts[0].0 / total, NutritionPalette.protein)
                    legend("Kohlenh.", n.carbs, parts[1].0 / total, NutritionPalette.carbs)
                    legend("Fett", n.fat, parts[2].0 / total, NutritionPalette.fat)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: food.source == .ai ? "sparkle" : "checkmark.seal")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(food.source == .ai ? NutritionPalette.estimate : AppPalette.fillSuccess)
                Text(sourceText)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(food.source == .ai ? NutritionPalette.estimate : AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .nutritionCard()
    }

    private var sourceText: String {
        switch food.source {
        case .off: return (food.barcode.map { "Barcode \($0) · " } ?? "") + "Werte vom Hersteller (Open Food Facts)"
        case .base: return "Durchschnittswerte für \(food.name)\(food.note.map { ", \($0)" } ?? "")"
        case .ai: return "Schätzung von AyriAI · bitte prüfen"
        case .recipe: return "Eigenes Rezept · Werte pro Portion"
        case .custom: return "Eigenes Lebensmittel"
        case .quick: return "Schnell erfasst"
        }
    }

    private func legend(_ title: String, _ grams: Double, _ share: Double, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary)
            Spacer(minLength: 4)
            Text("\(NutritionFormat.grams(grams)) g")
                .font(AppPalette.font(14, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
            Text("\(Int((share * 100).rounded())) %")
                .font(AppPalette.font(12.5))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textMuted)
                .frame(width: 36, alignment: .trailing)
        }
    }

    // MARK: Menge

    private var step: Double { unit.isBase ? (amount < 20 ? 1 : 10) : (amount < 2 ? 0.5 : 1) }

    private var quickPicks: [Double] { unit.isBase ? [100, 150, 250, 500] : [0.5, 1, 2, 3] }

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Menge").font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(food.allUnits) { option in
                        let selected = option == unit
                        Button {
                            switchUnit(to: option)
                        } label: {
                            Text(option.name)
                                .font(AppPalette.font(14, .bold))
                                .foregroundStyle(selected ? NutritionPalette.accent : AppPalette.textSecondary)
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .background(selected ? NutritionPalette.accent.opacity(0.14) : Color.white.opacity(0.05), in: Capsule())
                                .overlay(Capsule().strokeBorder(selected ? NutritionPalette.accent.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
            }
            HStack {
                stepButton("minus") { amount = max(step, ((amount - step) / step).rounded() * step) }
                Spacer()
                Group {
                    if editingAmount {
                        TextField("", text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.center)
                            .focused($amountFocused)
                            .font(AppPalette.font(52, .light))
                            .frame(width: 150)
                            .onSubmit(commitAmount)
                            .onChange(of: amountFocused) { _, focused in if !focused { commitAmount() } }
                    } else {
                        Button {
                            amountText = NutritionFormat.amount(amount)
                            editingAmount = true
                            DispatchQueue.main.async { amountFocused = true }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(NutritionFormat.amount(amount))
                                    .font(AppPalette.font(52, .light))
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                                Text(unit.isBase ? unit.name : "×")
                                    .font(AppPalette.font(18, .bold))
                                    .foregroundStyle(AppPalette.textSecondary)
                            }
                            .foregroundStyle(AppPalette.textPrimary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Menge \(NutritionFormat.amount(amount)) \(unit.name), ändern")
                    }
                }
                .animation(.premium(0.25), value: amount)
                Spacer()
                stepButton("plus") { amount = ((amount + step) / step).rounded() * step }
            }
            if !unit.isBase {
                Text("= \(NutritionFormat.amount(grams)) \(food.isLiquid ? "ml" : "g")")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            HStack(spacing: 8) {
                ForEach(quickPicks, id: \.self) { value in
                    Button {
                        withAnimation(.premium(0.25)) { amount = value }
                        Feedback.play(.tick)
                    } label: {
                        Text(unit.isBase ? "\(Int(value)) \(unit.name)" : "\(NutritionFormat.amount(value))×")
                            .font(AppPalette.font(14, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(Color.white.opacity(amount == value ? 0.12 : 0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
        .nutritionCard()
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.premium(0.2)) { action() }
            Feedback.play(.tick)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 52, height: 52)
                .background(Color.white.opacity(0.06), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel(icon == "plus" ? "Mehr" : "Weniger")
    }

    private func switchUnit(to option: FoodUnit) {
        guard option != unit else { return }
        withAnimation(.premium(0.25)) {
            // Gleiche Menge in der neuen Einheit, gerundet auf sinnvolle Schritte.
            if option.isBase {
                amount = max(1, grams.rounded())
            } else {
                amount = max(0.5, ((grams / option.grams) * 2).rounded() / 2)
            }
            unit = option
        }
        Feedback.play(.tick)
    }

    private func commitAmount() {
        let value = Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? amount
        amount = max(unit.isBase ? 1 : 0.25, min(value, unit.isBase ? 5000 : 50))
        editingAmount = false
    }

    // MARK: Mahlzeit

    private var mealPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Mahlzeit", size: 10.5)
                Spacer()
                Text(dayText)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 6) {
                ForEach(store.meals) { option in
                    let selected = option.id == meal
                    Button {
                        withAnimation(.premium(0.25)) { meal = option.id }
                        Feedback.play(.tick)
                    } label: {
                        Text(option.name)
                            .font(AppPalette.font(13, .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(selected ? AppPalette.textPrimary : AppPalette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(Color.white.opacity(selected ? 0.12 : 0.05), in: Capsule())
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private var dayText: String {
        let todayKey = NutritionStore.dayKey(for: Date())
        let time = PremiumFormat.time(entry?.ts ?? Date())
        if day == todayKey { return "heute · \(time)" }
        if let date = CheckInDay.date(day) { return PremiumFormat.dayMonth(date) }
        return day
    }

    // MARK: So passt es in deinen Tag

    private var fitCard: some View {
        let others = NutritionTotals.sum(store.entries(on: day).filter { $0.id != entry?.id })
        let n = nutrients
        return VStack(alignment: .leading, spacing: 14) {
            Text("So passt es in deinen Tag").font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
            fitBar("Kalorien", before: others.kcal, add: n.kcal, target: targets.kcal, unit: "", color: NutritionPalette.accent)
            fitBar("Protein", before: others.protein, add: n.protein, target: targets.protein, unit: " g", color: NutritionPalette.protein)
        }
        .nutritionCard()
    }

    private func fitBar(_ title: String, before: Double, add: Double, target: Double, unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary)
                Spacer()
                (Text("\(PremiumFormat.num(before)) → ").foregroundColor(AppPalette.textSecondary)
                 + Text(PremiumFormat.num(before + add)).foregroundColor(AppPalette.textPrimary).bold()
                 + Text(" / \(PremiumFormat.num(target))\(unit)").foregroundColor(AppPalette.textSecondary))
                    .font(AppPalette.font(13.5))
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                let scale = max(target, before + add, 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(color.opacity(0.45))
                        .frame(width: width * CGFloat(min(1, (before + add) / scale)))
                    Capsule().fill(color)
                        .frame(width: width * CGFloat(min(1, before / scale)))
                }
            }
            .frame(height: 6)
            .animation(.premium(0.3), value: add)
        }
    }

    // MARK: Nährwerte

    private var nutrientsCard: some View {
        let n = nutrients
        let unitText = food.isLiquid ? "ml" : "g"
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Nährwerte").font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("für \(NutritionFormat.amount(grams)) \(unitText)").font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textMuted)
            }
            .padding(.bottom, 10)
            row("Energie", "\(PremiumFormat.num(n.kcal * 4.184)) kJ / \(PremiumFormat.num(n.kcal)) kcal", bold: true)
            row("Fett", "\(NutritionFormat.grams(n.fat)) g", bold: true)
            row("davon gesättigte Fettsäuren", food.satFat == nil ? "–" : "\(NutritionFormat.grams(n.satFat)) g", indent: true)
            row("Kohlenhydrate", "\(NutritionFormat.grams(n.carbs)) g", bold: true)
            row("davon Zucker", food.sugar == nil ? "–" : "\(NutritionFormat.grams(n.sugar)) g", indent: true)
            row("Ballaststoffe", food.fiber == nil ? "–" : "\(NutritionFormat.grams(n.fiber)) g", bold: true)
            row("Eiweiß", "\(NutritionFormat.grams(n.protein)) g", bold: true)
            row("Salz", food.salt == nil ? "–" : String(format: "%.2f g", n.salt).replacingOccurrences(of: ".", with: ","), bold: true)
            ForEach(food.micros ?? [], id: \.name) { micro in
                let value = micro.amount * grams / 100
                let percent = micro.reference.map { " · \(Int((value / $0 * 100).rounded())) %" } ?? ""
                row(micro.name, "\(NutritionFormat.amount(value)) \(micro.unit)\(percent)", bold: true)
            }
        }
        .nutritionCard()
    }

    private func row(_ title: String, _ value: String, bold: Bool = false, indent: Bool = false) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
            HStack {
                Text(title)
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(indent ? AppPalette.textSecondary : AppPalette.textPrimary)
                    .padding(.leading, indent ? 16 : 0)
                Spacer()
                Text(value)
                    .font(AppPalette.font(14.5, bold && !indent ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(indent ? AppPalette.textSecondary : AppPalette.textPrimary)
            }
            .frame(minHeight: 46)
        }
    }

    // MARK: Aktionen

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 8) {
            if let entry {
                HStack(spacing: 10) {
                    Button {
                        store.delete(entry.id)
                        Feedback.play(.tick)
                        onDone(false)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AppPalette.accentRed)
                            .frame(width: 58, height: 58)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .accessibilityLabel("Löschen")
                    primaryButton("Speichern · \(PremiumFormat.num(nutrients.kcal)) kcal") {
                        store.update(entry, food: food, amount: amount, unit: unit, meal: meal)
                        Feedback.play(.success)
                        onDone(false)
                    }
                }
            } else {
                primaryButton("Zu \(store.meal(meal).name) hinzufügen · \(PremiumFormat.num(nutrients.kcal)) kcal", icon: "plus") {
                    store.add(food: food, amount: amount, unit: unit, meal: meal, day: day)
                    Feedback.play(.success)
                    onDone(true)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func primaryButton(_ title: String, icon: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .bold)) }
                Text(title).font(AppPalette.font(16.5, .heavy)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(NutritionPalette.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: NutritionPalette.accent.opacity(0.35), radius: 18, y: 8)
        }
        .buttonStyle(PlayfulPressStyle())
    }
}
