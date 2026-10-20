import SwiftUI

// Vela · Detailseiten-Gerüst (DESIGN.md §4, §5 „Detailseite“): Kopf (Zurück, AyriAI zum Thema, ⓘ) → Titel →
// Zeitraum Tag/Woche/Monat/Jahr → Readout → Diagramm mit Scrubbing → Abschnitte. Gilt für Erholung, Schlaf,
// Belastung, Stress, Vitalwerte, Gewicht und Schritte.

// MARK: - Zeitraum

enum VelaRange: String, CaseIterable, Identifiable {
    case day, week, month, year

    var id: String { rawValue }

    func label(nightly: Bool) -> String {
        switch self {
        case .day: return nightly ? "Nacht" : "Tag"
        case .week: return "Woche"
        case .month: return "Monat"
        case .year: return "Jahr"
        }
    }

    /// Gemerkter Zeitraum je Metrik (`hm.detail.range.<key>`), Standard Woche.
    static func stored(_ key: String) -> VelaRange {
        UserDefaults.standard.string(forKey: "hm.detail.range." + key).flatMap(VelaRange.init(rawValue:)) ?? .week
    }

    static func store(_ range: VelaRange, key: String) {
        UserDefaults.standard.set(range.rawValue, forKey: "hm.detail.range." + key)
    }
}

// MARK: - Daten

/// Ein Tageswert einer Metrik.
struct VelaDailyValue {
    let date: Date
    let value: Double?
}

/// Alles, was das Gerüst über eine Metrik wissen muss.
struct VelaDetailSeries {
    enum Aggregation {
        /// Scores/Mittelwerte: Monat als Linie, Jahr als Monatsmittel.
        case average
        /// Summen (Schritte, kcal): Monat als Balken, Jahr als Monatsmittel.
        case sum
    }

    /// Tageswerte (älteste zuerst).
    let daily: [VelaDailyValue]
    /// Rohwerte für „Tag“/„Nacht“ (optional – ohne sie gibt es den Zeitraum nicht).
    var dayPoints: [VelaChartPoint]?
    var dayLabels: [VelaAxisLabel] = []
    var aggregation: Aggregation = .average
    /// Fester Bereich (Scores 0–100, Belastung 0–21).
    var domain: ClosedRange<Double>?
    var color: Color = VelaColor.accentRecovery
    /// Persönlicher Normalbereich (Ø ± 1 SD der letzten 60 Tage) anzeigen.
    var showsNormalBand = true
    /// Zielbereich (Belastung) statt Normalbereich.
    var targetBand: ClosedRange<Double>?
    let unit: String?
    var decimals: Int = 0
    /// Eigene Formatierung des Werts (z. B. Dauer „7:42“).
    var format: ((Double) -> String)?
    /// Zustand zum Wert (z. B. „Hoch“ in Tide).
    var state: ((Double) -> (text: String, color: Color)?)?
    /// Höher = besser? (Farbe des Deltas); `nil` = neutral.
    var higherIsBetter: Bool?
    /// Gestrichelte Bezugslinie in Balken (z. B. Ø-Schlafbedarf).
    var referenceLine: Double?
    /// Eigener Normalbereich statt Ø ± 1 SD der letzten 60 Tage (Vitalwerte: letzte 30 Nächte).
    var customNormalBand: ClosedRange<Double>?

    func text(_ value: Double) -> String {
        format?(value) ?? VelaFormat.decimal(value, decimals)
    }

    /// Persönlicher Normalbereich aus den letzten 60 Tagen.
    var normalBand: ClosedRange<Double>? {
        guard showsNormalBand else { return nil }
        if let customNormalBand { return customNormalBand }
        let values = daily.suffix(60).compactMap(\.value)
        guard values.count >= 7 else { return nil }
        let mean = Statistics.mean(values)
        let spread = Statistics.standardDeviation(values)
        guard spread > 0 else { return nil }
        return (mean - spread)...(mean + spread)
    }
}

// MARK: - Seite

struct VelaDetailPage<Sections: View, DayContent: View>: View {
    let title: String
    let parentTitle: String
    /// Schlüssel für den gemerkten Zeitraum.
    let rangeKey: String
    var nightly = false
    var askTopic: AskTopic?
    var info: MetricInfo?
    var infoValues: [InfoValue] = []
    let series: VelaDetailSeries
    let onClose: () -> Void
    /// Eigener Inhalt für „Tag“/„Nacht“ statt Readout + Diagramm (z. B. Schlafphasen).
    let dayContent: (() -> DayContent)?
    let sections: () -> Sections

    @Environment(\.askAyri) private var askAyri
    @State private var range: VelaRange
    @State private var selection: Int?
    @State private var showingInfo = false

    init(title: String, parentTitle: String, rangeKey: String, nightly: Bool = false, askTopic: AskTopic? = nil,
         info: MetricInfo? = nil, infoValues: [InfoValue] = [], series: VelaDetailSeries, onClose: @escaping () -> Void,
         dayContent: (() -> DayContent)?, @ViewBuilder sections: @escaping () -> Sections) {
        self.title = title
        self.parentTitle = parentTitle
        self.rangeKey = rangeKey
        self.nightly = nightly
        self.askTopic = askTopic
        self.info = info
        self.infoValues = infoValues
        self.series = series
        self.onClose = onClose
        self.dayContent = dayContent
        self.sections = sections
        let stored = VelaRange.stored(rangeKey)
        let hasDay = series.dayPoints != nil || dayContent != nil
        _range = State(initialValue: stored == .day && !hasDay ? .week : stored)
    }

    private var ayriAction: (() -> Void)? {
        guard let topic = askTopic, let action = askAyri else { return nil }
        return { action(topic) }
    }

    private var ranges: [VelaRange] {
        series.dayPoints == nil && dayContent == nil ? [.week, .month, .year] : VelaRange.allCases
    }

    var body: some View {
        let chart = chartData
        VStack(spacing: 0) {
            VelaCompactHeader(
                title: title, showsTitle: false, backTitle: parentTitle, onBack: onClose,
                onAyri: ayriAction,
                onInfo: info == nil ? nil : { showingInfo = true },
                showsDivider: false
            )
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    Text(title)
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .velaCascade(0)
                    VelaSegmented(items: ranges, selection: rangeBinding, title: { $0.label(nightly: nightly) })
                        .velaCascade(1)
                    Group {
                        if range == .day, let dayContent {
                            dayContent()
                                .transition(.opacity)
                        } else {
                            readout(chart)
                                .frame(minHeight: 100, alignment: .topLeading)
                                .velaCascade(2)
                            chartView(chart)
                                .id(range)
                                .transition(.opacity)
                                .velaCascade(3)
                        }
                    }
                    if range != .day || dayContent == nil, let band = series.normalBand, series.targetBand == nil {
                        HStack(spacing: VelaSpace.s2) {
                            RoundedRectangle(cornerRadius: 2).fill(VelaColor.normalBand)
                                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(VelaColor.normalBandEdge, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                                .frame(width: 14, height: 8)
                            Text("Dein Normalbereich " + series.text(band.lowerBound) + "–" + series.text(band.upperBound))
                                .monospacedDigit()
                            Spacer(minLength: VelaSpace.s2)
                            Text("Zum Ansehen über die Kurve streichen")
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                    }
                    VStack(alignment: .leading, spacing: VelaSpace.s6) {
                        sections()
                    }
                    .padding(.top, VelaSpace.s5)
                    .velaCascade(4)
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s10)
            }
            .scrollIndicators(.hidden)
        }
        .background(VelaColor.bgBase.ignoresSafeArea())
        .velaSheet(isPresented: $showingInfo) {
            if let info {
                MetricInfoSheet(info: info, values: infoValues)
            }
        }
    }

    private var rangeBinding: Binding<VelaRange> {
        Binding(
            get: { range },
            set: { newValue in
                selection = nil
                withAnimation(VelaMotion.standard(VelaMotion.slow)) { range = newValue }
                VelaRange.store(newValue, key: rangeKey)
            }
        )
    }

    // MARK: Diagramm-Daten

    private struct ChartData {
        let points: [VelaChartPoint]
        let labels: [VelaAxisLabel]
        let captions: [String]
        let bars: Bool
        let currentCaption: String
        let comparison: String
    }

    private var chartData: ChartData {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        switch range {
        case .day:
            let points = series.dayPoints ?? []
            let captions = points.map { PremiumFormat.time($0.date) + " Uhr" }
            return ChartData(points: points, labels: series.dayLabels, captions: captions, bars: false,
                             currentCaption: nightly ? "Letzte Nacht" : "Heute", comparison: "")
        case .week, .month:
            let count = range == .week ? 7 : 30
            var points: [VelaChartPoint] = []
            var captions: [String] = []
            for offset in stride(from: count - 1, through: 0, by: -1) {
                guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
                let value = series.daily.last { calendar.isDate($0.date, inSameDayAs: day) }?.value
                points.append(VelaChartPoint(id: points.count, date: day, value: value, label: value == nil ? "keine Daten" : nil))
                captions.append(Self.dayCaption(day))
            }
            let labels: [VelaAxisLabel]
            if range == .week {
                labels = points.map { VelaAxisLabel(index: $0.id, text: Self.weekdayLetter($0.date)) }
            } else {
                labels = [0, 10, 20, 29].map { VelaAxisLabel(index: $0, text: $0 == 29 ? "Heute" : PremiumFormat.dayMonth(points[$0].date)) }
            }
            let bars = range == .week || series.aggregation == .sum
            return ChartData(points: points, labels: labels, captions: captions, bars: bars,
                             currentCaption: "Heute", comparison: range == .week ? "zu Ø Woche" : "zu Ø 30 Tage")
        case .year:
            var points: [VelaChartPoint] = []
            var captions: [String] = []
            for offset in stride(from: 11, through: 0, by: -1) {
                guard let month = calendar.date(byAdding: .month, value: -offset, to: today),
                      let interval = calendar.dateInterval(of: .month, for: month) else { continue }
                let values = series.daily.filter { interval.contains($0.date) }.compactMap(\.value)
                let value = values.isEmpty ? nil : Statistics.mean(values)
                points.append(VelaChartPoint(id: points.count, date: interval.start, value: value))
                captions.append("Ø " + Self.monthCaption(interval.start) + (offset == 0 ? " (bisher)" : ""))
            }
            let labels = [0, 3, 6, 9, 11].map { VelaAxisLabel(index: $0, text: Self.monthShort(points[$0].date)) }
            return ChartData(points: points, labels: labels, captions: captions, bars: false,
                             currentCaption: captions.last ?? "", comparison: "zu Ø 12 Monate")
        }
    }

    // MARK: Readout

    private func readout(_ chart: ChartData) -> some View {
        let index = selection ?? chart.points.lastIndex { $0.value != nil }
        let point = index.flatMap { chart.points.indices.contains($0) ? chart.points[$0] : nil }
        let caption = index.map { chart.captions.indices.contains($0) ? chart.captions[$0] : "" } ?? chart.currentCaption
        let value = point?.value
        let others = chart.points.enumerated().filter { $0.offset != index }.compactMap { $0.element.value }
        let average = others.isEmpty ? nil : Statistics.mean(others)
        let state = value.flatMap { series.state?($0) }
        return VStack(alignment: .leading, spacing: 2) {
            Text(selection == nil && index == chart.points.count - 1 ? chart.currentCaption : caption)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value.map(series.text) ?? "– –")
                    .font(VelaFont.displayL)
                    .monospacedDigit()
                    .tracking(VelaFont.tracking(forSize: 64))
                    .foregroundStyle(value == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                    .contentTransition(.numericText())
                if let unit = series.unit, value != nil {
                    Text(unit).font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                }
            }
            HStack(spacing: VelaSpace.s3) {
                if let state {
                    Text(state.text).font(VelaFont.label).foregroundStyle(state.color)
                }
                if let value, let average, !chart.comparison.isEmpty {
                    Text(deltaText(value - average) + " " + chart.comparison)
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(deltaColor(value - average))
                } else if value == nil {
                    Text(point?.label ?? "Keine Daten").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
                }
            }
        }
        .animation(.easeInOut(duration: VelaMotion.fast), value: selection)
        .accessibilityElement(children: .combine)
    }

    private func deltaText(_ delta: Double) -> String {
        if let format = series.format {
            if (delta * 60).rounded() == 0 { return "± 0" }
            return (delta > 0 ? "+" : "−") + format(abs(delta))
        }
        return VelaFormat.signed(delta, series.decimals)
    }

    private func deltaColor(_ delta: Double) -> Color {
        guard let higher = series.higherIsBetter, abs(delta) > 0.0001 else { return VelaColor.textTertiary }
        return (delta > 0) == higher ? VelaColor.stateHighText : VelaColor.stateLowText
    }

    // MARK: Diagramm

    @ViewBuilder
    private func chartView(_ chart: ChartData) -> some View {
        let summary = summaryText(chart)
        if chart.points.allSatisfy({ $0.value == nil }) {
            VelaEmptyState(title: "Noch keine Daten", message: "Für diesen Zeitraum liegen noch keine Werte vor.")
                .frame(height: 180)
        } else if chart.bars {
            VelaBarChart(
                points: chart.points, domain: series.domain, color: series.color,
                targetBand: series.targetBand ?? series.normalBand,
                targetColor: series.targetBand == nil ? VelaColor.accentRecovery : series.color,
                xLabels: chart.labels, referenceLine: series.referenceLine, selection: $selection, height: 180,
                accessibilitySummary: summary, valueText: series.text
            )
        } else {
            VelaLineChart(
                points: chart.points, domain: series.domain, color: series.color,
                normalBand: series.targetBand == nil ? series.normalBand : nil,
                xLabels: chart.labels, selection: $selection, height: 180,
                accessibilitySummary: summary, valueText: series.text
            )
        }
    }

    private func summaryText(_ chart: ChartData) -> String {
        let values = chart.points.compactMap(\.value)
        guard let low = values.min(), let high = values.max() else { return "\(title), keine Daten" }
        let trend: String
        if let first = values.first, let last = values.last, values.count > 2 {
            trend = last > first * 1.03 ? ", steigend" : (last < first * 0.97 ? ", fallend" : ", gleichbleibend")
        } else {
            trend = ""
        }
        return "\(title) \(range.label(nightly: nightly)), \(series.text(low)) bis \(series.text(high))" + (series.unit.map { " " + $0 } ?? "") + trend
    }

    // MARK: Texte

    private static var germanLocale: Locale { Locale(identifier: "de_DE") }

    private static func dayCaption(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Heute" }
        if calendar.isDateInYesterday(date) { return "Gestern" }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(germanLocale))
    }

    private static func weekdayLetter(_ date: Date) -> String {
        WeekPlan.weekdayShort(date)
    }

    private static func monthShort(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).locale(germanLocale))
    }

    private static func monthCaption(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).year().locale(germanLocale))
    }
}

extension VelaDetailPage where DayContent == EmptyView {
    init(title: String, parentTitle: String, rangeKey: String, nightly: Bool = false, askTopic: AskTopic? = nil,
         info: MetricInfo? = nil, infoValues: [InfoValue] = [], series: VelaDetailSeries, onClose: @escaping () -> Void,
         @ViewBuilder sections: @escaping () -> Sections) {
        self.init(title: title, parentTitle: parentTitle, rangeKey: rangeKey, nightly: nightly, askTopic: askTopic,
                  info: info, infoValues: infoValues, series: series, onClose: onClose,
                  dayContent: nil, sections: sections)
    }
}

// MARK: - Abschnitts-Bausteine

/// Zeile „Name · Wert · Abweichung“ für Einflussfaktoren und Vergleiche.
struct VelaFactorRow: View {
    let title: String
    let value: String
    var unit: String?
    let delta: String
    var deltaColor: Color = VelaColor.textTertiary

    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            Text(title).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
            Spacer(minLength: VelaSpace.s2)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(VelaFont.bodyM).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
                if let unit { Text(unit).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary) }
            }
            Text(delta)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(deltaColor)
                .frame(minWidth: 84, alignment: .trailing)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}

/// Abschnitt mit Titel und Karte (Ebene 1) für beliebige Inhalte.
struct VelaDetailSection<Content: View>: View {
    let title: String
    var trailing: String?
    let content: () -> Content

    init(_ title: String, trailing: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: title, trailing: trailing)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .velaSurface()
        }
    }
}
