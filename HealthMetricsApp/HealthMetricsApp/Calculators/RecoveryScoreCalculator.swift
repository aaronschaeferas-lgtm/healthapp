import Foundation

/// WHOOP-ähnliche Recovery-Berechnung: Ruheherzfrequenz gegen die persönliche 30-Tage-Baseline (z-Score → Sigmoid),
/// anschließend Modifikation durch Schlafqualität sowie Abzüge bei auffälliger Atemfrequenz, Hauttemperatur oder SpO2.
enum RecoveryScoreCalculator {

    /// RHR wird über einen z-Score gegen die persönliche Baseline auf 0-100 gemappt. Ein Sigmoid statt
    /// linearer Skalierung verhindert, dass einzelne Ausreißer den Score überproportional verzerren.
    static func baseScore(
        rhr: Double?, rhrBaselineMean: Double?, rhrBaselineStdDev: Double?
    ) -> Double {
        guard let rhr, let rhrBaselineMean, let rhrBaselineStdDev else { return 50 }
        // Niedrigere RHR als Baseline ist positiv → Vorzeichen im z-Score umgedreht.
        let z = Statistics.zScore(value: rhrBaselineMean, mean: rhr, standardDeviation: rhrBaselineStdDev)
        return Statistics.sigmoid(z, slope: 1.1) * 100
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
        rhr: Double?, rhrBaselineMean: Double?, rhrBaselineStdDev: Double?,
        sleepPerformanceScore: Double?,
        respiratoryRate: Double?, respiratoryRateBaseline: Double?,
        skinTemperature: Double?, skinTemperatureBaseline: Double?,
        spo2: Double?
    ) -> Double {
        let base = baseScore(rhr: rhr, rhrBaselineMean: rhrBaselineMean, rhrBaselineStdDev: rhrBaselineStdDev)
        let afterSleep = base * sleepModifier(sleepPerformanceScore: sleepPerformanceScore)
        let penalties = respiratoryPenalty(current: respiratoryRate, baseline: respiratoryRateBaseline)
            + skinTemperaturePenalty(current: skinTemperature, baseline: skinTemperatureBaseline)
            + spo2Penalty(current: spo2)
        return Statistics.clamp(afterSleep - penalties, 0, 100)
    }
}
