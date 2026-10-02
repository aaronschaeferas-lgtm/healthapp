import Foundation

/// Unter welchen Einstellungen ein gesicherter Verlauf berechnet wurde. Weicht etwas davon ab, wird der
/// Verlauf komplett neu geladen (Belastung hängt an der max. Herzfrequenz, Erholung der letzten 30 Tage an
/// der Google-Verbindung). Der Schlaf-Grundbedarf gehört bewusst NICHT dazu – Schlafbedarf und Scores
/// werden nach jedem Laden ohnehin aus den Rohwerten neu berechnet (`DashboardViewModel.rescore`).
struct HealthHistoryConfig: Codable, Equatable {
    var maxHeartRate: Double
    var googleConnected: Bool
}

/// Gesicherter Verlauf (Schlaf, Erholung, Belastung). Beim Start kommen die Werte sofort von hier,
/// neu abgefragt werden nur die letzten Tage (siehe `DashboardViewModel.loadHistory`).
struct HealthHistorySnapshot: Codable {
    static let currentVersion = 1

    var version: Int
    var savedAt: Date
    var config: HealthHistoryConfig
    var sleep: [SleepMetrics]
    var recovery: [RecoveryMetrics]
    /// Ohne `heartRateSamples` – die stehen platzsparend in `heartRates` (gleiche Reihenfolge).
    var strain: [StrainMetrics]
    var heartRates: [HeartRateSeries]

    /// Pulswerte eines Tages kompakt: Sekunden seit Tagesbeginn und Schläge pro Minute.
    struct HeartRateSeries: Codable {
        var seconds: [Int]
        var bpm: [Double]
    }
}

/// Liest/schreibt den Verlauf als Datei im Cache-Ordner (kein Backup nötig, jederzeit neu ladbar).
/// Kodieren und Dateizugriff laufen abseits des Main Threads.
enum HealthHistoryCache {
    /// Pulsverläufe werden nur für die letzten Tage gesichert: Stress braucht 28 + 14 Tage, Workout-Details
    /// nur die aktuelle Woche. Ältere Tage behalten ihre fertigen Werte (Zonen, Score, Durchschnitt).
    static let heartRateDays = 50

    private static var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("HealthHistory.json")
    }

    static func load() async -> HealthHistorySnapshot? {
        await Task.detached(priority: .userInitiated) { () -> HealthHistorySnapshot? in
            guard let url = fileURL,
                  let data = try? Data(contentsOf: url),
                  let snapshot = try? JSONDecoder().decode(HealthHistorySnapshot.self, from: data),
                  snapshot.version == HealthHistorySnapshot.currentVersion,
                  snapshot.sleep.count == snapshot.recovery.count,
                  snapshot.sleep.count == snapshot.strain.count else { return nil }
            return restoringHeartRates(snapshot)
        }.value
    }

    static func save(sleep: [SleepMetrics], recovery: [RecoveryMetrics], strain: [StrainMetrics], config: HealthHistoryConfig) {
        Task.detached(priority: .utility) {
            guard let url = fileURL else { return }
            let snapshot = compacted(sleep: sleep, recovery: recovery, strain: strain, config: config)
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    static func clear() {
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Kompakte Pulswerte

    private static func compacted(sleep: [SleepMetrics], recovery: [RecoveryMetrics], strain: [StrainMetrics], config: HealthHistoryConfig) -> HealthHistorySnapshot {
        let cutoff = Calendar.current.date(byAdding: .day, value: -heartRateDays, to: Calendar.current.startOfDay(for: Date())) ?? .distantPast
        var strippedStrain: [StrainMetrics] = []
        var series: [HealthHistorySnapshot.HeartRateSeries] = []
        strippedStrain.reserveCapacity(strain.count)
        series.reserveCapacity(strain.count)
        for day in strain {
            if day.date >= cutoff {
                series.append(.init(
                    seconds: day.heartRateSamples.map { Int($0.date.timeIntervalSince(day.date).rounded()) },
                    bpm: day.heartRateSamples.map(\.bpm)
                ))
            } else {
                series.append(.init(seconds: [], bpm: []))
            }
            var copy = day
            copy.heartRateSamples = []
            strippedStrain.append(copy)
        }
        // Schlafphasen sind klein (rund 30 je Nacht), werden aber ebenfalls nur für die letzten Tage gebraucht.
        let strippedSleep = sleep.map { night -> SleepMetrics in
            guard night.date < cutoff else { return night }
            var copy = night
            copy.stageSamples = []
            return copy
        }
        return HealthHistorySnapshot(
            version: HealthHistorySnapshot.currentVersion,
            savedAt: Date(),
            config: config,
            sleep: strippedSleep,
            recovery: recovery,
            strain: strippedStrain,
            heartRates: series
        )
    }

    private static func restoringHeartRates(_ snapshot: HealthHistorySnapshot) -> HealthHistorySnapshot {
        var result = snapshot
        for index in result.strain.indices where index < snapshot.heartRates.count {
            let series = snapshot.heartRates[index]
            guard !series.seconds.isEmpty, series.seconds.count == series.bpm.count else { continue }
            let start = result.strain[index].date
            result.strain[index].heartRateSamples = zip(series.seconds, series.bpm).map { offset, bpm in
                HeartRateSample(date: start.addingTimeInterval(TimeInterval(offset)), bpm: bpm)
            }
        }
        result.heartRates = []
        return result
    }
}
