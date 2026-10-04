import SwiftUI

/// Hero-Karte "Tagesform" (Premium-Update, Variante B – Briefing 4.1): Tagesform-Wert + Headline, drei
/// 270°-Gauges (Erholung, Schlaf, Belastung mit Zielbereich) samt Veränderung zu gestern, der Stress-Block
/// (16 Balken seit 06:00) und darunter das aufklappbare Fitness-Briefing. Ersetzt den früheren
/// konzentrischen Dreifach-Ring mit den aufklappbaren Detail-Panels – Details gibt es jetzt auf eigenen
/// Unterseiten (`onOpen`).
struct MetricSummaryCard: View {
    let sleepMetrics: SleepMetrics?
    let recoveryMetrics: RecoveryMetrics?
    let strainMetrics: StrainMetrics?
    let yesterdaySleep: SleepMetrics?
    let yesterdayRecovery: RecoveryMetrics?
    let yesterdayStrain: StrainMetrics?
    let stressToday: StressDay?

    // Für das eingebettete Fitness-Briefing.
    let briefingRecentRecovery: [RecoveryMetrics]
    let briefingRecentStrain: [StrainMetrics]
    let checkIn: CheckInEntry?
    @ObservedObject var briefingStore: FitnessBriefingStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    let onOpen: (PremiumScreen) -> Void
    /// Teil 19: weiche Headline in der Pause ("Gut erholt – genieß den Tag.").
    var pauseLine: String? = nil

    /// Mittelwert aus Schlaf und Erholung (fehlt einer, zählt nur der andere).
    private var dayForm: Int? {
        let values = [sleepMetrics?.sleepPerformanceScore, recoveryMetrics?.recoveryScore].compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return Int((values.reduce(0, +) / Double(values.count)).rounded())
    }

    /// Eigene Werte für das ⓘ der Tagesform.
    private var dayFormInfoValues: [InfoValue] {
        var values: [InfoValue] = []
        if let recovery = recoveryMetrics?.recoveryScore {
            values.append(InfoValue(label: "Erholung", value: "\(Int(recovery.rounded())) %"))
        }
        if let sleep = sleepMetrics?.sleepPerformanceScore {
            values.append(InfoValue(label: "Schlafleistung", value: "\(Int(sleep.rounded())) %"))
        }
        if let dayForm {
            values.append(InfoValue(label: "Tagesform", value: "\(dayForm)"))
        }
        return values
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Nur "Tagesform" und der Wert, groß (ohne Satz darunter).
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Tagesform")
                        .font(AppPalette.font(24, .bold))
                        .tracking(-0.48)
                        .foregroundStyle(AppPalette.fillSuccess)
                    AnimatedNumber(value: dayForm.map(Double.init))
                        .font(AppPalette.font(30, .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer(minLength: 0)
                InfoButton(info: .dayForm, values: dayFormInfoValues, size: 28)
                    .padding(.vertical, -8)
            }
            .tourTarget(.tagesformHead)

            if let pauseLine {
                Text(pauseLine)
                    .font(AppPalette.font(24, .bold))
                    .tracking(-0.5)
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }

            HStack(spacing: 8) {
                recoveryGauge
                sleepGauge
                strainGauge
            }
            .tourTarget(.tagesformGauges)

            StressSummaryBlock(day: stressToday) { onOpen(.stress) }
                .cardFrame("today/screen-stress")

            FitnessBriefingRow(
                sleep: sleepMetrics,
                recovery: recoveryMetrics,
                todayStrain: strainMetrics,
                yesterdayStrain: yesterdayStrain,
                recentRecovery: briefingRecentRecovery,
                recentStrain: briefingRecentStrain,
                checkIn: checkIn,
                store: briefingStore,
                apiKeySettings: apiKeySettings
            )
            .tourTarget(.briefingRow)
        }
        .playfulCard()
    }

    // MARK: - Gauges

    private var recoveryGauge: some View {
        let value = recoveryMetrics?.recoveryScore
        return GaugeTile(
            heroID: "recovery", title: "Erholung", value: value, decimals: 0, unit: "%",
            fraction: value.map { $0 / 100 }, color: AppPalette.fillSuccess,
            delta: delta(value, yesterdayRecovery?.recoveryScore, decimals: 0)
        ) { onOpen(.recovery) }
    }

    private var sleepGauge: some View {
        let value = sleepMetrics?.sleepPerformanceScore
        return GaugeTile(
            heroID: "sleep", title: "Schlaf", value: value, decimals: 0, unit: "%",
            fraction: value.map { $0 / 100 }, color: AppPalette.accentBlue,
            delta: delta(value, yesterdaySleep?.sleepPerformanceScore, decimals: 0)
        ) { onOpen(.sleep) }
    }

    private var strainGauge: some View {
        let value = strainMetrics?.strainScore
        let target = PremiumInsights.strainTarget(forRecovery: recoveryMetrics?.recoveryScore)
        return GaugeTile(
            heroID: "strain", title: "Belastung", value: value, decimals: 1, unit: "von 21",
            fraction: value.map { $0 / 21 }, color: AppPalette.accentCoral,
            band: (target.lowerBound / 21)...(target.upperBound / 21),
            delta: delta(value, yesterdayStrain?.strainScore, decimals: 1)
        ) { onOpen(.strain) }
    }

    private func delta(_ today: Double?, _ yesterday: Double?, decimals: Int) -> Double? {
        guard let today, let yesterday else { return nil }
        let factor = pow(10, Double(decimals))
        return ((today - yesterday) * factor).rounded() / factor
    }
}

/// Eine der drei Gauge-Kacheln: 86-pt-Bogen (r 36, Strich 6), Wert in der Mitte, Name und Veränderung
/// zu gestern darunter. Antippen öffnet die jeweilige Unterseite.
private struct GaugeTile: View {
    /// `PremiumScreen.id` der Zielseite – Schlüssel für den Karten-Rahmen ("Karte wird Seite", Teil 12).
    let heroID: String
    let title: String
    let value: Double?
    let decimals: Int
    let unit: String
    let fraction: Double?
    let color: Color
    var band: ClosedRange<Double>? = nil
    let delta: Double?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    ArcGauge(fraction: fraction, color: color, lineWidth: 6, band: band, inset: 7)
                        .frame(width: 86, height: 86)
                    VStack(spacing: 0) {
                        AnimatedNumber(value: value, decimals: decimals)
                            .font(AppPalette.font(22, .medium))
                            .tracking(-0.66)
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(unit)
                            .font(AppPalette.font(10, .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .frame(width: 62)
                }
                Text(title)
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                deltaLabel
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .cardFrame("today/screen-" + heroID)
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(title) \(value.map { PremiumFormat.fix($0, decimals) } ?? "keine Daten") – Details öffnen")
    }

    @ViewBuilder
    private var deltaLabel: some View {
        if let delta {
            HStack(spacing: 3) {
                if delta != 0 {
                    Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
                        .font(.system(size: 10, weight: .bold))
                }
                Text(PremiumFormat.signed(delta, decimals: decimals))
                    .font(AppPalette.font(11, .semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(color)
        } else {
            Text("–")
                .font(AppPalette.font(11, .semibold))
                .foregroundStyle(AppPalette.textMuted)
        }
    }
}

/// Stress-Block der Tagesform-Karte: aktueller Wert + 16 Balken von 06:00 bis jetzt (lila, Deckkraft je
/// nach Wert). Antippen der Kopfzeile (bzw. der Fläche außerhalb der Balken) öffnet die Stress-Seite;
/// Antippen/Wischen über den Balken zeigt den Wert des jeweiligen Abschnitts.
struct StressSummaryBlock: View {
    let day: StressDay?
    let action: () -> Void

    private static let barCount = 16

    @State private var scrub: Double?

    private struct Slice {
        let start: Date
        let end: Date
        let value: Double?
    }

    private var slices: [Slice] {
        let calendar = Calendar.current
        let now = Date()
        guard let start = calendar.date(bySettingHour: StressDay.dayStartHour, minute: 0, second: 0, of: now),
              now.timeIntervalSince(start) >= 30 * 60, let day else { return [] }
        let length = now.timeIntervalSince(start) / Double(Self.barCount)
        return (0..<Self.barCount).map { index in
            let from = start.addingTimeInterval(Double(index) * length)
            let to = from.addingTimeInterval(length)
            return Slice(start: from, end: to, value: day.average(from: from, to: to))
        }
    }

    private var middleLabel: String {
        let calendar = Calendar.current
        let now = Date()
        guard let start = calendar.date(bySettingHour: StressDay.dayStartHour, minute: 0, second: 0, of: now) else { return "" }
        return PremiumFormat.time(start.addingTimeInterval(now.timeIntervalSince(start) / 2))
    }

    var body: some View {
        let values = slices
        let selected = scrubIndex(scrub, count: values.count)
        return VStack(alignment: .leading, spacing: 12) {
            Button(action: action) {
                header.contentShape(Rectangle())
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
            .accessibilityLabel("Stress heute – Details öffnen")

            if values.isEmpty || values.allSatisfy({ $0.value == nil }) {
                Text("Ab 06:00 erscheint hier dein Stressverlauf – aus deinem Puls in Ruhe.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                bars(values, selected: selected)
                    .chartScrub($scrub)
                    .overlay {
                        if let selected, values.indices.contains(selected) {
                            TooltipLayer(
                                anchor: (Double(selected) + 0.5) / Double(values.count),
                                title: "\(PremiumFormat.time(values[selected].start)) – \(PremiumFormat.time(values[selected].end))",
                                lines: [tooltipLine(values[selected].value)],
                                yOffset: -22
                            )
                        }
                    }
                    .appHaptic(.selection, trigger: selected)
                HStack {
                    Text("06:00")
                    Spacer()
                    Text(middleLabel)
                    Spacer()
                    Text("jetzt")
                }
                .font(AppPalette.font(11))
                .foregroundStyle(AppPalette.textMuted)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .animation(.easeOut(duration: 0.18), value: selected)
    }

    private func tooltipLine(_ value: Double?) -> TooltipLine {
        guard let value else { return TooltipLine(text: "nicht gewertet", color: AppPalette.textMuted) }
        let level = StressLevel(value: value)
        return TooltipLine(text: "\(PremiumFormat.fix(value)) · \(level.label)", color: level.color)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform.path")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppPalette.lilac)
            Text("Stress heute")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            if let latest = day?.latest {
                Text("\(PremiumFormat.fix(latest.value)) · \(StressLevel(value: latest.value).label)")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.lilac)
                    .monospacedDigit()
            } else {
                Text("Noch keine Werte")
                    .font(AppPalette.font(13, .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppPalette.textMuted)
        }
        .frame(minHeight: 30)
    }

    private func bars(_ values: [Slice], selected: Int?) -> some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(values.indices, id: \.self) { index in
                bar(values[index].value, index: index)
                    .opacity(selected == nil || selected == index ? 1 : 0.35)
            }
        }
        .frame(height: 34, alignment: .bottom)
    }

    @ViewBuilder
    private func bar(_ value: Double?, index: Int) -> some View {
        if let value {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(AppPalette.lilac.opacity(0.25 + value / 3 * 0.75))
                .frame(height: max(5, CGFloat(value / 3) * 34))
                .frame(maxWidth: .infinity)
                .growY(delay: Double(index) * 0.025)
        } else {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(height: 4)
                .frame(maxWidth: .infinity)
        }
    }
}
