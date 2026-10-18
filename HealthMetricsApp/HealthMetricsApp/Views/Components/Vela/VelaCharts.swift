import Accessibility
import SwiftUI

// MARK: - Daten

/// Ein Datenpunkt eines Diagramms. `value == nil` = Lücke (nie interpolieren).
struct VelaChartPoint: Identifiable, Equatable {
    let id: Int
    let date: Date
    let value: Double?
    /// Beschriftung für fehlende Werte („Ruhe“, „keine Daten“) bzw. Readout-Text des Punkts.
    var label: String?
}

/// Beschriftung der X-Achse an einem Punkt-Index.
struct VelaAxisLabel: Identifiable, Equatable {
    let index: Int
    let text: String

    var id: Int { index }
}

// MARK: - Rechenhilfen

enum VelaChartMath {
    /// Wertebereich der vorhandenen Werte mit etwas Luft.
    static func domain(_ values: [Double?], padding: Double = 0.1) -> ClosedRange<Double> {
        let present = values.compactMap { $0 }
        guard let low = present.min(), let high = present.max() else { return 0...1 }
        let span = max(high - low, max(abs(high) * 0.05, 1))
        return (low - span * padding)...(high + span * padding)
    }

    /// Bildpunkte je Wert (gleichmäßig über die Breite), `nil` für Lücken.
    static func points(values: [Double?], in size: CGSize, domain: ClosedRange<Double>) -> [CGPoint?] {
        let count = values.count
        guard count > 0 else { return [] }
        let span = max(domain.upperBound - domain.lowerBound, .ulpOfOne)
        return values.enumerated().map { index, value in
            guard let value else { return nil }
            let x = count == 1 ? size.width / 2 : size.width * CGFloat(index) / CGFloat(count - 1)
            let y = size.height * (1 - CGFloat((value - domain.lowerBound) / span))
            return CGPoint(x: x, y: y)
        }
    }

    /// Zusammenhängende Abschnitte ohne Lücke.
    static func segments(_ points: [CGPoint?]) -> [[CGPoint]] {
        var result: [[CGPoint]] = []
        var current: [CGPoint] = []
        for point in points {
            if let point {
                current.append(point)
            } else if !current.isEmpty {
                result.append(current)
                current = []
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// Verbindungen über Lücken hinweg (letzter Punkt vor, erster nach der Lücke) – werden gestrichelt gezeichnet.
    static func gapBridges(_ points: [CGPoint?]) -> [(start: CGPoint, end: CGPoint)] {
        var bridges: [(start: CGPoint, end: CGPoint)] = []
        var lastPoint: CGPoint?
        var inGap = false
        for point in points {
            if let point {
                if inGap, let start = lastPoint { bridges.append((start: start, end: point)) }
                lastPoint = point
                inGap = false
            } else if lastPoint != nil {
                inGap = true
            }
        }
        return bridges
    }

    /// Catmull-Rom-geglättete Linie durch die Punkte.
    static func smoothPath(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 1 else {
            path.addLine(to: CGPoint(x: first.x + 0.5, y: first.y))
            return path
        }
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(index + 2, points.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }

    /// Bis zu drei runde Rasterwerte im Bereich (max. 3 horizontale Linien).
    static func gridValues(_ domain: ClosedRange<Double>) -> [Double] {
        let span = domain.upperBound - domain.lowerBound
        guard span > 0 else { return [domain.lowerBound] }
        let raw = span / 3
        let magnitude = pow(10, floor(log10(raw)))
        let candidates = [1.0, 2.0, 2.5, 5.0, 10.0].map { $0 * magnitude }
        let step = candidates.first { $0 >= raw } ?? raw
        var values: [Double] = []
        var value = ceil(domain.lowerBound / step) * step
        while value <= domain.upperBound + step * 0.001 && values.count < 3 {
            values.append(value)
            value += step
        }
        return values
    }

    static func format(_ value: Double) -> String {
        let decimals = abs(value) < 10 && value.rounded() != value ? 1 : 0
        return value.formatted(.number.precision(.fractionLength(decimals)).locale(Locale(identifier: "de_DE")))
    }
}

// MARK: - Readout

/// Readout über einem Diagramm (DESIGN.md §4): Datum bzw. Kontext, Wert mit Einheit, Zustand und Delta. Das
/// Diagramm ist der Beweis – kein schwebender Tooltip.
struct VelaReadout: View {
    enum Size {
        /// Detailseite (display.l, 64)
        case large
        /// Karte (36)
        case medium

        var font: Font { self == .large ? VelaFont.displayL : Font.custom(VelaFontName.ultraLight, size: 44, relativeTo: .title) }
        var points: CGFloat { self == .large ? 64 : 44 }
    }

    let caption: String
    let value: String
    var unit: String?
    var status: String?
    var statusColor: Color = VelaColor.textSecondary
    var size: Size = .large

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
                .contentTransition(.opacity)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                Text(value)
                    .font(size.font)
                    .monospacedDigit()
                    .tracking(VelaFont.tracking(forSize: size.points))
                    .foregroundStyle(VelaColor.textPrimary)
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                }
                if let status {
                    Text(status).font(VelaFont.label).foregroundStyle(statusColor).lineLimit(1)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .animation(.easeInOut(duration: VelaMotion.fast), value: value)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Scrubbing

/// Gemeinsame Logik für Finger-Scrubbing: rastet auf Punkte ein (Haptik je Punkt, gedrosselt 40 ms) und springt
/// 1,5 s nach dem Loslassen zurück auf den aktuellen Wert (`selection = nil`).
private struct VelaScrubModifier: ViewModifier {
    let count: Int
    let indexForX: (CGFloat, CGFloat) -> Int
    @Binding var selection: Int?

    @State private var lastHaptic = Date.distantPast
    @State private var releaseToken = 0

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            content
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard count > 0 else { return }
                            releaseToken += 1
                            let index = min(max(indexForX(drag.location.x, proxy.size.width), 0), count - 1)
                            if index != selection {
                                selection = index
                                let now = Date()
                                if now.timeIntervalSince(lastHaptic) >= 0.04 {
                                    lastHaptic = now
                                    VelaHaptic.scrubTick.play()
                                }
                            }
                        }
                        .onEnded { _ in
                            releaseToken += 1
                            let token = releaseToken
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                if token == releaseToken {
                                    withAnimation(.easeInOut(duration: VelaMotion.fast)) { selection = nil }
                                }
                            }
                        }
                )
        }
    }
}

// MARK: - Liniendiagramm

/// Liniendiagramm (DESIGN.md §4): 1,75 pt, Catmull-Rom geglättet, keine Fläche; Punkt nur für Heute (3) und Auswahl
/// (5er-Ring). Max. 3 Rasterlinien, Y-Werte rechts, persönlicher Normalbereich als Band, Lücken gestrichelt neutral.
struct VelaLineChart: View {
    let points: [VelaChartPoint]
    /// Fester Bereich (Scores 0–100, Belastung 0–21); sonst aus den Daten.
    var domain: ClosedRange<Double>?
    var color: Color = VelaColor.accentRecovery
    var normalBand: ClosedRange<Double>?
    var xLabels: [VelaAxisLabel] = []
    /// Index des aktuellen Werts (Heute); Standard: letzter vorhandener.
    var currentIndex: Int?
    /// Gestrichelte Bezugslinie (z. B. Kalenderalter).
    var referenceLine: Double?
    @Binding var selection: Int?
    var height: CGFloat = 160
    /// Zusammenfassung für VoiceOver, z. B. „HRV 30 Tage, 58–72 ms, steigend“.
    var accessibilitySummary: String
    var valueText: (Double) -> String = VelaChartMath.format

    private var values: [Double?] { points.map(\.value) }

    private var resolvedDomain: ClosedRange<Double> {
        if let domain { return domain }
        var all = values.compactMap { $0 }
        if let band = normalBand { all += [band.lowerBound, band.upperBound] }
        if let line = referenceLine { all.append(line) }
        return VelaChartMath.domain(all.map { Optional($0) }, padding: 0.12)
    }

    private var current: Int? {
        currentIndex ?? points.lastIndex { $0.value != nil }
    }

    var body: some View {
        let chartDomain = resolvedDomain
        let grid = VelaChartMath.gridValues(chartDomain)
        VStack(spacing: VelaSpace.s2) {
            HStack(alignment: .top, spacing: VelaSpace.s2) {
                plot(domain: chartDomain, grid: grid)
                    .modifier(VelaScrubModifier(count: points.count, indexForX: { x, width in
                        guard points.count > 1 else { return 0 }
                        return Int((x / width * CGFloat(points.count - 1)).rounded())
                    }, selection: $selection))
                    .frame(height: height)
                yAxis(domain: chartDomain, grid: grid)
                    .frame(width: 28, height: height)
            }
            if !xLabels.isEmpty {
                VelaXAxis(labels: xLabels, count: points.count, trailingInset: 28 + VelaSpace.s2)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityChartDescriptor(VelaChartDescriptor(title: accessibilitySummary, points: points, domain: chartDomain,
                                                          valueText: valueText))
    }

    private func plot(domain: ClosedRange<Double>, grid: [Double]) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let span = max(domain.upperBound - domain.lowerBound, .ulpOfOne)
            let mapped = VelaChartMath.points(values: values, in: size, domain: domain)
            ZStack(alignment: .topLeading) {
                ForEach(grid, id: \.self) { value in
                    let y = size.height * (1 - CGFloat((value - domain.lowerBound) / span))
                    Rectangle().fill(VelaColor.dataGrid).frame(height: 1).position(x: size.width / 2, y: y)
                }
                Rectangle().fill(VelaColor.dataBaseline).frame(height: 1).position(x: size.width / 2, y: size.height - 0.5)
                if let band = normalBand {
                    let top = size.height * (1 - CGFloat((band.upperBound - domain.lowerBound) / span))
                    let bottom = size.height * (1 - CGFloat((band.lowerBound - domain.lowerBound) / span))
                    Rectangle().fill(VelaColor.normalBand)
                        .frame(width: size.width, height: max(bottom - top, 1))
                        .position(x: size.width / 2, y: (top + bottom) / 2)
                    ForEach([top, bottom], id: \.self) { y in
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        .stroke(VelaColor.normalBandEdge, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                if let line = referenceLine {
                    let y = size.height * (1 - CGFloat((line - domain.lowerBound) / span))
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    .stroke(VelaColor.textSecondary, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                ForEach(Array(VelaChartMath.gapBridges(mapped).enumerated()), id: \.offset) { _, bridge in
                    Path { path in
                        path.move(to: bridge.start)
                        path.addLine(to: bridge.end)
                    }
                    .stroke(VelaColor.dataNeutral, style: StrokeStyle(lineWidth: 1.25, dash: [3, 4]))
                }
                ForEach(Array(VelaChartMath.segments(mapped).enumerated()), id: \.offset) { _, segment in
                    VelaChartMath.smoothPath(segment)
                        .stroke(color, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                }
                if let current, selection == nil, current < mapped.count, let point = mapped[current] {
                    Circle().fill(color).frame(width: 6, height: 6).position(point)
                }
                if let selected = selection, selected < mapped.count {
                    let x = points.count > 1 ? size.width * CGFloat(selected) / CGFloat(points.count - 1) : size.width / 2
                    Rectangle().fill(VelaColor.textPrimary.opacity(0.35)).frame(width: 1, height: size.height)
                        .position(x: x, y: size.height / 2)
                    if let point = mapped[selected] {
                        Circle().fill(VelaColor.bgBase).frame(width: 10, height: 10)
                            .overlay(Circle().stroke(color, lineWidth: 1.5))
                            .position(point)
                    }
                }
            }
        }
    }

    private func yAxis(domain: ClosedRange<Double>, grid: [Double]) -> some View {
        GeometryReader { proxy in
            let span = max(domain.upperBound - domain.lowerBound, .ulpOfOne)
            ForEach(grid, id: \.self) { value in
                Text(VelaChartMath.format(value))
                    .font(VelaFont.micro)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textTertiary)
                    .position(x: 14, y: proxy.size.height * (1 - CGFloat((value - domain.lowerBound) / span)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Balkendiagramm

/// Balkendiagramm (DESIGN.md §4): Woche 7 × 32 pt mit Radius 6 oben, Monat 30 × 6 pt. Vergangenes neutral, Heute und
/// Auswahl im Akzent; Zielbereich als Band in der Metrikfarbe (8 %). Fehlender Wert = Strich auf der Basis + Label.
struct VelaBarChart: View {
    let points: [VelaChartPoint]
    var domain: ClosedRange<Double>?
    var color: Color = VelaColor.accentRecovery
    var targetBand: ClosedRange<Double>?
    var targetColor: Color = VelaColor.accentStrain
    var xLabels: [VelaAxisLabel] = []
    var currentIndex: Int?
    /// Feste Balkenbreite; sonst 32 (≤ 7 Balken) bzw. 6.
    var barWidth: CGFloat?
    /// Optionale Linie (z. B. Ø-Schlafbedarf), gestrichelt.
    var referenceLine: Double?
    @Binding var selection: Int?
    var height: CGFloat = 160
    var accessibilitySummary: String
    var valueText: (Double) -> String = VelaChartMath.format

    private var resolvedDomain: ClosedRange<Double> {
        if let domain { return domain }
        var high = points.compactMap(\.value).max() ?? 1
        if let band = targetBand { high = max(high, band.upperBound) }
        if let line = referenceLine { high = max(high, line) }
        return 0...(high * 1.1)
    }

    private var current: Int? { currentIndex ?? points.indices.last }

    var body: some View {
        let chartDomain = resolvedDomain
        let grid = VelaChartMath.gridValues(chartDomain)
        VStack(spacing: VelaSpace.s2) {
            HStack(alignment: .top, spacing: VelaSpace.s2) {
                plot(domain: chartDomain, grid: grid)
                    .modifier(VelaScrubModifier(count: points.count, indexForX: { x, width in
                        guard !points.isEmpty else { return 0 }
                        return Int(x / width * CGFloat(points.count))
                    }, selection: $selection))
                    .frame(height: height)
                VStack {
                    GeometryReader { proxy in
                        let span = max(chartDomain.upperBound - chartDomain.lowerBound, .ulpOfOne)
                        ForEach(grid, id: \.self) { value in
                            Text(VelaChartMath.format(value))
                                .font(VelaFont.micro)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textTertiary)
                                .position(x: 14, y: proxy.size.height * (1 - CGFloat((value - chartDomain.lowerBound) / span)))
                        }
                    }
                }
                .frame(width: 28, height: height)
                .accessibilityHidden(true)
            }
            if !xLabels.isEmpty {
                VelaXAxis(labels: xLabels, count: points.count, centered: true, trailingInset: 28 + VelaSpace.s2)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityChartDescriptor(VelaChartDescriptor(title: accessibilitySummary, points: points, domain: chartDomain,
                                                          valueText: valueText))
    }

    private func plot(domain: ClosedRange<Double>, grid: [Double]) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let span = max(domain.upperBound - domain.lowerBound, .ulpOfOne)
            let slot = size.width / CGFloat(max(points.count, 1))
            let width = barWidth ?? (points.count <= 7 ? min(32, slot * 0.7) : max(min(6, slot * 0.7), 2))
            ZStack(alignment: .topLeading) {
                ForEach(grid, id: \.self) { value in
                    Rectangle().fill(VelaColor.dataGrid).frame(height: 1)
                        .position(x: size.width / 2, y: size.height * (1 - CGFloat((value - domain.lowerBound) / span)))
                }
                if let band = targetBand {
                    let top = size.height * (1 - CGFloat((band.upperBound - domain.lowerBound) / span))
                    let bottom = size.height * (1 - CGFloat((band.lowerBound - domain.lowerBound) / span))
                    Rectangle().fill(targetColor.opacity(0.08))
                        .frame(width: size.width, height: max(bottom - top, 1))
                        .position(x: size.width / 2, y: (top + bottom) / 2)
                }
                ForEach(points) { point in
                    let index = point.id
                    let x = slot * (CGFloat(index) + 0.5)
                    if let value = point.value, value > 0 {
                        let barHeight = max(size.height * CGFloat((value - domain.lowerBound) / span), 2)
                        UnevenRoundedRectangle(topLeadingRadius: min(6, width / 2), topTrailingRadius: min(6, width / 2),
                                               style: .continuous)
                            .fill(barColor(index))
                            .frame(width: width, height: barHeight)
                            .position(x: x, y: size.height - barHeight / 2)
                    } else {
                        Rectangle().fill(VelaColor.dataNeutral).frame(width: width, height: 2)
                            .position(x: x, y: size.height - 1)
                    }
                }
                if let line = referenceLine {
                    let y = size.height * (1 - CGFloat((line - domain.lowerBound) / span))
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    .stroke(VelaColor.textSecondary, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                Rectangle().fill(VelaColor.dataBaseline).frame(height: 1).position(x: size.width / 2, y: size.height - 0.5)
            }
        }
    }

    private func barColor(_ index: Int) -> Color {
        if let selection { return index == selection ? color : VelaColor.dataNeutral }
        return index == current ? color : VelaColor.dataNeutral
    }
}

/// X-Achse: 4–7 Labels, erstes links-, letztes rechtsbündig.
private struct VelaXAxis: View {
    let labels: [VelaAxisLabel]
    let count: Int
    var centered = false
    var trailingInset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width - trailingInset
            ForEach(labels) { label in
                let x = position(label.index, width: width)
                let isFirst = label.id == labels.first?.id
                let isLast = label.id == labels.last?.id
                Text(label.text)
                    .font(VelaFont.micro)
                    .foregroundStyle(VelaColor.textTertiary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: 80, alignment: alignment(first: isFirst, last: isLast))
                    .position(x: anchorX(x, first: isFirst, last: isLast), y: 7)
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    private func position(_ index: Int, width: CGFloat) -> CGFloat {
        if centered {
            let slot = width / CGFloat(max(count, 1))
            return slot * (CGFloat(index) + 0.5)
        }
        guard count > 1 else { return width / 2 }
        return width * CGFloat(index) / CGFloat(count - 1)
    }

    private func alignment(first: Bool, last: Bool) -> Alignment {
        if centered { return .center }
        if first { return .leading }
        if last { return .trailing }
        return .center
    }

    private func anchorX(_ x: CGFloat, first: Bool, last: Bool) -> CGFloat {
        if centered { return x }
        if first { return x + 40 }
        if last { return x - 40 }
        return x
    }
}

// MARK: - Audio Graphs

/// AXChartDescriptor für VoiceOver-Audiographen und einzeln erreichbare Datenpunkte.
private struct VelaChartDescriptor: AXChartDescriptorRepresentable {
    let title: String
    let points: [VelaChartPoint]
    let domain: ClosedRange<Double>
    let valueText: (Double) -> String

    func makeChartDescriptor() -> AXChartDescriptor {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.setLocalizedDateFormatFromTemplate("EEEdMMM")
        let labels = points.map { formatter.string(from: $0.date) }
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Datum", categoryOrder: labels)
        let format = valueText
        let yAxis = AXNumericDataAxisDescriptor(title: "Wert", range: domain, gridlinePositions: []) { value in
            format(value)
        }
        let series = AXDataSeriesDescriptor(name: title, isContinuous: false, dataPoints: points.enumerated().compactMap { index, point in
            guard let value = point.value else { return nil }
            return AXDataPoint(x: labels[index], y: value)
        })
        return AXChartDescriptor(title: title, summary: nil, xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series])
    }
}

#Preview("Diagramme") {
    struct Demo: View {
        @State private var lineSelection: Int?
        @State private var barSelection: Int?

        private let hrv: [VelaChartPoint] = Demo.makeHRV()
        private let strain: [VelaChartPoint] = Demo.makeStrain()
        private let weekLabels: [VelaAxisLabel] = Demo.makeWeekLabels()

        private static func makeHRV() -> [VelaChartPoint] {
            var points: [VelaChartPoint] = []
            for index in 0..<30 {
                let day = Double(index)
                let wave: Double = 6 * sin(day / 3)
                let trend: Double = day * 0.15
                let value: Double? = (12...14).contains(index) ? nil : 64 + wave + trend
                let date = Date().addingTimeInterval(Double(index - 29) * 86_400)
                points.append(VelaChartPoint(id: index, date: date, value: value))
            }
            return points
        }

        private static func makeStrain() -> [VelaChartPoint] {
            let values: [Double] = [9.8, 12.6, 5.1, 14.2, 10.3, 0, 13.4]
            var points: [VelaChartPoint] = []
            for (index, raw) in values.enumerated() {
                let date = Date().addingTimeInterval(Double(index - 6) * 86_400)
                let value: Double? = raw == 0 ? nil : raw
                let label: String? = raw == 0 ? "Ruhe" : nil
                points.append(VelaChartPoint(id: index, date: date, value: value, label: label))
            }
            return points
        }

        private static func makeWeekLabels() -> [VelaAxisLabel] {
            let names: [String] = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
            var labels: [VelaAxisLabel] = []
            for (index, name) in names.enumerated() {
                labels.append(VelaAxisLabel(index: index, text: name))
            }
            return labels
        }

        private var lineValue: Double {
            if let selected = lineSelection, let value = hrv[selected].value { return value }
            return hrv.last?.value ?? 0
        }

        private var barValue: Double {
            if let selected = barSelection, let value = strain[selected].value { return value }
            return strain.last?.value ?? 0
        }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s8) {
                    VStack(alignment: .leading, spacing: VelaSpace.s4) {
                        VelaReadout(caption: lineSelection == nil ? "Heute" : "Ausgewählt", value: VelaChartMath.format(lineValue),
                                    unit: "ms HRV", status: "Über Normalbereich", statusColor: VelaColor.stateHighText, size: .medium)
                        VelaLineChart(points: hrv, normalBand: 60...68,
                                      xLabels: [VelaAxisLabel(index: 0, text: "19.9."), VelaAxisLabel(index: 10, text: "29.9."),
                                                VelaAxisLabel(index: 20, text: "9.10."), VelaAxisLabel(index: 29, text: "Heute")],
                                      selection: $lineSelection, accessibilitySummary: "HRV 30 Tage, 58 bis 72 ms, steigend")
                    }
                    VStack(alignment: .leading, spacing: VelaSpace.s4) {
                        VelaReadout(caption: "Diese Woche · Ø 9,1", value: VelaChartMath.format(barValue), unit: "Belastung",
                                    status: "im Zielbereich", size: .medium)
                        VelaBarChart(points: strain, domain: 0...21, color: VelaColor.accentStrain, targetBand: 12...15,
                                     xLabels: weekLabels,
                                     selection: $barSelection, accessibilitySummary: "Belastung diese Woche, Durchschnitt 9,1")
                    }
                }
                .padding(VelaLayout.margin)
            }
            .background(VelaColor.bgBase)
        }
    }
    return Demo()
}
