import SwiftUI

// Diagramm-Bausteine der Premium-Detailseiten. Alle mit fester Höhe (kein GeometryReader ohne feste
// Höhe innerhalb der ScrollView), Säulen wachsen beim ersten Erscheinen gestaffelt von unten.

/// Waagerechte Linie (für gestrichelte Referenzlinien).
struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Säulen

struct ChartColumn: Identifiable {
    let id: Int
    let value: Double?
    let color: Color
    var label: String? = nil
    var isHighlighted: Bool = false
}

/// Einfache Säulen mit optionaler Beschriftung darunter und gestrichelter Referenzlinie (z.B. Schlafbedarf).
struct ColumnChart: View {
    let columns: [ChartColumn]
    let maxValue: Double
    var height: CGFloat = 110
    var spacing: CGFloat = 16
    var cornerRadius: CGFloat = 9
    var reference: Double? = nil
    var referenceColor: Color = AppPalette.accentBlue.opacity(0.55)
    var staggerStep: Double = 0.03

    private var hasLabels: Bool { columns.contains { $0.label != nil } }

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                        bar(column, index: index)
                    }
                }
                if let reference, maxValue > 0 {
                    HorizontalLine()
                        .stroke(referenceColor, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .frame(height: 1)
                        .offset(y: -CGFloat(min(reference / maxValue, 1)) * height)
                }
            }
            .frame(height: height, alignment: .bottom)

            if hasLabels {
                HStack(spacing: spacing) {
                    ForEach(columns) { column in
                        Text(column.label ?? "")
                            .font(AppPalette.font(12, column.isHighlighted ? .bold : .medium))
                            .foregroundStyle(column.isHighlighted ? AppPalette.textPrimary : AppPalette.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func bar(_ column: ChartColumn, index: Int) -> some View {
        if let value = column.value, maxValue > 0 {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(column.color)
                .frame(height: max(4, CGFloat(min(value / maxValue, 1)) * height))
                .frame(maxWidth: .infinity)
                .growY(delay: Double(index) * staggerStep)
        } else {
            RoundedRectangle(cornerRadius: min(cornerRadius, 2), style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(height: 4)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Doppelsäulen je Tag (z.B. Belastung coral + Erholung grün).
struct DualColumnChart: View {
    struct Pair: Identifiable {
        let id: Int
        let first: Double?
        let second: Double?
        let label: String
        var isHighlighted: Bool = false
    }

    let pairs: [Pair]
    let firstMax: Double
    let secondMax: Double
    let firstColor: Color
    let secondColor: Color
    var height: CGFloat = 130

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(Array(pairs.enumerated()), id: \.element.id) { index, pair in
                    HStack(alignment: .bottom, spacing: 5) {
                        column(pair.first, max: firstMax, color: firstColor, highlighted: pair.isHighlighted, delay: Double(index) * 0.04)
                        column(pair.second, max: secondMax, color: secondColor, highlighted: pair.isHighlighted, delay: Double(index) * 0.04 + 0.02)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: height, alignment: .bottom)

            HStack(spacing: 12) {
                ForEach(pairs) { pair in
                    Text(pair.label)
                        .font(AppPalette.font(12, pair.isHighlighted ? .bold : .medium))
                        .foregroundStyle(pair.isHighlighted ? AppPalette.textPrimary : AppPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func column(_ value: Double?, max maximum: Double, color: Color, highlighted: Bool, delay: Double) -> some View {
        if let value, maximum > 0 {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.opacity(highlighted ? 1 : 0.62))
                .frame(height: max(4, CGFloat(min(value / maximum, 1)) * height))
                .frame(maxWidth: .infinity)
                .growY(delay: delay)
        } else {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(height: 4)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Kleine Legende "● Belastung  ● Erholung".
struct ChartLegend: View {
    let items: [(label: String, color: Color)]

    var body: some View {
        HStack(spacing: 16) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 7) {
                    Circle().fill(items[index].color).frame(width: 8, height: 8)
                    Text(items[index].label)
                        .font(AppPalette.font(12.5, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Balken

/// Von der Mitte ausgehender Balken: rechts = besser, links = schlechter, Mittellinie = Schnitt.
/// `value` −1…1.
struct CenterBar: View {
    let value: Double
    let color: Color
    var height: CGFloat = 8

    var body: some View {
        let clamped = Statistics.clamp(value, -1, 1)
        HStack(spacing: 0) {
            ZStack(alignment: .trailing) {
                Color.clear
                if clamped < 0 {
                    Capsule().fill(color).growX(fraction: -clamped, anchor: .trailing)
                }
            }
            ZStack(alignment: .leading) {
                Color.clear
                if clamped > 0 {
                    Capsule().fill(color).growX(fraction: clamped)
                }
            }
        }
        .frame(height: height)
        .background(Capsule().fill(Color.white.opacity(0.07)))
        .overlay(Rectangle().fill(Color.white.opacity(0.3)).frame(width: 1, height: height + 8))
        .overlay {
            // Praktisch genau auf dem Schnitt: ein Punkt statt eines unsichtbar kurzen Balkens.
            if abs(clamped) < 0.04 {
                Circle().fill(color).frame(width: height + 2, height: height + 2).offset(x: 3)
            }
        }
    }
}

/// Gestapelter Balken (z.B. Stress-Verteilung), Anteile summieren sich zu 1.
struct StackedBar: View {
    let segments: [(fraction: Double, color: Color)]
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            let visible = segments.filter { $0.fraction > 0.001 }
            let gaps = CGFloat(max(0, visible.count - 1)) * 3
            let width = max(0, proxy.size.width - gaps)
            HStack(spacing: 3) {
                ForEach(visible.indices, id: \.self) { index in
                    Capsule()
                        .fill(visible[index].color.opacity(0.85))
                        .frame(width: max(height, width * CGFloat(visible[index].fraction)))
                }
            }
            .growX()
        }
        .frame(height: height)
    }
}

/// Skala mit farbigen Bereichen und rundem Marker (Trainingslast 7 vs. 28 Tage).
struct ZoneScale: View {
    struct Zone {
        let upperBound: Double
        let color: Color
    }

    let range: ClosedRange<Double>
    let zones: [Zone]
    let marker: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let span = range.upperBound - range.lowerBound
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(zones.indices, id: \.self) { index in
                        let lower = index == 0 ? range.lowerBound : zones[index - 1].upperBound
                        let upper = min(zones[index].upperBound, range.upperBound)
                        Rectangle()
                            .fill(zones[index].color.opacity(0.7))
                            .frame(width: max(0, width * CGFloat((upper - lower) / span)))
                    }
                }
                .frame(height: 10)
                .clipShape(Capsule())

                if let marker {
                    let x = width * CGFloat(Statistics.clamp((marker - range.lowerBound) / span, 0, 1))
                    Circle()
                        .fill(AppPalette.textPrimary)
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 3))
                        .shadow(color: .black.opacity(0.4), radius: 4)
                        .offset(x: min(max(x - 11, -2), width - 20))
                }
            }
            .frame(height: 22)
        }
        .frame(height: 22)
    }
}

// MARK: - Linie

/// Liniendiagramm mit Verlaufsfläche und markiertem Tiefstwert (Herzfrequenz in der Nacht).
struct LineAreaChart: View {
    let values: [Double]
    var color: Color = AppPalette.accentRed
    var height: CGFloat = 120

    @State private var reveal: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let minValue = values.min(), let maxValue = values.max() else { return }
            let span = max(maxValue - minValue, 1)
            let inset: CGFloat = 6
            let points: [CGPoint] = values.enumerated().map { (index, value) -> CGPoint in
                let x = size.width * CGFloat(index) / CGFloat(values.count - 1)
                let y = inset + (size.height - 2 * inset) * CGFloat(1 - (value - minValue) / span)
                return CGPoint(x: x, y: y)
            }
            var line = Path()
            line.addLines(points)

            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [color.opacity(0.28), color.opacity(0)]),
                startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

            if let lowIndex = values.firstIndex(of: minValue) {
                let point = points[lowIndex]
                let marker = Path(ellipseIn: CGRect(x: point.x - 6, y: point.y - 6, width: 12, height: 12))
                context.fill(marker, with: .color(AppPalette.bgApp))
                context.stroke(marker, with: .color(color), lineWidth: 2.5)
            }
        }
        .frame(height: height)
        .mask(alignment: .leading) {
            Rectangle().scaleEffect(x: max(reveal, 0.0001), y: 1, anchor: .leading)
        }
        .onAppear {
            guard reveal == 0 else { return }
            if reduceMotion { reveal = 1 } else {
                withAnimation(PremiumMotion.ease(1.4).delay(0.2)) { reveal = 1 }
            }
        }
    }
}

// MARK: - Hypnogramm

/// Schlafphasen als Blöcke auf vier Ebenen (Wach oben grau, REM lila, Leicht blau, Tief grün unten),
/// Beschriftung links.
struct HypnogramBlocks: View {
    let samples: [SleepStageSample]
    let start: Date
    let end: Date

    private static let lanes: [(label: String, color: Color)] = [
        ("Wach", AppPalette.textMuted),
        ("REM", AppPalette.lilac),
        ("Leicht", AppPalette.accentBlue),
        ("Tief", AppPalette.fillSuccess),
    ]

    private static func lane(for stage: SleepStage) -> Int? {
        switch stage {
        case .awake: return 0
        case .rem: return 1
        case .core, .unspecified: return 2
        case .deep: return 3
        case .inBed: return nil
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.lanes.indices, id: \.self) { index in
                    Text(Self.lanes[index].label)
                        .font(AppPalette.font(11, .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(height: 27, alignment: .center)
                }
            }
            .fixedSize()

            Canvas { context, size in
                let total = end.timeIntervalSince(start)
                guard total > 0 else { return }
                let laneHeight = size.height / 4
                for sample in samples {
                    guard let lane = Self.lane(for: sample.stage) else { continue }
                    let startX = size.width * CGFloat(max(0, sample.startDate.timeIntervalSince(start)) / total)
                    let endX = size.width * CGFloat(min(total, sample.endDate.timeIntervalSince(start)) / total)
                    let width = max(endX - startX, lane == 0 ? 3 : 4)
                    let blockHeight = laneHeight - 9
                    let rect = CGRect(x: startX, y: CGFloat(lane) * laneHeight + 4.5, width: width, height: blockHeight)
                    let radius = min(6, width / 2)
                    context.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(Self.lanes[lane].color.opacity(lane == 0 ? 0.7 : 0.9)))
                }
            }
            .frame(height: 108)
        }
    }
}

// MARK: - Chips-Layout

/// Umbrechendes Layout für Chips (Check-in).
struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                y += rowHeight + lineSpacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + lineSpacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
