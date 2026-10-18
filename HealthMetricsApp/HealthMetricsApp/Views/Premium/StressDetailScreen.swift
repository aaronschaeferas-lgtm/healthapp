import SwiftUI

/// Vela · Seite „Stress“ (Skala 0–3): „Tag“ als Streifen aus Halbstunden-Abschnitten ab 06:00 in Ember-Stufen
/// (Training gestrichelt, nicht gewertet) mit Scrubbing über den Readout; Woche bis Jahr als Tagesschnitt. Darunter
/// Einordnung, Verteilung als Strich-Meter und der stressigste Wochentag.
struct StressDetailScreen: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var parentTitle = "Körper"
    let onClose: () -> Void

    @State private var stripSelection: Int?

    private var today: StressDay? { dataStore.todayStress }

    var body: some View {
        VelaDetailPage(
            title: "Stress", parentTitle: parentTitle, rangeKey: "stress", askTopic: .stress,
            info: .stress, infoValues: infoValues, series: series, onClose: onClose,
            dayContent: { dayContent }
        ) {
            Text(heroSentence)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            distributionSection
            if let insight = weekdayInsight {
                VelaDetailSection("Wochentage") {
                    Text(.init(insight))
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(VelaSpace.s4)
                }
            }
        }
    }

    private var series: VelaDetailSeries {
        VelaDetailSeries(
            daily: dataStore.stressHistory.map { VelaDailyValue(date: $0.date, value: $0.average) },
            domain: 0...3,
            color: VelaColor.accentStrain,
            unit: "/ 3",
            decimals: 1,
            state: { value in
                let level = StressLevel(value: value)
                return (text: level.label, color: Self.levelColor(level))
            },
            higherIsBetter: false
        )
    }

    /// Ember-Stufung: Ruhe neutral, dann leicht → hoch wärmer.
    static func levelColor(_ level: StressLevel) -> Color {
        switch level {
        case .calm: return VelaColor.textSecondary
        case .low: return VelaColor.stateLowText.opacity(0.75)
        case .medium: return VelaColor.stateLowText
        case .high: return VelaColor.accentStrain
        }
    }

    static func levelFill(_ level: StressLevel) -> Color {
        VelaColor.stressLevels[level.rawValue]
    }

    // MARK: - Tag

    private var isLive: Bool {
        guard let latest = today?.latest else { return false }
        return Date().timeIntervalSince(latest.at) <= 60 * 60
    }

    /// Halbstunden-Abschnitte ab 06:00 (je zwei 15-min-Werte zusammengefasst; die Berechnung bleibt unverändert).
    private var halfHours: [StressHalfHour] {
        guard let today else { return [] }
        let quarters = today.buckets(until: Date())
        var result: [StressHalfHour] = []
        var index = 0
        while index < quarters.count {
            let pair = Array(quarters[index..<min(index + 2, quarters.count)])
            let start = pair[0].start
            let end = start.addingTimeInterval(StressDay.bucketSeconds * 2)
            let values = pair.compactMap { $0.value }
            let workout = today.workouts.contains { $0.start < end && $0.end > start }
            result.append(StressHalfHour(start: start, value: values.isEmpty ? nil : Statistics.mean(values), workout: workout))
            index += 2
        }
        return result
    }

    private var dayContent: some View {
        let parts = halfHours
        let selected = stripSelection.flatMap { parts.indices.contains($0) ? parts[$0] : nil }
        let value = selected?.value ?? (selected == nil ? today?.latest?.value : nil)
        let level = value.map { StressLevel(value: $0) }
        let caption: String
        if let selected {
            caption = "\(PremiumFormat.time(selected.start))–\(PremiumFormat.time(selected.start.addingTimeInterval(1800)))"
        } else {
            caption = isLive ? "Jetzt" : "Zuletzt"
        }
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(caption).font(VelaFont.labelRegular).monospacedDigit().foregroundStyle(VelaColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value.map { VelaFormat.decimal($0, 1) } ?? "– –")
                        .font(VelaFont.displayL)
                        .monospacedDigit()
                        .tracking(VelaFont.tracking(forSize: 64))
                        .foregroundStyle(value == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                        .contentTransition(.numericText())
                    if value != nil {
                        Text("/ 3").font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                    }
                }
                HStack(spacing: VelaSpace.s3) {
                    if let level {
                        Text(level.label).font(VelaFont.label).foregroundStyle(Self.levelColor(level))
                    } else if selected?.workout == true {
                        Text("Training – nicht gewertet").font(VelaFont.label).foregroundStyle(VelaColor.textTertiary)
                    } else if selected != nil {
                        Text("nicht gewertet").font(VelaFont.label).foregroundStyle(VelaColor.textTertiary)
                    }
                    if let average = today?.average, selected == nil {
                        Text("Ø heute \(VelaFormat.decimal(average, 1))")
                            .font(VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }
            }
            .frame(minHeight: 100, alignment: .topLeading)
            .animation(.easeInOut(duration: VelaMotion.fast), value: stripSelection)
            .accessibilityElement(children: .combine)

            if parts.contains(where: { $0.value != nil }) {
                StressStrip(parts: parts, selection: $stripSelection)
                Text("Während des Trainings wird Stress nicht gewertet – dein Puls steigt dort aus gutem Grund. Ebenso Zeiten, in denen du viel gehst.")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Ab 06:00 erscheint hier dein Verlauf – sobald Pulswerte in Ruhe vorliegen.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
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
            return "Noch keine Stresswerte – dafür braucht es Pulswerte in Ruhe, ohne Bewegung oder Training."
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

    // MARK: - Verteilung

    private var distributionSection: some View {
        let distribution = today?.distribution ?? [:]
        return VelaDetailSection("Verteilung heute") {
            if distribution.isEmpty {
                Text("Noch keine gewerteten Zeiten heute.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .padding(VelaSpace.s4)
            } else {
                VStack(spacing: VelaSpace.s4) {
                    ForEach(StressLevel.allCases.reversed()) { level in
                        let share = distribution[level] ?? 0
                        VelaMeterRow(title: level.label, value: share * 100, goal: 100,
                                     valueText: "\(Int((share * 100).rounded())) %", goalText: "100 %",
                                     ticks: 30, color: Self.levelFill(level))
                    }
                }
                .padding(VelaSpace.s4)
            }
        }
    }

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
        return "**\(names[top.key] ?? "Einzelne Tage")** sind bei dir die stressigsten Tage – im Schnitt **\(VelaFormat.signed(diff, 1))** über dem Wochenmittel."
    }

    /// Eigene Werte für die Erklärung (ⓘ).
    private var infoValues: [InfoValue] {
        guard let today, let average = today.average else { return [] }
        return [
            InfoValue(label: "Ø heute", value: "\(VelaFormat.decimal(average, 1)) · \(StressLevel(value: average).label)"),
        ]
    }
}


/// Halbstunde des Stress-Verlaufs.
private struct StressHalfHour {
    let start: Date
    let value: Double?
    let workout: Bool
}

/// Streifen aus Halbstunden-Abschnitten: Stufe als Ember-Ton, Training gestrichelt, nicht gewertet als Strich auf der
/// Basis. Finger auflegen und ziehen wählt einen Abschnitt (Haptik je Abschnitt), Loslassen springt nach 1,5 s zurück.
private struct StressStrip: View {
    let parts: [StressHalfHour]
    @Binding var selection: Int?

    @State private var releaseToken = 0

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            GeometryReader { proxy in
                let count = max(parts.count, 1)
                let slot = proxy.size.width / CGFloat(count)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(parts.indices, id: \.self) { index in
                        tile(parts[index], selected: selection == index)
                            .frame(width: max(slot - 2, 1))
                            .frame(width: slot)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            releaseToken += 1
                            let index = min(max(Int(drag.location.x / slot), 0), count - 1)
                            if index != selection {
                                selection = index
                                VelaHaptic.scrubTick.play()
                            }
                        }
                        .onEnded { _ in
                            releaseToken += 1
                            let token = releaseToken
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                if token == releaseToken { selection = nil }
                            }
                        }
                )
            }
            .frame(height: 56)
            HStack {
                Text("06:00")
                Spacer()
                if parts.count > 8 { Text(PremiumFormat.time(parts[parts.count / 2].start)) }
                Spacer()
                Text("jetzt")
            }
            .font(VelaFont.micro)
            .foregroundStyle(VelaColor.textTertiary)
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private func tile(_ part: StressHalfHour, selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
        if let value = part.value {
            shape
                .fill(StressDetailScreen.levelFill(StressLevel(value: value)))
                .overlay(shape.strokeBorder(selected ? VelaColor.textPrimary : .clear, lineWidth: 1.5))
                .frame(height: 56)
        } else if part.workout {
            shape
                .strokeBorder(VelaColor.dataNeutral, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .overlay(shape.strokeBorder(selected ? VelaColor.textPrimary : .clear, lineWidth: 1.5))
                .frame(height: 56)
        } else {
            Rectangle()
                .fill(selected ? VelaColor.textPrimary : VelaColor.dataNeutral)
                .frame(height: 2)
        }
    }

    private var accessibilityText: String {
        let rated = parts.compactMap(\.value)
        guard let high = rated.max() else { return "Stress heute, noch keine Werte" }
        return "Stress heute in Halbstunden, höchste Stufe \(StressLevel(value: high).label), \(parts.filter(\.workout).count) Abschnitte Training"
    }
}
