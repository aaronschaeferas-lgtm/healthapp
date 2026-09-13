import Foundation

/// Leichtgewichtiger Schnappschuss der heutigen Kennzahlen für die Home-Screen-Widgets (siehe
/// `DailyRingsWidget`/`SleepDetailWidget` in der Widget-Extension `HealthWidgets`). Die Extension läuft
/// als eigener Prozess ohne Zugriff auf den HealthKit-Datenbestand der App – deshalb schreibt die App
/// bei jedem Datenabgleich (`WidgetSyncService`) diesen Schnappschuss in die App-Group-UserDefaults,
/// von wo die Widgets ihn lesen.
struct WidgetSnapshot: Codable {
    var sleepScore: Int
    var recoveryScore: Int
    /// "gut" / "mittel" / "niedrig" – aus `RecoveryMetrics.RecoveryZone` abgeleitet.
    var recoveryZoneLabel: String
    var strainScore: Double
    /// Kurzer Statustext passend zur Erholungszone, z.B. "Bereit für Training".
    var statusText: String

    var sleepHours: Int
    var sleepMinutes: Int
    var bedTime: Date?
    var wakeTime: Date?
    /// Anteile an `timeInBed` (0-1), in der Reihenfolge Wach/Leicht/Tief/REM wie in der App-Detailansicht.
    var awakePercent: Double
    var lightPercent: Double
    var deepPercent: Double
    var remPercent: Double
    var sleepPerformancePercent: Int
    var deepSleepPercent: Int

    static let appGroupID = "group.com.example.HealthMetricsApp.shared"
    private static let key = "widget.snapshot"

    static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let defaults = UserDefaults(suiteName: Self.appGroupID),
              let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
