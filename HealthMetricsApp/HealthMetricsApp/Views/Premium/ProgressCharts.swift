import SwiftUI

// Bausteine der Trainingsentwicklung: Sparkline, Fortschritts-Linie mit Bestwert-Punkten und Prognose,
// Segment-Umschalter über die volle Breite und kurze Datumsformate ("28.9.", "Mo 28.9.").

enum DevFormat {
    /// "28.9."
    static func shortDate(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        return "\(components.day ?? 1).\(components.month ?? 1)."
    }

    /// "Mo 28.9."
    static func weekdayDate(_ date: Date) -> String {
        "\(PremiumFormat.weekdayShort(date)) \(shortDate(date))"
    }

    /// "9:37" (Stunden:Minuten)
    static func hoursMinutes(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// "1 h 58 min" bzw. "21 min"
    static func longDuration(_ interval: TimeInterval) -> String {
        let minutes = Int((interval / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }

    /// "+15 %", "−3 %", "±0 %"
    static func signedPercent(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        if rounded == 0 { return "±0 %" }
        return rounded > 0 ? "+\(rounded) %" : "−\(abs(rounded)) %"
    }
}

// MARK: - Sparkline

/// Schmale Linie ohne Achsen (Trend-Kacheln, Übungsliste). Zeichnet sich beim ersten Erscheinen von links.
struct Sparkline: View {
    let values: [Double]
    var color: Color = AppPalette.fillSuccess
    var lineWidth: CGFloat = 2

    @State private var reveal: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let minValue = values.min(), let maxValue = values.max() else {
                if values.count == 1 {
                    var flat = Path()
                    flat.move(to: CGPoint(x: 0, y: size.height / 2))
                    flat.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    context.stroke(flat, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                }
                return
            }
            let span = maxValue - minValue
            let inset = lineWidth
            var path = Path()
            for (index, value) in values.enumerated() {
                let x = size.width * CGFloat(index) / CGFloat(values.count - 1)
                let fraction = span > 0 ? (value - minValue) / span : 0.5
                let y = inset + (size.height - 2 * inset) * CGFloat(1 - fraction)
                if index == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .mask(alignment: .leading) {
            Rectangle().scaleEffect(x: max(reveal, 0.0001), y: 1, anchor: .leading)
        }
        .onAppear {
            guard reveal == 0 else { return }
            if reduceMotion { reveal = 1 } else { withAnimation(PremiumMotion.ease(1.2).delay(0.15)) { reveal = 1 } }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Fortschritts-Linie

/// Verlauf einer Übung: Fläche + Linie, Punkte je Einheit (gefüllt = Bestwert erreicht, hohl = sonst),
/// optional gestrichelte Prognose in Gold und Achsenwerte rechts. Antippen/Wischen zeigt den Wert.
struct ProgressLineChart: View {
    let values: [Double]
    let dates: [Date]
    let prFlags: [Bool]
    var color: Color = AppPalette.fillSuccess
    var height: CGFloat = 150
    var forecast: Double? = nil
    var showsAxis = false
    /// Formatiert Werte für Tooltip und Achse.
    var format: (Double) -> String = { String(Int($0.rounded())) }
    var unit: String = ""

    @State private var reveal: CGFloat = 0
    @State private var scrub: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let forecastColor = AppPalette.age

    /// Anzahl Plätze auf der x-Achse (Prognose belegt einen zusätzlichen).
    private var slots: Int { values.count + (forecast != nil ? 1 : 0) }

    private var domain: (low: Double, high: Double) {
        let all = values + (forecast.map { [$0] } ?? [])
        let low = all.min() ?? 0, high = all.max() ?? 1
        let pad = max((high - low) * 0.18, max(abs(high) * 0.02, 1))
        return (low - pad, high + pad)
    }

    private var selected: Int? {
        guard let scrub, values.count > 1 else { return nil }
        return min(values.count - 1, max(0, Int((scrub * Double(slots - 1)).rounded())))
    }

    private var axisInset: CGFloat { showsAxis ? 30 : 0 }

    var body: some View {
        VStack(spacing: 10) {
            Canvas { context, size in draw(context: context, size: size) }
                .frame(height: height)
                .mask(alignment: .leading) {
                    Rectangle().scaleEffect(x: max(reveal, 0.0001), y: 1, anchor: .leading)
                }
                .overlay(alignment: .topTrailing) { axisLabels }
                .chartScrub($scrub)
                .overlay {
                    if let selected, values.indices.contains(selected) {
                        TooltipLayer(
                            anchor: Double(selected) / Double(max(slots - 1, 1)) * plotFraction,
                            title: dates.indices.contains(selected) ? DevFormat.weekdayDate(dates[selected]) + (prFlags.indices.contains(selected) && prFlags[selected] ? " · Bestwert" : "") : "",
                            lines: [TooltipLine(text: "\(format(values[selected])) \(unit)".trimmingCharacters(in: .whitespaces), color: color)],
                            yOffset: -12
                        )
                    }
                }
                .sensoryFeedback(.selection, trigger: selected)
            xLabels
        }
        .onAppear {
            guard reveal == 0 else { return }
            if reduceMotion { reveal = 1 } else { withAnimation(PremiumMotion.ease(1.4).delay(0.15)) { reveal = 1 } }
        }
    }

    /// Anteil der Breite, den die Datenfläche einnimmt (rechts bleibt Platz für die Achsenwerte).
    private var plotFraction: Double { 1 }

    private func point(_ index: Int, value: Double, size: CGSize) -> CGPoint {
        let width = size.width - axisInset - 12
        let x = 6 + width * CGFloat(index) / CGFloat(max(slots - 1, 1))
        let d = domain
        let fraction = (value - d.low) / max(d.high - d.low, 0.0001)
        return CGPoint(x: x, y: size.height * CGFloat(1 - fraction))
    }

    private func draw(context: GraphicsContext, size: CGSize) {
        // Hilfslinien
        for step in 1...3 {
            let y = size.height * CGFloat(step) / 4
            var grid = Path()
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width - axisInset, y: y))
            context.stroke(grid, with: .color(Color.white.opacity(0.06)), lineWidth: 1)
        }
        guard !values.isEmpty else { return }
        let points = values.enumerated().map { point($0.offset, value: $0.element, size: size) }

        if points.count > 1 {
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: points.last!.x, y: size.height))
            area.addLine(to: CGPoint(x: points.first!.x, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [color.opacity(0.26), color.opacity(0)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }

        if let forecast, let last = points.last {
            let target = point(values.count, value: forecast, size: size)
            var dashed = Path()
            dashed.move(to: last)
            dashed.addLine(to: target)
            context.stroke(dashed, with: .color(Self.forecastColor), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
            let ring = Path(ellipseIn: CGRect(x: target.x - 5, y: target.y - 5, width: 10, height: 10))
            context.fill(ring, with: .color(AppPalette.bgApp))
            context.stroke(ring, with: .color(Self.forecastColor), lineWidth: 2)
        }

        for (index, p) in points.enumerated() {
            let isPR = prFlags.indices.contains(index) && prFlags[index]
            let isSelected = selected == index
            let radius: CGFloat = isSelected ? 7 : (isPR ? 6 : 5)
            let dot = Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
            if isPR || isSelected {
                context.fill(dot, with: .color(color))
                if isSelected { context.stroke(dot, with: .color(AppPalette.bgApp), lineWidth: 2) }
            } else {
                context.fill(dot, with: .color(AppPalette.bgApp))
                context.stroke(dot, with: .color(color), lineWidth: 2)
            }
        }

        if let selected, points.indices.contains(selected) {
            var guide = Path()
            guide.move(to: CGPoint(x: points[selected].x, y: 0))
            guide.addLine(to: CGPoint(x: points[selected].x, y: size.height))
            context.stroke(guide, with: .color(Color.white.opacity(0.25)), lineWidth: 1)
        }
    }

    @ViewBuilder
    private var axisLabels: some View {
        if showsAxis {
            GeometryReader { proxy in
                let d = domain
                ForEach(1...3, id: \.self) { step in
                    let fraction = Double(step) / 4
                    let value = d.high - (d.high - d.low) * fraction
                    Text(format(value))
                        .font(AppPalette.font(10.5, .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .monospacedDigit()
                        .position(x: proxy.size.width - 13, y: proxy.size.height * CGFloat(fraction) - 8)
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// Vier Datumswerte gleichmäßig verteilt, bei Prognose "Prognose" am Ende.
    private var xLabels: some View {
        let picks: [Int] = {
            guard dates.count > 1 else { return dates.indices.map { $0 } }
            let wanted = forecast != nil ? 3 : 4
            let count = min(wanted, dates.count)
            return (0..<count).map { Int((Double($0) / Double(max(count - 1, 1)) * Double(dates.count - 1)).rounded()) }
        }()
        return HStack(spacing: 0) {
            ForEach(Array(picks.enumerated()), id: \.offset) { position, index in
                Text(DevFormat.shortDate(dates[index]))
                    .frame(maxWidth: .infinity, alignment: position == 0 ? .leading : (position == picks.count - 1 && forecast == nil ? .trailing : .center))
            }
            if forecast != nil {
                Text("Prognose").frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .font(AppPalette.font(11, .medium))
        .foregroundStyle(AppPalette.textMuted)
        .padding(.trailing, axisInset)
    }
}

// MARK: - Segment-Umschalter

/// Gleich breite Segmente über die volle Breite (Zeitraum, Kennzahl).
struct FullWidthSegmented<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var height: CGFloat = 38

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let isActive = option.value == selection
                Button {
                    withAnimation(.premium(0.32)) { selection = option.value }
                } label: {
                    Text(option.label)
                        .font(AppPalette.font(13, isActive ? .bold : .semibold))
                        .foregroundStyle(isActive ? AppPalette.textPrimary : AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background {
                            if isActive {
                                Capsule().fill(Color.white.opacity(0.12))
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Kleine Plakette ("Bestwert", "Stagniert", "PR").
struct StatusBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(AppPalette.font(10.5, .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .background(color.opacity(0.13), in: Capsule())
    }
}
