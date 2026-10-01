import Foundation

/// Hält den API-Schlüssel für die KI-Funktion der App im Schlüsselbund statt in UserDefaults (siehe
/// `KeychainStore`), nie im Code oder in Git:
/// - `geminiApiKey` (Google AI Studio): Fitness-Briefing (Gemini, siehe `FitnessBriefingService`) –
///   kostenlos unter aistudio.google.com erstellbar.
/// Wird einmalig in den Einstellungen eingegeben; danach blendet `APIKeySettingsSheet` den Bereich aus.
@MainActor
final class APIKeySettingsStore: ObservableObject {
    @Published var geminiApiKey: String {
        didSet {
            if geminiApiKey.isEmpty {
                KeychainStore.delete(forKey: Self.geminiKey)
            } else {
                KeychainStore.set(geminiApiKey, forKey: Self.geminiKey)
            }
        }
    }

    private static let geminiKey = "geminiApiKey"
    /// Früher für den (entfernten) Kassenzettel-Scan gespeicherter Anthropic-Schlüssel – wird beim Start
    /// aus dem Schlüsselbund entfernt.
    private static let legacyAnthropicKey = "anthropicApiKey"

    init() {
        self.geminiApiKey = KeychainStore.get(forKey: Self.geminiKey) ?? ""
        KeychainStore.delete(forKey: Self.legacyAnthropicKey)
    }

    var hasGeminiKey: Bool { !geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
