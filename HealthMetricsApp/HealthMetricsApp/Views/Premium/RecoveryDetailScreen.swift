import SwiftUI

/// Vela · Seite „Erholung“: Detail-Gerüst mit Zeitraum (Woche/Monat/Jahr), Readout, Diagramm mit Scrubbing und
/// Normalbereich; darunter Einordnung, Einflussfaktoren gegen den 30-Tage-Schnitt und „Dein Einfluss“ aus den
/// Morgen-Check-ins.
struct RecoveryDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var checkIns: CheckInStore
    var parentTitle = "Körper"
    let onClose: () -> Void

    private var recovery: RecoveryMetrics? { dataStore.recoveryHistory.last }

    var body: some View {
        VelaDetailPage(
            title: "Erholung", parentTitle: parentTitle, rangeKey: "recovery", askTopic: .recovery,
            info: .recovery, infoValues: infoValues, series: series, onClose: onClose
        ) {
            Text(heroSentence)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            factorsSection
            influenceSection
        }
    }

    private var series: VelaDetailSeries {
        VelaDetailSeries(
            daily: dataStore.recoveryHistory.map { VelaDailyValue(date: $0.date, value: $0.recoveryScore) },
            domain: 0...100,
            unit: nil,
            state: { value in
                let state = VelaScoreState(score: value)
                return (text: state.word, color: state.textColor)
            },
            higherIsBetter: true
        )
    }

    /// Eigene Werte für die Erklärung (ⓘ).
    private var infoValues: [InfoValue] {
        guard let recovery else { return [] }
        var values = [InfoValue(label: "Erholung", value: "\(Int(recovery.recoveryScore.rounded())) %")]
        if let hrv = recovery.heartRateVariability {
            values.append(InfoValue(label: "HRV · Basis", value: "\(Int(hrv.rounded())) · \(recovery.heartRateVariabilityBaseline.map { "\(Int($0.rounded()))" } ?? "–") ms"))
        }
        if let rhr = recovery.restingHeartRate {
            values.append(InfoValue(label: "Ruhepuls · Basis", value: "\(Int(rhr.rounded())) · \(recovery.rhrBaselineMean.map { "\(Int($0.rounded()))" } ?? "–") bpm"))
        }
        if let sleep = recovery.sleepPerformanceScore {
            values.append(InfoValue(label: "Schlafleistung", value: "\(Int(sleep.rounded())) %"))
        }
        if let rate = recovery.respiratoryRate {
            values.append(InfoValue(label: "Atemfrequenz · Basis", value: "\(PremiumFormat.fix(rate)) · \(recovery.respiratoryRateBaseline.map { PremiumFormat.fix($0) } ?? "–") /min"))
        }
        return values
    }

    // MARK: - Einordnung

    private var heroSentence: String {
        guard let recovery else { return "Für heute liegen noch keine Erholungswerte vor." }
        let factors = self.factors
        let strongest = factors.max { $0.bar < $1.bar }
        let weakest = factors.min { $0.bar < $1.bar }
        if recovery.recoveryScore >= 67 {
            let driver = strongest.flatMap { $0.bar > 0.25 ? " \($0.driverText)" : nil } ?? ""
            return "Dein Körper ist bereit für Belastung." + driver
        }
        let limiter = weakest.flatMap { $0.bar < -0.2 ? " \($0.limiterText)" : nil } ?? ""
        if recovery.recoveryScore >= 34 {
            return "Solide, aber nicht voll erholt." + limiter
        }
        return "Dein Körper braucht heute Erholung." + limiter
    }

    // MARK: - Faktoren

    private struct Factor: Identifiable {
        let id: String
        let icon: String
        let title: String
        let value: String
        /// −1…1: rechts besser, links schlechter als der Schnitt.
        let bar: Double
        let color: Color
        let verdict: String
        let influence: String
        let driverText: String
        let limiterText: String
    }

    private static func color(forGoodness goodness: Double) -> Color {
        if goodness >= -0.2 { return VelaColor.stateHighText }
        if goodness >= -0.6 { return VelaColor.stateMid }
        return VelaColor.stateLowText
    }

    private static func verdict(z: Double, percent: Double?) -> String {
        if z > 1, let percent { return "\(PremiumFormat.signed(percent)) % über Normal" }
        if z < -1, let percent { return "\(PremiumFormat.signed(percent)) % unter Normal" }
        if z > 0.5 { return "leicht über Ø" }
        if z < -0.5 { return "leicht unter Ø" }
        return "im Normalbereich"
    }

    private var factors: [Factor] {
        guard let recovery else { return [] }
        var result: [Factor] = []

        if let hrv = recovery.heartRateVariability, let mean = recovery.heartRateVariabilityBaseline, mean > 0 {
            let sd = max(recovery.heartRateVariabilityBaselineStdDev ?? mean * 0.1, mean * 0.07)
            let z = (hrv - mean) / sd
            let bar = Statistics.clamp(z / 2.5, -1, 1)
            result.append(Factor(
                id: "hrv", icon: "heart", title: "HRV", value: "\(Int(hrv.rounded())) ms",
                bar: bar, color: Self.color(forGoodness: bar),
                verdict: Self.verdict(z: z, percent: (hrv - mean) / mean * 100), influence: "Einfluss hoch",
                driverText: "Die HRV zieht den Wert heute klar nach oben.",
                limiterText: "Vor allem die HRV liegt unter deinem Schnitt."
            ))
        }
        if let rhr = recovery.restingHeartRate, let mean = recovery.rhrBaselineMean {
            let sd = max(recovery.rhrBaselineStdDev ?? 2, 1.5)
            let z = (rhr - mean) / sd
            let bar = Statistics.clamp(-z / 2.5, -1, 1)
            let verdict: String
            if z > 1 { verdict = "erhöht (\(PremiumFormat.signed(rhr - mean)) bpm)" }
            else if z > 0.5 { verdict = "leicht erhöht" }
            else if z < -1 { verdict = "niedriger als sonst" }
            else { verdict = "im Normalbereich" }
            result.append(Factor(
                id: "rhr", icon: "heart", title: "Ruhepuls", value: "\(Int(rhr.rounded())) bpm",
                bar: bar, color: Self.color(forGoodness: bar), verdict: verdict, influence: "Einfluss mittel",
                driverText: "Dein Ruhepuls ist angenehm niedrig.",
                limiterText: "Dein Ruhepuls ist erhöht – oft ein Zeichen für Belastung oder einen Infekt."
            ))
        }
        let sleepScores = dataStore.sleepHistory.suffix(31).dropLast().map(\.sleepPerformanceScore)
        if let sleepScore = recovery.sleepPerformanceScore, sleepScores.count >= 5 {
            let mean = Statistics.mean(sleepScores)
            let sd = max(Statistics.standardDeviation(sleepScores), 5)
            let z = (sleepScore - mean) / sd
            let bar = Statistics.clamp(z / 2.5, -1, 1)
            result.append(Factor(
                id: "sleep", icon: "moon", title: "Schlafleistung", value: "\(Int(sleepScore.rounded())) %",
                bar: bar, color: Self.color(forGoodness: bar),
                verdict: Self.verdict(z: z, percent: nil), influence: "Einfluss mittel",
                driverText: "Vor allem dein Schlaf trägt dazu bei.",
                limiterText: "Der Schlaf bremst den Wert heute."
            ))
        }
        if let rate = recovery.respiratoryRate, let baseline = recovery.respiratoryRateBaseline {
            let deviation = rate - baseline
            let magnitude = abs(deviation)
            let bar = magnitude <= 0.7 ? 0 : -min(magnitude / 3, 1)
            let verdict = magnitude <= 1 ? "im Normalbereich" : (magnitude <= 1.5 ? (deviation > 0 ? "leicht erhöht" : "leicht erniedrigt") : (deviation > 0 ? "erhöht" : "erniedrigt"))
            result.append(Factor(
                id: "resp", icon: "wind", title: "Atemfrequenz", value: "\(PremiumFormat.fix(rate)) /min",
                bar: bar, color: magnitude <= 1 ? VelaColor.stateHighText : (magnitude <= 1.5 ? VelaColor.stateMid : VelaColor.stateLowText),
                verdict: verdict, influence: "Einfluss niedrig",
                driverText: "", limiterText: "Die Atemfrequenz weicht von deinem Normalwert ab."
            ))
        }
        if let temperature = recovery.skinTemperature, let baseline = recovery.skinTemperatureBaseline {
            let deviation = temperature - baseline
            let magnitude = abs(deviation)
            let bar = magnitude <= 0.15 ? 0 : -min(magnitude, 1)
            let verdict = magnitude <= 0.3 ? "im Normalbereich" : (magnitude <= 0.5 ? (deviation > 0 ? "leicht erhöht" : "leicht erniedrigt") : (deviation > 0 ? "erhöht" : "erniedrigt"))
            result.append(Factor(
                id: "temp", icon: "thermometer.medium", title: "Hauttemperatur", value: "\(PremiumFormat.signed(deviation, decimals: 1)) °C",
                bar: bar, color: magnitude <= 0.3 ? VelaColor.stateHighText : (magnitude <= 0.5 ? VelaColor.stateMid : VelaColor.stateLowText),
                verdict: verdict, influence: "Einfluss niedrig",
                driverText: "", limiterText: "Die Hauttemperatur ist erhöht – achte auf erste Infektzeichen."
            ))
        }
        return result
    }

    private var factorsSection: some View {
        VelaDetailSection("Was deine Erholung ausmacht", trailing: "vs. 30-Tage-Ø") {
            if factors.isEmpty {
                Text("Sobald genug Messwerte für deinen 30-Tage-Schnitt vorliegen, siehst du hier, was deine Erholung bestimmt.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(VelaSpace.s4)
            } else {
                ForEach(Array(factors.enumerated()), id: \.element.id) { index, factor in
                    VelaFactorRow(title: factor.title, value: factor.value, delta: factor.verdict,
                                  deltaColor: Self.factorColor(factor.bar))
                    if index < factors.count - 1 { VelaListDivider() }
                }
            }
        }
    }

    /// Gut = Tide, ungünstig = Ember, sonst neutral.
    private static func factorColor(_ bar: Double) -> Color {
        if bar > 0.2 { return VelaColor.stateHighText }
        if bar < -0.2 { return VelaColor.stateLowText }
        return VelaColor.textTertiary
    }

    // MARK: - Dein Einfluss

    private var influence: CheckInInfluence.Result {
        CheckInInfluence.compute(entries: checkIns.entries, recoveryHistory: dataStore.recoveryHistory, sleepHistory: dataStore.sleepHistory)
    }

    private var influenceSection: some View {
        let result = influence
        return VelaDetailSection("Dein Einfluss", trailing: result.isUnlocked ? "Aus \(result.totalCheckIns) Check-ins" : nil) {
            if !result.isUnlocked {
                lockedInfluence(result)
                    .padding(VelaSpace.s4)
            } else if result.rows.isEmpty {
                Text("Noch zu wenige Wiederholungen: Ein Tag braucht mindestens \(CheckInInfluence.minimumOccurrences) Vorkommen (und genauso viele Tage ohne), damit ein Vergleich aussagekräftig ist.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(VelaSpace.s4)
            } else {
                Text("So verändert sich deine Erholung am Folgetag, wenn du im Check-in angibst …")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding([.horizontal, .top], VelaSpace.s4)
                ForEach(Array(result.rows.enumerated()), id: \.element.id) { index, row in
                    VelaFactorRow(title: row.tag, value: "\(row.count)×", delta: VelaFormat.signed(row.effect) + " %",
                                  deltaColor: row.effect >= 0 ? VelaColor.stateHighText : VelaColor.stateLowText)
                    if index < result.rows.count - 1 { VelaListDivider() }
                }
                if let top = result.rows.first {
                    Text(.init(influenceInsight(top)))
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(VelaSpace.s4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(VelaColor.bgRaised)
                }
            }
        }
    }

    private func influenceInsight(_ row: CheckInInfluence.Row) -> String {
        let magnitude = Int(abs(row.effect).rounded())
        if row.effect >= 0 {
            return "Nach **\(row.tag)** liegt deine Erholung am Folgetag im Schnitt **\(magnitude) % höher** – das lohnt sich zu wiederholen."
        }
        return "Nach **\(row.tag)** liegt deine Erholung am Folgetag im Schnitt **\(magnitude) % niedriger** als an anderen Tagen."
    }

    private func lockedInfluence(_ result: CheckInInfluence.Result) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(spacing: VelaSpace.s2) {
                VelaIcon(name: .lock, size: 18).foregroundStyle(VelaColor.textSecondary)
                Text("Noch \(result.remaining) Check-in\(result.remaining == 1 ? "" : "s") bis zu deiner persönlichen Auswertung")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VelaMeter(value: Double(result.totalCheckIns), goal: Double(CheckInInfluence.minimumCheckIns),
                      ticks: CheckInInfluence.minimumCheckIns, height: 12,
                      accessibilityText: "\(result.totalCheckIns) von \(CheckInInfluence.minimumCheckIns) Check-ins")
            Text("Beantworte morgens in der Tour ein paar kurze Fragen – ab \(CheckInInfluence.minimumCheckIns) Check-ins siehst du hier, was deine Erholung am Folgetag hebt oder drückt.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
