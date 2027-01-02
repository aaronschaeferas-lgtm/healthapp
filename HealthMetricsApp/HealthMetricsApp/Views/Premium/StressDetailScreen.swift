import SwiftUI

/// Unterseite "Stress" (Briefing 6.4, neu): aktueller Wert auf der Skala 0–3, Verlauf heute in
/// Viertelstunden (Workouts hinterlegt und nicht gewertet), Verteilung auf die vier Stufen und die Woche.
/// Wie der Wert entsteht, erklärt das ⓘ oben rechts. Bewusst ohne Atemübung.
struct StressDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let onClose: () -> Void

    @State private var range: DetailRange = .day

    private var today: StressDay? { dataStore.todayStress }

    var body: some View {
        PremiumFocusScaffold(glow: .stress, onClose: onClose) {
            DetailHeader(title: "Stress", range: $range, info: .stress, infoValues: infoValues, onBack: onClose)
        } sections: {
            let color = AppPalette.lilac
            FocusSection("Heute", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    hero.fadeUp(0)
                    timelineCard.fadeUp(1)
                }
            }
            FocusSection("Verteilung", color: color) { distributionCard.fadeUp(2) }
            FocusSection("Woche", color: color) {
                VStack(spacing: 16) {
                    weekCard.fadeUp(3)
                    AskTopicChip(topic: .stress).fadeUp(4)
                }
            }
        }
    }

    // MARK: - Hero

    private var isLive: Bool {
        guard let latest = today?.latest else { return false }
        return Date().timeIntervalSince(latest.at) <= 60 * 60
    }

    private var weekAverage: Double? {
        let values = dataStore.stressHistory.suffix(7).compactMap(\.average)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    private var hero: some View {
        let value = range == .day ? today?.latest?.value : weekAverage
        let level = value.map { StressLevel(value: $0) }
        let prefix = range == .week ? "Ø Woche" : (isLive ? "Jetzt" : "Zuletzt")
        return DetailHero(
            fraction: value.map { $0 / 3 },
            color: AppPalette.lilac,
            status: level.map { "\(prefix) · \($0.label)" } ?? "Keine Daten",
            statusColor: level?.color ?? AppPalette.lilac,
            showsPulse: range == .day && isLive,
            value: value,
            decimals: 1,
            caption: heroCaption,
            sentence: heroSentence
        )
    }

    private var heroCaption: String {
        if range == .week { return "Skala 0 – 3 · Ø 7 Tage" }
        guard let average = today?.average else { return "Skala 0 – 3" }
        return "Skala 0 – 3 · Ø heute \(PremiumFormat.fix(average))"
    }

    private static func partOfDay(_ date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case ..<11: return "Vormittag"
        case ..<14: return "Mittag"
        case ..<18: return "Nachmittag"
        default: return "Abend"
        }
    }

    private var heroSentence: String {
        guard let today, let latest = today.latest else {
            return "Noch keine Stresswerte – dafür braucht es Pulswerte in Ruhe, ohne Bewegung oder Workout."
        }
        let part = Self.partOfDay(Date())
        let level = StressLevel(value: latest.value)
        var sentence: String
        switch level {
        case .calm, .low: sentence = "Ruhiger \(part)."
        case .medium: sentence = "Etwas angespannter \(part)."
        case .high: sentence = "Hohe Anspannung am \(part) – eine kurze Pause ohne Bildschirm hilft."
        }
        let buckets = today.buckets(until: Date())
        if let peakIndex = buckets.indices.filter({ buckets[$0].value != nil }).max(by: { (buckets[$0].value ?? 0) < (buckets[$1].value ?? 0) }),
           let peak = buckets[peakIndex].value, peak >= 2.0, latest.value <= peak - 0.6 {
            let hour = Calendar.current.component(.hour, from: buckets[peakIndex].start)
            sentence += " Die Spitze um \(hour) Uhr hat sich schnell wieder gelegt – gutes Zeichen für deine Regulation."
        }
        return sentence
    }

    // MARK: - Verlauf heute

    private var timelineCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Verlauf heute", trailing: "06:00 – jetzt")
            if let today, !today.dayValues.isEmpty {
                StressTimelineChart(day: today, end: Date())
                    .frame(height: 170)
                Text("Während des Workouts wird Stress nicht gewertet – dein Puls steigt dort aus gutem Grund. Ebenso Zeiten, in denen du viel gehst.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Ab 06:00 erscheint hier dein Verlauf – sobald Pulswerte in Ruhe vorliegen.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }

    // MARK: - Verteilung

    private var distributionCard: some View {
        let distribution = today?.distribution ?? [:]
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Verteilung heute")
            if distribution.isEmpty {
                Text("Noch keine gewerteten Zeiten heute.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            } else {
                StackedBar(segments: StressLevel.allCases.map { (fraction: distribution[$0] ?? 0, color: $0.color) }, labels: StressLevel.allCases.map(\.label))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 24), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                    ForEach(StressLevel.allCases) { level in
                        HStack(spacing: 8) {
                            Circle().fill(level.color).frame(width: 8, height: 8)
                            Text(level.label)
                                .font(AppPalette.font(14.5))
                                .foregroundStyle(AppPalette.textSecondary)
                            Spacer()
                            Text("\(Int(((distribution[level] ?? 0) * 100).rounded())) %")
                                .font(AppPalette.font(14.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .playfulCard()
    }

    // MARK: - Woche

    private var weekCard: some View {
        let days = Array(dataStore.stressHistory.suffix(7))
        let columns = days.enumerated().map { index, day in
            ChartColumn(
                id: index,
                value: day.average,
                color: index == days.count - 1 ? AppPalette.lilac : AppPalette.lilac.opacity(0.45),
                label: PremiumFormat.weekdayShort(day.date),
                isHighlighted: index == days.count - 1,
                tooltipTitle: "\(PremiumFormat.weekdayLong(day.date)), \(PremiumFormat.dayMonth(day.date))",
                tooltipValue: day.average.map { "Ø \(PremiumFormat.fix($0)) · \(StressLevel(value: $0).label)" }
            )
        }
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Diese Woche", trailing: weekAverage.map { "Ø \(PremiumFormat.fix($0))" })
            ColumnChart(columns: columns, maxValue: 3, height: 120, spacing: 18)
            if let insight = weekdayInsight {
                InsightBox(text: insight, color: AppPalette.lilac, systemImage: "info.circle")
            }
        }
        .playfulCard()
    }

    /// Stressigster Wochentag aus den letzten vier Wochen (je Wochentag mindestens zwei Werte).
    private var weekdayInsight: String? {
        let calendar = Calendar.current
        var byWeekday: [Int: [Double]] = [:]
        for day in dataStore.stressHistory {
            guard let average = day.average else { continue }
            byWeekday[calendar.component(.weekday, from: day.date), default: []].append(average)
        }
        let usable = byWeekday.filter { $0.value.count >= 2 }
        guard usable.count >= 4 else { return nil }
        let overall = Statistics.mean(usable.values.flatMap { $0 })
        guard let top = usable.max(by: { Statistics.mean($0.value) < Statistics.mean($1.value) }) else { return nil }
        let diff = Statistics.mean(top.value) - overall
        guard diff >= 0.2 else {
            return "Deine Wochentage sind ähnlich stressig – kein Tag sticht heraus."
        }
        let names = [1: "Sonntage", 2: "Montage", 3: "Dienstage", 4: "Mittwoche", 5: "Donnerstage", 6: "Freitage", 7: "Samstage"]
        return "**\(names[top.key] ?? "Einzelne Tage")** sind bei dir die stressigsten Tage – im Schnitt **\(PremiumFormat.signed(diff, decimals: 1))** über dem Wochenmittel."
    }

    /// Eigene Werte für die Erklärung (ⓘ).
    private var infoValues: [InfoValue] {
        guard let today, let average = today.average else { return [] }
        return [
            InfoValue(label: "Ø heute", value: "\(PremiumFormat.fix(average)) · \(StressLevel(value: average).label)"),
        ]
    }
}

/// Säulen je Viertelstunde von 06:00 bis jetzt, nach Stufe eingefärbt; Workouts als hinterlegter Bereich.
struct StressTimelineChart: View {
    let day: StressDay
    let end: Date

    @State private var scrub: Double?

    private var buckets: [(start: Date, value: Double?)] { day.buckets(until: end) }

    var body: some View {
        let buckets = self.buckets
        let selected = scrubIndex(scrub, count: buckets.count)
        return Canvas { context, size in
            guard let first = buckets.first?.start else { return }
            let axisHeight: CGFloat = 22
            let chartHeight = size.height - axisHeight
            let span = max(end.timeIntervalSince(first), StressDay.bucketSeconds)
            let slot = size.width / CGFloat(max(buckets.count, 1))
            let barWidth = max(2, slot * 0.72)

            func x(_ date: Date) -> CGFloat {
                size.width * CGFloat(date.timeIntervalSince(first) / span)
            }

            for workout in day.workouts where workout.end > first && workout.start < end {
                let startX = max(0, x(workout.start))
                let endX = min(size.width, x(workout.end))
                guard endX > startX else { continue }
                let rect = CGRect(x: startX, y: 0, width: endX - startX, height: chartHeight)
                context.fill(Path(rect), with: .color(AppPalette.accentCoral.opacity(0.07)))
                context.draw(
                    Text("WORKOUT").font(AppPalette.font(9.5, .bold)).foregroundStyle(AppPalette.accentCoral),
                    at: CGPoint(x: min(max(startX + 30, 30), size.width - 30), y: 8)
                )
            }

            if let selected {
                let rect = CGRect(x: CGFloat(selected) * slot, y: 0, width: slot, height: chartHeight)
                context.fill(Path(roundedRect: rect, cornerRadius: min(4, slot / 2)), with: .color(Color.white.opacity(0.08)))
            }

            for (index, bucket) in buckets.enumerated() {
                guard let value = bucket.value else { continue }
                let height = max(4, chartHeight * 0.86 * CGFloat(value / 3))
                let rect = CGRect(x: CGFloat(index) * slot + (slot - barWidth) / 2, y: chartHeight - height, width: barWidth, height: height)
                let color = StressLevel(value: value).color
                let opacity = selected == nil || selected == index ? 0.85 : 0.3
                context.fill(Path(roundedRect: rect, cornerRadius: min(4, barWidth / 2)), with: .color(color.opacity(opacity)))
            }

            // Achse: volle gerade Stunden, am Ende "jetzt".
            let calendar = Calendar.current
            var labelDate = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: first) ?? first
            while labelDate < end.addingTimeInterval(-50 * 60) {
                let labelX = x(labelDate)
                if labelX < size.width - 50 {
                    context.draw(
                        Text(PremiumFormat.time(labelDate)).font(AppPalette.font(11)).foregroundStyle(AppPalette.textMuted),
                        at: CGPoint(x: max(labelX, 16), y: size.height - 8)
                    )
                }
                labelDate = labelDate.addingTimeInterval(2 * 3600)
            }
            context.draw(
                Text("jetzt").font(AppPalette.font(11)).foregroundStyle(AppPalette.textMuted),
                at: CGPoint(x: size.width - 14, y: size.height - 8)
            )
        }
        .growY()
        .chartScrub($scrub)
        .overlay {
            if let selected, buckets.indices.contains(selected) {
                TooltipLayer(
                    anchor: (Double(selected) + 0.5) / Double(buckets.count),
                    title: "\(PremiumFormat.time(buckets[selected].start)) – \(PremiumFormat.time(buckets[selected].start.addingTimeInterval(StressDay.bucketSeconds)))",
                    lines: [tooltipLine(for: buckets[selected])]
                )
            }
        }
        .appHaptic(.selection, trigger: selected)
    }

    private func tooltipLine(for bucket: (start: Date, value: Double?)) -> TooltipLine {
        if let value = bucket.value {
            let level = StressLevel(value: value)
            return TooltipLine(text: "\(PremiumFormat.fix(value)) · \(level.label)", color: level.color)
        }
        let inWorkout = day.workouts.contains { $0.start < bucket.start.addingTimeInterval(StressDay.bucketSeconds) && $0.end > bucket.start }
        return TooltipLine(text: inWorkout ? "Workout – nicht gewertet" : "nicht gewertet", color: AppPalette.textMuted)
    }
}
