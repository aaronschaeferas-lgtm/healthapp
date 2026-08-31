import Foundation

struct RecoveryScoreWeights {
    var hrv: Double = 0.65
    var rhr: Double = 0.35

    static let `default` = RecoveryScoreWeights()
}

/// WHOOP-ähnliche Recovery-Berechnung: HRV & RHR gegen die persönliche 30-Tage-Baseline (z-Score → Sigmoid),
/// anschließend Modifikation durch Schlafqualität sowie Abzüge bei auffälliger Atemfrequenz, Hauttemperatur oder SpO2.
enum RecoveryScoreCalculator {

    /// HRV (Hauptfaktor) und RHR werden über einen z-Score gegen die persönliche Baseline auf 0-100 gemappt.
    /// Ein Sigmoid statt linearer Skalierung verhindert, dass einzelne Ausreißer den Score überproportional verzerren.
    static func baseScore(
        hrv: Double?, hrvBaselineMean: Double?, hrvBaselineStdDev: Double?,
        rhr: Double?, rhrBaselineMean: Double?, rhrBaselineStdDev: Double?,
        weights: RecoveryScoreWeights = .default
    ) -> Double {
        var components: [(score: Double, weight: Double)] = []

        if let hrv, let hrvBaselineMean, let hrvBaselineStdDev {
            let z = Statistics.zScore(value: hrv, mean: hrvBaselineMean, standardDeviation: hrvBaselineStdDev)
            components.append((Statistics.sigmoid(z, slope: 1.1) * 100, weights.hrv))
        }
        if let rhr, let rhrBaselineMean, let rhrBaselineStdDev {
            // Niedrigere RHR als Baseline ist positiv → Vorzeichen im z-Score umgedreht.
            let z = Statistics.zScore(value: rhrBaselineMean, mean: rhr, standardDeviation: rhrBaselineStdDev)
            components.append((Statistics.sigmoid(z, slope: 1.1) * 100, weights.rhr))
        }

        guard !components.isEmpty else { return 50 }
        let totalWeight = components.reduce(0) { $0 + $1.weight }
        guard totalWeight > 0 else { return 50 }
        return components.reduce(0) { $0 + $1.score * $1.weight } / totalWeight
    }

    /// Schlecht ausgeschlafen (Sleep-Performance < 70%) senkt die Erholung um bis zu 15%.
    static func sleepModifier(sleepPerformanceScore: Double?) -> Double {
        guard let sleepPerformanceScore, sleepPerformanceScore < 70 else { return 1.0 }
        return 0.85 + 0.15 * (sleepPerformanceScore / 100)
    }

    static func respiratoryPenalty(current: Double?, baseline: Double?) -> Double {
        guard let current, let baseline else { return 0 }
        let deviation = abs(current - baseline)
        guard deviation > 2 else { return 0 }
        return min((deviation - 2) * 3, 15)
    }

    static func skinTemperaturePenalty(current: Double?, baseline: Double?) -> Double {
        guard let current, let baseline else { return 0 }
        let deviation = abs(current - baseline)
        guard deviation > 0.7 else { return 0 }
        return min((deviation - 0.7) * 10, 15)
    }

    static func spo2Penalty(current: Double?) -> Double {
        guard let current, current < 94 else { return 0 }
        return min((94 - current) * 4, 25)
    }

    static func recoveryScore(
        hrv: Double?, hrvBaselineMean: Double?, hrvBaselineStdDev: Double?,
        rhr: Double?, rhrBaselineMean: Double?, rhrBaselineStdDev: Double?,
        sleepPerformanceScore: Double?,
        respiratoryRate: Double?, respiratoryRateBaseline: Double?,
        skinTemperature: Double?, skinTemperatureBaseline: Double?,
        spo2: Double?
    ) -> Double {
        let base = baseScore(
            hrv: hrv, hrvBaselineMean: hrvBaselineMean, hrvBaselineStdDev: hrvBaselineStdDev,
            rhr: rhr, rhrBaselineMean: rhrBaselineMean, rhrBaselineStdDev: rhrBaselineStdDev
        )
        let afterSleep = base * sleepModifier(sleepPerformanceScore: sleepPerformanceScore)
        let penalties = respiratoryPenalty(current: respiratoryRate, baseline: respiratoryRateBaseline)
            + skinTemperaturePenalty(current: skinTemperature, baseline: skinTemperatureBaseline)
            + spo2Penalty(current: spo2)
        return Statistics.clamp(afterSleep - penalties, 0, 100)
    }
}
