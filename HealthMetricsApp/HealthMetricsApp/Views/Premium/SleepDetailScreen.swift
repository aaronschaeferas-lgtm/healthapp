import SwiftUI

/// Vela · Seite „Schlaf“: Zeitraum Nacht/Woche/Monat/Jahr. „Nacht“ zeigt Dauer als Readout mit Score und Bedarf,
/// die Phasen als gestapelten Balken, die Herzfrequenz in der Nacht und den Bedarf für heute Nacht; Woche bis Jahr
/// die Schlafdauer mit Ø-Bedarf als Bezugslinie. Darunter Kennzahlen und die Zusammensetzung des Bedarfs.
struct SleepDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var parentTitle = "Körper"
    let onClose: () -> Void

    private var sleep: SleepMetrics? { dataStore.sleepHistory.last }
    private var plan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }

    var body: some View {
        VelaDetailPage(
            title: "Schlaf", parentTitle: parentTitle, rangeKey: "sleep", nightly: true, askTopic: .sleep,
            info: .sleep, infoValues: infoValues, series: series, onClose: onClose,
            dayContent: { nightContent }
        ) {
            Text(heroSentence)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            keyFiguresSection
            needSection
        }
    }

    private var series: VelaDetailSeries {
        let nights = dataStore.sleepHistory
        let averageNeed = nights.suffix(7).isEmpty ? nil : Statistics.mean(nights.suffix(7).map(\.sleepNeed)) / 3600
        return VelaDetailSeries(
            daily: nights.map { VelaDailyValue(date: $0.date, value: $0.timeAsleep > 0 ? $0.timeAsleep / 3600 : nil) },
            showsNormalBand: false,
            unit: "h",
            format: { PremiumFormat.duration($0 * 3600) },
            higherIsBetter: true,
            referenceLine: averageNeed
        )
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

    // MARK: - Einordnung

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

    // MARK: - Nacht

    private var nightContent: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s5) {
            nightReadout
            stagesBlock
            heartRateBlock
            tonightCard
        }
    }

    private var nightReadout: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(nightCaption)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(sleep.map { PremiumFormat.duration($0.timeAsleep) } ?? "– –")
                    .font(VelaFont.displayL)
                    .monospacedDigit()
                    .tracking(VelaFont.tracking(forSize: 64))
                    .foregroundStyle(sleep == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                if sleep != nil {
                    Text("h").font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                }
            }
            if let sleep {
                let state = VelaScoreState(score: sleep.sleepPerformanceScore)
                let missing = (sleep.timeAsleep - sleep.sleepNeed) / 60
                HStack(spacing: VelaSpace.s3) {
                    Text("Score \(Int(sleep.sleepPerformanceScore.rounded())) · \(state.word)")
                        .font(VelaFont.label)
                        .foregroundStyle(state.textColor)
                    Text("Bedarf \(PremiumFormat.duration(sleep.sleepNeed)) · \(VelaFormat.signed(missing)) min")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textTertiary)
                }
            } else {
                Text("Für die letzte Nacht liegen keine Schlafdaten vor.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var nightCaption: String {
        guard let sleep else { return "Letzte Nacht" }
        let weekday = sleep.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "de_DE")))
        return "Nacht zu \(weekday)" + (nightRangeText.map { " · " + $0 } ?? "")
    }

    private var stagesBlock: some View {
        Group {
            if let sleep, sleep.timeAsleep > 0 {
                let total = max(sleep.timeAsleep + sleep.awakeDuration, 1)
                let stages: [(name: String, duration: TimeInterval, color: Color)] = [
                    (name: "Tief", duration: sleep.deepDuration, color: VelaColor.sleepDeep),
                    (name: "Kern", duration: sleep.coreDuration, color: VelaColor.sleepCore),
                    (name: "REM", duration: sleep.remDuration, color: VelaColor.sleepREM),
                    (name: "Wach", duration: sleep.awakeDuration, color: VelaColor.sleepAwake),
                ]
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    GeometryReader { proxy in
                        HStack(spacing: 3) {
                            ForEach(stages.indices, id: \.self) { index in
                                let stage = stages[index]
                                RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous)
                                    .fill(stage.color)
                                    .frame(width: max((proxy.size.width - 9) * CGFloat(stage.duration / total), stage.duration > 0 ? 4 : 0))
                            }
                        }
                    }
                    .frame(height: 28)
                    .accessibilityHidden(true)
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(stages.indices, id: \.self) { index in
                            let stage = stages[index]
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 2).fill(stage.color).frame(width: 10, height: 10)
                                    Text(stage.name).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                                }
                                Text(PremiumFormat.duration(stage.duration))
                                    .font(VelaFont.titleM)
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textPrimary)
                                Text("\(Int((stage.duration / total * 100).rounded())) %")
                                    .font(VelaFont.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textTertiary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            } else {
                Text("Für die letzte Nacht liegen keine Schlafphasen vor.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    @State private var heartRateSelection: Int?

    private var heartRateBlock: some View {
        let points = nightHeartRate
        let lowest = points.min { $0.bpm < $1.bpm }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text("Herzfrequenz in der Nacht").font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                Spacer(minLength: VelaSpace.s2)
                if let lowest {
                    Text("Tiefpunkt \(Int(lowest.bpm.rounded())) bpm · \(PremiumFormat.time(lowest.date))")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            if points.count > 2, let lowest {
                let chartPoints = points.enumerated().map { VelaChartPoint(id: $0.offset, date: $0.element.date, value: $0.element.bpm) }
                let last = chartPoints.count - 1
                VelaLineChart(
                    points: chartPoints,
                    color: VelaColor.accentRecovery,
                    xLabels: [VelaAxisLabel(index: 0, text: PremiumFormat.time(points[0].date)),
                              VelaAxisLabel(index: last / 2, text: PremiumFormat.time(points[last / 2].date)),
                              VelaAxisLabel(index: last, text: PremiumFormat.time(points[last].date))],
                    currentIndex: points.firstIndex { $0.date == lowest.date },
                    selection: $heartRateSelection,
                    height: 150,
                    accessibilitySummary: "Herzfrequenz in der Nacht, Tiefpunkt \(Int(lowest.bpm.rounded())) bpm um \(PremiumFormat.time(lowest.date))"
                )
                Text(lowestPointSentence(lowest.date))
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Für diese Nacht liegen keine Pulswerte vor.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    private var tonightCard: some View {
        let plan = self.plan
        return VelaCard {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .sleep, size: 22).foregroundStyle(VelaColor.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Heute Nacht \(PremiumFormat.duration(plan.need)) h Bedarf")
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("Bett um \(PremiumFormat.time(plan.bedtime)) für Wecker \(PremiumFormat.time(plan.wake))")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Kennzahlen

    private var keyFiguresSection: some View {
        VelaDetailSection("Kennzahlen der letzten Nacht") {
            VelaFactorRow(title: "Einschlafen", value: latencyText, delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Effizienz", value: sleep.map { "\(Int($0.sleepEfficiency.rounded())) %" } ?? "– –", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Regelmäßigkeit", value: sleep.map { "\(Int($0.sleepConsistencyScore.rounded())) %" } ?? "– –", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Wachphasen", value: wakeText, delta: "")
        }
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

    private var nightRangeText: String? {
        guard let start = sleep?.bedTime, let end = sleep?.wakeTime else { return nil }
        return "\(PremiumFormat.time(start)) – \(PremiumFormat.time(end))"
    }

    // MARK: - Schlafbedarf heute Nacht

    private var needSection: some View {
        let plan = self.plan
        let strainLabel = SleepPlan.isEvening() ? "Belastung von heute" : "Belastung von gestern"
        return VelaDetailSection("Dein Schlafbedarf heute Nacht") {
            VelaFactorRow(title: "Grundbedarf", value: PremiumFormat.duration(plan.baseNeed), unit: "h", delta: "")
            VelaListDivider()
            VelaFactorRow(title: strainLabel, value: "+ " + PremiumFormat.duration(plan.strainExtra), unit: "h", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Schlafschuld (3 Nächte)", value: "+ " + PremiumFormat.duration(plan.debtExtra), unit: "h", delta: "")
            if plan.pauseExtra > 0 {
                VelaListDivider()
                VelaFactorRow(title: "Krank · mehr Erholung", value: "+ " + PremiumFormat.duration(plan.pauseExtra), unit: "h", delta: "")
            }
            VelaListDivider()
            VelaFactorRow(title: "Empfohlen", value: PremiumFormat.duration(plan.need), unit: "h",
                          delta: "Bett \(PremiumFormat.time(plan.bedtime))", deltaColor: VelaColor.textSecondary)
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

    private func lowestPointSentence(_ date: Date) -> String {
        guard let start = sleep?.bedTime, let end = sleep?.wakeTime else { return "" }
        let position = date.timeIntervalSince(start) / max(end.timeIntervalSince(start), 1)
        if position <= 0.55 {
            return "Früher Tiefpunkt um \(PremiumFormat.time(date)) – ein Zeichen, dass dein Körper gut runtergefahren hat."
        }
        return "Später Tiefpunkt um \(PremiumFormat.time(date)) – dein Körper brauchte länger zum Runterfahren (z. B. spätes Essen, Alkohol oder Training am Abend)."
    }
}
