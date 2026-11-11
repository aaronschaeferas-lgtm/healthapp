import Foundation

/// Berechnet den kardiovaskulären Strain (0-21) analog zu WHOOP: Zeit in HF-Zonen wird gewichtet aufsummiert
/// und über eine Sättigungskurve (exponentiell abnehmender Grenznutzen) auf die 0-21-Skala gemappt.
/// Dadurch braucht ein Anstieg von 18 auf 19 deutlich mehr Belastung als von 5 auf 6 – wie beim WHOOP-Strain.
enum StrainScoreCalculator {
    /// Kalibriert, sodass ein moderates ~45-60-minütiges Training (überwiegend Zone 2-4) einen Strain von
    /// ca. 10-12 ergibt, statt bereits bei einem moderaten Training den Maximalwert zu erreichen.
    private static let saturationConstant = 0.0065
    private static let maxStrain = 21.0

    static func score(forZoneDurations zoneDurations: [HeartRateZoneDuration]) -> Double {
        let rawLoad = zoneDurations.reduce(0.0) { partial, zoneDuration in
            partial + (zoneDuration.duration / 60) * zoneDuration.zone.strainMultiplier
        }
        let strain = maxStrain * (1 - exp(-saturationConstant * rawLoad))
        return Statistics.clamp(strain, 0, maxStrain)
    }

    static func score(forHeartRateSamples samples: [HeartRateSample], maxHeartRate: Double) -> (score: Double, zoneDurations: [HeartRateZoneDuration]) {
        let zones = HeartRateZoneCalculator.zoneDurations(for: samples, maxHeartRate: maxHeartRate)
        return (score(forZoneDurations: zones), zones)
    }
    // MARK: - Lesende Hilfen (Belastungsseite)

    /// Tageslast: Minuten je Zone × Punkte je Minute (dieselbe Summe wie in `score(forZoneDurations:)`).
    static func load(forZoneDurations zoneDurations: [HeartRateZoneDuration]) -> Double {
        zoneDurations.reduce(0.0) { $0 + ($1.duration / 60) * $1.zone.strainMultiplier }
    }

    /// Belastung 0–21 aus einer Tageslast (Sättigungskurve wie in `score(forZoneDurations:)`).
    static func strain(forLoad load: Double) -> Double {
        Statistics.clamp(maxStrain * (1 - exp(-saturationConstant * max(0, load))), 0, maxStrain)
    }

    /// Verlauf der Belastung über einen Tag: nach jedem Pulswert die bis dahin aufgelaufene Belastung (gleiche Regeln
    /// wie `HeartRateZoneCalculator`: Zeit zählt in der Zone des ersten Werts, Lücken über 15 Minuten zählen nicht).
    static func cumulative(samples: [HeartRateSample], maxHeartRate: Double) -> [(date: Date, strain: Double)] {
        guard samples.count > 1, maxHeartRate > 0 else { return [] }
        let sorted = samples.sorted { $0.date < $1.date }
        var load = 0.0
        var result: [(date: Date, strain: Double)] = [(date: sorted[0].date, strain: 0)]
        for index in 0..<(sorted.count - 1) {
            let current = sorted[index]
            let next = sorted[index + 1]
            let gap = next.date.timeIntervalSince(current.date)
            if gap > 0, gap <= 15 * 60,
               let zone = HeartRateZoneCalculator.zone(forPercentOfMax: current.bpm / maxHeartRate) {
                load += gap / 60 * zone.strainMultiplier
            }
            result.append((date: next.date, strain: strain(forLoad: load)))
        }
        return result
    }
}

