import Foundation

/// Hält den gemeinsamen "Haushalts-Code" für den Budget-&-Einkauf-Sync (siehe `CloudSyncService`)
/// sowie den Sync-Status. Der Code selbst ist kein Geheimnis (bestimmt nur den Firestore-Pfad
/// `households/{code}/…`, unter dem die Daten des Haushalts liegen) – daher UserDefaults statt
/// Keychain, anders als der Anthropic-API-Schlüssel in `APIKeySettingsStore`.
@MainActor
final class HouseholdSyncStore: ObservableObject {
    @Published var householdCode: String {
        didSet { defaults.set(householdCode, forKey: Self.codeKey) }
    }
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncError: String?
    @Published private(set) var lastSyncDate: Date?

    private let defaults: UserDefaults
    private static let codeKey = "householdSync.code"
    private static let lastSyncKey = "householdSync.lastSyncDate"

    var isEnabled: Bool { !householdCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.householdCode = defaults.string(forKey: Self.codeKey) ?? ""
        self.lastSyncDate = defaults.object(forKey: Self.lastSyncKey) as? Date
    }

    /// Manuell ausgelöst (vom Aktualisieren-Button auf dem Dashboard) – kein Hintergrund-/Push-Sync.
    func sync(with budgetStore: BudgetStore) async {
        guard isEnabled, !isSyncing else { return }
        isSyncing = true
        lastSyncError = nil
        do {
            try await CloudSyncService.sync(code: householdCode, budgetStore: budgetStore)
            lastSyncDate = Date()
            defaults.set(lastSyncDate, forKey: Self.lastSyncKey)
        } catch {
            lastSyncError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isSyncing = false
    }
}
