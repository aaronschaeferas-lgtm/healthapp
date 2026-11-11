import SwiftUI

/// Nachtgold · Gericht anlegen/bearbeiten (bundle.js `RecipeForm`): Name, Zutaten über dieselbe Suche bzw. denselben
/// Scan, Portionen und Werte je Portion; goldenes „Gericht sichern“.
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
        NGNutritionWindow {
            NGWindowHead(title: recipeID == nil ? "Gericht anlegen" : "Gericht bearbeiten", small: true, onBack: onDone)
            NGNutritionField(label: "Name", placeholder: "Zum Beispiel: Hähnchen-Reis-Bowl", text: $name)
            NGNutritionCard(title: "Zutaten",
                            detail: ingredients.isEmpty ? nil : "\(PremiumFormat.num(draft.totalGrams)) g gesamt") {
                VStack(spacing: 0) {
                    ForEach(Array(ingredients.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                        ingredientRow(item)
                    }
                    if !ingredients.isEmpty { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    NGNutritionLinkRow(title: "Zutat hinzufügen", icon: .plus) { picking = true }
                }
            }
            summaryCard
            if recipeID != nil {
                NGTextButton("Gericht löschen", role: .danger, icon: .trash) { confirmDelete = true }
                    .frame(maxWidth: .infinity)
            }
        } dock: {
            NGGoldButton(title: "Gericht sichern", action: save)
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.45)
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
        .confirmationDialog("Gericht löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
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
        let gramsPerPortion = servings > 0 ? draft.totalGrams / servings : 0
        return NGNutritionCard(title: "Je Portion") {
            NGOptionRow(label: "Portionen", sub: "So viele Teller ergibt das Rezept") {
                NGStepper(accessibilityName: "Portionen", canDecrement: servings > 1, canIncrement: servings < 20, compact: true,
                          onStep: { direction in
                              servings = max(1, min(20, servings + Double(direction)))
                              Feedback.ng(.veryLight)
                          }) {
                    Text(NutritionFormat.amount(servings))
                        .font(NGFont.fixed(16, weight: 600))
                        .foregroundStyle(NGColor.ink)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(PremiumFormat.num(portion.kcal))
                        .ngFont(.metricL)
                        .foregroundStyle(NGColor.ink)
                        .contentTransition(.numericText())
                    Text("kcal")
                        .font(NGFont.fixed(15, weight: 500))
                        .foregroundStyle(NGColor.inkMuted)
                }
                Text("je Portion · \(PremiumFormat.num(gramsPerPortion)) g")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            if !ingredients.isEmpty {
                NGMacroSplit(protein: portion.protein, carbs: portion.carbs, fat: portion.fat)
            }
        }
    }

    private func ingredientRow(_ item: RecipeIngredient) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(Font(NGFont.uiFont(size: 15, weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                Text(item.amountText + " · " + PremiumFormat.num(item.totals.kcal) + " kcal")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            Spacer(minLength: 8)
            Button {
                withAnimation(NGMotion.luxe(0.3)) { ingredients.removeAll { $0.id == item.id } }
                Feedback.ng(.veryLight)
            } label: {
                NGIcon(name: .close, size: 15, strokeWidth: 2.2)
                    .foregroundStyle(NGColor.inkSoft)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(NGColor.fillSoft))
                    .frame(width: 40, height: NGLayout.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.ngGlass)
            .accessibilityLabel("\(item.name) entfernen")
        }
        .padding(.vertical, 8)
    }

    private func save() {
        guard canSave else { return }
        store.saveRecipe(draft)
        Feedback.ng(.success)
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
            NGTrainingBackdrop(tone: .leaf)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button(selected == nil ? "Abbrechen" : "Zurück") {
                        if selected != nil { withAnimation(.premium(0.3)) { selected = nil } } else { onCancel() }
                    }
                    .font(VelaFont.bodyM)
                    .foregroundStyle(NGColor.inkSoft)
                    Spacer()
                    Text("Zutat")
                        .font(VelaFont.titleS)
                        .foregroundStyle(NGColor.ink)
                    Spacer()
                    Button {
                        scanning = true
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.title3.weight(.semibold))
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
                Image(systemName: "magnifyingglass").foregroundStyle(NGColor.inkSoft)
                TextField("", text: $query, prompt: Text("Zutat suchen").foregroundColor(NGColor.inkMuted))
                    .font(VelaFont.bodyM)
                    .foregroundStyle(NGColor.ink)
                    .focused($searchFocused)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .ngMaterial(radius: 16)

            ScrollView {
                LazyVStack(spacing: 0) {
                    let items = results
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, food in
                        if index > 0 { Rectangle().fill(NGColor.fill).frame(height: 1) }
                        Button { choose(food) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(food.name)
                                        .font(VelaFont.bodyM)
                                        .foregroundStyle(NGColor.ink)
                                        .lineLimit(1)
                                    Text([food.brand ?? food.note, "\(PremiumFormat.num(food.kcal)) kcal / 100 \(food.baseUnit.name)"].compactMap { $0 }.joined(separator: " · "))
                                        .font(VelaFont.labelRegular)
                                        .foregroundStyle(NGColor.inkSoft)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(NGColor.inkMuted)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if searching {
                        ProgressView().tint(NGColor.inkSoft).padding(.top, 14)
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
                    .font(VelaFont.titleM)
                    .foregroundStyle(NGColor.ink)
            }
            HStack(spacing: 10) {
                TextField("", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($amountFocused)
                    .font(VelaFont.titleM)
                    .foregroundStyle(NGColor.ink)
                    .multilineTextAlignment(.center)
                    .frame(width: 120, height: 58)
                    .ngMaterial(radius: 16)
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(food.allUnits) { option in
                            Button { unit = option } label: {
                                Text(option.name)
                                    .font(VelaFont.label)
                                    .foregroundStyle(unit == option ? NGColor.onGold : NGColor.ink)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .background(unit == option ? NGColor.leaf : NGColor.fill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            Text("\(PremiumFormat.num(values.kcal)) kcal · P \(NutritionFormat.grams(values.protein)) · K \(NutritionFormat.grams(values.carbs)) · F \(NutritionFormat.grams(values.fat))")
                .font(VelaFont.bodyM)
                .foregroundStyle(NGColor.inkSoft)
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
                    .font(VelaFont.titleS)
                    .foregroundStyle(NGColor.onGold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Capsule(style: .continuous).fill(NGColor.gold))
            }
            .buttonStyle(.ngCard)
            .disabled(amount <= 0)
            .opacity(amount > 0 ? 1 : 0.45)
            Spacer()
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }
}
