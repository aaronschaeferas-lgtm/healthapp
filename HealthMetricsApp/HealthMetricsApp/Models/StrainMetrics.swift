import Foundation

/// Herzfrequenz-Zonen nach Prozent der individuellen maximalen Herzfrequenz (%HRmax).
enum HeartRateZone: Int, Codable, CaseIterable, Hashable {
    case zone1 = 1, zone2, zone3, zone4, zone5

    var lowerBoundPercent: Double {
        switch self {
        case .zone1: return 0.50
        case .zone2: return 0.60
        case .zone3: return 0.70
        case .zone4: return 0.80
        case .zone5: return 0.90
        }
    }

    var upperBoundPercent: Double {
        switch self {
        case .zone1: return 0.60
        case .zone2: return 0.70
        case .zone3: return 0.80
        case .zone4: return 0.90
        case .zone5: return 1.20
        }
    }

    /// Gewichtung, mit der eine Minute in dieser Zone zum Strain-Rohwert beiträgt.
    var strainMultiplier: Double {
        switch self {
        case .zone1: return 0.5
        case .zone2: return 1.0
        case .zone3: return 2.0
        case .zone4: return 3.5
        case .zone5: return 5.0
        }
    }
}

struct HeartRateZoneDuration: Codable, Equatable {
    let zone: HeartRateZone
    var duration: TimeInterval
}

struct HeartRateSample: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let bpm: Double

    init(id: UUID = UUID(), date: Date, bpm: Double) {
        self.id = id
        self.date = date
        self.bpm = bpm
    }
}

struct WorkoutSummary: Identifiable, Codable, Equatable {
    let id: UUID
    var activityName: String
    var startDate: Date
    var endDate: Date
    var totalEnergyBurned: Double?   // kcal
    var totalDistance: Double?       // Meter
    var averageHeartRate: Double?
    var maxHeartRate: Double?
    var zoneDurations: [HeartRateZoneDuration]
    /// Anteil dieses Workouts am Tages-Strain (gleiche 0-21 Skala wie StrainMetrics.strainScore).
    var strainContribution: Double
}

/// Aggregierte und berechnete Belastungswerte für einen Tag (WHOOP-ähnliches "Strain"-Modell, Skala 0-21).
struct StrainMetrics: Codable, Equatable {
    var date: Date

    var heartRateSamples: [HeartRateSample]
    var zoneDurations: [HeartRateZoneDuration]
    var workouts: [WorkoutSummary]

    var averageHeartRate: Double?
    var maxHeartRate: Double?
    var activeEnergyBurned: Double?  // kcal
    var totalDistance: Double?       // Meter
    /// Fließt nicht in den Strain-Score ein, wird nur fürs Schritteziel in "Ziele" mitgeführt.
    var steps: Double?
    /// Über Health erfasste konsumierte Kalorien des Tages – fließt nicht in den Strain-Score ein,
    /// wird nur fürs Kalorienziel in "Ziele" mitgeführt.
    var dietaryEnergyConsumed: Double?  // kcal

    var strainScore: Double          // 0-21

    /// Unter dieser Schwelle gilt ein Tag als nicht vollständig getrackt (realistisch unmöglich für einen
    /// ganzen Tag) statt als tatsächlich sehr geringe Aufnahme – meist vergessene Mahlzeiten, nicht Diät.
    static let minimumReliableDietaryEnergyKcal: Double = 1000

    /// Ob `dietaryEnergyConsumed` für diesen Tag als vollständig genug erfasst gilt, um in Auswertungen
    /// (Energiebilanz, Wochendurchschnitt) einzufließen. Der LAUFENDE Tag gilt immer als zuverlässig: Die
    /// 1.000-kcal-Schwelle greift erst, wenn der Tag vorbei ist – tagsüber ist ein Wert darunter normal
    /// (Mahlzeiten folgen noch) und muss nachvollziehbar angezeigt werden.
    var isDietaryEnergyTrackedReliably: Bool {
        guard let dietaryEnergyConsumed else { return false }
        if Calendar.current.isDateInToday(date) { return true }
        return dietaryEnergyConsumed >= Self.minimumReliableDietaryEnergyKcal
    }

    /// `dietaryEnergyConsumed`, aber `nil` auch dann, wenn der Wert unrealistisch niedrig ist (siehe
    /// `isDietaryEnergyTrackedReliably`) – für alle Anzeigen/Berechnungen, die nicht durch einen
    /// unvollständig getrackten Tag verfälscht werden sollen. Statt der Zahl gehört dort eine Anmerkung hin.
    var reliableDietaryEnergyConsumed: Double? {
        isDietaryEnergyTrackedReliably ? dietaryEnergyConsumed : nil
    }
}
