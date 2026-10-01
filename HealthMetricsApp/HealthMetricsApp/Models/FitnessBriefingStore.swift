import Foundation

/// Hält das zuletzt generierte Fitness-Briefing (siehe `FitnessBriefingService`) über UserDefaults
/// persistiert, damit es beim Tab-Wechsel oder Neustart der App sichtbar bleibt – aber nur für den Tag, an
/// dem es erstellt wurde: ab Mitternacht verfällt es automatisch (`expireIfStale`). Kein Geheimnis wie der
/// API-Schlüssel, daher UserDefaults statt Keychain.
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
        expireIfStale()
    }

    /// Entfernt ein Briefing von einem früheren Kalendertag (wird beim Start, beim Zurückkehren in die App
    /// und minütlich von `DashboardView` aufgerufen).
    func expireIfStale(now: Date = Date(), calendar: Calendar = .current) {
        guard text != nil || generatedAt != nil else { return }
        if let generatedAt, calendar.isDate(generatedAt, inSameDayAs: now) { return }
        text = nil
        generatedAt = nil
        UserDefaults.standard.removeObject(forKey: Self.textKey)
        UserDefaults.standard.removeObject(forKey: Self.dateKey)
    }

    func save(_ text: String) {
        self.text = text
        self.generatedAt = Date()
        UserDefaults.standard.set(text, forKey: Self.textKey)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.dateKey)
    }
}
