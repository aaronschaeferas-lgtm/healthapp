import SwiftUI

// Nachtgold · Seite „Erholung“ (design/nachtgold/components/Erholung): wächst als Kreis aus dem Zifferblatt.
// 1. Erster Bildschirm: Datum, Titel, Zifferblatt mit der Zone im Auge und Delta zu 7 Tagen, ein Satz, Zonen-Skala.
// 2. Was den Wert ausmacht: AyriAI-Satz, Zusammensetzung, Bausteine mit Urteil in Worten, Abzüge, Prüfungen.
// 3. Letzte 30 Tage in Zonenfarben.
// 4. So wird der Erholungswert berechnet (S-Kurve und Regeln), zugeklappt.
// 5. Fußzeile mit Quelle, Basis und Zeitpunkt.
// Die Rechnung kommt unverändert aus `RecoveryScoreCalculator` (Aufschlüsselung nur lesend).

struct NGRecoveryPage: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var googleConnected = false
    let onClose: () -> Void

    private var history: [RecoveryMetrics] { dataStore.recoveryHistory }
    private var day: RecoveryMetrics? { history.last }
    /// Die 30 Tage vor dem gezeigten Tag (Basis der Rechnung).
    private var baseline: [RecoveryMetrics] { Array(history.dropLast().suffix(30)) }

    var body: some View {
        NGAreaPage(kicker: day.map { PremiumFormat.headerDate($0.date) }, title: "Erholung", foot: foot, onClose: onClose,
                   zoomKey: "recovery") { available in
            firstScreen
                .frame(height: available)
        } rest: {
            if let day {
                breakdown(day)
                if history.count > 1 {
                    NGScoreHistory(values: historyValues, labels: historyLabels, delay: 1.0)
                }
            }
            NGDisclosure("So wird der Erholungswert berechnet") {
                Text("Jeder Baustein wird mit deinen eigenen letzten 30 Tagen verglichen. Wie weit du heute davon abweichst, übersetzt diese Kurve in Punkte.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
                NGScoreCurve(markers: curveMarkers, delay: 0.1)
                NGExplainRules(rules: Self.rules)
            }
        }
    }

    // MARK: - Erster Bildschirm

    private var score: Double? { day?.recoveryScore }

    private var zone: NGScoreZone { NGScoreZone.zone(for: score ?? 0, in: NGScoreZone.recovery) }

    private var tone: NGTone {
        guard let score else { return .gold }
        if score >= 67 { return .jade }
        if score >= 34 { return .gold }
        return .copper
    }

    private var firstScreen: some View {
        VStack(spacing: NGSpace.m) {
            Spacer(minLength: 0)
            NGTabDial(
                fill: (score ?? 0) / 100,
                tone: tone,
                showsMark: score != nil,
                label: score == nil ? "Erholung" : zone.label,
                value: score.map { VelaFormat.integer($0) } ?? "– –",
                sub: delta,
                subTone: tone,
                size: 252,
                instant: true,
                accessibilityText: score.map { "Erholung \(Int($0.rounded())) von 100, \(zone.label)" } ?? "Erholung, keine Daten"
            )
            .ngZoomTarget("recovery.dial", mode: .box)
            NGPageLead(text: lead)
                .ngZoomRest(2)
            Spacer(minLength: 0)
            if let score {
                NGZoneScale(value: score, delay: 0.7)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 6)
                    .ngZoomRest(3)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var delta: String? {
        guard let score else { return nil }
        let previous = Array(history.dropLast().suffix(7).map(\.recoveryScore))
        guard !previous.isEmpty else { return nil }
        let value = (score - previous.reduce(0, +) / Double(previous.count)).rounded()
        if value > 0 { return "▲ \(Int(value)) über Ø 7 Tage" }
        if value < 0 { return "▼ \(Int(-value)) unter Ø 7 Tage" }
        return "wie Ø 7 Tage"
    }

    private var lead: String {
        guard let score else { return "Für die letzte Nacht liegen noch keine Werte vor. Trag die Uhr beim Schlafen." }
        if score >= 85 { return "Ein wirklich guter Tag. Heute verträgst du hohe Intensität." }
        if score >= 72 { return "Besser erholt als an einem normalen Tag. Heute verträgst du hohe Intensität." }
        if score >= 67 { return "Ein normaler, guter Tag. Intensität ist drin." }
        if score >= 50 { return "Etwas weniger erholt als üblich. Moderat trainieren passt." }
        if score >= 34 { return "Weniger erholt als üblich. Halte es heute eher locker." }
        return "Dein Körper braucht heute Erholung. Lieber locker bewegen oder pausieren."
    }

    // MARK: - Bausteine

    private func calculatorBreakdown(_ day: RecoveryMetrics) -> RecoveryScoreCalculator.Breakdown {
        RecoveryScoreCalculator.breakdown(
            rhr: day.restingHeartRate, rhrHistory: baseline.compactMap(\.restingHeartRate),
            hrv: day.heartRateVariability, hrvHistory: baseline.compactMap(\.heartRateVariability),
            sleepPerformanceScore: day.sleepPerformanceScore,
            respiratoryRate: day.respiratoryRate, respiratoryRateBaseline: day.respiratoryRateBaseline,
            skinTemperature: day.skinTemperature, skinTemperatureBaseline: day.skinTemperatureBaseline,
            spo2: day.bloodOxygen
        )
    }

    private static func verdict(z: Double) -> (text: String, color: Color?) {
        if z >= 1.5 { return (text: "deutlich besser als üblich", color: NGColor.jadeLight) }
        if z >= 0.5 { return (text: "etwas besser als üblich", color: nil) }
        if z > -0.5 { return (text: "wie üblich", color: nil) }
        if z > -1.5 { return (text: "etwas schlechter als üblich", color: nil) }
        return (text: "deutlich schlechter als üblich", color: NGColor.copperLight)
    }

    /// Reihe der letzten 30 Nächte samt Labels für einen Wert.
    private func series(_ path: KeyPath<RecoveryMetrics, Double?>) -> (values: [Double], labels: [String]) {
        let calendar = Calendar.current
        let nights = history.suffix(30).filter { $0[keyPath: path] != nil }
        let values = nights.compactMap { $0[keyPath: path] }
        let labels = nights.map { calendar.isDateInToday($0.date) ? "Heute" : PremiumFormat.dayMonth($0.date) }
        return (values: values, labels: labels)
    }

    private func breakdown(_ day: RecoveryMetrics) -> some View {
        let parts = calculatorBreakdown(day)
        var rows: [NGBreakdownPart] = []

        // HRV (50 %)
        let hrvSeries = series(\.heartRateVariability)
        let hrvValues = baseline.compactMap(\.heartRateVariability)
        let hrvMean = hrvValues.isEmpty ? nil : Statistics.mean(hrvValues)
        let hrvSD = hrvValues.count >= 2 ? Statistics.standardDeviation(hrvValues) : nil
        if let part = parts.hrv, let z = part.z, let hrv = day.heartRateVariability {
            let verdict = Self.verdict(z: z)
            let diff = hrv - (hrvMean ?? hrv)
            rows.append(NGBreakdownPart(
                id: "hrv", label: "HRV", color: NGColor.gold, weight: RecoveryScoreCalculator.hrvWeight, score: part.score,
                verdict: verdict.text, verdictColor: verdict.color, gauge: .z(z),
                detail: "Deine HRV lag \(VelaFormat.integer(abs(diff))) ms \(diff >= 0 ? "über" : "unter") deiner Basis von \(VelaFormat.integer(hrvMean ?? hrv)) ms – \(verdict.text). Ein ganz normaler Wert ergibt 70 Punkte, je weiter darüber, desto mehr.",
                series: hrvSeries.values, labels: hrvSeries.labels,
                band: hrvMean.flatMap { mean in hrvSD.map { (mean - $0)...(mean + $0) } },
                bandLabel: hrvMean.flatMap { mean in hrvSD.map { "üblich \(VelaFormat.integer(mean - $0))–\(VelaFormat.integer(mean + $0)) ms" } },
                average: hrvMean, tone: .gold
            ))
        } else {
            rows.append(NGBreakdownPart(id: "hrv", label: "HRV", color: NGColor.gold, weight: RecoveryScoreCalculator.hrvWeight,
                                        sub: hrvValues.count < RecoveryScoreCalculator.minimumBaselineDays ? "Basis entsteht ab 5 Nächten" : nil,
                                        tone: .gold, missing: true))
        }

        // Ruhepuls (20 %)
        let rhrSeries = series(\.restingHeartRate)
        let rhrValues = baseline.compactMap(\.restingHeartRate)
        let rhrMean = rhrValues.isEmpty ? nil : Statistics.mean(rhrValues)
        let rhrSD = rhrValues.count >= 2 ? max(Statistics.standardDeviation(rhrValues), RecoveryScoreCalculator.minimumRHRStdDev) : nil
        if let part = parts.rhr, let z = part.z, let rhr = day.restingHeartRate {
            let verdict = Self.verdict(z: z)
            let diff = rhr - (rhrMean ?? rhr)
            rows.append(NGBreakdownPart(
                id: "rhr", label: "Ruhepuls", color: NGColor.jade, weight: RecoveryScoreCalculator.rhrWeight, score: part.score,
                verdict: verdict.text, verdictColor: verdict.color, gauge: .z(z),
                detail: abs(diff) < 0.5
                    ? "Dein Ruhepuls lag genau auf deiner Basis von \(VelaFormat.integer(rhrMean ?? rhr)) bpm."
                    : "Dein Ruhepuls lag \(VelaFormat.integer(abs(diff))) Schläge \(diff < 0 ? "unter" : "über") deiner Basis von \(VelaFormat.integer(rhrMean ?? rhr)) bpm. Niedriger ist hier besser.",
                series: rhrSeries.values, labels: rhrSeries.labels,
                band: rhrMean.flatMap { mean in rhrSD.map { (mean - $0)...(mean + $0) } },
                bandLabel: rhrMean.flatMap { mean in rhrSD.map { "üblich \(VelaFormat.integer(mean - $0))–\(VelaFormat.integer(mean + $0)) bpm" } },
                average: rhrMean, tone: .jade
            ))
        } else {
            rows.append(NGBreakdownPart(id: "rhr", label: "Ruhepuls", color: NGColor.jade, weight: RecoveryScoreCalculator.rhrWeight,
                                        tone: .jade, missing: true))
        }

        // Schlafleistung (30 %)
        let sleepScores = dataStore.sleepHistory.suffix(30).map(\.sleepPerformanceScore)
        let sleepAverage = sleepScores.isEmpty ? nil : Statistics.mean(sleepScores)
        if let sleep = parts.sleep {
            let verdict: String
            if sleep >= 80 { verdict = "gut geschlafen" }
            else if sleep >= 60 { verdict = "solide geschlafen" }
            else { verdict = "wenig erholsam" }
            let calendar = Calendar.current
            let nights = dataStore.sleepHistory.suffix(30)
            rows.append(NGBreakdownPart(
                id: "sleep", label: "Schlafleistung", color: NGColor.moon, weight: RecoveryScoreCalculator.sleepWeight, score: sleep,
                verdict: verdict, verdictColor: sleep < 60 ? NGColor.copperLight : nil,
                gauge: .score(sleep, normal: sleepAverage ?? 70),
                detail: "Der Schlafscore geht direkt ein: wie gut und wie ausreichend du letzte Nacht geschlafen hast.",
                series: nights.map(\.sleepPerformanceScore),
                labels: nights.map { calendar.isDateInToday($0.date) ? "Heute" : PremiumFormat.dayMonth($0.date) },
                average: sleepAverage, tone: .moon
            ))
        } else {
            rows.append(NGBreakdownPart(id: "sleep", label: "Schlafleistung", color: NGColor.moon, weight: RecoveryScoreCalculator.sleepWeight,
                                        tone: .moon, missing: true))
        }

        // Abzüge
        var deductions: [NGBreakdownPart] = []
        var checks: [String] = []
        if let rate = day.respiratoryRate, let base = day.respiratoryRateBaseline {
            let over = rate - base
            if parts.respiratoryPenalty > 0 {
                let rateSeries = series(\.respiratoryRate)
                deductions.append(NGBreakdownPart(
                    id: "resp", label: "Atemfrequenz erhöht", color: NGColor.alert,
                    points: -(parts.respiratoryPenalty * 10).rounded() / 10,
                    gauge: .threshold(over, threshold: 1.5, max: 3.5),
                    detail: "Deine Atemfrequenz lag \(VelaFormat.decimal(over, 1)) Atemzüge pro Minute über deinem Schnitt von \(VelaFormat.decimal(base, 1)). Ab 1,5 zieht das bis zu 8 Punkte ab. Das kommt selten vor, oft bei Stress, Alkohol oder einem beginnenden Infekt.",
                    sub: "+\(VelaFormat.decimal(over, 1)) /min über deinem Schnitt · zählt ab +1,5",
                    series: rateSeries.values, labels: rateSeries.labels,
                    band: (base - 1.5)...(base + 1.5), bandLabel: "Abzug ab \(VelaFormat.decimal(base + 1.5, 1)) /min",
                    average: base, decimals: 1, tone: .alert, isDeduction: true
                ))
            } else {
                checks.append("Atemfrequenz")
            }
        }
        if let temperature = day.skinTemperature, let base = day.skinTemperatureBaseline {
            let off = abs(temperature - base)
            if parts.skinTemperaturePenalty > 0 {
                deductions.append(NGBreakdownPart(
                    id: "temp", label: temperature > base ? "Hauttemperatur erhöht" : "Hauttemperatur niedrig", color: NGColor.alert,
                    points: -(parts.skinTemperaturePenalty * 10).rounded() / 10,
                    gauge: .threshold(off, threshold: 0.5, max: 1.3),
                    detail: "Deine Hauttemperatur lag \(VelaFormat.decimal(off, 1)) °C neben deinem Schnitt. Ab 0,5 °C zieht das bis zu 8 Punkte ab – oft ein frühes Zeichen für einen Infekt.",
                    sub: "\(PremiumFormat.signed(temperature - base, decimals: 1)) °C zu deinem Schnitt · zählt ab ±0,5",
                    tone: .alert, isDeduction: true
                ))
            } else {
                checks.append("Hauttemperatur")
            }
        }
        if let spo2 = day.bloodOxygen {
            if parts.spo2Penalty > 0 {
                deductions.append(NGBreakdownPart(
                    id: "spo2", label: "Blutsauerstoff niedrig", color: NGColor.alert,
                    points: -(parts.spo2Penalty * 10).rounded() / 10,
                    gauge: .threshold(100 - spo2, threshold: 8, max: 12),
                    detail: "Dein Blutsauerstoff lag in der Nacht bei \(VelaFormat.integer(spo2)) %. Unter 92 % zieht das bis zu 10 Punkte ab.",
                    sub: "\(VelaFormat.integer(spo2)) % · zählt unter 92 %",
                    tone: .alert, isDeduction: true
                ))
            } else {
                checks.append("Blutsauerstoff")
            }
        }

        return NGScoreBreakdown(
            summary: summary(rows: rows, deductions: deductions),
            parts: rows, deductions: deductions, checks: checks, total: day.recoveryScore, delay: 0.6
        )
    }

    /// Ein Satz aus den Bausteinen: erst der größte, dann Abzüge mit Namen.
    private func summary(rows: [NGBreakdownPart], deductions: [NGBreakdownPart]) -> String? {
        let present = rows.filter { !$0.missing }
        guard !present.isEmpty else { return nil }
        let above = present.filter { $0.score >= 72 }.count
        let below = present.filter { $0.score < 60 }
        var text: String
        if above == present.count {
            text = present.count == 1 ? "Der Baustein liegt über deinem Normal." : "Alle \(present.count == 3 ? "drei" : "zwei") Bausteine liegen über deinem Normal, am meisten zählt die HRV."
        } else if let weakest = below.min(by: { $0.score < $1.score }) {
            text = "Am meisten bremst heute \(weakest.id == "sleep" ? "der Schlaf" : (weakest.id == "rhr" ? "der Ruhepuls" : "die HRV"))."
        } else {
            text = "Die Bausteine liegen ungefähr bei deinem Normal, am meisten zählt die HRV."
        }
        if rows.contains(where: { $0.missing }) {
            text += " Ein Baustein fehlt heute, die anderen zählen dafür mehr."
        }
        for deduction in deductions {
            let points = VelaFormat.decimal(abs(deduction.points), abs(deduction.points).truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)
            text += " " + deduction.label.replacingOccurrences(of: " erhöht", with: "")
                .replacingOccurrences(of: " niedrig", with: "") + " kostet \(points) Punkte."
        }
        return text
    }

    // MARK: - Verlauf und Kurve

    private var historyValues: [Double] { history.suffix(30).map(\.recoveryScore) }

    private var historyLabels: [String] {
        let calendar = Calendar.current
        return history.suffix(30).map { calendar.isDateInToday($0.date) ? "Heute" : PremiumFormat.dayMonth($0.date) }
    }

    private var curveMarkers: [NGCurveMarker] {
        guard let day else { return [] }
        let parts = calculatorBreakdown(day)
        var markers: [NGCurveMarker] = []
        if let hrv = parts.hrv, let z = hrv.z {
            markers.append(NGCurveMarker(label: "HRV \(Int(hrv.score.rounded()))", z: z, score: hrv.score, tone: .gold, labelAbove: true))
        }
        if let rhr = parts.rhr, let z = rhr.z {
            markers.append(NGCurveMarker(label: "Ruhepuls \(Int(rhr.score.rounded()))", z: z, score: rhr.score, tone: .jade, labelAbove: false))
        }
        return markers
    }

    static let rules = [
        "Ein normaler Tag ergibt 70, nicht 50. Ab etwa 85 ist es ein wirklich guter Tag.",
        "HRV zählt 50 %, Schlaf 30 %, Ruhepuls 20 %. Die HRV wird logarithmisch verglichen, damit Ausschläge nach oben und unten gleich zählen.",
        "Atemfrequenz, Hauttemperatur und Blutsauerstoff geben nur Abzüge, und nur wenn sie deutlich auffallen.",
        "Fehlt ein Baustein, zählen die übrigen entsprechend mehr. Fehlt alles, steht der Wert neutral auf 50.",
        "Eine eigene Basis entsteht ab 5 Tagen mit Daten.",
        "Ist Google Health verbunden, kommen alle 30 Tage von dort. So stammen heute und deine Basis aus derselben Quelle."
    ]

    private var foot: String? {
        guard day != nil else { return nil }
        let nights = baseline.filter { $0.heartRateVariability != nil || $0.restingHeartRate != nil }.count
        let source = googleConnected ? "Google Health" : "Apple Health"
        return "\(source) · Basis aus \(nights) von \(max(baseline.count, 1)) Nächten"
    }
}
