import SwiftUI

/// Unterseite "Erholung" (Briefing 6.2): Hero, die Faktoren im Vergleich zum 30-Tage-Schnitt als von der
/// Mitte ausgehende Balken, die letzten 30 Tage nach Zone eingefärbt und "Dein Einfluss" aus den
/// Morgen-Check-ins.
struct RecoveryDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var checkIns: CheckInStore
    let onClose: () -> Void

    @State private var range: DetailRange = .day

    private var recovery: RecoveryMetrics? { dataStore.recoveryHistory.last }
    private var yesterday: RecoveryMetrics? { dataStore.recoveryHistory.dropLast().last }

    var body: some View {
        PremiumFocusScaffold(glow: .recovery, onClose: onClose) {
            DetailHeader(title: "Erholung", range: $range, info: .recovery, infoValues: infoValues, onBack: onClose)
        } sections: {
            let color = AppPalette.fillSuccess
            FocusSection("Überblick", color: color) { hero.fadeUp(0) }
            FocusSection("Faktoren", color: color) { factorsCard.fadeUp(1) }
            FocusSection("30 Tage", color: color) { last30Card.fadeUp(2) }
            FocusSection("Einfluss", color: color) {
                VStack(spacing: 16) {
                    influenceCard.fadeUp(3)
                    AskTopicChip(topic: .recovery).fadeUp(4)
                }
            }
        }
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

    // MARK: - Hero

    private var hero: some View {
        let weekValue = PremiumInsights.average(dataStore.recoveryHistory.map(\.recoveryScore))
        let value = range == .day ? recovery?.recoveryScore : weekValue
        return DetailHero(
            fraction: value.map { $0 / 100 },
            color: AppPalette.recoveryBand(value),
            status: PremiumInsights.recoveryStatus(value),
            value: value,
            unit: "%",
            caption: heroCaption,
            sentence: heroSentence
        )
    }

    private var heroCaption: String {
        if range == .week { return "Ø 7 Tage" }
        guard let today = recovery?.recoveryScore else { return "Keine Daten" }
        guard let previous = yesterday?.recoveryScore else { return "Heute" }
        return "\(PremiumFormat.signed(today - previous)) zu gestern"
    }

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
        if goodness >= -0.2 { return AppPalette.fillSuccess }
        if goodness >= -0.6 { return AppPalette.gold }
        return AppPalette.accentRed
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
                bar: bar, color: magnitude <= 1 ? AppPalette.fillSuccess : (magnitude <= 1.5 ? AppPalette.gold : AppPalette.accentRed),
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
                bar: bar, color: magnitude <= 0.3 ? AppPalette.fillSuccess : (magnitude <= 0.5 ? AppPalette.gold : AppPalette.accentRed),
                verdict: verdict, influence: "Einfluss niedrig",
                driverText: "", limiterText: "Die Hauttemperatur ist erhöht – achte auf erste Infektzeichen."
            ))
        }
        return result
    }

    private var factorsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            CardHeader(title: "Was deine Erholung ausmacht", trailing: "vs. 30-Tage-Ø", trailingIsLabel: true)
            if factors.isEmpty {
                Text("Sobald genug Messwerte für deinen 30-Tage-Schnitt vorliegen, siehst du hier, was deine Erholung bestimmt.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            } else {
                ForEach(factors) { factor in
                    factorRow(factor)
                }
            }
        }
        .playfulCard()
    }

    private func factorRow(_ factor: Factor) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: factor.icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(width: 20)
                Text(factor.title)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text(factor.value)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
            }
            CenterBar(value: factor.bar, color: factor.color)
            HStack {
                Text(factor.verdict)
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(factor.color)
                Spacer()
                Text(factor.influence)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
    }

    // MARK: - Letzte 30 Tage

    private var last30Card: some View {
        let days = Array(dataStore.recoveryHistory.suffix(30))
        let columns = days.enumerated().map { index, day in
            ChartColumn(
                id: index,
                value: max(day.recoveryScore, 3),
                color: PremiumInsights.recoveryZoneColor(day.recoveryScore).opacity(index == days.count - 1 ? 1 : 0.55),
                tooltipTitle: "\(PremiumFormat.weekdayShort(day.date)), \(PremiumFormat.dayMonth(day.date))",
                tooltipValue: "\(Int(day.recoveryScore.rounded())) % Erholung"
            )
        }
        let average = days.isEmpty ? nil : Statistics.mean(days.map(\.recoveryScore))
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Letzte 30 Tage", trailing: average.map { "Ø \(Int($0.rounded())) %" })
            ColumnChart(columns: columns, maxValue: 100, height: 130, spacing: 4, cornerRadius: 3, staggerStep: 0.012)
            ChartLegend(items: [
                ("67–100 %", AppPalette.recoveryHigh),
                ("34–66 %", AppPalette.recoveryMedium),
                ("0–33 %", AppPalette.recoveryLow),
            ])
        }
        .playfulCard()
    }

    // MARK: - Dein Einfluss

    private var influence: CheckInInfluence.Result {
        CheckInInfluence.compute(entries: checkIns.entries, recoveryHistory: dataStore.recoveryHistory, sleepHistory: dataStore.sleepHistory)
    }

    private var influenceCard: some View {
        let result = influence
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Dein Einfluss", trailing: result.isUnlocked ? "Aus \(result.totalCheckIns) Check-ins" : nil, trailingIsLabel: true)
            if !result.isUnlocked {
                lockedInfluence(result)
            } else if result.rows.isEmpty {
                Text("Noch zu wenige Wiederholungen: Ein Tag braucht mindestens \(CheckInInfluence.minimumOccurrences) Vorkommen (und genauso viele Tage ohne), damit ein Vergleich aussagekräftig ist.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("So verändert sich deine Erholung am Folgetag, wenn du im Check-in angibst …")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(result.rows.enumerated()), id: \.element.id) { index, row in
                    influenceRow(row, index: index)
                }
                if let top = result.rows.first {
                    InsightBox(text: influenceInsight(top), color: top.effect >= 0 ? AppPalette.fillSuccess : AppPalette.accentRed)
                }
            }
        }
        .playfulCard()
    }

    private func influenceColor(_ effect: Double) -> Color {
        if effect >= 0 { return AppPalette.fillSuccess }
        if effect >= -8 { return AppPalette.gold }
        return AppPalette.accentRed
    }

    private func influenceRow(_ row: CheckInInfluence.Row, index: Int) -> some View {
        let color = influenceColor(row.effect)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(row.tag)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("· \(row.count)×")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textMuted)
                Spacer()
                Text("\(PremiumFormat.signed(row.effect)) %")
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            SolidBar(fraction: min(abs(row.effect) / 15, 1), color: color, height: 5, delay: Double(index) * 0.06)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                Text("Noch \(result.remaining) Check-in\(result.remaining == 1 ? "" : "s") bis zu deiner persönlichen Auswertung")
                    .font(AppPalette.font(14.5, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SolidBar(fraction: Double(result.totalCheckIns) / Double(CheckInInfluence.minimumCheckIns), color: AppPalette.fillSuccess, height: 5)
            Text("Beantworte morgens in der Tour ein paar kurze Fragen – ab \(CheckInInfluence.minimumCheckIns) Check-ins siehst du hier, was deine Erholung am Folgetag hebt oder drückt.")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
