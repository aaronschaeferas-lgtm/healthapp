import Foundation

/// Eine Zutat innerhalb eines Rezepts. Menge als Freitext (z.B. "200 g", "1 Bund", "2"), damit
/// beliebige Einheiten möglich sind, ohne ein eigenes Einheiten-Enum pflegen zu müssen.
struct RecipeIngredient: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var amount: String
}

/// Ein frei angelegtes Rezept/eine Mahlzeit mit Zutatenliste und optionaler Anleitung, verwaltet über
/// `BudgetStore.recipes`. Zutaten lassen sich gesammelt per
/// `BudgetStore.addRecipeIngredientsToShoppingList` auf die Einkaufsliste setzen.
struct Recipe: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var ingredients: [RecipeIngredient]
    var instructions: String
}
