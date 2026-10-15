import SwiftUI

/// Teil 16 · Eigenes Produkt anlegen (unbekannter Barcode oder nicht gefunden): Name, Marke, Nährwerte je
/// 100 g, Portionsgröße. Kommt die Vorlage aus einer fotografierten Nährwerttabelle, sind die Felder schon
/// ausgefüllt und nur noch zu prüfen.
struct CustomFoodView: View {
    struct Draft: Identifiable {
        var id = UUID()
        var barcode: String?
        var reading: NutritionLabelReading?
        var name = ""
    }

    let draft: Draft
    let onSave: (FoodItem) -> Void
    let onCancel: () -> Void

    @State private var name = ""
    @State private var brand = ""
    @State private var kcal = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var sugar = ""
    @State private var fat = ""
    @State private var satFat = ""
    @State private var fiber = ""
    @State private var salt = ""
    @State private var serving = ""
    @State private var isLiquid = false
    @State private var loaded = false

    private func value(_ text: String) -> Double? {
        Double(text.trimmed.replacingOccurrences(of: ",", with: "."))
    }

    private var canSave: Bool { !name.trimmed.isEmpty && (value(kcal) ?? -1) >= 0 }
    private var per: String { isLiquid ? "100 ml" : "100 g" }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        NutritionHeaderButton(icon: "xmark", label: "Abbrechen", action: onCancel)
                        Spacer()
                        VStack(spacing: 2) {
                            if let barcode = draft.barcode {
                                PremiumLabel(text: barcode, size: 10.5)
                            }
                            Text("Produkt anlegen")
                                .font(AppPalette.headline(18, .bold))
                                .pulseHeadline(18)
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.top, 6)

                    if draft.reading != nil {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "sparkles").foregroundStyle(NutritionPalette.estimate)
                            Text("Von AyriAI aus der Nährwerttabelle gelesen – bitte kurz prüfen.")
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(AppPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .nutritionCard(padding: 14, tint: NutritionPalette.estimate)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        field("Name", text: $name, keyboard: .default)
                        field("Marke (optional)", text: $brand, keyboard: .default)
                        Toggle(isOn: $isLiquid) {
                            Text("Getränk (Angaben je 100 ml)")
                                .font(AppPalette.font(14.5, .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        .tint(NutritionPalette.accent)
                    }
                    .nutritionCard()

                    VStack(alignment: .leading, spacing: 12) {
                        PremiumLabel(text: "Nährwerte je \(per)")
                        field("Energie (kcal)", text: $kcal, keyboard: .decimalPad)
                        HStack(spacing: 8) {
                            field("Fett g", text: $fat, keyboard: .decimalPad)
                            field("davon gesättigt", text: $satFat, keyboard: .decimalPad)
                        }
                        HStack(spacing: 8) {
                            field("Kohlenhydrate g", text: $carbs, keyboard: .decimalPad)
                            field("davon Zucker", text: $sugar, keyboard: .decimalPad)
                        }
                        HStack(spacing: 8) {
                            field("Eiweiß g", text: $protein, keyboard: .decimalPad)
                            field("Ballaststoffe g", text: $fiber, keyboard: .decimalPad)
                        }
                        HStack(spacing: 8) {
                            field("Salz g", text: $salt, keyboard: .decimalPad)
                            field(isLiquid ? "Portion ml" : "Portion g", text: $serving, keyboard: .decimalPad)
                        }
                    }
                    .nutritionCard()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            Button(action: save) {
                Text("Speichern")
                    .font(AppPalette.font(16.5, .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(NutritionPalette.accent, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(!canSave)
            .opacity(canSave ? 1 : 0.45)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        name = draft.name
        guard let reading = draft.reading else { return }
        func text(_ value: Double?) -> String { value.map { NutritionFormat.amount($0) } ?? "" }
        name = reading.name ?? draft.name
        brand = reading.brand ?? ""
        kcal = text(reading.kcal)
        protein = text(reading.protein)
        carbs = text(reading.carbs)
        sugar = text(reading.sugar)
        fat = text(reading.fat)
        satFat = text(reading.satFat)
        fiber = text(reading.fiber)
        salt = text(reading.salt)
        serving = text(reading.serving)
        isLiquid = reading.isLiquid
    }

    private func field(_ title: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            TextField("", text: text)
                .keyboardType(keyboard)
                .font(AppPalette.font(17, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 46)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        }
    }

    private func save() {
        guard canSave, let energy = value(kcal) else { return }
        var units: [FoodUnit] = []
        let unitName = isLiquid ? "ml" : "g"
        if let portion = value(serving), portion > 0 {
            units.append(FoodUnit(name: "Portion (\(NutritionFormat.amount(portion)) \(unitName))", grams: portion))
        }
        if let package = draft.reading?.package, package > 0, package != units.first?.grams {
            units.append(FoodUnit(name: "Packung (\(NutritionFormat.amount(package)) \(unitName))", grams: package))
        }
        let id = "custom:" + (draft.barcode ?? UUID().uuidString)
        let food = FoodItem(
            id: id, name: name.trimmed, brand: brand.trimmed.isEmpty ? nil : brand.trimmed, source: .custom,
            kcal: energy, protein: value(protein) ?? 0, carbs: value(carbs) ?? 0, fat: value(fat) ?? 0,
            fiber: value(fiber), sugar: value(sugar), satFat: value(satFat), salt: value(salt),
            units: units, isLiquid: isLiquid, barcode: draft.barcode
        )
        Feedback.play(.success)
        onSave(food)
    }
}
