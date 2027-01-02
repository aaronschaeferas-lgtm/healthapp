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
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.ink, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(PlayfulPressStyle())

                    Button {
                        KeyboardDismiss.now()
                        store.addRecipeIngredientsToShoppingList(recipe)
                    } label: {
                        Text("🛒 Zutaten auf Einkaufsliste setzen")
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .disabled(recipe.ingredients.isEmpty)
                }
                .padding(20)
            }
        }
        .background(AppPalette.bgApp)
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
            .font(AppPalette.display(18, weight: .bold))
            .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(AppPalette.display(16, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .padding(20)
    }

    private func ingredientsSection(for recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ZUTATEN")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            if recipe.ingredients.isEmpty {
                Text("Noch keine Zutaten hinzugefügt.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(recipe.ingredients) { ingredient in
                        HStack(spacing: 8) {
                            TextField("Zutat", text: Binding(
                                get: { ingredient.name },
                                set: { store.updateIngredient(ingredient, in: recipe, name: $0) }
                            ))
                            .font(AppPalette.body(13.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                            TextField("Menge", text: Binding(
                                get: { ingredient.amount },
                                set: { store.updateIngredient(ingredient, in: recipe, amount: $0) }
                            ))
                            .font(AppPalette.body(13.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .multilineTextAlignment(.center)
                            .frame(width: 84)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                            Button {
                                withAnimation(.playful) {
                                    store.removeIngredient(ingredient, from: recipe)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(AppPalette.body(11, weight: .semibold))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            .buttonStyle(PlayfulPressStyle())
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
                    .font(AppPalette.body(12.5, weight: .semibold))
                    .foregroundStyle(AppPalette.accentBlue)
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    private func instructionsSection(for recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ANLEITUNG (OPTIONAL)")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            TextEditor(text: Binding(
                get: { recipe.instructions },
                set: { store.updateRecipe(recipe, instructions: $0) }
            ))
            .font(AppPalette.body(13.5))
            .foregroundStyle(AppPalette.textPrimary)
            .frame(minHeight: 120)
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
        }
    }
}

#Preview {
    let store = BudgetStore()
    store.addRecipe(name: "Pasta Bolognese")
    return RecipeSheetView(store: store, recipeID: store.recipes.last!.id)
}
