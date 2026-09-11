import Foundation

/// Hält den Anthropic-API-Schlüssel für den Kassenzettel-Scan (Claude Vision, siehe
/// `ReceiptScanService`) – im Schlüsselbund gespeichert statt in UserDefaults (siehe `KeychainStore`).
@MainActor
final class APIKeySettingsStore: ObservableObject {
    @Published var apiKey: String {
        didSet {
            if apiKey.isEmpty {
                KeychainStore.delete(forKey: Self.key)
            } else {
                KeychainStore.set(apiKey, forKey: Self.key)
            }
        }
    }

    private static let key = "anthropicApiKey"

    init() {
        self.apiKey = KeychainStore.get(forKey: Self.key) ?? ""
    }

    var hasKey: Bool { !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
