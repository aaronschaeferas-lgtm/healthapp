import Foundation

/// Hält die API-Schlüssel für die KI-Funktionen der App im Schlüsselbund statt in UserDefaults (siehe
/// `KeychainStore`), nie im Code oder in Git:
/// - `geminiApiKey` (Google AI Studio): Standard für alle KI-Funktionen (Gemini, siehe `FitnessBriefingService`) –
///   kostenlos unter aistudio.google.com erstellbar.
/// - `claudeApiKey` (Anthropic, console.anthropic.com): optionaler Ersatz – liefert Gemini keine Antwort
///   (Überlastung, Fehler, Zeitüberschreitung), versucht die App es automatisch über Claude (`ClaudeService`).
///   Ist nur dieser Schlüssel hinterlegt, läuft alles direkt über Claude.
/// Beide lassen sich in den Einstellungen (Kalender & AyriAI) jederzeit ändern oder entfernen.
@MainActor
final class APIKeySettingsStore: ObservableObject {
    @Published var geminiApiKey: String {
        didSet { Self.store(geminiApiKey, forKey: Self.geminiKey) }
    }

    @Published var claudeApiKey: String {
        didSet { Self.store(claudeApiKey, forKey: Self.claudeKey) }
    }

    /// Workspace-ID (`wrkspc_…`) für Claude-Schlüssel, die keinem Workspace zugeordnet sind – wird dann als
    /// Header `anthropic-workspace-id` mitgeschickt. Kein Geheimnis, daher in UserDefaults.
    @Published var claudeWorkspaceID: String {
        didSet {
            let trimmed = claudeWorkspaceID.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.claudeWorkspaceKey)
            } else {
                UserDefaults.standard.set(trimmed, forKey: Self.claudeWorkspaceKey)
            }
        }
    }

    private static let geminiKey = "geminiApiKey"
    private static let claudeKey = "claudeApiKey"
    nonisolated private static let claudeWorkspaceKey = "hm.ai.claudeWorkspace"
    /// Früher für den (entfernten) Kassenzettel-Scan gespeicherter Anthropic-Schlüssel – wird beim Start
    /// aus dem Schlüsselbund entfernt.
    private static let legacyAnthropicKey = "anthropicApiKey"

    init() {
        self.geminiApiKey = KeychainStore.get(forKey: Self.geminiKey) ?? ""
        self.claudeApiKey = KeychainStore.get(forKey: Self.claudeKey) ?? ""
        self.claudeWorkspaceID = UserDefaults.standard.string(forKey: Self.claudeWorkspaceKey) ?? ""
        KeychainStore.delete(forKey: Self.legacyAnthropicKey)
    }

    private static func store(_ value: String, forKey key: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            KeychainStore.delete(forKey: key)
        } else {
            KeychainStore.set(trimmed, forKey: key)
        }
    }

    /// Aktueller Gemini-Schlüssel direkt aus dem Schlüsselbund (für Dienste ohne Zugriff auf den Store, Teil 16).
    nonisolated static var currentKey: String { KeychainStore.get(forKey: "geminiApiKey") ?? "" }

    /// Aktueller Claude-Schlüssel (Ersatz) direkt aus dem Schlüsselbund.
    nonisolated static var currentClaudeKey: String { KeychainStore.get(forKey: "claudeApiKey") ?? "" }

    /// Workspace-ID für Claude (leer = Schlüssel ist schon einem Workspace zugeordnet).
    nonisolated static var currentClaudeWorkspace: String { UserDefaults.standard.string(forKey: claudeWorkspaceKey) ?? "" }

    /// Mindestens ein Schlüssel hinterlegt – AyriAI ist nutzbar.
    nonisolated static var hasAnyKey: Bool {
        !currentKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !currentClaudeKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasGeminiKey: Bool { !geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var hasClaudeKey: Bool { !claudeApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
