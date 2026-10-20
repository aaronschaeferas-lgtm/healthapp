import SwiftUI

// Teil 16 · Ernährung: Lebensmittel, Einträge, Mahlzeiten und Tagessummen.

/// Herkunft eines Lebensmittels bzw. Eintrags.
enum FoodSource: String, Codable {
    /// Open Food Facts (Markenprodukte).
    case off
    /// Eingebaute Liste der Grundnahrungsmittel.
    case base
    /// Schätzung von AyriAI (Foto, Beschreibung, Nährwerttabelle).
    case ai
    case recipe
    /// Nur kcal (und optional Makros), z.B. Restaurant.
    case quick
    /// Selbst angelegt.
    case custom
}

/// Einheit mit Grammzahl ("Stück" = 120 g, "Becher (500 g)" …). `g`/`ml` ist immer 1.
struct FoodUnit: Codable, Hashable, Identifiable {
    var name: String
    var grams: Double

    var id: String { name }
    var isBase: Bool { grams == 1 }
}

/// Ein Lebensmittel mit Nährwerten je 100 g (bzw. 100 ml).
struct FoodItem: Codable, Hashable, Identifiable {
    /// "off:<barcode>", "base:<slug>", "custom:<uuid>", "ai:<uuid>", "quick".
    var id: String
    var name: String
    var brand: String?
    var source: FoodSource
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var satFat: Double?
    var salt: Double?
    /// Weitere Einheiten neben g/ml (Stück, Portion, Packung).
    var units: [FoodUnit] = []
    var isLiquid = false
    var barcode: String?
    /// Vitamine/Mineralstoffe je 100 g, soweit bekannt (z.B. "Calcium" → mg).
    var micros: [FoodMicro]?
    /// Zusatz zur Menge in Listen ("gekocht", "gebraten").
    var note: String?

    var baseUnit: FoodUnit { FoodUnit(name: isLiquid ? "ml" : "g", grams: 1) }
    var allUnits: [FoodUnit] { [baseUnit] + units }

    /// Standardmenge: erste Portion/Stück, sonst 100 g.
    var defaultAmount: (amount: Double, unit: FoodUnit) {
        if let unit = units.first { return (1, unit) }
        return (100, baseUnit)
    }

    func nutrients(grams: Double) -> NutritionTotals {
        let f = grams / 100
        return NutritionTotals(
            kcal: kcal * f, protein: protein * f, carbs: carbs * f, fat: fat * f,
            fiber: (fiber ?? 0) * f, sugar: (sugar ?? 0) * f, satFat: (satFat ?? 0) * f, salt: (salt ?? 0) * f
        )
    }
}

struct FoodMicro: Codable, Hashable {
    var name: String
    /// Menge je 100 g in `unit`.
    var amount: Double
    var unit: String
    /// EU-Referenzmenge (für "% Referenzmenge").
    var reference: Double?
}

/// Ein Eintrag im Ernährungstagebuch – gespeichert beim logischen Tag (Teil 13).
struct FoodEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    /// "yyyy-MM-dd" des logischen Tags.
    var day: String
    /// Index in `NutritionStore.meals`.
    var meal: Int
    var ts: Date
    var name: String
    var brand: String?
    var foodId: String?
    var source: FoodSource
    var amount: Double
    var unit: String
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double?
    var sugar: Double?
    var satFat: Double?
    var salt: Double?
    /// Gespeichertes Apple-Health-Objekt (zum Löschen/Ändern).
    var healthID: UUID?
    /// Aus Apple Health übernommen (frühere Ernährungs-App) – wird nicht zurückgeschrieben.
    var imported: Bool?

    var totals: NutritionTotals {
        NutritionTotals(kcal: kcal, protein: protein, carbs: carbs, fat: fat,
                        fiber: fiber ?? 0, sugar: sugar ?? 0, satFat: satFat ?? 0, salt: salt ?? 0)
    }

    /// "60 g · Kölln", "1 Stück (120 g)".
    var amountText: String {
        var text: String
        if unit == "g" || unit == "ml" {
            text = "\(NutritionFormat.amount(amount)) \(unit)"
        } else {
            let count = NutritionFormat.amount(amount)
            text = "\(count) \(unit)"
            if grams > 0 { text += " (\(NutritionFormat.amount(grams)) g)" }
        }
        if let brand, !brand.isEmpty { text += " · \(brand)" }
        return text
    }
}

/// Summen von Kalorien und Nährstoffen.
struct NutritionTotals: Equatable, Codable {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
    var fiber: Double = 0
    var sugar: Double = 0
    var satFat: Double = 0
    var salt: Double = 0

    static func + (lhs: NutritionTotals, rhs: NutritionTotals) -> NutritionTotals {
        NutritionTotals(
            kcal: lhs.kcal + rhs.kcal, protein: lhs.protein + rhs.protein, carbs: lhs.carbs + rhs.carbs,
            fat: lhs.fat + rhs.fat, fiber: lhs.fiber + rhs.fiber, sugar: lhs.sugar + rhs.sugar,
            satFat: lhs.satFat + rhs.satFat, salt: lhs.salt + rhs.salt
        )
    }

    static func sum(_ entries: [FoodEntry]) -> NutritionTotals {
        entries.reduce(NutritionTotals()) { $0 + $1.totals }
    }
}

/// Zutat eines Rezepts (Werte für die gewählte Menge).
struct RecipeIngredient: Codable, Identifiable, Equatable {
    var id = UUID()
    var foodId: String?
    var name: String
    var amount: Double
    var unit: String
    var grams: Double
    var totals: NutritionTotals

    var amountText: String {
        unit == "g" || unit == "ml"
            ? "\(NutritionFormat.amount(amount)) \(unit)"
            : "\(NutritionFormat.amount(amount)) \(unit)" + (grams > 0 && !unit.contains("(") ? " (\(NutritionFormat.amount(grams)) g)" : "")
    }
}

/// Eigenes Rezept (Teil 16 · Etappe 4): Zutaten über Suche/Scan, Werte pro Portion.
struct Recipe: Codable, Identifiable, Equatable {
    /// "recipe:<uuid>" – zugleich die ID des Lebensmittels im Tagebuch.
    var id: String
    var name: String
    var servings: Double
    var ingredients: [RecipeIngredient]

    var totalGrams: Double { ingredients.reduce(0) { $0 + $1.grams } }
    var totals: NutritionTotals { ingredients.reduce(NutritionTotals()) { $0 + $1.totals } }

    var perPortion: NutritionTotals {
        let t = totals
        let n = max(servings, 1)
        return NutritionTotals(kcal: t.kcal / n, protein: t.protein / n, carbs: t.carbs / n, fat: t.fat / n,
                               fiber: t.fiber / n, sugar: t.sugar / n, satFat: t.satFat / n, salt: t.salt / n)
    }

    /// Als Lebensmittel: Einheit "Portion" (Gewicht = Gesamtgewicht / Portionen, sonst 100 g).
    var food: FoodItem {
        let portionGrams = totalGrams > 0 ? totalGrams / max(servings, 1) : 100
        let p = perPortion
        let f = 100 / portionGrams
        return FoodItem(
            id: id, name: name, brand: nil, source: .recipe,
            kcal: p.kcal * f, protein: p.protein * f, carbs: p.carbs * f, fat: p.fat * f,
            fiber: p.fiber * f, sugar: p.sugar * f, satFat: p.satFat * f, salt: p.salt * f,
            units: [FoodUnit(name: "Portion (\(NutritionFormat.amount(portionGrams.rounded())) g)", grams: portionGrams)],
            note: "eigenes Rezept"
        )
    }
}

/// Gespeicherte Mahlzeit (wiederverwendbare Kombination aus Einträgen).
struct SavedMeal: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var items: [FoodEntry]

    var totals: NutritionTotals { NutritionTotals.sum(items) }
}

/// Eine Mahlzeit (Name, Symbol, Farbe, Anteil am Tagesziel).
struct MealConfig: Codable, Hashable, Identifiable {
    var id: Int
    var name: String
    var icon: String
    /// Anteil am Tagesziel in Prozent.
    var share: Double

    var color: Color {
        switch id % 4 {
        case 0: return VelaColor.mood
        case 1: return VelaColor.actionPrimary
        case 2: return VelaColor.accentRecovery
        default: return VelaColor.statusCritical
        }
    }

    static let defaults: [MealConfig] = [
        MealConfig(id: 0, name: "Frühstück", icon: "cup.and.saucer", share: 25),
        MealConfig(id: 1, name: "Mittagessen", icon: "takeoutbag.and.cup.and.straw", share: 35),
        MealConfig(id: 2, name: "Abendessen", icon: "fork.knife", share: 30),
        MealConfig(id: 3, name: "Snacks", icon: "carrot", share: 10),
    ]
}

/// Tagesziele (Etappe 3 berechnet sie aus Profil und Tempo; bis dahin aus dem Kalorienziel).
struct NutritionTargets: Equatable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double = 30
    var sugarMax: Double = 50
    var salt: Double = 6

    /// Protein 2,0 g/kg, Fett 0,9 g/kg, Kohlenhydrate = Rest.
    static func make(kcal: Double, weightKg: Double, proteinPerKg: Double = 2.0, fatPerKg: Double = 0.9) -> NutritionTargets {
        let protein = (weightKg * proteinPerKg).rounded()
        let fat = (weightKg * fatPerKg).rounded()
        let carbs = max(0, ((kcal - protein * 4 - fat * 9) / 4).rounded())
        return NutritionTargets(kcal: kcal, protein: protein, carbs: carbs, fat: fat)
    }
}

enum NutritionFormat {
    /// "250", "1,5", "0,25" (deutsch, ohne überflüssige Nachkommastellen).
    static func amount(_ value: Double) -> String {
        if value >= 100 || value.rounded() == value { return PremiumFormat.num(value) }
        let decimals = value < 1 ? 2 : 1
        var text = String(format: "%.\(decimals)f", value).replacingOccurrences(of: ".", with: ",")
        while text.contains(","), text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(",") { text.removeLast() }
        return text
    }

    /// Gramm mit einer Nachkommastelle unter 10 ("0,5 g", "27,5 g", "128 g").
    static func grams(_ value: Double) -> String {
        if value >= 10 { return "\(Int(value.rounded()))" }
        return String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }

    static func kcal(_ value: Double) -> String { PremiumFormat.num(value) }
}
