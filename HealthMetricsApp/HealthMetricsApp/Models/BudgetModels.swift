import Foundation

/// Eine erfasste Ausgabe (aus einem freigegebenen Kassenzettel). Fließt nur in der Kalenderwoche von
/// `date` in den Wochenbudget-Verbrauch ein (siehe `BudgetStore.spent`).
struct PurchaseItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var price: Double
    var qty: Int
    var date: Date

    init(id: UUID = UUID(), name: String, price: Double, qty: Int, date: Date = Date()) {
        self.id = id
        self.name = name
        self.price = price
        self.qty = qty
        self.date = date
    }

    private enum CodingKeys: String, CodingKey { case id, name, price, qty, date }

    // Eigener Decoder statt Synthese: bereits gespeicherte Einkäufe aus einer Version ohne `date`
    // sollen beim Laden nicht verworfen werden, sondern bekommen "jetzt" als Rückfalldatum.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        price = try container.decode(Double.self, forKey: .price)
        qty = try container.decode(Int.self, forKey: .qty)
        date = try container.decodeIfPresent(Date.self, forKey: .date) ?? Date()
    }
}

struct ShoppingListItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var qty: Int
}

struct ShoppingList: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var items: [ShoppingListItem]
}

enum FridgeStatus: String, Codable, Equatable, Hashable {
    case voll, wenig, leer
}

struct FridgeItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var qty: Int
    var status: FridgeStatus
}

/// Eine frei angelegte Budget-Kategorie fürs "Monatsbudget" (z.B. "Lebensmittel", "Freizeit") mit dem
/// dafür geplanten Betrag – reine Planungsgröße, unabhängig von den tatsächlich erfassten `PurchaseItem`s.
struct BudgetCategory: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var amount: Double
}
