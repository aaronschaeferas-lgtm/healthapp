import Foundation

enum SleepStage: String, Codable {
    case inBed
    case awake
    case rem
    case core
    case deep
    case unspecified
}

/// Ein einzelnes HealthKit-Sample aus der Schlafphasen-Analyse (HKCategoryValueSleepAnalysis).
struct SleepStageSample: Identifiable, Codable, Equatable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    let stage: SleepStage

    var duration: TimeInterval { endDate.timeIntervalSince(startDate) }

    init(id: UUID = UUID(), startDate: Date, endDate: Date, stage: SleepStage) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.stage = stage
    }
}

/// Aggregierte und berechnete Schlafwerte für eine Nacht (WHOOP-ähnliches "Sleep Performance"-Modell).
struct SleepMetrics: Codable, Equatable {
    var date: Date

    var bedTime: Date?
    var wakeTime: Date?
    var stageSamples: [SleepStageSample]

    var timeInBed: TimeInterval
    var timeAsleep: TimeInterval
    var remDuration: TimeInterval
    var deepDuration: TimeInterval
    var coreDuration: TimeInterval
    var awakeDuration: TimeInterval

    /// Individueller Schlafbedarf inkl. Anpassung durch Schlafdefizit & Vortages-Belastung.
    var sleepNeed: TimeInterval
    var sleepDebt: TimeInterval

    var sleepEfficiency: Double
    var sleepConsistencyScore: Double
    var sleepSufficiencyScore: Double
    var sleepQualityScore: Double
    /// Gesamtscore (0-100), gewichtete Kombination der vier Teilscores.
    var sleepPerformanceScore: Double

    var remPercentage: Double { timeAsleep > 0 ? remDuration / timeAsleep : 0 }
    var deepPercentage: Double { timeAsleep > 0 ? deepDuration / timeAsleep : 0 }
}
