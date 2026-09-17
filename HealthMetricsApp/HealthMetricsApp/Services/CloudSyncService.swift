import Foundation

enum CloudSyncError: LocalizedError {
    case notConfigured
    case network(Error)
    case server(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Firebase ist noch nicht eingerichtet (FirebaseConfig.swift: Projekt-ID/Web-API-Key eintragen)."
        case .network(let error):
            return "Netzwerkfehler: \(error.localizedDescription)"
        case .server(let code, let message):
            return "Firestore-Fehler (\(code)): \(message)"
        case .invalidResponse:
            return "Unerwartete Antwort von Firestore."
        }
    }
}

/// Synchronisiert Budget & Einkauf (Ausgaben, Einkaufslisten, Kühlschrank, Monatsbudget,
/// Monatsbudget-Kategorien, Rezepte) zwischen allen
/// Geräten, die denselben Haushalts-Code eingetragen haben (`HouseholdSyncStore`) – über die
/// Firestore-REST-API eines kostenlosen Firebase-Projekts (`FirebaseConfig`), erreichbar per normalem
/// HTTPS-Aufruf ohne jede Apple-Capability (Apples "Personal Team"/kostenlose Entwickler-Accounts
/// unterstützen keine iCloud-Capabilities – das war der Grund für den Wechsel von CloudKit hierher).
///
/// Jeder Haushalt bekommt eine eigene Firestore-Sammlung unter `households/{code}/…` – die Trennung
/// zwischen Haushalten passiert also schon über den Dokumentpfad, nicht erst client-seitig. Es gibt
/// bewusst keine echte Zugriffskontrolle (Firestore-Regeln müssen offen sein, siehe Setup-Anleitung) –
/// der Code ist eine weiche Trennung, kein Passwort.
///
/// Merge-Strategie: klassischer 3-Wege-Merge pro Eintrag (lokaler Stand / Server-Stand / letzter
/// gemeinsamer Stand beim vorigen erfolgreichen Sync als "Ancestor"), nicht "wer zuletzt synct,
/// gewinnt komplett" – dadurch überschreiben unabhängige Änderungen beider Personen einander nicht.
/// Einzige bekannte Lücke: Einkaufslisten werden als Ganzes verglichen (Positionen als JSON im selben
/// Dokument), d.h. bearbeiten beide Personen zeitgleich unterschiedliche Positionen DERSELBEN Liste,
/// gewinnt bei diesem einen Dokument die lokale Version. Bei Ausgaben/Kühlschrank (je ein Dokument
/// pro Artikel) kann das nicht passieren.
///
/// `@MainActor`, weil `BudgetStore` (dessen `purchases`/`lists`/`fridge`/`monthlyBudget` hier gelesen
/// und über `applyMerged*`/`setMonthlyBudget` geschrieben werden) selbst `@MainActor`-isoliert ist –
/// ohne diese Annotation lehnt der Swift-6-Compiler den Zugriff von hier aus ab. Der einzige Aufrufer
/// (`HouseholdSyncStore.sync`) ist ohnehin schon `@MainActor`, kostet also nichts zusätzlich.
@MainActor
enum CloudSyncService {
    private static let ancestorPurchasesKey = "sync.ancestor.purchases"
    private static let ancestorListsKey = "sync.ancestor.lists"
    private static let ancestorFridgeKey = "sync.ancestor.fridge"
    private static let ancestorBudgetKey = "sync.ancestor.budget"
    private static let ancestorCategoriesKey = "sync.ancestor.categories"
    private static let ancestorRecipesKey = "sync.ancestor.recipes"

    private static var baseURL: String {
        "https://firestore.googleapis.com/v1/projects/\(FirebaseConfig.projectID)/databases/(default)/documents"
    }

    private static func householdPath(_ code: String) -> String {
        let encoded = code.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? code
        return "households/\(encoded)"
    }

    static func sync(code: String, budgetStore: BudgetStore) async throws {
        guard FirebaseConfig.isConfigured else { throw CloudSyncError.notConfigured }
        try await syncPurchases(code: code, budgetStore: budgetStore)
        try await syncFridge(code: code, budgetStore: budgetStore)
        try await syncLists(code: code, budgetStore: budgetStore)
        try await syncBudget(code: code, budgetStore: budgetStore)
        try await syncCategories(code: code, budgetStore: budgetStore)
        try await syncRecipes(code: code, budgetStore: budgetStore)
    }

    // MARK: - Ausgaben

    private static func syncPurchases(code: String, budgetStore: BudgetStore) async throws {
        let collectionPath = "\(householdPath(code))/purchases"
        let remoteDocs = (try? await fetchAll(collectionPath: collectionPath)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteDocs.compactMap { doc -> (UUID, PurchaseItem)? in
            guard let item = purchaseItem(from: doc) else { return nil }
            return (item.id, item)
        })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.purchases.map { ($0.id, $0) })
        let ancestor = loadAncestor([PurchaseItem].self, key: ancestorPurchasesKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedPurchases(result.merged)

        for item in result.toUpsertRemote {
            try await setDocument(path: "\(collectionPath)/\(item.id.uuidString)", fields: fields(for: item))
        }
        for id in result.idsToDeleteRemote {
            try await deleteDocument(path: "\(collectionPath)/\(id.uuidString)")
        }
        saveAncestor(result.merged, key: ancestorPurchasesKey)
    }

    private static func fields(for item: PurchaseItem) -> [String: Any] {
        [
            "name": ["stringValue": item.name],
            "price": ["doubleValue": item.price],
            "qty": ["integerValue": String(item.qty)],
            "date": ["timestampValue": iso8601.string(from: item.date)],
        ]
    }

    private static func purchaseItem(from doc: [String: Any]) -> PurchaseItem? {
        guard let id = documentID(from: doc) else { return nil }
        let fields = fieldsDict(from: doc)
        guard
            let name = stringField(fields, "name"),
            let price = doubleField(fields, "price"),
            let qty = intField(fields, "qty"),
            let date = dateField(fields, "date")
        else { return nil }
        return PurchaseItem(id: id, name: name, price: price, qty: qty, date: date)
    }

    // MARK: - Einkaufslisten

    private static func syncLists(code: String, budgetStore: BudgetStore) async throws {
        let collectionPath = "\(householdPath(code))/lists"
        let remoteDocs = (try? await fetchAll(collectionPath: collectionPath)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteDocs.compactMap { doc -> (UUID, ShoppingList)? in
            guard let list = shoppingList(from: doc) else { return nil }
            return (list.id, list)
        })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.lists.map { ($0.id, $0) })
        let ancestor = loadAncestor([ShoppingList].self, key: ancestorListsKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedLists(result.merged)

        for list in result.toUpsertRemote {
            guard let fields = fields(for: list) else { continue }
            try await setDocument(path: "\(collectionPath)/\(list.id.uuidString)", fields: fields)
        }
        for id in result.idsToDeleteRemote {
            try await deleteDocument(path: "\(collectionPath)/\(id.uuidString)")
        }
        saveAncestor(result.merged, key: ancestorListsKey)
    }

    private static func fields(for list: ShoppingList) -> [String: Any]? {
        guard let itemsData = try? JSONEncoder().encode(list.items),
              let itemsJSON = String(data: itemsData, encoding: .utf8) else { return nil }
        return [
            "name": ["stringValue": list.name],
            "itemsJSON": ["stringValue": itemsJSON],
        ]
    }

    private static func shoppingList(from doc: [String: Any]) -> ShoppingList? {
        guard let id = documentID(from: doc) else { return nil }
        let fields = fieldsDict(from: doc)
        guard
            let name = stringField(fields, "name"),
            let itemsJSON = stringField(fields, "itemsJSON"),
            let itemsData = itemsJSON.data(using: .utf8),
            let items = try? JSONDecoder().decode([ShoppingListItem].self, from: itemsData)
        else { return nil }
        return ShoppingList(id: id, name: name, items: items)
    }

    // MARK: - Kühlschrank

    private static func syncFridge(code: String, budgetStore: BudgetStore) async throws {
        let collectionPath = "\(householdPath(code))/fridge"
        let remoteDocs = (try? await fetchAll(collectionPath: collectionPath)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteDocs.compactMap { doc -> (UUID, FridgeItem)? in
            guard let item = fridgeItem(from: doc) else { return nil }
            return (item.id, item)
        })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.fridge.map { ($0.id, $0) })
        let ancestor = loadAncestor([FridgeItem].self, key: ancestorFridgeKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedFridge(result.merged)

        for item in result.toUpsertRemote {
            try await setDocument(path: "\(collectionPath)/\(item.id.uuidString)", fields: fields(for: item))
        }
        for id in result.idsToDeleteRemote {
            try await deleteDocument(path: "\(collectionPath)/\(id.uuidString)")
        }
        saveAncestor(result.merged, key: ancestorFridgeKey)
    }

    private static func fields(for item: FridgeItem) -> [String: Any] {
        [
            "name": ["stringValue": item.name],
            "qty": ["integerValue": String(item.qty)],
            "status": ["stringValue": item.status.rawValue],
        ]
    }

    private static func fridgeItem(from doc: [String: Any]) -> FridgeItem? {
        guard let id = documentID(from: doc) else { return nil }
        let fields = fieldsDict(from: doc)
        guard
            let name = stringField(fields, "name"),
            let qty = intField(fields, "qty"),
            let statusRaw = stringField(fields, "status"),
            let status = FridgeStatus(rawValue: statusRaw)
        else { return nil }
        return FridgeItem(id: id, name: name, qty: qty, status: status)
    }

    // MARK: - Monatsbudget-Kategorien

    private static func syncCategories(code: String, budgetStore: BudgetStore) async throws {
        let collectionPath = "\(householdPath(code))/budgetCategories"
        let remoteDocs = (try? await fetchAll(collectionPath: collectionPath)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteDocs.compactMap { doc -> (UUID, BudgetCategory)? in
            guard let category = budgetCategory(from: doc) else { return nil }
            return (category.id, category)
        })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.budgetCategories.map { ($0.id, $0) })
        let ancestor = loadAncestor([BudgetCategory].self, key: ancestorCategoriesKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedCategories(result.merged)

        for category in result.toUpsertRemote {
            try await setDocument(path: "\(collectionPath)/\(category.id.uuidString)", fields: fields(for: category))
        }
        for id in result.idsToDeleteRemote {
            try await deleteDocument(path: "\(collectionPath)/\(id.uuidString)")
        }
        saveAncestor(result.merged, key: ancestorCategoriesKey)
    }

    private static func fields(for category: BudgetCategory) -> [String: Any] {
        [
            "name": ["stringValue": category.name],
            "amount": ["doubleValue": category.amount],
        ]
    }

    private static func budgetCategory(from doc: [String: Any]) -> BudgetCategory? {
        guard let id = documentID(from: doc) else { return nil }
        let fields = fieldsDict(from: doc)
        guard
            let name = stringField(fields, "name"),
            let amount = doubleField(fields, "amount")
        else { return nil }
        return BudgetCategory(id: id, name: name, amount: amount)
    }

    // MARK: - Rezepte

    private static func syncRecipes(code: String, budgetStore: BudgetStore) async throws {
        let collectionPath = "\(householdPath(code))/recipes"
        let remoteDocs = (try? await fetchAll(collectionPath: collectionPath)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteDocs.compactMap { doc -> (UUID, Recipe)? in
            guard let recipe = recipe(from: doc) else { return nil }
            return (recipe.id, recipe)
        })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.recipes.map { ($0.id, $0) })
        let ancestor = loadAncestor([Recipe].self, key: ancestorRecipesKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedRecipes(result.merged)

        for recipe in result.toUpsertRemote {
            guard let fields = fields(for: recipe) else { continue }
            try await setDocument(path: "\(collectionPath)/\(recipe.id.uuidString)", fields: fields)
        }
        for id in result.idsToDeleteRemote {
            try await deleteDocument(path: "\(collectionPath)/\(id.uuidString)")
        }
        saveAncestor(result.merged, key: ancestorRecipesKey)
    }

    private static func fields(for recipe: Recipe) -> [String: Any]? {
        guard let ingredientsData = try? JSONEncoder().encode(recipe.ingredients),
              let ingredientsJSON = String(data: ingredientsData, encoding: .utf8) else { return nil }
        return [
            "name": ["stringValue": recipe.name],
            "ingredientsJSON": ["stringValue": ingredientsJSON],
            "instructions": ["stringValue": recipe.instructions],
        ]
    }

    private static func recipe(from doc: [String: Any]) -> Recipe? {
        guard let id = documentID(from: doc) else { return nil }
        let fields = fieldsDict(from: doc)
        guard
            let name = stringField(fields, "name"),
            let ingredientsJSON = stringField(fields, "ingredientsJSON"),
            let ingredientsData = ingredientsJSON.data(using: .utf8),
            let ingredients = try? JSONDecoder().decode([RecipeIngredient].self, from: ingredientsData)
        else { return nil }
        let instructions = stringField(fields, "instructions") ?? ""
        return Recipe(id: id, name: name, ingredients: ingredients, instructions: instructions)
    }

    // MARK: - Monatsbudget (ein Dokument pro Haushalt statt pro Artikel)

    private static func syncBudget(code: String, budgetStore: BudgetStore) async throws {
        let path = "\(householdPath(code))/settings/budget"
        let remoteDoc = try? await getDocument(path: path)
        let remoteValue = remoteDoc.flatMap { doubleField(fieldsDict(from: $0), "monthlyBudget") }

        let ancestorValue = UserDefaults.standard.object(forKey: ancestorBudgetKey) as? Double
        let localValue = budgetStore.monthlyBudget

        var merged = localValue
        if let remoteValue, localValue == ancestorValue {
            // Lokal seit dem letzten Sync unverändert -> Remote-Stand übernehmen.
            merged = remoteValue
        }
        // Sonst: lokal geändert (oder beide geändert) -> lokaler Wert gewinnt.

        if merged != localValue {
            budgetStore.setMonthlyBudget(merged)
        }
        if merged != remoteValue {
            try await setDocument(path: path, fields: ["monthlyBudget": ["doubleValue": merged]])
        }

        UserDefaults.standard.set(merged, forKey: ancestorBudgetKey)
    }

    // MARK: - Generischer 3-Wege-Merge (unverändert gegenüber der CloudKit-Variante)

    private struct MergeResult<T> {
        var merged: [T]
        var toUpsertRemote: [T]
        var idsToDeleteRemote: [UUID]
    }

    /// `ancestor`/`local`/`remote` sind jeweils nach Objekt-ID geschlüsselt. Pro ID:
    /// - nur lokal neu → hochladen; nur remote neu → übernehmen
    /// - unverändert auf einer Seite, gelöscht auf der anderen → Löschung übernehmen
    /// - auf einer Seite geändert, auf der anderen unverändert → geänderte Seite gewinnt
    /// - auf beiden Seiten unterschiedlich geändert (echter Konflikt) → lokale Version gewinnt und wird hochgeladen
    private static func threeWayMerge<T>(
        ancestor: [UUID: T],
        local: [UUID: T],
        remote: [UUID: T],
        isEqual: (T, T) -> Bool
    ) -> MergeResult<T> {
        var merged: [UUID: T] = [:]
        var toUpsertRemote: [T] = []
        var idsToDeleteRemote: [UUID] = []

        let allIDs = Set(ancestor.keys).union(local.keys).union(remote.keys)

        for id in allIDs {
            switch (ancestor[id], local[id], remote[id]) {
            case (nil, let l?, nil):
                merged[id] = l
                toUpsertRemote.append(l)
            case (nil, nil, let r?):
                merged[id] = r
            case (nil, let l?, let r?):
                merged[id] = l
                if !isEqual(l, r) { toUpsertRemote.append(l) }
            case (_, nil, nil):
                break // auf beiden Seiten gelöscht
            case (let a?, let l?, nil):
                if isEqual(l, a) {
                    idsToDeleteRemote.append(id) // remote gelöscht, lokal unverändert -> übernehmen
                } else {
                    merged[id] = l // lokal geändert, remote gelöscht -> lokale Änderung gewinnt
                    toUpsertRemote.append(l)
                }
            case (let a?, nil, let r?):
                if isEqual(r, a) {
                    idsToDeleteRemote.append(id) // lokal gelöscht, remote unverändert -> übernehmen
                } else {
                    merged[id] = r // remote geändert, lokal gelöscht -> Remote-Änderung gewinnt
                }
            case (let a?, let l?, let r?):
                if isEqual(l, r) {
                    merged[id] = l
                } else if isEqual(l, a) {
                    merged[id] = r // nur remote geändert
                } else if isEqual(r, a) {
                    merged[id] = l // nur lokal geändert
                    toUpsertRemote.append(l)
                } else {
                    merged[id] = l // echter Konflikt -> lokal gewinnt
                    toUpsertRemote.append(l)
                }
            }
        }

        return MergeResult(merged: allIDs.compactMap { merged[$0] }, toUpsertRemote: toUpsertRemote, idsToDeleteRemote: idsToDeleteRemote)
    }

    // MARK: - Firestore-REST-Hilfsfunktionen

    private static let iso8601 = ISO8601DateFormatter()
    private static let iso8601Fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// Firestore-Zeitstempel kommen mit Sekundenbruchteilen zurück ("…T12:00:00.123456Z"), gehen beim
    /// Schreiben aber auch ohne – daher zwei Formatter mit Fallback beim Lesen.
    private static func dateField(_ fields: [String: Any], _ key: String) -> Date? {
        guard let value = (fields[key] as? [String: Any])?["timestampValue"] as? String else { return nil }
        return iso8601Fractional.date(from: value) ?? iso8601.date(from: value)
    }
    private static func stringField(_ fields: [String: Any], _ key: String) -> String? {
        (fields[key] as? [String: Any])?["stringValue"] as? String
    }
    private static func doubleField(_ fields: [String: Any], _ key: String) -> Double? {
        if let value = (fields[key] as? [String: Any])?["doubleValue"] as? Double { return value }
        if let value = (fields[key] as? [String: Any])?["integerValue"] as? String { return Double(value) }
        return nil
    }
    private static func intField(_ fields: [String: Any], _ key: String) -> Int? {
        guard let value = (fields[key] as? [String: Any])?["integerValue"] as? String else { return nil }
        return Int(value)
    }

    /// Firestore liefert pro Dokument u.a. `"name"`: den vollen Ressourcenpfad
    /// (".../documents/households/CODE/purchases/<UUID>") – der letzte Pfadabschnitt ist unsere ID.
    private static func documentID(from doc: [String: Any]) -> UUID? {
        guard let resourceName = doc["name"] as? String,
              let lastComponent = resourceName.split(separator: "/").last else { return nil }
        return UUID(uuidString: String(lastComponent))
    }

    private static func fieldsDict(from doc: [String: Any]) -> [String: Any] {
        doc["fields"] as? [String: Any] ?? [:]
    }

    /// Holt alle Dokumente einer (Unter-)Sammlung, seitenweise. Eine noch nicht existierende Sammlung
    /// ist in Firestore kein Fehler, sondern liefert einfach eine leere Liste.
    private static func fetchAll(collectionPath: String) async throws -> [[String: Any]] {
        var documents: [[String: Any]] = []
        var pageToken: String?
        repeat {
            var components = URLComponents(string: "\(baseURL)/\(collectionPath)")!
            var query = [URLQueryItem(name: "key", value: FirebaseConfig.webAPIKey), URLQueryItem(name: "pageSize", value: "300")]
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            components.queryItems = query

            let (data, _) = try await request(url: components.url!, method: "GET")
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw CloudSyncError.invalidResponse
            }
            if let docs = json["documents"] as? [[String: Any]] { documents.append(contentsOf: docs) }
            pageToken = json["nextPageToken"] as? String
        } while pageToken != nil
        return documents
    }

    private static func getDocument(path: String) async throws -> [String: Any]? {
        let url = URL(string: "\(baseURL)/\(path)?key=\(FirebaseConfig.webAPIKey)")!
        do {
            let (data, _) = try await request(url: url, method: "GET")
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch CloudSyncError.server(404, _) {
            return nil
        }
    }

    /// PATCH ohne `updateMask` ersetzt in Firestore das komplette Dokument (Upsert) statt nur
    /// einzelne Felder zusammenzuführen – genau das wollen wir, da wir bereits selbst gemergt haben.
    private static func setDocument(path: String, fields: [String: Any]) async throws {
        let url = URL(string: "\(baseURL)/\(path)?key=\(FirebaseConfig.webAPIKey)")!
        let body = try JSONSerialization.data(withJSONObject: ["fields": fields])
        _ = try await request(url: url, method: "PATCH", body: body)
    }

    private static func deleteDocument(path: String) async throws {
        let url = URL(string: "\(baseURL)/\(path)?key=\(FirebaseConfig.webAPIKey)")!
        _ = try await request(url: url, method: "DELETE")
    }

    private static func request(url: URL, method: String, body: Data? = nil) async throws -> (Data, HTTPURLResponse) {
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        if let body {
            urlRequest.httpBody = body
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: urlRequest)
        } catch {
            throw CloudSyncError.network(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else { throw CloudSyncError.invalidResponse }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])
                .flatMap { $0["error"] as? [String: Any] }
                .flatMap { $0["message"] as? String }
                ?? "HTTP \(httpResponse.statusCode)"
            throw CloudSyncError.server(httpResponse.statusCode, message)
        }
        return (data, httpResponse)
    }

    private static func loadAncestor<T: Codable & Identifiable>(_ type: [T].Type, key: String) -> [UUID: T] where T.ID == UUID {
        guard let data = UserDefaults.standard.data(forKey: key),
              let array = try? JSONDecoder().decode([T].self, from: data) else { return [:] }
        return Dictionary(uniqueKeysWithValues: array.map { ($0.id, $0) })
    }

    private static func saveAncestor<T: Codable>(_ array: [T], key: String) {
        if let data = try? JSONEncoder().encode(array) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
