import SwiftUI

/// Unterseite "Belastung" (Briefing 6.3): Hero mit Zielbereich-Band (abhängig von der Erholung),
/// Kennzahlen, Herzfrequenz-Zonen, Zusammensetzung (Workouts + Alltag), Trainingslast 7 vs. 28 Tage und
/// Belastung vs. Erholung am Folgetag.
struct StrainDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let onClose: () -> Void

    @State private var range: DetailRange = .day

    private var strain: StrainMetrics? { dataStore.strainHistory.last }
    private var recoveryScore: Double? { dataStore.recoveryHistory.last?.recoveryScore }
    private var target: ClosedRange<Double> { PremiumInsights.strainTarget(forRecovery: recoveryScore) }

    var body: some View {
        PremiumFocusScaffold(glow: .strain, onClose: onClose) {
            DetailHeader(title: "Belastung", range: $range, info: .strain, infoValues: infoValues, onBack: onClose)
        } sections: {
            let color = AppPalette.accentCoral
            FocusSection("Überblick", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    hero.fadeUp(0)
                    tiles.fadeUp(1)
                }
            }
            FocusSection("Zonen", color: color) { zonesCard.fadeUp(2) }
            FocusSection("Zusammensetzung", color: color) { compositionCard.fadeUp(3) }
            FocusSection("Trainingslast", color: color) { loadCard.fadeUp(4) }
            FocusSection("vs. Erholung", color: color) {
                VStack(spacing: 16) {
                    strainVsRecoveryCard.fadeUp(5)
                    AskTopicChip(topic: .strain).fadeUp(6)
                }
            }
        }
    }

    // MARK: - Hero

    /// Eigene Werte für die Erklärung (ⓘ): Minuten je Zone und das Ergebnis.
    private var infoValues: [InfoValue] {
        guard let strain else { return [] }
        var values = [InfoValue(label: "Belastung", value: PremiumFormat.fix(strain.strainScore))]
        for zone in HeartRateZone.allCases {
            let minutes = strain.zoneDurations.filter { $0.zone == zone }.reduce(0) { $0 + $1.duration } / 60
            values.append(InfoValue(label: "Zone \(zone.rawValue) (× \(PremiumFormat.fix(zone.strainMultiplier)))", value: "\(Int(minutes.rounded())) Min."))
        }
        values.append(InfoValue(label: "Zielbereich heute", value: "\(Int(target.lowerBound))–\(Int(target.upperBound))"))
        return values
    }

    private var hero: some View {
        let weekValue = PremiumInsights.average(dataStore.strainHistory.map(\.strainScore))
        let value = range == .day ? strain?.strainScore : weekValue
        return DetailHero(
            fraction: value.map { $0 / 21 },
            color: AppPalette.accentCoral,
            band: (target.lowerBound / 21)...(target.upperBound / 21),
            status: PremiumInsights.strainStatus(value),
            value: value,
            decimals: 1,
            caption: range == .week ? "Ø 7 Tage" : "Ziel heute \(Int(target.lowerBound)) – \(Int(target.upperBound))",
            sentence: heroSentence
        )
    }

    private var heroSentence: String {
        guard let value = strain?.strainScore else { return "Für heute liegen noch keine Belastungswerte vor." }
        guard let recoveryScore else {
            return "Ohne Erholungswert gilt heute ein moderater Zielbereich von \(Int(target.lowerBound)) – \(Int(target.upperBound))."
        }
        let recoveryText = "\(Int(recoveryScore.rounded())) %"
        if value < target.lowerBound {
            let gap = target.lowerBound - value
            let minutes = gap <= 2 ? "20–30" : (gap <= 4 ? "30–40" : "45–60")
            return "Bei \(recoveryText) Erholung liegt dein optimaler Bereich höher. Eine Einheit von \(minutes) Min. bringt dich hinein."
        }
        if value <= target.upperBound {
            return "Du liegst genau im Zielbereich für \(recoveryText) Erholung – gut dosiert."
        }
        return "Du liegst über dem Zielbereich für \(recoveryText) Erholung – plane heute Abend bewusst Erholung und genug Schlaf ein."
    }

    // MARK: - Kacheln

    private var tiles: some View {
        TileGrid(tiles: [
            MetricTile(label: "Aktive kcal", value: strain?.activeEnergyBurned.map { PremiumFormat.num($0) } ?? "–"),
            MetricTile(label: "Ø Puls", value: strain?.averageHeartRate.map { "\(Int($0.rounded())) bpm" } ?? "–"),
            MetricTile(label: "Max. Puls", value: strain?.maxHeartRate.map { "\(Int($0.rounded())) bpm" } ?? "–"),
            MetricTile(label: "Schritte", value: strain?.steps.map { PremiumFormat.num($0) } ?? "–"),
        ])
    }

    // MARK: - Zonen

    private static func zoneColor(_ zone: HeartRateZone) -> Color {
        switch zone {
        case .zone5: return AppPalette.accentRed
        case .zone4: return AppPalette.accentCoral
        case .zone3: return AppPalette.gold
        case .zone2: return AppPalette.fillSuccess
        case .zone1: return AppPalette.accentBlue
        }
    }

    private var zonesCard: some View {
        let zones = strain?.zoneDurations ?? []
        let total = zones.reduce(0) { $0 + $1.duration }
        let longest = max(zones.map(\.duration).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Herzfrequenz-Zonen", trailing: total > 0 ? "\(PremiumFormat.duration(total)) h aktiv" : nil)
            if total > 0 {
                ForEach(Array(HeartRateZone.allCases.reversed().enumerated()), id: \.element) { index, zone in
                    zoneRow(zone, duration: zones.first { $0.zone == zone }?.duration ?? 0, longest: longest, index: index)
                }
            } else {
                Text("Heute noch keine Zeit in den Herzfrequenz-Zonen.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }

    private func zoneRow(_ zone: HeartRateZone, duration: TimeInterval, longest: TimeInterval, index: Int) -> some View {
        let color = Self.zoneColor(zone)
        return HStack(spacing: 14) {
            Text("Zone \(zone.rawValue)")
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(color)
                .frame(width: 62, alignment: .leading)
            SolidBar(fraction: max(duration / longest, duration > 0 ? 0.04 : 0), color: color.opacity(0.85), height: 18, track: Color.white.opacity(0.05), delay: Double(index) * 0.05)
            Text(PremiumFormat.duration(duration))
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }
    }

    // MARK: - Zusammensetzung

    /// Belastung nur aus den Pulswerten AUSSERHALB der Workouts – der "Alltag".
    private var everydayStrain: Double? {
        guard let strain, !strain.heartRateSamples.isEmpty else { return nil }
        let outside = strain.heartRateSamples.filter { sample in
            !strain.workouts.contains { sample.date >= $0.startDate && sample.date <= $0.endDate }
        }
        return StrainScoreCalculator.score(forHeartRateSamples: outside, maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate()).score
    }

    private var compositionCard: some View {
        let workouts = strain?.workouts ?? []
        return VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Woraus sich \(strain.map { PremiumFormat.fix($0.strainScore) } ?? "–") zusammensetzt")
            ForEach(workouts) { workout in
                compositionRow(
                    icon: WorkoutType.from(healthActivityName: workout.activityName).systemImage,
                    tint: AppPalette.accentCoral,
                    title: workout.activityName,
                    subtitle: workoutSubtitle(workout),
                    value: workout.strainContribution
                )
            }
            if let everydayStrain {
                compositionRow(icon: "bolt", tint: AppPalette.accentBlue, title: "Alltag", subtitle: "Gehen, Treppen, Stehen – alles ohne Workout", value: everydayStrain)
            }
            if !workouts.isEmpty {
                Text("Die Teilwerte addieren sich nicht exakt: Belastung wächst mit abnehmendem Zuwachs – je höher der Tag schon ist, desto weniger bringt jede weitere Minute.")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .playfulCard()
    }

    private func workoutSubtitle(_ workout: WorkoutSummary) -> String {
        var parts = [PremiumFormat.time(workout.startDate)]
        parts.append("\(max(0, Int(workout.endDate.timeIntervalSince(workout.startDate) / 60))) Min")
        if let distance = workout.totalDistance, distance > 0 {
            parts.append(String(format: "%.1f km", distance / 1000))
        }
        return parts.joined(separator: " · ")
    }

    private func compositionRow(icon: String, tint: Color, title: String, subtitle: String, value: Double) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 6)
            Text(PremiumFormat.fix(value))
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
        .subTile(padding: 12)
    }

    // MARK: - Trainingslast

    private var loadRatio: Double? {
        let history = dataStore.strainHistory.map(\.strainScore)
        guard history.count >= 14 else { return nil }
        let acute = Statistics.mean(Array(history.suffix(7)))
        let chronic = Statistics.mean(Array(history.suffix(28)))
        guard chronic > 0.5 else { return nil }
        return acute / chronic
    }

    private func loadStatus(_ ratio: Double) -> (label: String, color: Color, sentence: String) {
        switch ratio {
        case ..<0.8:
            return ("Erhalt", AppPalette.accentBlue, "Du belastest dich weniger als im 4-Wochen-Schnitt – gut für die Erholung, auf Dauer baust du so aber keine Fitness auf.")
        case ..<1.0:
            return ("Optimaler Aufbau", AppPalette.fillSuccess, "Deine Belastung der letzten 7 Tage liegt leicht unter deinem 4-Wochen-Schnitt – stabil im Bereich, in dem Fitness aufgebaut wird.")
        case ...1.3:
            return ("Optimaler Aufbau", AppPalette.fillSuccess, "Deine Belastung der letzten 7 Tage liegt leicht über deinem 4-Wochen-Schnitt – genau der Bereich, in dem Fitness aufgebaut wird.")
        case ...1.5:
            return ("Erhöht", AppPalette.gold, "Die letzten 7 Tage waren deutlich intensiver als dein Schnitt – achte jetzt auf ausreichend Erholung.")
        default:
            return ("Risiko", AppPalette.accentRed, "Sehr starker Anstieg gegenüber deinem Schnitt – das Verletzungsrisiko steigt. Plane Ruhetage ein.")
        }
    }

    private var loadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Trainingslast", trailing: "7 vs. 28 Tage", trailingIsLabel: true)
            if let ratio = loadRatio {
                let status = loadStatus(ratio)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    AnimatedNumber(value: ratio, decimals: 2)
                        .font(AppPalette.font(40, .light))
                        .tracking(-1.2)
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(status.label)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(status.color)
                }
                ZoneScale(
                    range: 0.4...1.9,
                    zones: [
                        .init(upperBound: 0.8, color: AppPalette.accentBlue),
                        .init(upperBound: 1.3, color: AppPalette.fillSuccess),
                        .init(upperBound: 1.5, color: AppPalette.gold),
                        .init(upperBound: 1.9, color: AppPalette.accentRed),
                    ],
                    marker: ratio
                )
                HStack {
                    Text("Erhalt <0.8")
                    Spacer()
                    Text("0.8–1.3")
                    Spacer()
                    Text("Risiko >1.5")
                }
                .font(AppPalette.font(12))
                .foregroundStyle(AppPalette.textMuted)
                Text(status.sentence)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Für das Verhältnis aus 7- und 28-Tage-Belastung braucht es mindestens zwei Wochen Daten.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }

    // MARK: - Belastung vs. Erholung

    private var strainVsRecoveryCard: some View {
        let calendar = Calendar.current
        let strainDays = Array(dataStore.strainHistory.dropLast().suffix(7))
        let pairs = strainDays.enumerated().map { (index, day) -> DualColumnChart.Pair in
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day.date) ?? day.date
            let recovery = dataStore.recoveryHistory.last { calendar.isDate($0.date, inSameDayAs: nextDay) }?.recoveryScore
            return DualColumnChart.Pair(
                id: index, first: day.strainScore, second: recovery,
                label: PremiumFormat.weekdayShort(day.date),
                isHighlighted: index == strainDays.count - 1,
                tooltipTitle: "\(PremiumFormat.weekdayLong(day.date)), \(PremiumFormat.dayMonth(day.date))",
                firstText: "Belastung \(PremiumFormat.fix(day.strainScore))",
                secondText: "Erholung danach \(recovery.map { "\(Int($0.rounded())) %" } ?? "–")"
            )
        }
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Belastung vs. Erholung")
            DualColumnChart(pairs: pairs, firstMax: 21, secondMax: 100, firstColor: AppPalette.accentCoral, secondColor: AppPalette.fillSuccess)
            ChartLegend(items: [("Belastung", AppPalette.accentCoral), ("Erholung am Folgetag", AppPalette.fillSuccess)])
        }
        .playfulCard()
    }
}
