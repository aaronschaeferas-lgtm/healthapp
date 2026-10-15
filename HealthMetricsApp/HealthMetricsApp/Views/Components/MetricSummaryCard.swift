import SwiftUI

/// Entwürfe für den Tagesform-Bereich – Auswahl über den Umschalter oben in der Karte, bis entschieden ist.
enum TagesformVariant: String, CaseIterable, Identifiable {
    case a, b, c, original

    var id: String { rawValue }
    static let storageKey = "hm.design.tagesformVariant"

    var label: String {
        switch self {
        case .a: return "A"
        case .b: return "B"
        case .c: return "C"
        case .original: return "Original"
        }
    }

    var name: String {
        switch self {
        case .a: return "Drei Ringe – Erholung in der Mitte"
        case .b: return "Große Zahl + kompakte Liste"
        case .c: return "Balken untereinander"
        case .original: return "Bisheriges Layout mit drei Bögen"
        }
    }
}

/// Tagesform auf "Heute": Kopf (Tagesform-Wert + ⓘ), Erholung/Schlaf/Belastung in einem von vier Layouts
/// (`TagesformVariant`), darunter Stress-Block und aufklappbares Fitness-Briefing. Details gibt es auf eigenen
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

    @AppStorage(TagesformVariant.storageKey) private var variantRaw = TagesformVariant.a.rawValue
    private var variant: TagesformVariant { TagesformVariant(rawValue: variantRaw) ?? .a }

    // MARK: Werte

    private var recoveryScore: Double? { recoveryMetrics?.recoveryScore }
    private var sleepScore: Double? { sleepMetrics?.sleepPerformanceScore }
    private var strainScore: Double? { strainMetrics?.strainScore }
    private var hrv: Double? { recoveryMetrics?.heartRateVariability }
    private var recoveryColor: Color { AppPalette.recoveryBand(recoveryScore) }
    private var strainTarget: ClosedRange<Double> {
        let target = PremiumInsights.strainTarget(forRecovery: recoveryScore)
        return (target.lowerBound / 21)...(target.upperBound / 21)
    }

    private var recoveryDelta: Double? { delta(recoveryScore, yesterdayRecovery?.recoveryScore, decimals: 0) }
    private var sleepDelta: Double? { delta(sleepScore, yesterdaySleep?.sleepPerformanceScore, decimals: 0) }
    private var strainDelta: Double? { delta(strainScore, yesterdayStrain?.strainScore, decimals: 1) }
    private var hrvDelta: Double? { delta(hrv, yesterdayRecovery?.heartRateVariability, decimals: 0) }

    private func text(_ value: Double?, _ decimals: Int) -> String {
        value.map { PremiumFormat.fix($0, decimals) } ?? "–"
    }

    /// Mittelwert aus Schlaf und Erholung (fehlt einer, zählt nur der andere).
    private var dayForm: Int? {
        let values = [sleepScore, recoveryScore].compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return Int((values.reduce(0, +) / Double(values.count)).rounded())
    }

    /// Eigene Werte für das ⓘ der Tagesform.
    private var dayFormInfoValues: [InfoValue] {
        var values: [InfoValue] = []
        if let recovery = recoveryScore {
            values.append(InfoValue(label: "Erholung", value: "\(Int(recovery.rounded())) %"))
        }
        if let sleep = sleepScore {
            values.append(InfoValue(label: "Schlafleistung", value: "\(Int(sleep.rounded())) %"))
        }
        if let dayForm {
            values.append(InfoValue(label: "Tagesform", value: "\(dayForm)"))
        }
        return values
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            variantPicker
            if variant == .original {
                originalLayout
            } else {
                header
                if let pauseLine { pauseText(pauseLine) }
                Group {
                    switch variant {
                    case .a: ringsLayout
                    case .b: numberListLayout
                    case .c: barsLayout
                    case .original: EmptyView()
                    }
                }
                .tourTarget(.tagesformGauges)
                StressSummaryBlock(day: stressToday) { onOpen(.stress) }
                    .cardFrame("today/screen-stress")
                briefingRow
                    .padding(16)
                    .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
                    .tourTarget(.briefingRow)
            }
        }
        .animation(.premium(0.4), value: variantRaw)
    }

    // MARK: - Entwurf wählen

    private var variantPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                SectionLabel(text: "Entwurf", size: 11)
                    .padding(.trailing, 4)
                ForEach(TagesformVariant.allCases) { option in
                    let active = option == variant
                    Button {
                        Feedback.play(.select)
                        variantRaw = option.rawValue
                    } label: {
                        Text(option.label)
                            .font(AppPalette.headline(11, .bold))
                            .pulseHeadline(11)
                            .foregroundStyle(active ? AppPalette.onAccent : AppPalette.textSecondary)
                            .padding(.horizontal, 12)
                            .frame(minWidth: 36, minHeight: 32)
                            .background(Capsule().fill(active ? AppPalette.fillSuccess : Color.white.opacity(0.06)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Entwurf \(option.label): \(option.name)")
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }
            Text(variant.name)
                .font(AppPalette.font(12, .semibold))
                .foregroundStyle(AppPalette.textMuted)
        }
    }

    // MARK: - Gemeinsame Teile

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            SectionLabel(text: "Tagesform")
            if let dayForm {
                Text("\(dayForm)")
                    .font(AppPalette.number(20, .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            InfoButton(info: .dayForm, values: dayFormInfoValues, size: 28)
                .padding(.vertical, -8)
        }
        .tourTarget(.tagesformHead)
    }

    private func pauseText(_ line: String) -> some View {
        Text(line)
            .font(AppPalette.font(18, .semibold))
            .foregroundStyle(AppPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity)
    }

    private var briefingRow: some View {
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
    }

    private func deltaText(_ value: Double?, decimals: Int) -> some View {
        Text(value.map { "\(PremiumFormat.signed($0, decimals: decimals)) zu gestern" } ?? "–")
            .font(AppPalette.font(12, .semibold))
            .foregroundStyle(AppPalette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: - Entwurf A: drei Ringe

    private var ringsLayout: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 6) {
                ringButton(heroID: "sleep", screen: .sleep, progress: (sleepScore ?? 0) / 100, value: sleepScore.map { "\(Int($0.rounded()))%" } ?? "–",
                           label: "Schlaf", color: AppPalette.accentBlue, diameter: 92, delta: sleepDelta, decimals: 0)
                ringButton(heroID: "recovery", screen: .recovery, progress: (recoveryScore ?? 0) / 100, value: recoveryScore.map { "\(Int($0.rounded()))%" } ?? "–",
                           label: "Erholung", color: recoveryColor, diameter: 124, delta: recoveryDelta, decimals: 0)
                ringButton(heroID: "strain", screen: .strain, progress: (strainScore ?? 0) / 21, value: text(strainScore, 1),
                           label: "Belastung", color: AppPalette.accentCoral, diameter: 92, delta: strainDelta, decimals: 1)
            }
            .frame(maxWidth: .infinity)
            if recoveryScore != nil {
                PulseChip(text: "Erholung \(AppPalette.recoveryBandName(recoveryScore))", color: recoveryColor)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func ringButton(heroID: String, screen: PremiumScreen, progress: Double, value: String, label: String,
                            color: Color, diameter: CGFloat, delta: Double?, decimals: Int) -> some View {
        Button { onOpen(screen) } label: {
            VStack(spacing: 10) {
                ScoreRing(progress: progress, value: value, label: label, color: color, diameter: diameter)
                Text(delta.map { PremiumFormat.signed($0, decimals: decimals) } ?? "–")
                    .font(AppPalette.number(13, .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .cardFrame("today/screen-" + heroID)
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(label) \(value) – Details öffnen")
    }

    // MARK: - Entwurf B: große Zahl + kompakte Liste

    private var numberListLayout: some View {
        HStack(alignment: .center, spacing: 16) {
            Button { onOpen(.recovery) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Erholung", size: 11)
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(recoveryScore.map { "\(Int($0.rounded()))" } ?? "–")
                            .font(AppPalette.number(88, .bold))
                            .monospacedDigit()
                            .foregroundStyle(recoveryScore == nil ? AppPalette.textMuted : recoveryColor)
                            .contentTransition(.numericText())
                        Text("%")
                            .font(AppPalette.number(28, .semibold))
                            .foregroundStyle(Color.white.opacity(0.56))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    if recoveryScore != nil {
                        PulseChip(text: AppPalette.recoveryBandName(recoveryScore), color: recoveryColor)
                    }
                    deltaText(recoveryDelta, decimals: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .cardFrame("today/screen-recovery")
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))

            VStack(spacing: 0) {
                compactRow(heroID: "sleep", screen: .sleep, title: "Schlaf", value: text(sleepScore, 0), unit: "%",
                           fraction: sleepScore.map { $0 / 100 }, band: nil, color: AppPalette.accentBlue)
                Rectangle().fill(AppPalette.line).frame(height: 1)
                compactRow(heroID: "strain", screen: .strain, title: "Belastung", value: text(strainScore, 1), unit: "/21",
                           fraction: strainScore.map { $0 / 21 }, band: strainTarget, color: AppPalette.accentCoral)
                Rectangle().fill(AppPalette.line).frame(height: 1)
                compactRow(heroID: nil, screen: .recovery, title: "HRV", value: text(hrv, 0), unit: "ms",
                           fraction: nil, band: nil, color: AppPalette.recoveryNeutral)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
        }
    }

    private func compactRow(heroID: String?, screen: PremiumScreen, title: String, value: String, unit: String,
                            fraction: Double?, band: ClosedRange<Double>?, color: Color) -> some View {
        Button { onOpen(screen) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    SectionLabel(text: title, size: 10)
                    Spacer(minLength: 4)
                    Text(value)
                        .font(AppPalette.number(20, .bold))
                        .monospacedDigit()
                        .foregroundStyle(value == "–" ? AppPalette.textMuted : color)
                    Text(unit)
                        .font(AppPalette.number(11, .semibold))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                if fraction != nil || band != nil {
                    TagesformBar(fraction: fraction, band: band, color: color, height: 3)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .modifier(OptionalCardFrame(id: heroID.map { "today/screen-" + $0 }))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("\(title) \(value) \(unit) – Details öffnen")
    }

    // MARK: - Entwurf C: Balken untereinander

    private var barsLayout: some View {
        VStack(spacing: 10) {
            barRow(heroID: "recovery", screen: .recovery, title: "Erholung", value: recoveryScore.map { "\(Int($0.rounded()))" } ?? "–",
                   unit: "%", color: recoveryColor, delta: recoveryDelta, decimals: 0) {
                BandBar(score: recoveryScore)
            }
            barRow(heroID: "sleep", screen: .sleep, title: "Schlaf", value: text(sleepScore, 0),
                   unit: "%", color: AppPalette.accentBlue, delta: sleepDelta, decimals: 0) {
                TagesformBar(fraction: sleepScore.map { $0 / 100 }, band: nil, color: AppPalette.accentBlue, height: 8)
            }
            barRow(heroID: "strain", screen: .strain, title: "Belastung", value: text(strainScore, 1),
                   unit: "von 21", color: AppPalette.accentCoral, delta: strainDelta, decimals: 1) {
                TagesformBar(fraction: strainScore.map { $0 / 21 }, band: strainTarget, color: AppPalette.accentCoral, height: 8)
            }
        }
    }

    private func barRow<Bar: View>(heroID: String, screen: PremiumScreen, title: String, value: String, unit: String,
                                   color: Color, delta: Double?, decimals: Int, @ViewBuilder bar: () -> Bar) -> some View {
        Button { onOpen(screen) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    SectionLabel(text: title, size: 11)
                    Spacer(minLength: 8)
                    Text(delta.map { "\(PremiumFormat.signed($0, decimals: decimals)) zu gestern" } ?? "")
                        .font(AppPalette.font(12, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value)
                        .font(AppPalette.number(44, .bold))
                        .monospacedDigit()
                        .foregroundStyle(value == "–" ? AppPalette.textMuted : color)
                        .contentTransition(.numericText())
                    Text(unit)
                        .font(AppPalette.number(16, .semibold))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                bar()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .cardFrame("today/screen-" + heroID)
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("\(title) \(value) \(unit) – Details öffnen")
    }

    // MARK: - Original: Kopf + drei Bögen in einer Karte

    private var originalLayout: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Tagesform")
                        .font(AppPalette.font(24, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                    Text(dayForm.map { "\($0)" } ?? "–")
                        .font(AppPalette.number(30, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                InfoButton(info: .dayForm, values: dayFormInfoValues, size: 28)
                    .padding(.vertical, -8)
            }
            .tourTarget(.tagesformHead)

            if let pauseLine { pauseText(pauseLine) }

            HStack(spacing: 8) {
                OriginalGaugeTile(heroID: "recovery", title: "Erholung", value: recoveryScore, decimals: 0, unit: "%",
                                  fraction: recoveryScore.map { $0 / 100 }, color: recoveryColor, delta: recoveryDelta) { onOpen(.recovery) }
                OriginalGaugeTile(heroID: "sleep", title: "Schlaf", value: sleepScore, decimals: 0, unit: "%",
                                  fraction: sleepScore.map { $0 / 100 }, color: AppPalette.accentBlue, delta: sleepDelta) { onOpen(.sleep) }
                OriginalGaugeTile(heroID: "strain", title: "Belastung", value: strainScore, decimals: 1, unit: "von 21",
                                  fraction: strainScore.map { $0 / 21 }, color: AppPalette.accentCoral, band: strainTarget,
                                  delta: strainDelta) { onOpen(.strain) }
            }
            .tourTarget(.tagesformGauges)

            StressSummaryBlock(day: stressToday) { onOpen(.stress) }
                .cardFrame("today/screen-stress")

            briefingRow
                .tourTarget(.briefingRow)
        }
        .playfulCard()
    }

    private func delta(_ today: Double?, _ yesterday: Double?, decimals: Int) -> Double? {
        guard let today, let yesterday else { return nil }
        let factor = pow(10, Double(decimals))
        return ((today - yesterday) * factor).rounded() / factor
    }
}

/// Dünner Balken mit optionalem Zielbereich (hellere Spur), z. B. Belastung.
private struct TagesformBar: View {
    let fraction: Double?
    let band: ClosedRange<Double>?
    let color: Color
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                if let band {
                    Capsule()
                        .fill(color.opacity(0.3))
                        .frame(width: proxy.size.width * CGFloat(band.upperBound - band.lowerBound))
                        .offset(x: proxy.size.width * CGFloat(band.lowerBound))
                }
                if let fraction {
                    Capsule()
                        .fill(color)
                        .frame(width: proxy.size.width * CGFloat(min(max(fraction, 0), 1)))
                        .animation(.premium(0.8), value: fraction)
                }
            }
        }
        .frame(height: height)
    }
}

/// Bogen-Kachel des Original-Layouts: 86-pt-Bogen, Wert in der Mitte, Name und Veränderung darunter.
private struct OriginalGaugeTile: View {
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
                            .font(AppPalette.number(22, .bold))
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
                Group {
                    if let delta {
                        Text(PremiumFormat.signed(delta, decimals: decimals))
                            .foregroundStyle(color)
                    } else {
                        Text("–")
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                .font(AppPalette.number(12, .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .subTile(padding: 0, cornerRadius: AppPalette.radiusCard)
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .cardFrame("today/screen-" + heroID)
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(title) \(value.map { PremiumFormat.fix($0, decimals) } ?? "keine Daten") – Details öffnen")
    }
}

/// `cardFrame` nur, wenn eine Zielseite existiert.
private struct OptionalCardFrame: ViewModifier {
    let id: String?

    func body(content: Content) -> some View {
        if let id {
            content.cardFrame(id)
        } else {
            content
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
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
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
            SectionLabel(text: "Stress heute", color: AppPalette.textPrimary)
            Spacer()
            if let latest = day?.latest {
                Text("\(PremiumFormat.fix(latest.value)) · \(StressLevel(value: latest.value).label)")
                    .font(AppPalette.number(16, .bold))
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
