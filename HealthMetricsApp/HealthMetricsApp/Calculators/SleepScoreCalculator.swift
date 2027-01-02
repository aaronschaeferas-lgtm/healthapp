import Foundation

struct SleepScoreWeights {
    var sufficiency: Double = 0.45
    var consistency: Double = 0.20
    var efficiency: Double = 0.15
    var quality: Double = 0.20

    static let `default` = SleepScoreWeights()
}

/// WHOOP-ähnliche Sleep-Performance-Berechnung aus vier Teilscores: Suffizienz, Konsistenz, Effizienz, Qualität.
enum SleepScoreCalculator {

    // MARK: Sleep Need

    /// Individueller Schlafbedarf = Basisbedarf + aufgelaufenes Schlafdefizit (gedeckelt) + Mehrbedarf durch gestrige Belastung.
    static func sleepNeed(baseline: TimeInterval, trailingSleepDebt: TimeInterval, yesterdayStrain: Double?) -> TimeInterval {
        baseline + debtCarry(trailingSleepDebt: trailingSleepDebt) + strainBonus(strain: yesterdayStrain)
    }

    /// Anteil des Schlafdefizits, der in den Bedarf der nächsten Nacht einfließt: die Hälfte, höchstens
    /// 45 Min. (vorher das volle Defizit bis 90 Min. – ergab zusammen mit dem Belastungszuschlag
    /// unrealistische Bedarfe von 10 h und mehr). Einzeln abrufbar für die Aufschlüsselung "Dein
    /// Schlafbedarf heute Nacht" (siehe `SleepPlan`).
    static func debtCarry(trailingSleepDebt: TimeInterval) -> TimeInterval {
        Statistics.clamp(trailingSleepDebt * 0.5, 0, 45 * 60)
    }

    /// Mehrbedarf durch Belastung: bis zu 30 Min. bei Belastung 21.
    static func strainBonus(strain: Double?) -> TimeInterval {
        (strain.map { (Statistics.clamp($0, 0, 21) / 21.0) * 30 * 60 }) ?? 0
    }

    /// Durchschnittliches Schlafdefizit der letzten `days` Nächte. Mit `baseline` gegen den GRUNDbedarf
    /// gemessen statt gegen den (schon erhöhten) Bedarf der jeweiligen Nacht – sonst schaukelt sich der
    /// Bedarf selbst hoch: hoher Bedarf → großes Defizit → noch höherer Bedarf.
    static func trailingSleepDebt(from history: [SleepMetrics], baseline: TimeInterval? = nil, days: Int = 3) -> TimeInterval {
        let recent = history.suffix(days)
        guard !recent.isEmpty else { return 0 }
        let deficits = recent.map { max(0, (baseline ?? $0.sleepNeed) - $0.timeAsleep) }
        return Statistics.mean(deficits)
    }

    // MARK: Teilscores

    static func sufficiencyScore(timeAsleep: TimeInterval, sleepNeed: TimeInterval) -> Double {
        guard sleepNeed > 0 else { return 0 }
        return Statistics.clamp((timeAsleep / sleepNeed) * 100, 0, 100)
    }

    static func efficiencyScore(timeAsleep: TimeInterval, timeInBed: TimeInterval) -> Double {
        guard timeInBed > 0 else { return 0 }
        return Statistics.clamp((timeAsleep / timeInBed) * 100, 0, 100)
    }

    /// Konsistenz von Einschlaf- und Aufwachzeit über die letzten (bis zu) 4 Nächte inkl. der aktuellen.
    /// 0 Minuten Standardabweichung => 100 Punkte, ab 90 Minuten => 0 Punkte.
    static func consistencyScore(recentBedTimes: [Date], recentWakeTimes: [Date]) -> Double {
        guard recentBedTimes.count >= 2, recentWakeTimes.count >= 2 else { return 50 }
        let bedMinutes = recentBedTimes.map { DateHelpers.minutesFromNoonReference($0) }
        let wakeMinutes = recentWakeTimes.map { DateHelpers.minutesFromNoonReference($0) }
        let averageStdDev = (Statistics.standardDeviation(bedMinutes) + Statistics.standardDeviation(wakeMinutes)) / 2
        let score = 100 - (averageStdDev / 90) * 100
        return Statistics.clamp(score, 0, 100)
    }

    static func qualityScore(remPercentage: Double, deepPercentage: Double, awakeDuration: TimeInterval) -> Double {
        let remComponent = Statistics.triangularScore(value: remPercentage, ideal: 0.22, tolerance: 0.10)
        let deepComponent = Statistics.triangularScore(value: deepPercentage, ideal: 0.17, tolerance: 0.08)
        let awakeMinutes = awakeDuration / 60
        let continuityComponent = Statistics.clamp(100 - awakeMinutes * 2, 0, 100)
        return 0.40 * remComponent + 0.35 * deepComponent + 0.25 * continuityComponent
    }

    // MARK: Gesamtscore

    static func performanceScore(
        sufficiency: Double,
        consistency: Double,
        efficiency: Double,
        quality: Double,
        weights: SleepScoreWeights = .default
    ) -> Double {
        let score = sufficiency * weights.sufficiency
            + consistency * weights.consistency
            + efficiency * weights.efficiency
            + quality * weights.quality
        return Statistics.clamp(score, 0, 100)
    }
}
