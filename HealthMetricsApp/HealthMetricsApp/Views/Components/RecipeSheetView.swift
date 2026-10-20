import SwiftUI

/// Bottom-Sheet zum Bearbeiten eines Rezepts: Name, Zutatenliste (je Name + Mengen-Freitext, z.B.
/// "200 g") und optionale Anleitung. Änderungen landen sofort in `BudgetStore` (kein eigener
/// Speichern-Schritt), analog zu den Freitext-Feldern in `ShoppingListsCard`/`FridgeCard`. Liest live
/// über `recipeID` aus dem Store statt eine eigene Kopie zu halten, damit externe Änderungen (z.B.
/// Household-Sync) sofort sichtbar sind – gleiches Prinzip wie die Trainingsansichten mit `store`.
struct RecipeSheetView: View {
    @ObservedObject var store: BudgetStore
    let recipeID: UUID

    @Environment(\.dismiss) private var dismiss

    private var recipe: Recipe? {
        store.recipes.first(where: { $0.id == recipeID })
    }

    var body: some View {
        VStack(spacing: 0) {
            if let recipe {
                header(for: recipe)
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        ingredientsSection(for: recipe)
                        instructionsSection(for: recipe)
                    }
                    .padding(20)
                }

                // Feste Aktionsleiste statt im Scroll-Inhalt: "Rezept bestätigen" ist die einfache
                // Bestätigung/schließen (die Änderungen selbst sind längst gespeichert), "Zutaten auf
                // Einkaufsliste setzen" bleibt eine eigene, unabhängige Aktion – beide sollen immer
                // sichtbar sein, ohne erst runterscrollen zu müssen.
                VStack(spacing: 10) {
                    Button {
                        // Ein Sheet, das mit noch fokussiertem Textfeld geschlossen wird, lässt die
                        // Tastatur sonst hängen (iOS resignt den First Responder nicht automatisch vor
                        // der Dismiss-Animation) – deshalb hier explizit zuerst schließen.
                        KeyboardDismiss.now()
                        dismiss()
                    } label: {
                        Text("Rezept bestätigen")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.bgSurface)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(VelaColor.dataBaseline, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(VelaPlainPressStyle())

                    Button {
                        KeyboardDismiss.now()
                        store.addRecipeIngredientsToShoppingList(recipe)
                    } label: {
                        Text("🛒 Zutaten auf Einkaufsliste setzen")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.bgSurface)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(VelaColor.actionPrimary, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(VelaPlainPressStyle())
                    .disabled(recipe.ingredients.isEmpty)
                }
                .padding(20)
            }
        }
        .background(VelaColor.bgBase)
        // Eigene, einmalige Toolbar für dieses Sheet (Sheets laufen in SwiftUI als eigener
        // Präsentationskontext, die zentrale Toolbar aus DashboardView reicht hier nicht hinein) –
        // v.a. für die mehrzeilige Anleitung, aus der sich die Tastatur sonst gar nicht schließen lässt.
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { KeyboardDismiss.now() }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }

    private func header(for recipe: Recipe) -> some View {
        HStack {
            TextField("Rezeptname", text: Binding(
                get: { recipe.name },
                set: { store.updateRecipe(recipe, name: $0) }
            ))
            .font(VelaFont.titleS)
            .foregroundStyle(VelaColor.textPrimary)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textTertiary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Schließen")
        }
        .padding(20)
    }

    private func ingredientsSection(for recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ZUTATEN")
                .font(VelaFont.caption)
                .tracking(0.3)
                .foregroundStyle(VelaColor.textTertiary)

            if recipe.ingredients.isEmpty {
                Text("Noch keine Zutaten hinzugefügt.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            } else {
                VStack(spacing: 8) {
                    ForEach(recipe.ingredients) { ingredient in
                        HStack(spacing: 8) {
                            TextField("Zutat", text: Binding(
                                get: { ingredient.name },
                                set: { store.updateIngredient(ingredient, in: recipe, name: $0) }
                            ))
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                            TextField("Menge", text: Binding(
                                get: { ingredient.amount },
                                set: { store.updateIngredient(ingredient, in: recipe, amount: $0) }
                            ))
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .frame(width: 84)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                            Button {
                                withAnimation(.playful) {
                                    store.removeIngredient(ingredient, from: recipe)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(VelaFont.caption)
                                    .foregroundStyle(VelaColor.textTertiary)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Zutat entfernen")
                            .buttonStyle(VelaPlainPressStyle())
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }

            Button {
                withAnimation(.playful) {
                    store.addIngredient(to: recipe)
                }
            } label: {
                Text("+ Zutat")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.accentRecovery)
            }
            .buttonStyle(VelaPlainPressStyle())
        }
    }

    private func instructionsSection(for recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ANLEITUNG (OPTIONAL)")
                .font(VelaFont.caption)
                .tracking(0.3)
                .foregroundStyle(VelaColor.textTertiary)

            TextEditor(text: Binding(
                get: { recipe.instructions },
                set: { store.updateRecipe(recipe, instructions: $0) }
            ))
            .font(VelaFont.labelRegular)
            .foregroundStyle(VelaColor.textPrimary)
            .frame(minHeight: 120)
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))
        }
    }
}

#Preview {
    let store = BudgetStore()
    store.addRecipe(name: "Pasta Bolognese")
    return RecipeSheetView(store: store, recipeID: store.recipes.last!.id)
}
