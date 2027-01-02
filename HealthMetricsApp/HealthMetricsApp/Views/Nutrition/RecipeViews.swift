import SwiftUI

/// Teil 16 · Rezept erstellen/bearbeiten: Name, Portionen, Zutaten über dieselbe Suche bzw. denselben Scan.
/// Ergebnis: Werte pro Portion, im Tagebuch mit Koch-Symbol.
struct RecipeEditorView: View {
    @ObservedObject var store: NutritionStore
    /// Bestehendes Rezept (sonst neu).
    let recipeID: String?
    let onDone: () -> Void

    @State private var name = ""
    @State private var servings = 2.0
    @State private var ingredients: [RecipeIngredient] = []
    @State private var picking = false
    @State private var confirmDelete = false
    @State private var loaded = false

    private var draft: Recipe {
        Recipe(id: recipeID ?? "recipe:" + UUID().uuidString, name: name.trimmed, servings: servings, ingredients: ingredients)
    }

    private var canSave: Bool { !name.trimmed.isEmpty && !ingredients.isEmpty }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onDone)
                        Spacer()
                        Text(recipeID == nil ? "Neues Rezept" : "Rezept bearbeiten")
                            .font(AppPalette.font(18, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 14) {
                        TextField("", text: $name, prompt: Text("Name, z. B. Hähnchen-Reis-Bowl").foregroundColor(AppPalette.textMuted))
                            .font(AppPalette.font(18, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(height: 52)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        Stepper(value: $servings, in: 1...20, step: 1) {
                            HStack(spacing: 6) {
                                Text("Portionen")
                                    .font(AppPalette.font(15, .bold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text(NutritionFormat.amount(servings))
                                    .font(AppPalette.font(15, .heavy))
                                    .foregroundStyle(NutritionPalette.accent)
                                    .monospacedDigit()
                            }
                        }
                    }
                    .nutritionCard()

                    summaryCard

                    HStack {
                        PremiumLabel(text: "Zutaten")
                        Spacer()
                        if !ingredients.isEmpty {
                            Text("\(PremiumFormat.num(draft.totalGrams)) g gesamt")
                                .font(AppPalette.font(12.5))
                                .foregroundStyle(AppPalette.textMuted)
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(ingredients.enumerated()), id: \.element.id) { index, item in
                            if index > 0 { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 16) }
                            ingredientRow(item)
                        }
                        if !ingredients.isEmpty { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1) }
                        Button {
                            picking = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "plus").font(.system(size: 15, weight: .bold))
                                Text("Zutat hinzufügen").font(AppPalette.font(15.5, .bold))
                                Spacer()
                            }
                            .foregroundStyle(NutritionPalette.accent)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))

                    if recipeID != nil {
                        Button { confirmDelete = true } label: {
                            Text("Rezept löschen")
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.accentRed)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            Button(action: save) {
                Text("Rezept sichern")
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
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let recipeID, let recipe = store.recipe(recipeID) {
                name = recipe.name
                servings = recipe.servings
                ingredients = recipe.ingredients
            }
        }
        .sheet(isPresented: $picking) {
            IngredientPickerView(store: store) { ingredient in
                withAnimation(.premium(0.3)) { ingredients.append(ingredient) }
                picking = false
            } onCancel: {
                picking = false
            }
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Rezept löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                if let recipeID { store.deleteRecipe(recipeID) }
                onDone()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Bereits erfasste Einträge bleiben erhalten.")
        }
    }

    private var summaryCard: some View {
        let portion = draft.perPortion
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Pro Portion")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                Text("\(PremiumFormat.num(portion.kcal)) kcal")
                    .font(AppPalette.number(26, .bold))
                    .foregroundStyle(NutritionPalette.accent)
                    .monospacedDigit()
                    .rollingNumber(Int(portion.kcal))
            }
            HStack(spacing: 14) {
                macro("Protein", portion.protein, NutritionPalette.protein)
                macro("Kohlenhydr.", portion.carbs, NutritionPalette.carbs)
                macro("Fett", portion.fat, NutritionPalette.fat)
            }
        }
        .nutritionCard(padding: 18, tint: NutritionPalette.accent)
    }

    private func macro(_ title: String, _ grams: Double, _ color: Color) -> some View {
        (Text("\(NutritionFormat.grams(grams)) g").foregroundColor(color).bold()
         + Text(" \(title)").foregroundColor(AppPalette.textSecondary))
            .font(AppPalette.font(13.5))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private func ingredientRow(_ item: RecipeIngredient) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(item.amountText)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer(minLength: 8)
            Text("\(PremiumFormat.num(item.totals.kcal)) kcal")
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .monospacedDigit()
            Button {
                withAnimation(.premium(0.3)) { ingredients.removeAll { $0.id == item.id } }
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(width: 36, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name) entfernen")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .frame(minHeight: 60)
    }

    private func save() {
        guard canSave else { return }
        store.saveRecipe(draft)
        Feedback.play(.success)
        onDone()
    }
}

/// Zutat wählen: Suche (eigene, Grundnahrungsmittel, Open Food Facts) oder Barcode, dann die Menge.
struct IngredientPickerView: View {
    @ObservedObject var store: NutritionStore
    let onPick: (RecipeIngredient) -> Void
    let onCancel: () -> Void

    @State private var query = ""
    @State private var remote: [FoodItem] = []
    @State private var searching = false
    @State private var selected: FoodItem?
    @State private var amountText = ""
    @State private var unit = FoodUnit(name: "g", grams: 1)
    @State private var scanning = false
    @FocusState private var searchFocused: Bool
    @FocusState private var amountFocused: Bool

    var body: some View {
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button(selected == nil ? "Abbrechen" : "Zurück") {
                        if selected != nil { withAnimation(.premium(0.3)) { selected = nil } } else { onCancel() }
                    }
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    Spacer()
                    Text("Zutat")
                        .font(AppPalette.headline(17, .bold))
                        .pulseHeadline(17)
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button {
                        scanning = true
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(NutritionPalette.accent)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Barcode scannen")
                }
                .padding(.top, 12)

                if let selected {
                    amountStep(selected)
                } else {
                    searchStep
                }
            }
            .padding(.horizontal, 16)
        }
        .fullScreenCover(isPresented: $scanning) {
            BarcodeScanView(
                store: store, day: NutritionStore.dayKey(for: Date()), meal: 0,
                targets: NutritionGoals.shared.targets(on: NutritionStore.dayKey(for: Date())),
                onAdded: { _ in },
                onClose: { scanning = false },
                onPick: { food in
                    scanning = false
                    choose(food)
                }
            )
        }
        .task(id: query) { await searchRemote() }
    }

    // MARK: Suche

    private var searchStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(AppPalette.textSecondary)
                TextField("", text: $query, prompt: Text("Zutat suchen").foregroundColor(AppPalette.textMuted))
                    .font(AppPalette.font(16))
                    .foregroundStyle(AppPalette.textPrimary)
                    .focused($searchFocused)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

            ScrollView {
                LazyVStack(spacing: 0) {
                    let items = results
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, food in
                        if index > 0 { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1) }
                        Button { choose(food) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(food.name)
                                        .font(AppPalette.font(15.5, .bold))
                                        .foregroundStyle(AppPalette.textPrimary)
                                        .lineLimit(1)
                                    Text([food.brand ?? food.note, "\(PremiumFormat.num(food.kcal)) kcal / 100 \(food.baseUnit.name)"].compactMap { $0 }.joined(separator: " · "))
                                        .font(AppPalette.font(12.5))
                                        .foregroundStyle(AppPalette.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(AppPalette.textMuted)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if searching {
                        ProgressView().tint(AppPalette.textSecondary).padding(.top, 14)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear { searchFocused = true }
    }

    private var results: [FoodItem] {
        let text = query.trimmed
        guard !text.isEmpty else { return store.recentFoods(limit: 15).filter { $0.source != .recipe } }
        let local = store.searchLocal(text).filter { $0.source != .recipe }
        let ids = Set(local.map(\.id))
        return local + remote.filter { !ids.contains($0.id) }
    }

    private func searchRemote() async {
        let text = query.trimmed
        remote = []
        guard text.count >= 3 else { searching = false; return }
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        searching = true
        defer { if !Task.isCancelled { searching = false } }
        remote = (try? await OpenFoodFactsService.shared.search(text)) ?? []
    }

    // MARK: Menge

    private func choose(_ food: FoodItem) {
        let last = store.lastAmount(for: food)
        unit = last.unit
        amountText = NutritionFormat.amount(last.amount)
        withAnimation(.premium(0.3)) { selected = food }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { amountFocused = true }
    }

    private func amountStep(_ food: FoodItem) -> some View {
        let amount = Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let values = food.nutrients(grams: amount * unit.grams)
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                if let brand = food.brand { PremiumLabel(text: brand) }
                Text(food.name)
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            HStack(spacing: 10) {
                TextField("", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($amountFocused)
                    .font(AppPalette.number(28, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(width: 120, height: 58)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(food.allUnits) { option in
                            Button { unit = option } label: {
                                Text(option.name)
                                    .font(AppPalette.font(13.5, .bold))
                                    .foregroundStyle(unit == option ? AppPalette.bgApp : AppPalette.textPrimary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .background(unit == option ? NutritionPalette.accent : Color.white.opacity(0.07), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            Text("\(PremiumFormat.num(values.kcal)) kcal · P \(NutritionFormat.grams(values.protein)) · K \(NutritionFormat.grams(values.carbs)) · F \(NutritionFormat.grams(values.fat))")
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .monospacedDigit()
            Button {
                guard amount > 0 else { return }
                store.remember(food)
                onPick(RecipeIngredient(
                    foodId: food.id, name: food.name, amount: amount, unit: unit.name,
                    grams: amount * unit.grams, totals: values
                ))
            } label: {
                Text("Zutat übernehmen")
                    .font(AppPalette.font(16.5, .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(NutritionPalette.accent, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(amount <= 0)
            .opacity(amount > 0 ? 1 : 0.45)
            Spacer()
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }
}
