import Foundation

/// Hält Monatsbudget, erfasste Ausgaben, Einkaufslisten, Kühlschrank-Inventar, Monatsbudget-Kategorien
/// und Rezepte für die "Budget & Einkauf"-Ansicht dauerhaft in UserDefaults (JSON) – alles
/// wochenunabhängig gespeichert, im Gegensatz zu `TodoStore` (Tages-Key) oder
/// `TrainingAvatarStore.completed` (Wochen-Key); nur die Ausgaben-Summe (`spent`) wird auf die
/// laufende Kalenderwoche gefiltert, siehe dort.
@MainActor
final class BudgetStore: ObservableObject {
    /// Eintrags-Quelle der Wahrheit: monatlich, weil so eingegeben (siehe `BudgetGaugeCard`) – die
    /// Gauge zeigt trotzdem den Wochenanteil (`weeklyBudget`).
    @Published private(set) var monthlyBudget: Double
    @Published private(set) var purchases: [PurchaseItem]
    @Published private(set) var lists: [ShoppingList]
    @Published private(set) var fridge: [FridgeItem]
    /// Frei angelegte Kategorien fürs "Monatsbudget" (siehe `MonthlyBudgetCard`) – reine Planungsgrößen,
    /// unabhängig von `purchases`.
    @Published private(set) var budgetCategories: [BudgetCategory]
    /// Rezepte/Mahlzeiten für die "Ernährung"-Karte (siehe `NutritionCard`).
    @Published private(set) var recipes: [Recipe]

    private let defaults: UserDefaults
    private static let budgetKey = "budget.monthly"
    private static let purchasesKey = "budget.purchases"
    private static let listsKey = "budget.lists"
    private static let fridgeKey = "budget.fridge"
    private static let categoriesKey = "budget.categories"
    private static let recipesKey = "budget.recipes"

    /// Durchschnittliche Wochen pro Monat (365,25 Tage ÷ 12 Monate ÷ 7 Tage) für die Umrechnung
    /// Monats- → Wochenbudget.
    private static let weeksPerMonth = 365.25 / 12 / 7

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.monthlyBudget = (defaults.object(forKey: Self.budgetKey) as? Double) ?? 650

        if let data = defaults.data(forKey: Self.purchasesKey),
           let decoded = try? JSONDecoder().decode([PurchaseItem].self, from: data) {
            self.purchases = decoded
        } else {
            self.purchases = []
        }
        if let data = defaults.data(forKey: Self.listsKey),
           let decoded = try? JSONDecoder().decode([ShoppingList].self, from: data) {
            self.lists = decoded
        } else {
            self.lists = []
        }
        if let data = defaults.data(forKey: Self.fridgeKey),
           let decoded = try? JSONDecoder().decode([FridgeItem].self, from: data) {
            self.fridge = decoded
        } else {
            self.fridge = []
        }
        if let data = defaults.data(forKey: Self.categoriesKey),
           let decoded = try? JSONDecoder().decode([BudgetCategory].self, from: data) {
            self.budgetCategories = decoded
        } else {
            self.budgetCategories = []
        }
        if let data = defaults.data(forKey: Self.recipesKey),
           let decoded = try? JSONDecoder().decode([Recipe].self, from: data) {
            self.recipes = decoded
        } else {
            self.recipes = []
        }
    }

    var weeklyBudget: Double { monthlyBudget / Self.weeksPerMonth }
    /// Rechnet einen Monatsbetrag aufs Wochenäquivalent um – gleiche Umrechnung wie `weeklyBudget`,
    /// hier für beliebige Beträge (z.B. eine einzelne Kategorie) nutzbar.
    func weeklyEquivalent(_ monthlyAmount: Double) -> Double { monthlyAmount / Self.weeksPerMonth }

    /// Nur Ausgaben aus der laufenden Kalenderwoche zählen zum Wochenbudget-Verbrauch – sonst würde
    /// die Gauge nie zurückgesetzt und immer weiter Richtung/über 100 % wandern.
    var spent: Double {
        let calendar = Calendar.current
        return purchases
            .filter {
                calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
                    && calendar.isDate($0.date, equalTo: Date(), toGranularity: .yearForWeekOfYear)
            }
            .reduce(0) { $0 + $1.price * Double($1.qty) }
    }
    var remaining: Double { weeklyBudget - spent }
    /// Bewusst ungeklammert (kann > 1 sein), damit "über Budget" von den übrigen Zonen unterschieden werden kann.
    var spentFraction: Double { weeklyBudget > 0 ? spent / weeklyBudget : 0 }

    func setMonthlyBudget(_ value: Double) {
        monthlyBudget = max(0, value)
        defaults.set(monthlyBudget, forKey: Self.budgetKey)
    }

    /// Löscht die Ausgaben der laufenden Kalenderwoche (Gauge/"Ausgegeben" springt zurück auf 0 €) –
    /// das Monatsbudget selbst bleibt unverändert, nur der Wochenverbrauch wird zurückgesetzt.
    func resetSpending() {
        let calendar = Calendar.current
        purchases.removeAll {
            calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
                && calendar.isDate($0.date, equalTo: Date(), toGranularity: .yearForWeekOfYear)
        }
        persistPurchases()
    }

    /// Übernimmt geprüfte Kassenzettel-Positionen: als Ausgaben fürs Budget UND als Bestand im Kühlschrank.
    func confirmReceipt(_ items: [PurchaseItem]) {
        guard !items.isEmpty else { return }
        purchases.append(contentsOf: items)
        persistPurchases()
        for item in items {
            mergeIntoFridge(name: item.name, qty: item.qty, status: .voll)
        }
        persistFridge()
    }

    // MARK: - Einkaufslisten

    func addList() {
        lists.append(ShoppingList(name: "Neue Liste", items: []))
        persistLists()
    }

    func renameList(_ list: ShoppingList, to name: String) {
        guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists[index].name = name
        persistLists()
    }

    func deleteList(_ list: ShoppingList) {
        lists.removeAll { $0.id == list.id }
        persistLists()
    }

    func addItem(to list: ShoppingList) {
        guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists[index].items.append(ShoppingListItem(name: "", qty: 1))
        persistLists()
    }

    func updateItem(_ item: ShoppingListItem, in list: ShoppingList, name: String? = nil, qty: Int? = nil) {
        guard let listIndex = lists.firstIndex(where: { $0.id == list.id }),
              let itemIndex = lists[listIndex].items.firstIndex(where: { $0.id == item.id }) else { return }
        if let name { lists[listIndex].items[itemIndex].name = name }
        if let qty { lists[listIndex].items[itemIndex].qty = qty }
        persistLists()
    }

    func removeItem(_ item: ShoppingListItem, from list: ShoppingList) {
        guard let listIndex = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists[listIndex].items.removeAll { $0.id == item.id }
        persistLists()
    }

    /// Artikel als "eingekauft" markieren: verschwindet von der Liste, landet im Kühlschrank.
    func markPurchased(_ item: ShoppingListItem, in list: ShoppingList) {
        guard let listIndex = lists.firstIndex(where: { $0.id == list.id }) else { return }
        lists[listIndex].items.removeAll { $0.id == item.id }
        persistLists()
        mergeIntoFridge(name: item.name.isEmpty ? "Artikel" : item.name, qty: max(1, item.qty), status: .voll)
        persistFridge()
    }

    // MARK: - Monatsbudget-Kategorien

    var totalAllocated: Double { budgetCategories.reduce(0) { $0 + $1.amount } }

    func addCategory(name: String = "Neue Kategorie", amount: Double = 0) {
        budgetCategories.append(BudgetCategory(name: name, amount: amount))
        persistCategories()
    }

    func updateCategory(_ category: BudgetCategory, name: String? = nil, amount: Double? = nil) {
        guard let index = budgetCategories.firstIndex(where: { $0.id == category.id }) else { return }
        if let name { budgetCategories[index].name = name }
        if let amount { budgetCategories[index].amount = amount }
        persistCategories()
    }

    func deleteCategory(_ category: BudgetCategory) {
        budgetCategories.removeAll { $0.id == category.id }
        persistCategories()
    }

    // MARK: - Rezepte

    func addRecipe(name: String = "Neues Rezept") {
        recipes.append(Recipe(name: name, ingredients: [], instructions: ""))
        persistRecipes()
    }

    func updateRecipe(_ recipe: Recipe, name: String? = nil, instructions: String? = nil) {
        guard let index = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        if let name { recipes[index].name = name }
        if let instructions { recipes[index].instructions = instructions }
        persistRecipes()
    }

    func deleteRecipe(_ recipe: Recipe) {
        recipes.removeAll { $0.id == recipe.id }
        persistRecipes()
    }

    func addIngredient(to recipe: Recipe) {
        guard let index = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        recipes[index].ingredients.append(RecipeIngredient(name: "", amount: ""))
        persistRecipes()
    }

    func updateIngredient(_ ingredient: RecipeIngredient, in recipe: Recipe, name: String? = nil, amount: String? = nil) {
        guard let recipeIndex = recipes.firstIndex(where: { $0.id == recipe.id }),
              let ingredientIndex = recipes[recipeIndex].ingredients.firstIndex(where: { $0.id == ingredient.id }) else { return }
        if let name { recipes[recipeIndex].ingredients[ingredientIndex].name = name }
        if let amount { recipes[recipeIndex].ingredients[ingredientIndex].amount = amount }
        persistRecipes()
    }

    func removeIngredient(_ ingredient: RecipeIngredient, from recipe: Recipe) {
        guard let recipeIndex = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        recipes[recipeIndex].ingredients.removeAll { $0.id == ingredient.id }
        persistRecipes()
    }

    /// Setzt alle Zutaten eines Rezepts als neue Positionen auf die Einkaufsliste – auf die erste
    /// vorhandene Liste, sonst wird (benannt nach dem Rezept) eine neue angelegt. Gleiches Verhalten
    /// wie `requeueFridgeItem` weiter unten. Menge/Einheit landen als Freitext im Artikelnamen, da
    /// `ShoppingListItem.qty` nur eine reine Stückzahl kennt.
    func addRecipeIngredientsToShoppingList(_ recipe: Recipe) {
        guard !recipe.ingredients.isEmpty else { return }
        let newItems = recipe.ingredients.map { ingredient -> ShoppingListItem in
            let amount = ingredient.amount.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = amount.isEmpty ? ingredient.name : "\(ingredient.name) (\(amount))"
            return ShoppingListItem(name: name, qty: 1)
        }
        if lists.isEmpty {
            lists.append(ShoppingList(name: recipe.name, items: newItems))
        } else {
            lists[0].items.append(contentsOf: newItems)
        }
        persistLists()
    }

    // MARK: - Kühlschrank

    func setFridgeStatus(_ item: FridgeItem, to status: FridgeStatus) {
        guard let index = fridge.firstIndex(where: { $0.id == item.id }) else { return }
        fridge[index].status = status
        persistFridge()
    }

    func deleteFridgeItem(_ item: FridgeItem) {
        fridge.removeAll { $0.id == item.id }
        persistFridge()
    }

    /// Leeren Artikel zurück auf eine Einkaufsliste setzen (erste vorhandene, sonst neue "Nachschub"-Liste).
    func requeueFridgeItem(_ item: FridgeItem) {
        if lists.isEmpty {
            lists.append(ShoppingList(name: "Nachschub", items: [ShoppingListItem(name: item.name, qty: max(1, item.qty))]))
        } else {
            lists[0].items.append(ShoppingListItem(name: item.name, qty: max(1, item.qty)))
        }
        persistLists()
        fridge.removeAll { $0.id == item.id }
        persistFridge()
    }

    // MARK: - Sync (siehe CloudSyncService)

    /// Ersetzt den lokalen Stand einer Sammlung durch das Ergebnis eines 3-Wege-Merges mit dem
    /// Haushalts-Sync. Nutzt dieselbe Persistierung wie die übrigen Mutationsmethoden.
    func applyMergedPurchases(_ merged: [PurchaseItem]) {
        purchases = merged
        persistPurchases()
    }
    func applyMergedLists(_ merged: [ShoppingList]) {
        lists = merged
        persistLists()
    }
    func applyMergedFridge(_ merged: [FridgeItem]) {
        fridge = merged
        persistFridge()
    }
    func applyMergedCategories(_ merged: [BudgetCategory]) {
        budgetCategories = merged
        persistCategories()
    }
    func applyMergedRecipes(_ merged: [Recipe]) {
        recipes = merged
        persistRecipes()
    }

    private func mergeIntoFridge(name: String, qty: Int, status: FridgeStatus) {
        if let index = fridge.firstIndex(where: { $0.name == name }) {
            fridge[index].qty += qty
            fridge[index].status = status
        } else {
            fridge.append(FridgeItem(name: name, qty: qty, status: status))
        }
    }

    private func persistPurchases() {
        if let encoded = try? JSONEncoder().encode(purchases) { defaults.set(encoded, forKey: Self.purchasesKey) }
    }
    private func persistLists() {
        if let encoded = try? JSONEncoder().encode(lists) { defaults.set(encoded, forKey: Self.listsKey) }
    }
    private func persistFridge() {
        if let encoded = try? JSONEncoder().encode(fridge) { defaults.set(encoded, forKey: Self.fridgeKey) }
    }
    private func persistCategories() {
        if let encoded = try? JSONEncoder().encode(budgetCategories) { defaults.set(encoded, forKey: Self.categoriesKey) }
    }
    private func persistRecipes() {
        if let encoded = try? JSONEncoder().encode(recipes) { defaults.set(encoded, forKey: Self.recipesKey) }
    }
}
