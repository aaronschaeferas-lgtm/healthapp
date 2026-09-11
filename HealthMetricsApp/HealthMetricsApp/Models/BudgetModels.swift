import Foundation

/// Eine erfasste Ausgabe (aus einem freigegebenen Kassenzettel), fließt in den Wochenbudget-Verbrauch ein.
struct PurchaseItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var price: Double
    var qty: Int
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

enum FridgeStatus: String, Codable {
    case voll, wenig, leer
}

struct FridgeItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var qty: Int
    var status: FridgeStatus
}
