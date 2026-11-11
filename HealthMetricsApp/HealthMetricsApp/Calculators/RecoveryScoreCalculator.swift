import Foundation

/// Erholungs-Score (0–100), ausgerichtet an den etablierten Vorbildern (Fitbit/Google "Tagesform",
/// Bevel Recovery, WHOOP Recovery). Alle drei folgen demselben Grundmuster, das diese Berechnung übernimmt:
///
/// 1. **HRV gegen die eigene Baseline** ist der Hauptfaktor – bewertet auf der logarithmierten Skala
///    (ln RMSSD). HRV ist rechtsschief verteilt; erst logarithmiert sind Ausschläge nach oben und unten
///    vergleichbar (Standard in der HRV-Forschung, z.B. Plews et al., und so auch von HRV4Training/Elite HRV
///    genutzt). Ohne Logarithmus zählte ein Tag 20 ms unter dem Schnitt deutlich härter als einer 20 ms darüber.
/// 2. **Ruhepuls gegen die eigene Baseline** als zweiter, gröberer Faktor.
/// 3. **Schlaf der letzten Nacht** als eigener gewichteter Anteil (statt wie vorher nur als Abschlag).
///
/// Entscheidend für die Größenordnung: Bei allen Vorbildern ergibt ein ganz normaler Tag (Werte genau auf
/// der Baseline) einen GUTEN Score um ~70 – nicht 50. Die frühere Berechnung hat die Baseline auf 50 %
/// gelegt, einen fehlenden Wert als neutrale 50 gewertet und Schlaf zusätzlich multiplikativ abgezogen –
/// dadurch lag der Score systematisch 30–40 Punkte unter Google Health/Bevel. Jetzt:
/// - Baseline-Tag → 70, +1 Standardabweichung → ~86, −1 → ~46, −2 → ~24.
/// - Standardabweichungen haben eine Untergrenze, damit ein zufällig sehr gleichmäßiger Monat nicht schon
///   winzige Abweichungen als Ausreißer wertet.
/// - Fehlt eine Komponente (z.B. noch keine 5 Tage Baseline), wird sie weggelassen und die übrigen werden
///   neu gewichtet, statt einen neutralen Platzhalter einzurechnen.
/// - Atemfrequenz, Hauttemperatur und SpO2 geben nur bei deutlichen Auffälligkeiten (Infekt-Anzeichen)
///   kleine Abzüge, wie bei WHOOP/Fitbit auch.
enum RecoveryScoreCalculator {

    /// Gewichte der drei Hauptkomponenten (HRV dominiert, wie bei allen Vorbildern).
    static let hrvWeight = 0.5
    static let rhrWeight = 0.2
    static let sleepWeight = 0.3

    /// Mindestanzahl Vortage für eine belastbare Baseline.
    static let minimumBaselineDays = 5

    /// Untergrenzen für die Streuung der Baseline: ln(HRV) ≈ 7 %, Ruhepuls 1,5 bpm.
    static let minimumLnHRVStdDev = 0.07
    static let minimumRHRStdDev = 1.5

    /// Bildet eine Abweichung in Standardabweichungen (positiv = besser erholt) auf 0–100 ab. Logistische
    /// Kurve, deren Mitte bewusst bei z = −0,85 liegt, damit z = 0 (normaler Tag) auf 70 landet.
    static func score(forZ z: Double) -> Double {
        Statistics.sigmoid(z + 0.85, slope: 1.0) * 100
    }

    /// HRV-Komponente: heutiger Wert gegen Mittelwert/Streuung der logarithmierten Vortage.
    static func hrvScore(hrv: Double?, history: [Double]) -> Double? {
        let validHistory = history.filter { $0 > 0 }
        guard let hrv, hrv > 0, validHistory.count >= minimumBaselineDays else { return nil }
        let lnHistory = validHistory.map { log($0) }
        let stdDev = max(Statistics.standardDeviation(lnHistory), minimumLnHRVStdDev)
        let z = (log(hrv) - Statistics.mean(lnHistory)) / stdDev
        return score(forZ: z)
    }

    /// Ruhepuls-Komponente: NIEDRIGER als die Baseline ist besser, daher umgedrehtes Vorzeichen.
    static func rhrScore(rhr: Double?, history: [Double]) -> Double? {
        let validHistory = history.filter { $0 > 0 }
        guard let rhr, rhr > 0, validHistory.count >= minimumBaselineDays else { return nil }
        let stdDev = max(Statistics.standardDeviation(validHistory), minimumRHRStdDev)
        let z = (Statistics.mean(validHistory) - rhr) / stdDev
        return score(forZ: z)
    }

    /// Erhöhte Atemfrequenz (nur nach oben – ein Anstieg ist das typische Infekt-Frühzeichen) ab 1,5
    /// Atemzügen/min über der Baseline, höchstens 8 Punkte.
    static func respiratoryPenalty(current: Double?, baseline: Double?) -> Double {
        guard let current, let baseline else { return 0 }
        let deviation = current - baseline
        guard deviation > 1.5 else { return 0 }
        return min((deviation - 1.5) * 4, 8)
    }

    /// Hauttemperatur mehr als 0,5 °C von der Baseline entfernt, höchstens 8 Punkte.
    static func skinTemperaturePenalty(current: Double?, baseline: Double?) -> Double {
        guard let current, let baseline else { return 0 }
        let deviation = abs(current - baseline)
        guard deviation > 0.5 else { return 0 }
        return min((deviation - 0.5) * 10, 8)
    }

    /// SpO2 unter 92 % (Nachtwerte von Fitbit/Pixel Watch liegen normal bei 94–99 %), höchstens 10 Punkte.
    static func spo2Penalty(current: Double?) -> Double {
        guard let current, current < 92 else { return 0 }
        return min((92 - current) * 3, 10)
    }

    /// - Parameters:
    ///   - hrvHistory / rhrHistory: die Tageswerte der Vortage (bis zu 30, ohne den heutigen Tag).
    static func recoveryScore(
        rhr: Double?, rhrHistory: [Double],
        hrv: Double?, hrvHistory: [Double],
        sleepPerformanceScore: Double?,
        respiratoryRate: Double?, respiratoryRateBaseline: Double?,
        skinTemperature: Double?, skinTemperatureBaseline: Double?,
        spo2: Double?
    ) -> Double {
        var components: [(score: Double, weight: Double)] = []
        if let hrvComponent = hrvScore(hrv: hrv, history: hrvHistory) {
            components.append((hrvComponent, hrvWeight))
        }
        if let rhrComponent = rhrScore(rhr: rhr, history: rhrHistory) {
            components.append((rhrComponent, rhrWeight))
        }
        if let sleepPerformanceScore, sleepPerformanceScore > 0 {
            components.append((Statistics.clamp(sleepPerformanceScore, 0, 100), sleepWeight))
        }

        let totalWeight = components.reduce(0) { $0 + $1.weight }
        // Ganz ohne verwertbare Daten (neuer Nutzer, noch keine Baseline, kein Schlaf) ein neutraler Wert.
        guard totalWeight > 0 else { return 50 }
        let base = components.reduce(0) { $0 + $1.score * $1.weight } / totalWeight

        let penalties = respiratoryPenalty(current: respiratoryRate, baseline: respiratoryRateBaseline)
            + skinTemperaturePenalty(current: skinTemperature, baseline: skinTemperatureBaseline)
            + spo2Penalty(current: spo2)
        return Statistics.clamp(base - penalties, 0, 100)
    }
    // MARK: - Aufschlüsselung (nur lesend, für die Erholungsseite)

    /// Ein Baustein mit seiner Abweichung (z, in Streuungen, positiv = besser) und seinem Teilwert.
    struct Part {
        let z: Double?
        let score: Double
    }

    /// Wie der Wert heute zustande kommt – dieselben Formeln wie `recoveryScore`, aber in Teilen.
    struct Breakdown {
        var hrv: Part?
        var rhr: Part?
        var sleep: Double?
        var respiratoryPenalty: Double
        var skinTemperaturePenalty: Double
        var spo2Penalty: Double
    }

    static func breakdown(
        rhr: Double?, rhrHistory: [Double],
        hrv: Double?, hrvHistory: [Double],
        sleepPerformanceScore: Double?,
        respiratoryRate: Double?, respiratoryRateBaseline: Double?,
        skinTemperature: Double?, skinTemperatureBaseline: Double?,
        spo2: Double?
    ) -> Breakdown {
        var result = Breakdown(
            hrv: nil, rhr: nil, sleep: nil,
            respiratoryPenalty: respiratoryPenalty(current: respiratoryRate, baseline: respiratoryRateBaseline),
            skinTemperaturePenalty: skinTemperaturePenalty(current: skinTemperature, baseline: skinTemperatureBaseline),
            spo2Penalty: spo2Penalty(current: spo2)
        )
        let validHRV = hrvHistory.filter { $0 > 0 }
        if let hrv, hrv > 0, validHRV.count >= minimumBaselineDays {
            let ln = validHRV.map { log($0) }
            let stdDev = max(Statistics.standardDeviation(ln), minimumLnHRVStdDev)
            let z = (log(hrv) - Statistics.mean(ln)) / stdDev
            result.hrv = Part(z: z, score: score(forZ: z))
        }
        let validRHR = rhrHistory.filter { $0 > 0 }
        if let rhr, rhr > 0, validRHR.count >= minimumBaselineDays {
            let stdDev = max(Statistics.standardDeviation(validRHR), minimumRHRStdDev)
            let z = (Statistics.mean(validRHR) - rhr) / stdDev
            result.rhr = Part(z: z, score: score(forZ: z))
        }
        if let sleepPerformanceScore, sleepPerformanceScore > 0 {
            result.sleep = Statistics.clamp(sleepPerformanceScore, 0, 100)
        }
        return result
    }
}

