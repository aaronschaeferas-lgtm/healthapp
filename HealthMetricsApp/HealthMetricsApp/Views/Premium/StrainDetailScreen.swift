import SwiftUI

/// Unterseite "Belastung" (Briefing 6.3): Hero mit Zielbereich-Band (abhängig von der Erholung),
/// Kennzahlen, Herzfrequenz-Zonen, Zusammensetzung (Workouts + Alltag), Trainingslast 7 vs. 28 Tage und
/// Belastung vs. Erholung am Folgetag.
/// Vela · Seite „Belastung“ (0–21): „Tag“ mit Skala und Zielklammer, Woche bis Jahr als Balken mit Zielband; darunter
/// Einordnung, Zonen, Zusammensetzung, Trainingslast (7 : 28) als Band-Meter und Belastung vs. Erholung am Folgetag.
struct StrainDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var parentTitle = "Körper"
    let onClose: () -> Void

    private var strain: StrainMetrics? {
        dataStore.strainHistory.last.flatMap { Calendar.current.isDateInToday($0.date) ? $0 : nil }
    }
    private var recoveryScore: Double? { dataStore.recoveryHistory.last?.recoveryScore }
    private var target: ClosedRange<Double> { PremiumInsights.strainTarget(forRecovery: recoveryScore) }

    var body: some View {
        VelaDetailPage(
            title: "Belastung", parentTitle: parentTitle, rangeKey: "strain", askTopic: .strain,
            info: .strain, infoValues: infoValues, series: series, onClose: onClose,
            dayContent: { dayContent }
        ) {
            Text(heroSentence)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            zonesSection
            compositionSection
            loadSection
            strainVsRecoverySection
            keyFiguresSection
        }
    }

    private var series: VelaDetailSeries {
        VelaDetailSeries(
            daily: dataStore.strainHistory.map { VelaDailyValue(date: $0.date, value: $0.strainScore) },
            domain: 0...21,
            color: VelaColor.accentStrain,
            showsNormalBand: false,
            targetBand: target,
            unit: nil,
            decimals: 1
        )
    }

    // MARK: - Tag

    private var dayContent: some View {
        let value = strain?.strainScore ?? 0
        let status: String
        if value > target.upperBound {
            status = "über Ziel"
        } else if value >= target.lowerBound {
            status = "im Zielbereich"
        } else {
            status = "noch \(VelaFormat.decimal(target.lowerBound - value, 1)) bis zum Zielbereich"
        }
        return VStack(spacing: VelaSpace.s3) {
            VelaDial(value: value, scale: .strain, diameter: 200, color: VelaColor.accentStrain, target: target,
                     accessibilityText: "Belastung \(VelaFormat.decimal(value, 1)) von 21, Ziel \(VelaFormat.range(target))") {
                VStack(spacing: 2) {
                    Text("Heute").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                    Text(VelaFormat.decimal(value, 1))
                        .font(VelaFont.displayL)
                        .monospacedDigit()
                        .tracking(VelaFont.tracking(forSize: 64))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("Ziel " + VelaFormat.range(target))
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            Text(status)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.stateLowText)
                .padding(.horizontal, VelaSpace.s3)
                .frame(height: 28)
                .background(VelaColor.stateLowTint, in: Capsule())
        }
        .frame(maxWidth: .infinity)
    }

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

    private var keyFiguresSection: some View {
        VelaDetailSection("Kennzahlen heute") {
            VelaFactorRow(title: "Aktive kcal", value: strain?.activeEnergyBurned.map { VelaFormat.integer($0) } ?? "– –", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Ø Puls", value: strain?.averageHeartRate.map { "\(Int($0.rounded()))" } ?? "– –", unit: "bpm", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Max. Puls", value: strain?.maxHeartRate.map { "\(Int($0.rounded()))" } ?? "– –", unit: "bpm", delta: "")
            VelaListDivider()
            VelaFactorRow(title: "Schritte", value: strain?.steps.map { VelaFormat.integer($0) } ?? "– –", delta: "")
        }
    }

    private static let zoneNames = ["Locker", "Grundlage", "Tempo", "Schwelle", "Maximal"]

    private var zonesSection: some View {
        let durations = strain?.zoneDurations ?? []
        let total = durations.reduce(0) { $0 + $1.duration }
        let maxHR = dataStore.userProfile.estimatedMaxHeartRate()
        let zones = HeartRateZone.allCases.map { zone -> VelaZoneValue in
            let minutes = durations.filter { $0.zone == zone }.reduce(0) { $0 + $1.duration } / 60
            let low = Int((maxHR * zone.lowerBoundPercent).rounded())
            let high = Int((maxHR * zone.upperBoundPercent).rounded())
            return VelaZoneValue(zone: zone.rawValue, name: Self.zoneNames[zone.rawValue - 1], range: "\(low)–\(high)", minutes: minutes)
        }
        return VelaDetailSection("Herzfrequenz-Zonen", trailing: total > 0 ? "\(PremiumFormat.duration(total)) h aktiv" : nil) {
            if total > 0 {
                VelaZoneBar(zones: zones)
                    .padding(VelaSpace.s4)
            } else {
                Text("Heute noch keine Zeit in den Herzfrequenz-Zonen.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .padding(VelaSpace.s4)
            }
        }
    }

    private var everydayStrain: Double? {
        guard let strain, !strain.heartRateSamples.isEmpty else { return nil }
        let outside = strain.heartRateSamples.filter { sample in
            !strain.workouts.contains { sample.date >= $0.startDate && sample.date <= $0.endDate }
        }
        return StrainScoreCalculator.score(forHeartRateSamples: outside, maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate()).score
    }

    private var compositionSection: some View {
        let workouts = strain?.workouts ?? []
        return VelaDetailSection("Woraus sich \(strain.map { VelaFormat.decimal($0.strainScore, 1) } ?? "– –") ergibt") {
            ForEach(Array(workouts.enumerated()), id: \.element.id) { index, workout in
                compositionRow(title: workout.activityName, subtitle: workoutSubtitle(workout), value: workout.strainContribution)
                if index < workouts.count - 1 || everydayStrain != nil { VelaListDivider() }
            }
            if let everydayStrain {
                compositionRow(title: "Alltag", subtitle: "Gehen, Treppen, Stehen – alles ohne Workout", value: everydayStrain)
            }
            if workouts.isEmpty && everydayStrain == nil {
                Text("Heute noch keine Belastung erfasst.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .padding(VelaSpace.s4)
            }
            if !workouts.isEmpty {
                Text("Die Teilwerte addieren sich nicht exakt: Belastung wächst mit abnehmendem Zuwachs – je höher der Tag schon ist, desto weniger bringt jede weitere Minute.")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(VelaSpace.s4)
            }
        }
    }

    private func workoutSubtitle(_ workout: WorkoutSummary) -> String {
        var parts = [PremiumFormat.time(workout.startDate)]
        parts.append("\(max(0, Int(workout.endDate.timeIntervalSince(workout.startDate) / 60))) Min")
        if let distance = workout.totalDistance, distance > 0 {
            parts.append(String(format: "%.1f km", distance / 1000))
        }
        return parts.joined(separator: " · ")
    }

    private func compositionRow(title: String, subtitle: String, value: Double) -> some View {
        HStack(spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary).lineLimit(1)
                Text(subtitle).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: VelaSpace.s2)
            Text(VelaFormat.decimal(value, 1))
                .font(VelaFont.titleS)
                .monospacedDigit()
                .foregroundStyle(VelaColor.stateLowText)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 64)
        .accessibilityElement(children: .combine)
    }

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
            return (label: "Erhalt", color: VelaColor.textSecondary, sentence: "Du belastest dich weniger als im 4-Wochen-Schnitt – gut für die Erholung, auf Dauer baust du so aber keine Fitness auf.")
        case ..<1.0:
            return (label: "Aufbau", color: VelaColor.stateHighText, sentence: "Deine Belastung der letzten 7 Tage liegt leicht unter deinem 4-Wochen-Schnitt – stabil im Bereich, in dem Fitness aufgebaut wird.")
        case ...1.3:
            return (label: "Aufbau", color: VelaColor.stateHighText, sentence: "Deine Belastung der letzten 7 Tage liegt leicht über deinem 4-Wochen-Schnitt – genau der Bereich, in dem Fitness aufgebaut wird.")
        case ...1.5:
            return (label: "Erhöht", color: VelaColor.stateMid, sentence: "Die letzten 7 Tage waren deutlich intensiver als dein Schnitt – achte jetzt auf ausreichend Erholung.")
        default:
            return (label: "Risiko", color: VelaColor.stateLowText, sentence: "Sehr starker Anstieg gegenüber deinem Schnitt – das Verletzungsrisiko steigt. Plane Ruhetage ein.")
        }
    }

    private var loadSection: some View {
        VelaDetailSection("Trainingslast", trailing: "7 vs. 28 Tage") {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                if let ratio = loadRatio {
                    let status = loadStatus(ratio)
                    HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                        Text(VelaFormat.decimal(ratio, 2))
                            .font(VelaFont.displayS)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(status.label).font(VelaFont.titleS).foregroundStyle(status.color)
                    }
                    StrainLoadBand(ratio: ratio)
                    HStack {
                        Text("Erhalt < 0,8")
                        Spacer()
                        Text("Aufbau 0,8–1,3")
                        Spacer()
                        Text("Risiko > 1,5")
                    }
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    Text(status.sentence)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Für das Verhältnis aus 7- und 28-Tage-Belastung braucht es mindestens zwei Wochen Daten.")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(VelaSpace.s4)
        }
    }

    // MARK: - Belastung vs. Erholung

    private var strainVsRecoverySection: some View {
        let calendar = Calendar.current
        let days = Array(dataStore.strainHistory.dropLast().suffix(7).reversed())
        return VelaDetailSection("Belastung vs. Erholung am Folgetag") {
            if days.isEmpty {
                Text("Noch keine Vortage mit Belastung.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .padding(VelaSpace.s4)
            }
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let nextDay = calendar.date(byAdding: .day, value: 1, to: day.date) ?? day.date
                let recovery = dataStore.recoveryHistory.last { calendar.isDate($0.date, inSameDayAs: nextDay) }?.recoveryScore
                VelaFactorRow(
                    title: "\(PremiumFormat.weekdayShort(day.date)), \(PremiumFormat.dayMonth(day.date))",
                    value: VelaFormat.decimal(day.strainScore, 1),
                    delta: recovery.map { "Erholung \(Int($0.rounded()))" } ?? "Erholung – –",
                    deltaColor: recovery.map { VelaScoreState(score: $0).textColor } ?? VelaColor.textTertiary
                )
                if index < days.count - 1 { VelaListDivider() }
            }
        }
    }
}

/// Band-Meter der Trainingslast (0,4–1,9): Erhalt neutral, Aufbau Tide, Erhöht Stone, Risiko Ember; Marke = aktueller
/// Quotient.
private struct StrainLoadBand: View {
    let ratio: Double

    private let range: ClosedRange<Double> = 0.4...1.9
    private let zones: [(upper: Double, color: Color)] = [
        (upper: 0.8, color: VelaColor.dataNeutral),
        (upper: 1.3, color: VelaColor.scaleSpan),
        (upper: 1.5, color: VelaColor.stateMid),
        (upper: 1.9, color: VelaColor.accentStrain),
    ]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let span = range.upperBound - range.lowerBound
            ZStack(alignment: .leading) {
                HStack(spacing: 3) {
                    ForEach(zones.indices, id: \.self) { index in
                        let lower = index == 0 ? range.lowerBound : zones[index - 1].upper
                        RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
                            .fill(zones[index].color.opacity(0.55))
                            .frame(width: max((width - 9) * CGFloat((zones[index].upper - lower) / span), 0))
                    }
                }
                .frame(height: 10)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(VelaColor.textPrimary)
                    .frame(width: 3, height: 22)
                    .offset(x: width * CGFloat((min(max(ratio, range.lowerBound), range.upperBound) - range.lowerBound) / span) - 1.5)
            }
            .frame(height: 22)
        }
        .frame(height: 22)
        .accessibilityElement()
        .accessibilityLabel("Trainingslast \(VelaFormat.decimal(ratio, 2))")
    }
}
