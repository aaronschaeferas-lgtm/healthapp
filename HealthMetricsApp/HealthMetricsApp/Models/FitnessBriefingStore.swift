import Foundation

/// Hält das zuletzt generierte Fitness-Briefing (siehe `FitnessBriefingService`) über UserDefaults
/// persistiert, damit es beim Tab-Wechsel oder Neustart der App sichtbar bleibt, bis ein neues erstellt
/// wird. Kein Geheimnis wie der API-Schlüssel, daher UserDefaults statt Keychain.
@MainActor
final class FitnessBriefingStore: ObservableObject {
    @Published var text: String?
    @Published var generatedAt: Date?

    private static let textKey = "fitnessBriefing.text"
    private static let dateKey = "fitnessBriefing.generatedAt"

    init() {
        text = UserDefaults.standard.string(forKey: Self.textKey)
        let interval = UserDefaults.standard.double(forKey: Self.dateKey)
        generatedAt = interval > 0 ? Date(timeIntervalSince1970: interval) : nil
    }

    func save(_ text: String) {
        self.text = text
        self.generatedAt = Date()
        UserDefaults.standard.set(text, forKey: Self.textKey)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.dateKey)
    }
}
