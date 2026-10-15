import SwiftUI

/// Unterseite "Schlaf" (Briefing 6.1): Schlafleistung als Hero, Kennzahlen, Schlafphasen (Hypnogramm +
/// Anteile), der Schlafbedarf für heute Nacht aus dem gemeinsamen `SleepPlan`, Puls in der Nacht und die
/// letzten 7 Nächte.
struct SleepDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let onClose: () -> Void

    @State private var range: DetailRange = .day

    private var sleep: SleepMetrics? { dataStore.sleepHistory.last }
    private var plan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }

    var body: some View {
        PremiumFocusScaffold(glow: .sleep, onClose: onClose) {
            DetailHeader(title: "Schlaf", range: $range, info: .sleep, infoValues: infoValues, onBack: onClose)
        } sections: {
            let color = AppPalette.accentBlue
            FocusSection("Überblick", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    hero.fadeUp(0)
                    tiles.fadeUp(1)
                }
            }
            FocusSection("Phasen", color: color) { stagesCard.fadeUp(2) }
            FocusSection("Bedarf", color: color) { needCard.fadeUp(3) }
            FocusSection("Herzfrequenz", color: color) { heartRateCard.fadeUp(4) }
            FocusSection("Nächte", color: color) {
                VStack(spacing: 16) {
                    lastNightsCard.fadeUp(5)
                    AskTopicChip(topic: .sleep).fadeUp(6)
                }
            }
        }
    }

    /// Eigene Werte für die Erklärung (ⓘ).
    private var infoValues: [InfoValue] {
        guard let sleep else { return [] }
        let plan = self.plan
        return [
            InfoValue(label: "Schlafleistung", value: "\(Int(sleep.sleepPerformanceScore.rounded())) %"),
            InfoValue(label: "Dauer (45 %)", value: "\(Int(sleep.sleepSufficiencyScore.rounded())) Punkte"),
            InfoValue(label: "Regelmäßigkeit (20 %)", value: "\(Int(sleep.sleepConsistencyScore.rounded())) Punkte"),
            InfoValue(label: "Effizienz (15 %)", value: "\(Int(sleep.sleepEfficiency.rounded())) Punkte"),
            InfoValue(label: "Qualität (20 %)", value: "\(Int(sleep.sleepQualityScore.rounded())) Punkte"),
            InfoValue(label: "Geschlafen / Bedarf", value: "\(PremiumFormat.duration(sleep.timeAsleep)) / \(PremiumFormat.duration(sleep.sleepNeed)) h"),
            InfoValue(label: "Bettzeit heute", value: PremiumFormat.time(plan.bedtime)),
        ]
    }

    // MARK: - Hero

    private var hero: some View {
        let weekValue = PremiumInsights.average(dataStore.sleepHistory.map(\.sleepPerformanceScore))
        let value = range == .day ? sleep?.sleepPerformanceScore : weekValue
        return DetailHero(
            fraction: value.map { $0 / 100 },
            color: AppPalette.accentBlue,
            status: PremiumInsights.sleepStatus(value),
            value: value,
            unit: "%",
            caption: heroCaption,
            sentence: heroSentence
        )
    }

    private var heroCaption: String {
        if range == .week { return "Ø 7 Tage" }
        guard let sleep else { return "Keine Daten" }
        return "\(PremiumFormat.duration(sleep.timeAsleep)) von \(PremiumFormat.duration(sleep.sleepNeed)) h Bedarf"
    }

    private var heroSentence: String {
        guard let sleep, sleep.timeAsleep > 0 else { return "Für die letzte Nacht liegen noch keine Schlafdaten vor." }
        let score = sleep.sleepPerformanceScore
        let prefix: String
        if score >= 85 { prefix = "Erholsame Nacht" }
        else if score >= 70 { prefix = "Ordentliche Nacht" }
        else if score >= 50 { prefix = "Durchwachsene Nacht" }
        else { prefix = "Kurze Nacht" }
        let deepClause = deepSleepMostlyEarly(sleep) ? " mit viel Tiefschlaf in der ersten Hälfte." : "."
        let missing = Int(((sleep.sleepNeed - sleep.timeAsleep) / 60).rounded())
        let need = missing > 5 ? " \(missing) Min. fehlen zu deinem Bedarf." : " Dein Schlafbedarf ist gedeckt."
        return prefix + deepClause + need
    }

    private func deepSleepMostlyEarly(_ sleep: SleepMetrics) -> Bool {
        guard let start = sleep.bedTime, let end = sleep.wakeTime, sleep.deepDuration > 0 else { return false }
        let middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
        let early = sleep.stageSamples
            .filter { $0.stage == .deep }
            .reduce(0.0) { total, sample in
                let clippedEnd = min(sample.endDate, middle)
                return total + max(0, clippedEnd.timeIntervalSince(sample.startDate))
            }
        return early / sleep.deepDuration >= 0.6
    }

    // MARK: - Kacheln

    private var tiles: some View {
        TileGrid(tiles: [
            MetricTile(label: "Einschlafen", value: latencyText),
            MetricTile(label: "Effizienz", value: sleep.map { "\(Int($0.sleepEfficiency.rounded())) %" } ?? "–"),
            MetricTile(label: "Regelmäßigkeit", value: sleep.map { "\(Int($0.sleepConsistencyScore.rounded())) %" } ?? "–"),
            MetricTile(label: "Wachphasen", value: wakeText),
        ])
    }

    private var latencyText: String {
        guard let sleep, let bedTime = sleep.bedTime else { return "–" }
        let onset = sleep.stageSamples
            .filter { [.rem, .core, .deep, .unspecified].contains($0.stage) }
            .map(\.startDate)
            .min()
        guard let onset else { return "–" }
        return "\(max(0, Int((onset.timeIntervalSince(bedTime) / 60).rounded()))) Min"
    }

    private var wakeText: String {
        guard let sleep else { return "–" }
        let count = sleep.stageSamples.filter { $0.stage == .awake }.count
        return "\(count) · \(Int((sleep.awakeDuration / 60).rounded())) Min"
    }

    // MARK: - Schlafphasen

    private var stagesCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Schlafphasen", trailing: nightRangeText)
            if let sleep, let start = sleep.bedTime, let end = sleep.wakeTime, end > start {
                HypnogramBlocks(samples: sleep.stageSamples, start: start, end: end)
                let total = max(sleep.timeAsleep + sleep.awakeDuration, 1)
                let longest = max(sleep.deepDuration, sleep.remDuration, sleep.coreDuration, sleep.awakeDuration, 1)
                VStack(spacing: 14) {
                    stageRow("Tief", duration: sleep.deepDuration, total: total, longest: longest, color: AppPalette.sleepDeep, index: 0)
                    stageRow("REM", duration: sleep.remDuration, total: total, longest: longest, color: AppPalette.sleepREM, index: 1)
                    stageRow("Leicht", duration: sleep.coreDuration, total: total, longest: longest, color: AppPalette.sleepLight, index: 2)
                    stageRow("Wach", duration: sleep.awakeDuration, total: total, longest: longest, color: AppPalette.textMuted, index: 3)
                }
            } else {
                emptyText("Für die letzte Nacht liegen keine Schlafphasen vor.")
            }
        }
        .playfulCard()
    }

    private var nightRangeText: String? {
        guard let start = sleep?.bedTime, let end = sleep?.wakeTime else { return nil }
        return "\(PremiumFormat.time(start)) – \(PremiumFormat.time(end))"
    }

    /// Anteil als Zahl, Balkenlänge relativ zur längsten Phase (die füllt den Balken fast ganz).
    private func stageRow(_ label: String, duration: TimeInterval, total: TimeInterval, longest: TimeInterval, color: Color, index: Int) -> some View {
        let fraction = duration / total
        return VStack(spacing: 7) {
            HStack(spacing: 6) {
                Text(label)
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                Text("\(Int((fraction * 100).rounded())) %")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(color)
                Spacer()
                Text(PremiumFormat.duration(duration))
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
            }
            SolidBar(fraction: duration / longest * 0.99, color: color, delay: Double(index) * 0.05)
        }
    }

    // MARK: - Schlafbedarf heute Nacht

    private var needCard: some View {
        let plan = self.plan
        let strainLabel = SleepPlan.isEvening() ? "Belastung von heute" : "Belastung von gestern"
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Dein Schlafbedarf heute Nacht")
            needRow("Grundbedarf", value: PremiumFormat.duration(plan.baseNeed) + " h", color: AppPalette.textPrimary)
            needRow(strainLabel, value: "+ " + PremiumFormat.duration(plan.strainExtra) + " h", color: AppPalette.accentCoral)
            needRow("Schlafschuld (3 Nächte)", value: "+ " + PremiumFormat.duration(plan.debtExtra) + " h", color: AppPalette.accentBlue)
            if plan.pauseExtra > 0 {
                needRow("Krank · mehr Erholung", value: "+ " + PremiumFormat.duration(plan.pauseExtra) + " h", color: PauseType.sick.color)
            }
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                Text("Empfohlen")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                // Pulse: Schlafbedarf in Teal.
                Text(PremiumFormat.duration(plan.need) + " h")
                    .font(AppPalette.number(28, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .monospacedDigit()
            }
            InsightBox(
                text: "Für \(PremiumFormat.duration(plan.need)) h solltest du heute um **\(PremiumFormat.time(plan.bedtime)) Uhr** im Bett liegen. Wecker um \(PremiumFormat.time(plan.wake)) Uhr.",
                color: AppPalette.accentBlue,
                systemImage: "moon"
            )
        }
        .playfulCard()
    }

    private func needRow(_ label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
            Spacer()
            Text(value)
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }

    // MARK: - Herzfrequenz in der Nacht

    /// Pulswerte zwischen Einschlafen und Aufwachen, auf Viertelstunden gemittelt (die Nacht liegt in den
    /// Tagesdaten von gestern UND heute).
    private var nightHeartRate: [(date: Date, bpm: Double)] {
        guard let start = sleep?.bedTime, let end = sleep?.wakeTime, end > start else { return [] }
        let samples = dataStore.strainHistory.suffix(2).flatMap(\.heartRateSamples)
            .filter { $0.date >= start && $0.date <= end }
        guard !samples.isEmpty else { return [] }
        var buckets: [Int: [Double]] = [:]
        for sample in samples {
            buckets[Int(sample.date.timeIntervalSince(start) / 900), default: []].append(sample.bpm)
        }
        return buckets.keys.sorted().compactMap { key -> (date: Date, bpm: Double)? in
            guard let values = buckets[key], !values.isEmpty else { return nil }
            return (start.addingTimeInterval(Double(key) * 900 + 450), Statistics.mean(values))
        }
    }

    private var heartRateCard: some View {
        let points = nightHeartRate
        let lowest = points.min { $0.bpm < $1.bpm }
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Herzfrequenz in der Nacht", trailing: lowest.map { "tiefster Wert \(Int($0.bpm.rounded())) bpm" })
            if points.count > 2, let lowest {
                LineAreaChart(values: points.map(\.bpm), labels: points.map { PremiumFormat.time($0.date) }, unit: "bpm")
                Text(lowestPointSentence(lowest.date))
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                emptyText("Für diese Nacht liegen keine Pulswerte vor.")
            }
        }
        .playfulCard()
    }

    private func lowestPointSentence(_ date: Date) -> String {
        guard let start = sleep?.bedTime, let end = sleep?.wakeTime else { return "" }
        let position = date.timeIntervalSince(start) / max(end.timeIntervalSince(start), 1)
        if position <= 0.55 {
            return "Früher Tiefpunkt um \(PremiumFormat.time(date)) – ein Zeichen, dass dein Körper gut runtergefahren hat."
        }
        return "Später Tiefpunkt um \(PremiumFormat.time(date)) – dein Körper brauchte länger zum Runterfahren (z. B. spätes Essen, Alkohol oder Training am Abend)."
    }

    // MARK: - Letzte 7 Nächte

    private var lastNightsCard: some View {
        let nights = Array(dataStore.sleepHistory.suffix(7))
        let hours = nights.map { $0.timeAsleep / 3600 }
        let averageNeed = nights.isEmpty ? 8 : Statistics.mean(nights.map(\.sleepNeed)) / 3600
        let maxValue = max((hours.max() ?? 8) * 1.08, averageNeed * 1.12, 1)
        let columns = nights.enumerated().map { index, night in
            ChartColumn(
                id: index,
                value: night.timeAsleep > 0 ? night.timeAsleep / 3600 : nil,
                color: index == nights.count - 1 ? AppPalette.accentBlue : AppPalette.accentBlue.opacity(0.3),
                label: PremiumFormat.weekdayShort(night.date),
                isHighlighted: index == nights.count - 1,
                tooltipTitle: "\(PremiumFormat.weekdayLong(night.date)), \(PremiumFormat.dayMonth(night.date))",
                tooltipValue: "\(PremiumFormat.duration(night.timeAsleep)) h · \(Int(night.sleepPerformanceScore.rounded())) %"
            )
        }
        let average = Statistics.mean(nights.map(\.timeAsleep).filter { $0 > 0 })
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Letzte 7 Nächte", trailing: nights.isEmpty ? nil : "Ø \(PremiumFormat.duration(average)) h")
            ColumnChart(columns: columns, maxValue: maxValue, height: 120, spacing: 18, reference: averageNeed)
            Text("Gestrichelt: dein Bedarf (Ø \(PremiumFormat.duration(averageNeed * 3600)) h)")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .playfulCard()
    }

    private func emptyText(_ text: String) -> some View {
        Text(text)
            .font(AppPalette.font(13.5))
            .foregroundStyle(AppPalette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
