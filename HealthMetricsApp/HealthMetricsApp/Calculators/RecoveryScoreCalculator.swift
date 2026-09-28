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

    /// Analog zu `baseScore`, aber für Herzfrequenzvariabilität – anders als bei RHR ist hier ein
    /// HÖHERER Wert als die Baseline positiv (bessere Erholung), daher kein Vorzeichen-Trick im z-Score.
    /// `nil`, falls (noch) keine HRV-Daten/Baseline vorliegen, damit der Aufrufer sauber auf reinen
    /// RHR-Score zurückfallen kann statt eines irreführenden neutralen 50er-Werts.
    static func hrvScore(
        hrv: Double?, hrvBaselineMean: Double?, hrvBaselineStdDev: Double?
    ) -> Double? {
        guard let hrv, let hrvBaselineMean, let hrvBaselineStdDev else { return nil }
        let z = Statistics.zScore(value: hrv, mean: hrvBaselineMean, standardDeviation: hrvBaselineStdDev)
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
        hrv: Double? = nil, hrvBaselineMean: Double? = nil, hrvBaselineStdDev: Double? = nil,
        sleepPerformanceScore: Double?,
        respiratoryRate: Double?, respiratoryRateBaseline: Double?,
        skinTemperature: Double?, skinTemperatureBaseline: Double?,
        spo2: Double?
    ) -> Double {
        let rhrScore = baseScore(rhr: rhr, rhrBaselineMean: rhrBaselineMean, rhrBaselineStdDev: rhrBaselineStdDev)
        // Ohne HRV-Daten (z.B. noch keine 5 Tage Baseline) bleibt es beim reinen RHR-Score – kein
        // Rückfall auf einen neutralen 50er-Wert, der den kombinierten Score sonst künstlich verzerren würde.
        // Mit HRV-Daten fließt HRV stärker als RHR ein (60/40 statt 50/50): HRV bildet direkt das
        // Verhältnis von Sympathikus zu Parasympathikus ab und gilt physiologisch als der empfindlichere,
        // aussagekräftigere Erholungs-Marker der beiden – RHR ist eher ein gröberer, nachgelagerter Proxy
        // (steigt oft erst, wenn die Erholung schon spürbar beeinträchtigt ist). Dieselbe Gewichtung nutzt
        // z.B. auch WHOOP für seinen Recovery-Score.
        let base: Double
        if let hrvScoreValue = hrvScore(hrv: hrv, hrvBaselineMean: hrvBaselineMean, hrvBaselineStdDev: hrvBaselineStdDev) {
            base = 0.6 * hrvScoreValue + 0.4 * rhrScore
        } else {
            base = rhrScore
        }
        let afterSleep = base * sleepModifier(sleepPerformanceScore: sleepPerformanceScore)
        let penalties = respiratoryPenalty(current: respiratoryRate, baseline: respiratoryRateBaseline)
            + skinTemperaturePenalty(current: skinTemperature, baseline: skinTemperatureBaseline)
            + spo2Penalty(current: spo2)
        return Statistics.clamp(afterSleep - penalties, 0, 100)
    }
}
