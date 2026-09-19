import Foundation

/// Hält die API-Schlüssel für die beiden KI-Funktionen der App – jeweils im Schlüsselbund gespeichert
/// statt in UserDefaults (siehe `KeychainStore`), nie im Code oder in Git:
/// - `apiKey` (Anthropic): Kassenzettel-Scan (Claude Vision, siehe `ReceiptScanService`).
/// - `geminiApiKey` (Google AI Studio): Fitness-Briefing (Gemini, siehe `FitnessBriefingService`) –
///   kostenlos unter aistudio.google.com erstellbar, daher hier statt Claude für den Fitness-Coach.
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

    @Published var geminiApiKey: String {
        didSet {
            if geminiApiKey.isEmpty {
                KeychainStore.delete(forKey: Self.geminiKey)
            } else {
                KeychainStore.set(geminiApiKey, forKey: Self.geminiKey)
            }
        }
    }

    private static let key = "anthropicApiKey"
    private static let geminiKey = "geminiApiKey"

    init() {
        self.apiKey = KeychainStore.get(forKey: Self.key) ?? ""
        self.geminiApiKey = KeychainStore.get(forKey: Self.geminiKey) ?? ""
    }

    var hasKey: Bool { !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var hasGeminiKey: Bool { !geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
