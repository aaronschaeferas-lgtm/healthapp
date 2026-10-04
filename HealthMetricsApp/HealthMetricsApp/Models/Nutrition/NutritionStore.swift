import Foundation
import SwiftUI

/// Teil 16 · Ernährungstagebuch: Einträge (pro logischem Tag), genutzte Lebensmittel, Favoriten, zuletzt
/// gewählte Mengen und Mahlzeiten. Liegt als JSON in "Application Support" (`hm.nutrition.json`), wird
/// verzögert im Hintergrund geschrieben. Jeder Eintrag geht zusätzlich als Nahrung nach Apple Health (die App
/// ist die Quelle; Ernährungsdaten anderer Apps werden nicht mehr gelesen).
@MainActor
final class NutritionStore: ObservableObject {
    static let shared = NutritionStore()

    struct LastAmount: Codable, Hashable {
        var amount: Double
        var unit: String
    }

    private struct Snapshot: Codable {
        var entries: [FoodEntry] = []
        var foods: [FoodItem] = []
        var favorites: [String] = []
        var lastAmounts: [String: LastAmount] = [:]
        var meals: [MealConfig]?
        var importedFromHealth: Bool?
        var recipes: [Recipe]?
        var savedMeals: [SavedMeal]?
    }

    @Published private(set) var entries: [FoodEntry] = []
    @Published private(set) var foods: [String: FoodItem] = [:]
    @Published private(set) var favorites: Set<String> = []
    @Published private(set) var meals: [MealConfig] = MealConfig.defaults
    @Published private(set) var recipes: [Recipe] = []
    @Published private(set) var savedMeals: [SavedMeal] = []
    /// Erhöht sich bei jeder Änderung (für Zwischenspeicher in Ansichten).
    @Published private(set) var revision = 0

    private var lastAmounts: [String: LastAmount] = [:]
    private var importedFromHealth = false
    private var byDay: [String: [FoodEntry]] = [:]
    private var saveTask: Task<Void, Never>?
    private let ioQueue = DispatchQueue(label: "hm.nutrition.io", qos: .utility)

    /// Einmal ermittelt (der Ordner wird dabei angelegt).
    private static let fileURL: URL? = {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("hm.nutrition.json")
    }()

    private init() {
        guard let url = Self.fileURL, let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        entries = snapshot.entries
        foods = Dictionary(snapshot.foods.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
        favorites = Set(snapshot.favorites)
        lastAmounts = snapshot.lastAmounts
        if let meals = snapshot.meals, !meals.isEmpty { self.meals = meals }
        importedFromHealth = snapshot.importedFromHealth ?? false
        recipes = snapshot.recipes ?? []
        savedMeals = snapshot.savedMeals ?? []
        rebuildIndex()
    }

    // MARK: Tage

    /// Logischer Tag (Teil 13): Einträge nach Mitternacht bis Wecker − 90 Min. zählen zum Vortag.
    /// Wird pro Bildschirmaufbau oft für "jetzt" abgefragt (Tagesleiste, Ziele, Karte) – das Ergebnis gilt
    /// je Minute, daher zwischengespeichert.
    nonisolated static func dayKey(for date: Date) -> String {
        let minute = Int(date.timeIntervalSince1970 / 60)
        dayKeyLock.lock()
        defer { dayKeyLock.unlock() }
        if let cached = dayKeyCache, cached.minute == minute { return cached.key }
        let key = CheckInDay.key(PlannerPhaseCalculator.current(now: date).logicalDay)
        dayKeyCache = (minute, key)
        return key
    }

    private nonisolated(unsafe) static var dayKeyCache: (minute: Int, key: String)?
    private nonisolated(unsafe) static let dayKeyLock = NSLock()

    func entries(on day: String) -> [FoodEntry] { byDay[day] ?? [] }

    func entries(on day: String, meal: Int) -> [FoodEntry] {
        entries(on: day).filter { $0.meal == meal }
    }

    func totals(on day: String) -> NutritionTotals { NutritionTotals.sum(entries(on: day)) }

    /// Tage mit mindestens einem Eintrag.
    var trackedDays: Set<String> { Set(byDay.keys) }

    /// Mahlzeit nach Uhrzeit: bis 10:30 Frühstück, bis 15:00 Mittag, bis 21:00 Abend, sonst Snack.
    func defaultMeal(at date: Date = Date()) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let slot: Int
        switch minutes {
        case 0..<(10 * 60 + 30): slot = 0
        case (10 * 60 + 30)..<(15 * 60): slot = 1
        case (15 * 60)..<(21 * 60): slot = 2
        default: slot = 3
        }
        // Weniger Mahlzeiten konfiguriert → auf die letzte begrenzen.
        return min(slot, max(0, meals.count - 1))
    }

    func meal(_ index: Int) -> MealConfig {
        meals.indices.contains(index) ? meals[index] : meals.last ?? MealConfig.defaults[3]
    }

    /// Mahlzeiten ändern (3–6, Ziele-Seite). `newMeals` tragen ihre bisherige ID (neue: eine noch freie);
    /// danach werden die IDs neu durchnummeriert und die Einträge mitgenommen. Einträge entfallener
    /// Mahlzeiten wandern in die letzte.
    func setMeals(_ newMeals: [MealConfig]) {
        guard (3...6).contains(newMeals.count) else { return }
        var mapping: [Int: Int] = [:]
        for (index, meal) in newMeals.enumerated() { mapping[meal.id] = index }
        let normalized = newMeals.enumerated().map { index, meal in
            var meal = meal
            meal.id = index
            return meal
        }
        let oldIDs = meals.map(\.id)
        guard normalized != meals || mapping.contains(where: { $0.key != $0.value }) else { return }
        let last = normalized.count - 1
        for index in entries.indices {
            let old = entries[index].meal
            let new = oldIDs.contains(old) ? (mapping[old] ?? last) : min(old, last)
            if new != old { entries[index].meal = new }
        }
        meals = normalized
        changed()
    }

    // MARK: Lebensmittel

    func food(_ id: String?) -> FoodItem? {
        guard let id else { return nil }
        return foods[id] ?? BaseFoods.byID[id]
    }

    /// Bereits bekanntes Produkt zu einem Barcode (z.B. selbst angelegt, weil Open Food Facts es nicht kennt).
    func food(barcode: String) -> FoodItem? {
        foods["custom:" + barcode] ?? foods["off:" + barcode] ?? foods.values.first { $0.barcode == barcode }
    }

    /// Lebensmittel merken (z.B. ein Open-Food-Facts-Treffer, damit es offline in "Zuletzt" bleibt).
    func remember(_ food: FoodItem) {
        guard food.source != .base else { return }
        if foods[food.id] != food {
            foods[food.id] = food
            changed()
        }
    }

    func isFavorite(_ id: String) -> Bool { favorites.contains(id) }

    func toggleFavorite(_ food: FoodItem) {
        remember(food)
        if favorites.contains(food.id) { favorites.remove(food.id) } else { favorites.insert(food.id) }
        changed()
    }

    var favoriteFoods: [FoodItem] {
        favorites.compactMap { food($0) }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Zuletzt gewählte Menge, sonst die Standardmenge des Lebensmittels.
    func lastAmount(for food: FoodItem) -> (amount: Double, unit: FoodUnit) {
        if let last = lastAmounts[food.id], let unit = food.allUnits.first(where: { $0.name == last.unit }) {
            return (last.amount, unit)
        }
        return food.defaultAmount
    }

    /// "Zuletzt": nach Häufigkeit, Lebensmittel zur ähnlichen Uhrzeit bevorzugt.
    func recentFoods(limit: Int = 25, now: Date = Date()) -> [FoodItem] {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        var scores: [String: (score: Double, last: Date)] = [:]
        for entry in entries.suffix(600) {
            guard let id = entry.foodId else { continue }
            let entryHour = calendar.component(.hour, from: entry.ts)
            let distance = min(abs(entryHour - hour), 24 - abs(entryHour - hour))
            let bonus = distance <= 2 ? 1.5 : 1
            let current = scores[id] ?? (0, .distantPast)
            scores[id] = (current.score + bonus, max(current.last, entry.ts))
        }
        return scores
            .sorted { $0.value.score == $1.value.score ? $0.value.last > $1.value.last : $0.value.score > $1.value.score }
            .prefix(limit)
            .compactMap { food($0.key) }
    }

    /// Eigene Lebensmittel und Favoriten zuerst, dann die Grundnahrungsmittel.
    func searchLocal(_ query: String) -> [FoodItem] {
        let terms = Self.terms(query)
        guard !terms.isEmpty else { return [] }
        let own = foods.values.filter { Self.matches($0, terms) }
            .sorted { (favorites.contains($0.id) ? 0 : 1, $0.name) < (favorites.contains($1.id) ? 0 : 1, $1.name) }
        let base = BaseFoods.all.filter { Self.matches($0, terms) && foods[$0.id] == nil }
            .sorted { Self.rank($0, terms) < Self.rank($1, terms) }
        return Array((own + base).prefix(40))
    }

    nonisolated static func terms(_ query: String) -> [String] {
        query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .split(whereSeparator: { $0 == " " || $0 == "," })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }

    private static func matches(_ food: FoodItem, _ terms: [String]) -> Bool {
        let haystack = normalized(food.name + " " + (food.brand ?? "") + " " + (food.note ?? ""))
        return terms.allSatisfy { haystack.contains($0) }
    }

    /// Treffer am Wortanfang vor Treffern mittendrin, kurze Namen zuerst.
    private static func rank(_ food: FoodItem, _ terms: [String]) -> Int {
        let name = normalized(food.name)
        let prefix = terms.first.map { name.hasPrefix($0) } ?? false
        return (prefix ? 0 : 1000) + name.count
    }

    // MARK: Einträge

    @discardableResult
    func add(food: FoodItem, amount: Double, unit: FoodUnit, meal: Int, day: String, at date: Date = Date()) -> FoodEntry {
        let grams = amount * unit.grams
        let totals = food.nutrients(grams: grams)
        remember(food)
        lastAmounts[food.id] = LastAmount(amount: amount, unit: unit.name)
        let entry = FoodEntry(
            day: day, meal: meal, ts: date, name: food.name, brand: food.brand, foodId: food.id, source: food.source,
            amount: amount, unit: unit.name, grams: grams,
            kcal: totals.kcal, protein: totals.protein, carbs: totals.carbs, fat: totals.fat,
            fiber: food.fiber.map { $0 * grams / 100 }, sugar: food.sugar.map { $0 * grams / 100 },
            satFat: food.satFat.map { $0 * grams / 100 }, salt: food.salt.map { $0 * grams / 100 }
        )
        insert(entry)
        return entry
    }

    /// Schnell erfassen: Name optional, kcal Pflicht, Makros optional.
    @discardableResult
    func addQuick(name: String?, kcal: Double, protein: Double?, carbs: Double?, fat: Double?, meal: Int, day: String, at date: Date = Date()) -> FoodEntry {
        let title = name?.trimmed ?? ""
        let entry = FoodEntry(
            day: day, meal: meal, ts: date, name: title.isEmpty ? "Schnell erfasst" : title, source: .quick,
            amount: 1, unit: "Portion", grams: 0,
            kcal: kcal, protein: protein ?? 0, carbs: carbs ?? 0, fat: fat ?? 0
        )
        insert(entry)
        return entry
    }

    /// Bestehenden Eintrag mit neuer Menge/Mahlzeit speichern.
    func update(_ entry: FoodEntry, food: FoodItem?, amount: Double, unit: FoodUnit?, meal: Int) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        var updated = entries[index]
        updated.meal = meal
        if let food, let unit {
            let grams = amount * unit.grams
            let totals = food.nutrients(grams: grams)
            updated.amount = amount
            updated.unit = unit.name
            updated.grams = grams
            updated.kcal = totals.kcal
            updated.protein = totals.protein
            updated.carbs = totals.carbs
            updated.fat = totals.fat
            updated.fiber = food.fiber.map { $0 * grams / 100 }
            updated.sugar = food.sugar.map { $0 * grams / 100 }
            updated.satFat = food.satFat.map { $0 * grams / 100 }
            updated.salt = food.salt.map { $0 * grams / 100 }
            lastAmounts[food.id] = LastAmount(amount: amount, unit: unit.name)
        }
        let oldHealthID = updated.healthID
        updated.healthID = nil
        entries[index] = updated
        changed()
        Task { await syncHealth(remove: oldHealthID, add: updated) }
    }

    /// Löschen; gibt den Eintrag für "Rückgängig" zurück.
    @discardableResult
    func delete(_ id: UUID) -> FoodEntry? {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return nil }
        let entry = entries.remove(at: index)
        changed()
        Task { await syncHealth(remove: entry.healthID, add: nil) }
        return entry
    }

    /// Rückgängig: Eintrag wiederherstellen (neu nach Apple Health).
    func restore(_ entry: FoodEntry) {
        var restored = entry
        restored.healthID = nil
        insert(restored)
    }

    func move(_ id: UUID, to meal: Int) {
        guard let index = entries.firstIndex(where: { $0.id == id }), entries[index].meal != meal else { return }
        entries[index].meal = meal
        changed()
    }

    func deleteAll(day: String, meal: Int) -> [FoodEntry] {
        let removed = entries.filter { $0.day == day && $0.meal == meal }
        guard !removed.isEmpty else { return [] }
        entries.removeAll { $0.day == day && $0.meal == meal }
        changed()
        Task {
            for entry in removed { await syncHealth(remove: entry.healthID, add: nil) }
        }
        return removed
    }

    /// Mahlzeit eines Tages in eine (andere) Mahlzeit eines anderen Tages kopieren.
    @discardableResult
    func copy(from day: String, meal: Int, to targetDay: String, meal targetMeal: Int, at date: Date = Date()) -> Int {
        let source = entries(on: day, meal: meal)
        for (offset, entry) in source.enumerated() {
            var copy = entry
            copy.id = UUID()
            copy.day = targetDay
            copy.meal = targetMeal
            copy.ts = date.addingTimeInterval(Double(offset))
            copy.healthID = nil
            copy.imported = nil
            insert(copy)
        }
        return source.count
    }

    private func insert(_ entry: FoodEntry) {
        entries.append(entry)
        changed()
        guard entry.imported != true else { return }
        Task { await syncHealth(remove: nil, add: entry) }
    }

    // MARK: Rezepte & gespeicherte Mahlzeiten (Etappe 4)

    func recipe(_ id: String) -> Recipe? { recipes.first { $0.id == id } }

    /// Rezept anlegen oder ändern; das Lebensmittel dazu (Werte pro Portion) wird mitgeführt.
    func saveRecipe(_ recipe: Recipe) {
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes[index] = recipe
        } else {
            recipes.append(recipe)
        }
        foods[recipe.id] = recipe.food
        changed()
    }

    func deleteRecipe(_ id: String) {
        recipes.removeAll { $0.id == id }
        foods[id] = nil
        favorites.remove(id)
        changed()
    }

    /// Rezepte als Lebensmittel, alphabetisch.
    var recipeFoods: [FoodItem] {
        recipes.map { foods[$0.id] ?? $0.food }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Einträge einer Mahlzeit als wiederverwendbare Mahlzeit speichern.
    func saveMeal(name: String, entries source: [FoodEntry]) {
        let items = source.map { entry -> FoodEntry in
            var item = entry
            item.id = UUID()
            item.healthID = nil
            item.imported = nil
            return item
        }
        guard !items.isEmpty else { return }
        savedMeals.insert(SavedMeal(name: name, items: items), at: 0)
        changed()
    }

    func deleteSavedMeal(_ id: UUID) {
        savedMeals.removeAll { $0.id == id }
        changed()
    }

    /// Gespeicherte Mahlzeit eintragen; gibt die Anzahl der Einträge zurück.
    @discardableResult
    func add(savedMeal: SavedMeal, meal: Int, day: String, at date: Date = Date()) -> Int {
        for (offset, item) in savedMeal.items.enumerated() {
            var entry = item
            entry.id = UUID()
            entry.day = day
            entry.meal = meal
            entry.ts = date.addingTimeInterval(Double(offset))
            entry.healthID = nil
            entry.imported = nil
            insert(entry)
        }
        return savedMeal.items.count
    }

    // MARK: Apple Health

    private func syncHealth(remove oldID: UUID?, add entry: FoodEntry?) async {
        if let oldID { await HealthKitManager.shared.deleteFood(oldID) }
        guard let entry, entry.kcal > 0 || entry.protein > 0 else { return }
        guard let id = try? await HealthKitManager.shared.saveFood(entry) else { return }
        // Inzwischen gelöscht oder erneut geändert → das gerade gespeicherte Objekt wieder entfernen.
        guard let index = entries.firstIndex(where: { $0.id == entry.id }), entries[index].healthID == nil,
              entries[index].kcal == entry.kcal else {
            await HealthKitManager.shared.deleteFood(id)
            return
        }
        entries[index].healthID = id
        scheduleSave()
    }

    /// Einmalig: bisherige Tageswerte anderer Apps (Apple Health, letzte 90 Tage) als "Schnell erfasst"
    /// übernehmen – sie werden nicht zurückgeschrieben.
    func importFromHealthIfNeeded() async {
        guard !importedFromHealth else { return }
        importedFromHealth = true
        scheduleSave()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var imported: [FoodEntry] = []
        for offset in 1...90 {
            guard let start = calendar.date(byAdding: .day, value: -offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
            let key = CheckInDay.key(start)
            guard byDay[key] == nil,
                  let kcal = try? await HealthKitManager.shared.fetchDietaryEnergy(from: start, to: end, onlyThisApp: false),
                  kcal >= 1 else { continue }
            imported.append(FoodEntry(
                day: key, meal: max(0, meals.count - 1), ts: start.addingTimeInterval(12 * 3600),
                name: "Aus Apple Health übernommen", source: .quick, amount: 1, unit: "Tag", grams: 0,
                kcal: kcal, protein: 0, carbs: 0, fat: 0, imported: true
            ))
        }
        guard !imported.isEmpty else { return }
        entries.append(contentsOf: imported)
        changed()
    }

    // MARK: Speichern

    private func changed() {
        rebuildIndex()
        revision &+= 1
        scheduleSave()
    }

    private func rebuildIndex() {
        var index: [String: [FoodEntry]] = [:]
        for entry in entries { index[entry.day, default: []].append(entry) }
        for key in index.keys { index[key]?.sort { $0.ts < $1.ts } }
        byDay = index
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, !Task.isCancelled else { return }
            let snapshot = Snapshot(
                entries: entries, foods: Array(foods.values), favorites: Array(favorites),
                lastAmounts: lastAmounts, meals: meals, importedFromHealth: importedFromHealth,
                recipes: recipes, savedMeals: savedMeals
            )
            guard let url = Self.fileURL else { return }
            // Kodieren und Schreiben im Hintergrund – das Tagebuch wächst mit der Zeit.
            ioQueue.async {
                guard let data = try? JSONEncoder().encode(snapshot) else { return }
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}
