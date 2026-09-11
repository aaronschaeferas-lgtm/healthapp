import CloudKit
import Foundation

enum CloudSyncError: LocalizedError {
    case notSignedIn
    case cloudKit(Error)

    var errorDescription: String? {
        switch self {
        case .notSignedIn:
            return "Kein iCloud-Account auf diesem Gerät angemeldet (Einstellungen → [Name] → iCloud)."
        case .cloudKit(let error):
            return "iCloud-Sync fehlgeschlagen: \(error.localizedDescription)"
        }
    }
}

/// Synchronisiert Budget & Einkauf (Ausgaben, Einkaufslisten, Kühlschrank, Monatsbudget) zwischen allen
/// Geräten, die denselben Haushalts-Code eingetragen haben (`HouseholdSyncStore`) – über die
/// ÖFFENTLICHE CloudKit-Datenbank. Bewusst kein `CKShare`/Einladungs-Workflow: für zwei bekannte
/// Personen reicht ein gemeinsamer Code als Trennung zwischen Haushalten, ohne die Komplexität einer
/// echten Freigabe-UI. Wird ausschließlich manuell ausgelöst (Aktualisieren-Button im Dashboard),
/// kein Hintergrund-/Push-Sync.
///
/// Merge-Strategie: klassischer 3-Wege-Merge pro Eintrag (lokaler Stand / Server-Stand / letzter
/// gemeinsamer Stand beim vorigen erfolgreichen Sync als "Ancestor"), nicht "wer zuletzt synct,
/// gewinnt komplett" – dadurch überschreiben unabhängige Änderungen beider Personen einander nicht.
/// Einzige bekannte Lücke: Einkaufslisten werden als Ganzes verglichen (Positionen als JSON im selben
/// Datensatz), d.h. bearbeiten beide Personen zeitgleich unterschiedliche Positionen DERSELBEN Liste,
/// gewinnt bei diesem einen Datensatz die lokale Version. Bei Ausgaben/Kühlschrank (je ein Datensatz
/// pro Artikel) kann das nicht passieren.
enum CloudSyncService {
    private static let purchaseType = "Purchase"
    private static let listType = "ShoppingList"
    private static let fridgeType = "FridgeItem"
    private static let settingsType = "BudgetSettings"

    private static let ancestorPurchasesKey = "sync.ancestor.purchases"
    private static let ancestorListsKey = "sync.ancestor.lists"
    private static let ancestorFridgeKey = "sync.ancestor.fridge"
    private static let ancestorBudgetKey = "sync.ancestor.budget"

    private static var database: CKDatabase { CKContainer.default().publicCloudDatabase }

    static func sync(code: String, budgetStore: BudgetStore) async throws {
        let status = try await CKContainer.default().accountStatus()
        guard status == .available else { throw CloudSyncError.notSignedIn }

        do {
            try await syncPurchases(code: code, budgetStore: budgetStore)
            try await syncFridge(code: code, budgetStore: budgetStore)
            try await syncLists(code: code, budgetStore: budgetStore)
            try await syncBudget(code: code, budgetStore: budgetStore)
        } catch let error as CKError {
            throw CloudSyncError.cloudKit(error)
        }
    }

    // MARK: - Ausgaben

    private static func syncPurchases(code: String, budgetStore: BudgetStore) async throws {
        let remoteRecords = (try? await fetchAll(recordType: purchaseType)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteRecords
            .filter { ($0["householdCode"] as? String) == code }
            .compactMap { record -> (UUID, PurchaseItem)? in
                guard let item = purchaseItem(from: record) else { return nil }
                return (item.id, item)
            })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.purchases.map { ($0.id, $0) })
        let ancestor = loadAncestor([PurchaseItem].self, key: ancestorPurchasesKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedPurchases(result.merged)

        try await push(
            saving: result.toUpsertRemote.map { record(for: $0, code: code) },
            deletingIDs: result.idsToDeleteRemote.map { CKRecord.ID(recordName: $0.uuidString) }
        )
        saveAncestor(result.merged, key: ancestorPurchasesKey)
    }

    private static func record(for item: PurchaseItem, code: String) -> CKRecord {
        let record = CKRecord(recordType: purchaseType, recordID: CKRecord.ID(recordName: item.id.uuidString))
        record["householdCode"] = code
        record["name"] = item.name
        record["price"] = item.price
        record["qty"] = item.qty
        record["date"] = item.date
        return record
    }

    private static func purchaseItem(from record: CKRecord) -> PurchaseItem? {
        guard
            let name = record["name"] as? String,
            let price = record["price"] as? Double,
            let qty = record["qty"] as? Int,
            let date = record["date"] as? Date,
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        return PurchaseItem(id: id, name: name, price: price, qty: qty, date: date)
    }

    // MARK: - Einkaufslisten

    private static func syncLists(code: String, budgetStore: BudgetStore) async throws {
        let remoteRecords = (try? await fetchAll(recordType: listType)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteRecords
            .filter { ($0["householdCode"] as? String) == code }
            .compactMap { record -> (UUID, ShoppingList)? in
                guard let list = shoppingList(from: record) else { return nil }
                return (list.id, list)
            })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.lists.map { ($0.id, $0) })
        let ancestor = loadAncestor([ShoppingList].self, key: ancestorListsKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedLists(result.merged)

        try await push(
            saving: result.toUpsertRemote.compactMap { record(for: $0, code: code) },
            deletingIDs: result.idsToDeleteRemote.map { CKRecord.ID(recordName: $0.uuidString) }
        )
        saveAncestor(result.merged, key: ancestorListsKey)
    }

    private static func record(for list: ShoppingList, code: String) -> CKRecord? {
        guard let itemsData = try? JSONEncoder().encode(list.items),
              let itemsJSON = String(data: itemsData, encoding: .utf8) else { return nil }
        let record = CKRecord(recordType: listType, recordID: CKRecord.ID(recordName: list.id.uuidString))
        record["householdCode"] = code
        record["name"] = list.name
        record["itemsJSON"] = itemsJSON
        return record
    }

    private static func shoppingList(from record: CKRecord) -> ShoppingList? {
        guard
            let name = record["name"] as? String,
            let itemsJSON = record["itemsJSON"] as? String,
            let itemsData = itemsJSON.data(using: .utf8),
            let items = try? JSONDecoder().decode([ShoppingListItem].self, from: itemsData),
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        return ShoppingList(id: id, name: name, items: items)
    }

    // MARK: - Kühlschrank

    private static func syncFridge(code: String, budgetStore: BudgetStore) async throws {
        let remoteRecords = (try? await fetchAll(recordType: fridgeType)) ?? []
        let remote = Dictionary(uniqueKeysWithValues: remoteRecords
            .filter { ($0["householdCode"] as? String) == code }
            .compactMap { record -> (UUID, FridgeItem)? in
                guard let item = fridgeItem(from: record) else { return nil }
                return (item.id, item)
            })
        let local = Dictionary(uniqueKeysWithValues: budgetStore.fridge.map { ($0.id, $0) })
        let ancestor = loadAncestor([FridgeItem].self, key: ancestorFridgeKey)

        let result = threeWayMerge(ancestor: ancestor, local: local, remote: remote, isEqual: ==)
        budgetStore.applyMergedFridge(result.merged)

        try await push(
            saving: result.toUpsertRemote.map { record(for: $0, code: code) },
            deletingIDs: result.idsToDeleteRemote.map { CKRecord.ID(recordName: $0.uuidString) }
        )
        saveAncestor(result.merged, key: ancestorFridgeKey)
    }

    private static func record(for item: FridgeItem, code: String) -> CKRecord {
        let record = CKRecord(recordType: fridgeType, recordID: CKRecord.ID(recordName: item.id.uuidString))
        record["householdCode"] = code
        record["name"] = item.name
        record["qty"] = item.qty
        record["status"] = item.status.rawValue
        return record
    }

    private static func fridgeItem(from record: CKRecord) -> FridgeItem? {
        guard
            let name = record["name"] as? String,
            let qty = record["qty"] as? Int,
            let statusRaw = record["status"] as? String,
            let status = FridgeStatus(rawValue: statusRaw),
            let id = UUID(uuidString: record.recordID.recordName)
        else { return nil }
        return FridgeItem(id: id, name: name, qty: qty, status: status)
    }

    // MARK: - Monatsbudget (ein Datensatz pro Haushalt statt pro Artikel)

    private static func syncBudget(code: String, budgetStore: BudgetStore) async throws {
        let recordID = CKRecord.ID(recordName: "budget-\(code)")
        let remoteRecord = try? await database.record(for: recordID)
        let remoteValue = remoteRecord?["monthlyBudget"] as? Double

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
            let record = remoteRecord ?? CKRecord(recordType: settingsType, recordID: recordID)
            record["householdCode"] = code
            record["monthlyBudget"] = merged
            _ = try await database.save(record)
        }

        UserDefaults.standard.set(merged, forKey: ancestorBudgetKey)
    }

    // MARK: - Generischer 3-Wege-Merge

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

    // MARK: - CloudKit-Hilfsfunktionen

    /// Holt ALLE Datensätze eines Typs (kein Filter-Prädikat auf einem eigenen Feld, das erst als
    /// "queryable" markiert werden müsste) – die Trennung nach Haushalt passiert client-seitig über
    /// `householdCode`. Unproblematisch bei der erwarteten Datenmenge (privater Haushalt, keine
    /// Veröffentlichung im App Store).
    private static func fetchAll(recordType: String) async throws -> [CKRecord] {
        let query = CKQuery(recordType: recordType, predicate: NSPredicate(value: true))
        var records: [CKRecord] = []

        var matchResults: [(CKRecord.ID, Result<CKRecord, Error>)]
        var cursor: CKQueryOperation.Cursor?
        (matchResults, cursor) = try await database.records(matching: query)
        for (_, result) in matchResults {
            if case .success(let record) = result { records.append(record) }
        }

        while let currentCursor = cursor {
            (matchResults, cursor) = try await database.records(continuingMatchFrom: currentCursor)
            for (_, result) in matchResults {
                if case .success(let record) = result { records.append(record) }
            }
        }
        return records
    }

    private static func push(saving: [CKRecord], deletingIDs: [CKRecord.ID]) async throws {
        guard !saving.isEmpty || !deletingIDs.isEmpty else { return }
        _ = try await database.modifyRecords(saving: saving, deleting: deletingIDs, savePolicy: .allKeys, atomically: true)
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
