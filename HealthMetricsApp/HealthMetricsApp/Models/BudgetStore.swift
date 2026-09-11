import Foundation

/// Hält Wochenbudget, erfasste Ausgaben, Einkaufslisten und Kühlschrank-Inventar für die
/// "Budget & Einkauf"-Ansicht dauerhaft in UserDefaults (JSON) – wochenunabhängig, im Gegensatz zu
/// `TodoStore` (Tages-Key) oder `TrainingAvatarStore.completed` (Wochen-Key).
@MainActor
final class BudgetStore: ObservableObject {
    @Published private(set) var weeklyBudget: Double
    @Published private(set) var purchases: [PurchaseItem]
    @Published private(set) var lists: [ShoppingList]
    @Published private(set) var fridge: [FridgeItem]

    private let defaults: UserDefaults
    private static let budgetKey = "budget.weekly"
    private static let purchasesKey = "budget.purchases"
    private static let listsKey = "budget.lists"
    private static let fridgeKey = "budget.fridge"

    /// Beispielartikel für den simulierten Kassenzettel-Scan (siehe `simulatedScan`) – es gibt keine
    /// echte Texterkennung, ein Foto dient nur als Auslöser, analog zum Mockup.
    private static let receiptPool: [(name: String, price: Double)] = [
        ("Vollmilch 1L", 1.19), ("Hafermilch 1L", 1.79), ("Bananen 1kg", 1.99), ("Hühnerbrust 500g", 4.49),
        ("Reis 1kg", 2.29), ("Eier 10er", 2.99), ("Joghurt 500g", 1.49), ("Brokkoli", 1.79),
        ("Lachsfilet 400g", 7.99), ("Vollkornbrot", 2.49), ("Paprika 3er", 2.19), ("Tomaten 500g", 1.89),
        ("Käse Gouda 200g", 2.79), ("Butter 250g", 2.19), ("Nudeln 500g", 1.29), ("Äpfel 1kg", 2.49),
    ]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.weeklyBudget = (defaults.object(forKey: Self.budgetKey) as? Double) ?? 150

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
    }

    var spent: Double { purchases.reduce(0) { $0 + $1.price * Double($1.qty) } }
    var remaining: Double { weeklyBudget - spent }
    /// Bewusst ungeklammert (kann > 1 sein), damit "über Budget" von den übrigen Zonen unterschieden werden kann.
    var spentFraction: Double { weeklyBudget > 0 ? spent / weeklyBudget : 0 }

    func setWeeklyBudget(_ value: Double) {
        weeklyBudget = max(0, value)
        defaults.set(weeklyBudget, forKey: Self.budgetKey)
    }

    // MARK: - Simulierter Kassenzettel-Scan

    /// Liefert eine zufällige Auswahl "erkannter" Artikel aus dem Beispielpool, wie es ein OCR-Scan
    /// liefern würde. Es gibt keine echte Texterkennung – das ausgewählte Foto selbst löst nur die
    /// Erfassung aus, sein Inhalt wird nicht ausgewertet.
    func simulatedScan() -> [PurchaseItem] {
        Self.receiptPool.shuffled().prefix(Int.random(in: 4...6)).map {
            PurchaseItem(name: $0.name, price: $0.price, qty: Int.random(in: 1...2))
        }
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
}
