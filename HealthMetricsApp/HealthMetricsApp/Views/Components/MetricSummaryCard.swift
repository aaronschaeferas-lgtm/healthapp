import SwiftUI

// MARK: - Einstellungen der Tagesform

/// Layout des Tagesform-Bereichs (Anpassen über den Stift-Knopf).
enum TagesformVariant: String, CaseIterable, Identifiable {
    case b, a, c, original

    var id: String { rawValue }
    static let storageKey = "hm.tagesform.layout"

    var name: String {
        switch self {
        case .a: return "Drei Ringe"
        case .b: return "Zahl + Liste"
        case .c: return "Balken"
        case .original: return "Bögen"
        }
    }

    var detail: String {
        switch self {
        case .a: return "Hauptwert als großer Ring, zwei Werte daneben"
        case .b: return "Hauptwert als große Zahl, drei Werte als Liste"
        case .c: return "Alle Werte als Karten mit Balken untereinander"
        case .original: return "Hauptwert und zwei Werte als Bögen in einer Karte"
        }
    }
}

/// Werte, die die Tagesform zeigen kann.
enum TagesMetric: String, CaseIterable, Identifiable {
    case recovery, dayForm, sleep, strain, hrv, restingHR, stress, respiratory, spo2, sleepDuration

    var id: String { rawValue }

    static let mainKey = "hm.tagesform.main"
    static let listKey = "hm.tagesform.list"
    /// Als großer Hauptwert wählbar.
    static let mainOptions: [TagesMetric] = [.recovery, .dayForm, .sleep, .strain]
    static let defaultList: [TagesMetric] = [.sleep, .strain, .hrv]

    var title: String {
        switch self {
        case .recovery: return "Erholung"
        case .dayForm: return "Tagesform"
        case .sleep: return "Schlaf"
        case .strain: return "Belastung"
        case .hrv: return "HRV"
        case .restingHR: return "Ruhepuls"
        case .stress: return "Stress"
        case .respiratory: return "Atemfrequenz"
        case .spo2: return "SpO₂"
        case .sleepDuration: return "Schlafdauer"
        }
    }

    var icon: String {
        switch self {
        case .recovery: return "bolt.heart"
        case .dayForm: return "scope"
        case .sleep, .sleepDuration: return "moon"
        case .strain: return "flame"
        case .hrv: return "waveform.path.ecg"
        case .restingHR: return "heart"
        case .stress: return "waveform.path"
        case .respiratory: return "wind"
        case .spo2: return "drop"
        }
    }

    /// Liste aus dem gespeicherten Text ("sleep,strain,hrv"), ohne Hauptwert und Doppelte.
    static func list(from raw: String, main: TagesMetric) -> [TagesMetric] {
        var result: [TagesMetric] = []
        for part in raw.split(separator: ",") {
            if let metric = TagesMetric(rawValue: String(part)), metric != main, !result.contains(metric) {
                result.append(metric)
            }
        }
        for fallback in defaultList + allCases where result.count < 3 {
            if fallback != main, !result.contains(fallback) { result.append(fallback) }
        }
        return Array(result.prefix(3))
    }
}

/// Aufbereiteter Wert für die Anzeige.
private struct MetricShown {
    let metric: TagesMetric
    let value: Double?
    let text: String
    let unit: String
    let fraction: Double?
    var band: ClosedRange<Double>? = nil
    let color: Color
    let screen: PremiumScreen
    /// Schlüssel für "Karte wird Seite" – nur Erholung, Schlaf und Belastung haben eine eigene Zielseite.
    let heroID: String?
    let delta: Double?
    let decimals: Int

    var title: String { metric.title }
    var deltaText: String? { delta.map { PremiumFormat.signed($0, decimals: decimals) } }
}

// MARK: - Tagesform

/// Tagesform auf "Heute" als eigene Karte: Kopf (Tagesform-Wert, ⓘ, Stift zum Anpassen), darunter Hauptwert und
/// drei weitere Werte im gewählten Layout (Standard: große Zahl + Liste) und der Stress-Block. Details gibt es auf eigenen
/// Unterseiten (`onOpen`).
struct MetricSummaryCard: View {
    let sleepMetrics: SleepMetrics?
    let recoveryMetrics: RecoveryMetrics?
    let strainMetrics: StrainMetrics?
    let yesterdaySleep: SleepMetrics?
    let yesterdayRecovery: RecoveryMetrics?
    let yesterdayStrain: StrainMetrics?
    let stressToday: StressDay?

    // Früher für das eingebettete Fitness-Briefing – die Karte zeigt es nicht mehr.
    let briefingRecentRecovery: [RecoveryMetrics]
    let briefingRecentStrain: [StrainMetrics]
    let checkIn: CheckInEntry?
    @ObservedObject var briefingStore: FitnessBriefingStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    let onOpen: (PremiumScreen) -> Void
    /// Teil 19: weiche Headline in der Pause ("Gut erholt – genieß den Tag.").
    var pauseLine: String? = nil

    @AppStorage(TagesformVariant.storageKey) private var variantRaw = TagesformVariant.b.rawValue
    @AppStorage(TagesMetric.mainKey) private var mainRaw = TagesMetric.recovery.rawValue
    @AppStorage(TagesMetric.listKey) private var listRaw = "sleep,strain,hrv"
    @State private var customizing = false

    private var variant: TagesformVariant { TagesformVariant(rawValue: variantRaw) ?? .b }
    private var mainMetric: TagesMetric {
        let metric = TagesMetric(rawValue: mainRaw) ?? .recovery
        return TagesMetric.mainOptions.contains(metric) ? metric : .recovery
    }
    private var listMetrics: [TagesMetric] { TagesMetric.list(from: listRaw, main: mainMetric) }

    private var main: MetricShown { shown(mainMetric) }
    private var list: [MetricShown] { listMetrics.map(shown) }

    // MARK: Werte

    private func dayForm(_ sleep: SleepMetrics?, _ recovery: RecoveryMetrics?) -> Double? {
        let values = [sleep?.sleepPerformanceScore, recovery?.recoveryScore].compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return (values.reduce(0, +) / Double(values.count)).rounded()
    }

    private var strainTarget: ClosedRange<Double> {
        let target = PremiumInsights.strainTarget(forRecovery: recoveryMetrics?.recoveryScore)
        return (target.lowerBound / 21)...(target.upperBound / 21)
    }

    private func shown(_ metric: TagesMetric) -> MetricShown {
        func fix(_ value: Double?, _ decimals: Int) -> String { value.map { PremiumFormat.fix($0, decimals) } ?? "–" }
        switch metric {
        case .recovery:
            let value = recoveryMetrics?.recoveryScore
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "%", fraction: value.map { $0 / 100 },
                               color: AppPalette.recoveryBand(value), screen: .recovery, heroID: "recovery",
                               delta: delta(value, yesterdayRecovery?.recoveryScore, decimals: 0), decimals: 0)
        case .dayForm:
            let value = dayForm(sleepMetrics, recoveryMetrics)
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "", fraction: value.map { $0 / 100 },
                               color: AppPalette.recoveryBand(value), screen: .recovery, heroID: nil,
                               delta: delta(value, dayForm(yesterdaySleep, yesterdayRecovery), decimals: 0), decimals: 0)
        case .sleep:
            let value = sleepMetrics?.sleepPerformanceScore
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "%", fraction: value.map { $0 / 100 },
                               color: AppPalette.accentBlue, screen: .sleep, heroID: "sleep",
                               delta: delta(value, yesterdaySleep?.sleepPerformanceScore, decimals: 0), decimals: 0)
        case .strain:
            let value = strainMetrics?.strainScore
            return MetricShown(metric: metric, value: value, text: fix(value, 1), unit: "/21", fraction: value.map { $0 / 21 },
                               band: strainTarget, color: AppPalette.accentCoral, screen: .strain, heroID: "strain",
                               delta: delta(value, yesterdayStrain?.strainScore, decimals: 1), decimals: 1)
        case .hrv:
            let value = recoveryMetrics?.heartRateVariability
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "ms", fraction: nil,
                               color: AppPalette.recoveryNeutral, screen: .recovery, heroID: nil,
                               delta: delta(value, yesterdayRecovery?.heartRateVariability, decimals: 0), decimals: 0)
        case .restingHR:
            let value = recoveryMetrics?.restingHeartRate
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "bpm", fraction: nil,
                               color: AppPalette.recoveryNeutral, screen: .recovery, heroID: nil,
                               delta: delta(value, yesterdayRecovery?.restingHeartRate, decimals: 0), decimals: 0)
        case .stress:
            let value = stressToday?.latest?.value
            return MetricShown(metric: metric, value: value, text: fix(value, 1), unit: "/3", fraction: value.map { $0 / 3 },
                               color: AppPalette.lilac, screen: .stress, heroID: nil, delta: nil, decimals: 1)
        case .respiratory:
            let value = recoveryMetrics?.respiratoryRate
            return MetricShown(metric: metric, value: value, text: fix(value, 1), unit: "/min", fraction: nil,
                               color: AppPalette.recoveryNeutral, screen: .recovery, heroID: nil,
                               delta: delta(value, yesterdayRecovery?.respiratoryRate, decimals: 1), decimals: 1)
        case .spo2:
            let value = recoveryMetrics?.bloodOxygen
            return MetricShown(metric: metric, value: value, text: fix(value, 0), unit: "%", fraction: nil,
                               color: AppPalette.recoveryNeutral, screen: .recovery, heroID: nil,
                               delta: delta(value, yesterdayRecovery?.bloodOxygen, decimals: 0), decimals: 0)
        case .sleepDuration:
            let value = sleepMetrics.map { $0.timeAsleep / 3600 }
            let text = sleepMetrics.map { PremiumFormat.duration($0.timeAsleep) } ?? "–"
            let need = sleepMetrics.map { max($0.sleepNeed, 1) }
            return MetricShown(metric: metric, value: value, text: text, unit: "h",
                               fraction: sleepMetrics.flatMap { metrics in need.map { metrics.timeAsleep / $0 } },
                               color: AppPalette.accentBlue, screen: .sleep, heroID: nil,
                               delta: delta(value, yesterdaySleep.map { $0.timeAsleep / 3600 }, decimals: 1), decimals: 1)
        }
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
        if let form = dayForm(sleepMetrics, recoveryMetrics) {
            values.append(InfoValue(label: "Tagesform", value: "\(Int(form))"))
        }
        return values
    }

    var body: some View {
        Group {
            if variant == .original {
                originalLayout
            } else {
                VStack(alignment: .leading, spacing: 20) {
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
                }
                // Eigene Karte wie die übrigen Bereiche – innen nur leichte Kacheln.
                .playfulCard(padding: 18)
            }
        }
        .animation(.premium(0.4), value: variantRaw)
        .animation(.premium(0.4), value: mainRaw)
        .animation(.premium(0.4), value: listRaw)
        .sheet(isPresented: $customizing) {
            TagesformCustomizeSheet(variantRaw: $variantRaw, mainRaw: $mainRaw, listRaw: $listRaw)
        }
    }

    // MARK: - Gemeinsame Teile

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            SectionLabel(text: "Tagesform")
            if mainMetric != .dayForm, let form = dayForm(sleepMetrics, recoveryMetrics) {
                Text("\(Int(form))")
                    .font(AppPalette.number(20, .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            headerButtons
        }
        .tourTarget(.tagesformHead)
    }

    /// ⓘ und Stift (Anpassen).
    private var headerButtons: some View {
        HStack(spacing: 2) {
            Button {
                Feedback.play(.select)
                customizing = true
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tagesform anpassen")
            InfoButton(info: .dayForm, values: dayFormInfoValues, size: 28)
                .padding(.vertical, -8)
        }
    }

    private func pauseText(_ line: String) -> some View {
        Text(line)
            .font(AppPalette.font(18, .semibold))
            .foregroundStyle(AppPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity)
    }

    // MARK: - A: drei Ringe

    private var ringsLayout: some View {
        let side = Array(list.prefix(2))
        return VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 6) {
                if let left = side.first { ringButton(left, diameter: 92) }
                ringButton(main, diameter: 124)
                if side.count > 1 { ringButton(side[1], diameter: 92) }
            }
            .frame(maxWidth: .infinity)
            if mainMetric == .recovery, main.value != nil {
                PulseChip(text: "Erholung \(AppPalette.recoveryBandName(main.value))", color: main.color)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func ringButton(_ item: MetricShown, diameter: CGFloat) -> some View {
        Button { onOpen(item.screen) } label: {
            VStack(spacing: 10) {
                ScoreRing(progress: item.fraction ?? 0, value: item.text + (item.unit == "%" ? "%" : ""),
                          label: item.title, color: item.color, diameter: diameter)
                Text(item.deltaText ?? "–")
                    .font(AppPalette.number(13, .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .modifier(OptionalCardFrame(id: item.heroID.map { "today/screen-" + $0 }))
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(item.title) \(item.text) \(item.unit) – Details öffnen")
    }

    // MARK: - B: große Zahl + kompakte Liste

    private var numberListLayout: some View {
        HStack(alignment: .center, spacing: 16) {
            Button { onOpen(main.screen) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: main.title, size: 11)
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(main.text)
                            .font(AppPalette.number(88, .bold))
                            .monospacedDigit()
                            .foregroundStyle(main.value == nil ? AppPalette.textMuted : main.color)
                            .contentTransition(.numericText())
                        if !main.unit.isEmpty {
                            Text(main.unit)
                                .font(AppPalette.number(28, .semibold))
                                .foregroundStyle(Color.white.opacity(0.56))
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    if mainMetric == .recovery || mainMetric == .dayForm, main.value != nil {
                        PulseChip(text: AppPalette.recoveryBandName(main.value), color: main.color)
                    }
                    Text(main.deltaText.map { "\($0) zu gestern" } ?? "–")
                        .font(AppPalette.font(12, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .modifier(OptionalCardFrame(id: main.heroID.map { "today/screen-" + $0 }))
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))

            VStack(spacing: 0) {
                let rows = list
                ForEach(rows.indices, id: \.self) { index in
                    if index > 0 {
                        Rectangle().fill(AppPalette.line).frame(height: 1)
                    }
                    compactRow(rows[index])
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
        }
    }

    private func compactRow(_ item: MetricShown) -> some View {
        Button { onOpen(item.screen) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    SectionLabel(text: item.title, size: 10)
                    Spacer(minLength: 4)
                    Text(item.text)
                        .font(AppPalette.number(20, .bold))
                        .monospacedDigit()
                        .foregroundStyle(item.value == nil ? AppPalette.textMuted : item.color)
                    Text(item.unit)
                        .font(AppPalette.number(11, .semibold))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                if item.fraction != nil || item.band != nil {
                    TagesformBar(fraction: item.fraction, band: item.band, color: item.color, height: 3)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .modifier(OptionalCardFrame(id: item.heroID.map { "today/screen-" + $0 }))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("\(item.title) \(item.text) \(item.unit) – Details öffnen")
    }

    // MARK: - C: Balken untereinander

    private var barsLayout: some View {
        VStack(spacing: 10) {
            ForEach([main] + list, id: \.metric) { item in
                barRow(item)
            }
        }
    }

    private func barRow(_ item: MetricShown) -> some View {
        Button { onOpen(item.screen) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    SectionLabel(text: item.title, size: 11)
                    Spacer(minLength: 8)
                    Text(item.deltaText.map { "\($0) zu gestern" } ?? "")
                        .font(AppPalette.font(12, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(item.text)
                        .font(AppPalette.number(item.metric == mainMetric ? 44 : 32, .bold))
                        .monospacedDigit()
                        .foregroundStyle(item.value == nil ? AppPalette.textMuted : item.color)
                        .contentTransition(.numericText())
                    Text(item.unit)
                        .font(AppPalette.number(16, .semibold))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                if item.metric == .recovery || item.metric == .dayForm {
                    BandBar(score: item.value)
                } else if item.fraction != nil || item.band != nil {
                    TagesformBar(fraction: item.fraction, band: item.band, color: item.color, height: 8)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .modifier(OptionalCardFrame(id: item.heroID.map { "today/screen-" + $0 }))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("\(item.title) \(item.text) \(item.unit) – Details öffnen")
    }

    // MARK: - Bögen: Kopf + drei Bögen in einer Karte (Original)

    private var originalLayout: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Tagesform")
                        .font(AppPalette.font(24, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                    Text(dayForm(sleepMetrics, recoveryMetrics).map { "\(Int($0))" } ?? "–")
                        .font(AppPalette.number(30, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                headerButtons
            }
            .tourTarget(.tagesformHead)

            if let pauseLine { pauseText(pauseLine) }

            HStack(spacing: 8) {
                ForEach([main] + Array(list.prefix(2)), id: \.metric) { item in
                    OriginalGaugeTile(heroID: item.heroID, title: item.title, value: item.value, text: item.text,
                                      unit: item.unit.isEmpty ? " " : item.unit, fraction: item.fraction, color: item.color,
                                      band: item.band, delta: item.deltaText) { onOpen(item.screen) }
                }
            }
            .tourTarget(.tagesformGauges)

            StressSummaryBlock(day: stressToday) { onOpen(.stress) }
                .cardFrame("today/screen-stress")
        }
        .playfulCard()
    }

    private func delta(_ today: Double?, _ yesterday: Double?, decimals: Int) -> Double? {
        guard let today, let yesterday else { return nil }
        let factor = pow(10, Double(decimals))
        return ((today - yesterday) * factor).rounded() / factor
    }
}

// MARK: - Anpassen

/// Blatt hinter dem Stift: Layout, Hauptwert und die drei weiteren Werte.
private struct TagesformCustomizeSheet: View {
    @Binding var variantRaw: String
    @Binding var mainRaw: String
    @Binding var listRaw: String
    @Environment(\.dismiss) private var dismiss

    private var main: TagesMetric { TagesMetric(rawValue: mainRaw) ?? .recovery }
    private var list: [TagesMetric] { TagesMetric.list(from: listRaw, main: main) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    Text("Tagesform anpassen")
                        .font(AppPalette.headline(18, .bold))
                        .pulseHeadline(18)
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button("Fertig") { dismiss() }
                        .buttonStyle(PulseButtonStyle(kind: .text, height: 44))
                }

                section("Layout") {
                    VStack(spacing: 8) {
                        ForEach(TagesformVariant.allCases) { option in
                            choiceRow(title: option.name, detail: option.detail, selected: option.rawValue == variantRaw) {
                                variantRaw = option.rawValue
                            }
                        }
                    }
                }

                section("Hauptwert") {
                    chips(TagesMetric.mainOptions, isSelected: { $0 == main }) { metric in
                        mainRaw = metric.rawValue
                        // Die Liste behält ihre Auswahl, nur ohne den neuen Hauptwert.
                        listRaw = TagesMetric.list(from: listRaw, main: metric).map(\.rawValue).joined(separator: ",")
                    }
                }

                section("Weitere Werte · \(list.count) von 3") {
                    VStack(alignment: .leading, spacing: 10) {
                        chips(TagesMetric.allCases.filter { $0 != main }, isSelected: { list.contains($0) }) { metric in
                            toggle(metric)
                        }
                        Text("Tippe einen gewählten Wert, um ihn abzuwählen, dann einen neuen. Die Reihenfolge folgt deiner Auswahl.")
                            .font(AppPalette.font(12, .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(AppPalette.surface)
        .presentationCornerRadius(AppPalette.radiusSheet)
    }

    /// Abwählen ist immer möglich (mind. ein Platz bleibt frei zum Neuwählen); Wählen nur bei freiem Platz,
    /// sonst ersetzt der neue Wert den zuletzt gewählten.
    private func toggle(_ metric: TagesMetric) {
        Feedback.play(.select)
        var current = rawList()
        if let index = current.firstIndex(of: metric) {
            current.remove(at: index)
        } else if current.count < 3 {
            current.append(metric)
        } else {
            current[current.count - 1] = metric
        }
        listRaw = current.map(\.rawValue).joined(separator: ",")
    }

    /// Gespeicherte Auswahl ohne Auffüllen (damit Abwählen sichtbar bleibt).
    private func rawList() -> [TagesMetric] {
        var result: [TagesMetric] = []
        for part in listRaw.split(separator: ",") {
            if let metric = TagesMetric(rawValue: String(part)), metric != main, !result.contains(metric) {
                result.append(metric)
            }
        }
        return Array(result.prefix(3))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: title)
            content()
        }
    }

    private func choiceRow(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.select)
            action()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(detail)
                        .font(AppPalette.font(12.5, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? AppPalette.fillSuccess : AppPalette.textMuted)
            }
            .padding(14)
            .background(selected ? AppPalette.surfaceAlt : Color.white.opacity(0.03),
                        in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous)
                .strokeBorder(selected ? AppPalette.fillSuccess.opacity(0.5) : AppPalette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func chips(_ metrics: [TagesMetric], isSelected: @escaping (TagesMetric) -> Bool,
                       action: @escaping (TagesMetric) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(metrics) { metric in
                let selected = isSelected(metric)
                Button { action(metric) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: metric.icon)
                            .font(.system(size: 12, weight: .semibold))
                        Text(metric.title)
                            .font(AppPalette.font(13, .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? AppPalette.onAccent : AppPalette.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(Capsule().fill(selected ? AppPalette.fillSuccess : Color.white.opacity(0.06)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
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

/// Bogen-Kachel des Bögen-Layouts: 86-pt-Bogen, Wert in der Mitte, Name und Veränderung darunter.
private struct OriginalGaugeTile: View {
    /// `PremiumScreen.id` der Zielseite – Schlüssel für den Karten-Rahmen ("Karte wird Seite", Teil 12).
    let heroID: String?
    let title: String
    let value: Double?
    let text: String
    let unit: String
    let fraction: Double?
    let color: Color
    var band: ClosedRange<Double>? = nil
    let delta: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    ArcGauge(fraction: fraction, color: color, lineWidth: 6, band: band, inset: 7)
                        .frame(width: 86, height: 86)
                    VStack(spacing: 0) {
                        Text(text)
                            .font(AppPalette.number(22, .bold))
                            .foregroundStyle(value == nil ? AppPalette.textMuted : AppPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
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
                Text(delta ?? "–")
                    .font(AppPalette.number(12, .semibold))
                    .foregroundStyle(delta == nil ? AppPalette.textMuted : color)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .subTile(padding: 0, cornerRadius: AppPalette.radiusCard)
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .modifier(OptionalCardFrame(id: heroID.map { "today/screen-" + $0 }))
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(title) \(text) – Details öffnen")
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
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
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
