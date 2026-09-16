import SwiftUI

/// Trend-Kachel für Ruheherzfrequenz und Körpergewicht über die letzten 7 Tage oder 4 Wochen
/// (4-Wochen-Ansicht mittelt je 7-Tage-Block). Nutzt die ohnehin schon geladenen 30 Tage
/// `RecoveryMetrics`-Historie – "6 Monate" wurde bewusst weggelassen, siehe Erklärung im Gespräch.
struct TrendCard: View {
    let recoveryHistory: [RecoveryMetrics]

    @State private var range: TrendRange = .week
    @State private var metricKey: TrendMetricKey = .rhr
    @State private var isExpanded = false

    enum TrendRange: String, CaseIterable, Identifiable {
        case week, month
        var id: String { rawValue }
        var label: String { self == .week ? "7 T" : "4 W" }
        var longLabel: String { self == .week ? "Letzte 7 Tage" : "Letzte 4 Wochen" }
    }

    enum TrendMetricKey: String, CaseIterable, Identifiable {
        case rhr, weight
        var id: String { rawValue }
        var label: String {
            switch self {
            case .rhr: return "Ruhepuls"
            case .weight: return "Gewicht"
            }
        }
        var unit: String {
            switch self {
            case .rhr: return "BPM"
            case .weight: return "KG"
            }
        }
        var color: Color {
            switch self {
            case .rhr: return AppPalette.accentBlue
            case .weight: return AppPalette.fillSuccess
            }
        }
        var decimals: Int { self == .weight ? 1 : 0 }
        /// Für die Delta-Einfärbung: bei Ruhepuls ist "niedriger" besser.
        var higherIsBetter: Bool? {
            switch self {
            case .rhr: return false
            case .weight: return nil // Gewichtsveränderung ist nicht per se "gut" oder "schlecht".
            }
        }

        func keyPath() -> KeyPath<RecoveryMetrics, Double?> {
            switch self {
            case .rhr: return \.restingHeartRate
            case .weight: return \.bodyWeightKg
            }
        }
    }

    private struct Computed {
        let points: [(date: Date, value: Double)]
        let current: Double
        let delta: Double
        let avg: Double
        let min: Double
        let max: Double
    }

    private func series(for key: TrendMetricKey, range: TrendRange) -> [(date: Date, value: Double)] {
        let keyPath = key.keyPath()
        switch range {
        case .week:
            return recoveryHistory.suffix(7).compactMap { entry in
                guard let value = entry[keyPath: keyPath] else { return nil }
                return (entry.date, value)
            }
        case .month:
            let month = Array(recoveryHistory.suffix(28))
            var result: [(Date, Double)] = []
            var start = 0
            while start < month.count {
                let end = min(start + 7, month.count)
                let chunk = month[start..<end]
                let values = chunk.compactMap { $0[keyPath: keyPath] }
                if !values.isEmpty, let bucketDate = chunk.map(\.date).max() {
                    result.append((bucketDate, Statistics.mean(values)))
                }
                start += 7
            }
            return result
        }
    }

    private func computed(for key: TrendMetricKey, range: TrendRange) -> Computed? {
        let points = series(for: key, range: range)
        guard points.count >= 2 else { return nil }
        let values = points.map(\.value)
        return Computed(
            points: points,
            current: values.last!,
            delta: values.last! - values.first!,
            avg: Statistics.mean(values),
            min: values.min()!,
            max: values.max()!
        )
    }

    private func format(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }

    private func deltaColor(_ delta: Double, higherIsBetter: Bool?) -> Color {
        guard abs(delta) > 0.001, let higherIsBetter else { return AppPalette.textMuted }
        let isImproving = higherIsBetter ? delta > 0 : delta < 0
        return isImproving ? AppPalette.fillSuccess : AppPalette.gold
    }

    private func note(for key: TrendMetricKey, delta: Double) -> String {
        let threshold = key == .weight ? 0.3 : 1.0
        switch key {
        case .rhr:
            if delta < -threshold { return "Dein Ruhepuls sinkt in diesem Zeitraum – ein Zeichen guter Erholung." }
            if delta > threshold { return "Dein Ruhepuls steigt in diesem Zeitraum. Einzelne Ausschläge folgen oft auf harte Tage." }
            return "Dein Ruhepuls bleibt in diesem Zeitraum weitgehend stabil."
        case .weight:
            if abs(delta) < threshold { return "Dein Gewicht ist in diesem Zeitraum stabil geblieben." }
            return "Dein Gewicht hat sich in diesem Zeitraum um \(format(abs(delta), decimals: 1)) kg verändert."
        }
    }

    private func axisLabel(for date: Date, range: TrendRange) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        switch range {
        case .week:
            formatter.dateFormat = "EE"
            return formatter.string(from: date)
        case .month:
            let week = Calendar.current.component(.weekOfYear, from: date)
            return "KW \(week)"
        }
    }

    var body: some View {
        let data = computed(for: metricKey, range: range)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Button {
                    withAnimation(.playful) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(range.longLabel)
                                .font(AppPalette.body(13))
                                .foregroundStyle(AppPalette.textMuted)
                            Text("Fitnessentwicklung")
                                .font(AppPalette.display(20, weight: .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        Image(systemName: "chevron.down")
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle())

                Spacer()

                if isExpanded {
                    HStack(spacing: 4) {
                        ForEach(TrendRange.allCases) { r in
                            Button {
                                range = r
                            } label: {
                                Text(r.label)
                                    .font(AppPalette.body(11.5, weight: .medium))
                                    .foregroundStyle(r == range ? AppPalette.textPrimary : AppPalette.textMuted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(r == range ? AppPalette.fillControl : .clear, in: Capsule())
                            }
                            .buttonStyle(PlayfulPressStyle())
                        }
                    }
                    .padding(3)
                    .background(AppPalette.surfaceAlt, in: Capsule())
                }
            }
            .padding(.bottom, isExpanded ? 14 : 0)

            if isExpanded {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(TrendMetricKey.allCases) { key in
                        Button {
                            metricKey = key
                        } label: {
                            Text(key.label)
                                .font(AppPalette.body(12))
                                .foregroundStyle(key == metricKey ? AppPalette.textPrimary : AppPalette.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(key == metricKey ? key.color.opacity(0.16) : .clear, in: Capsule())
                                .overlay(Capsule().stroke(key == metricKey ? key.color : AppPalette.borderAccent, lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
            }
            .padding(.bottom, 16)

            if let data {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(format(data.current, decimals: metricKey.decimals))
                            .font(AppPalette.display(32, weight: .medium))
                            .foregroundStyle(metricKey.color)
                        Text(metricKey.unit)
                            .font(AppPalette.body(10.5))
                            .tracking(0.3)
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text((data.delta > 0 ? "+" : data.delta < 0 ? "−" : "±") + format(abs(data.delta), decimals: metricKey.decimals) + " " + metricKey.unit.lowercased())
                            .font(AppPalette.body(14, weight: .medium))
                            .foregroundStyle(deltaColor(data.delta, higherIsBetter: metricKey.higherIsBetter))
                        Text("GEGENÜBER START")
                            .font(AppPalette.body(10.5))
                            .tracking(0.3)
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                .padding(.bottom, 12)

                TrendChartView(points: data.points.map(\.value), color: metricKey.color)
                    .frame(height: 110)

                HStack {
                    ForEach(Array(data.points.enumerated()), id: \.offset) { _, point in
                        Text(axisLabel(for: point.date, range: range))
                            .font(AppPalette.body(10.5))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 8)

                HStack {
                    statTile(value: format(data.avg, decimals: metricKey.decimals), label: "Ø SCHNITT")
                    statTile(value: format(data.min, decimals: metricKey.decimals), label: "MINIMUM")
                    statTile(value: format(data.max, decimals: metricKey.decimals), label: "MAXIMUM")
                }
                .padding(.top, 18)
                .padding(.top, 16)
                .overlay(alignment: .top) {
                    DashedDivider()
                }

                Text(note(for: metricKey, delta: data.delta))
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .padding(.top, 16)
            } else {
                Text("Noch nicht genug Daten für diesen Zeitraum.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
            }
            }
        }
        .playfulCard()
    }

    @ViewBuilder
    private func statTile(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(AppPalette.body(16, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
            Text(label)
                .font(AppPalette.body(10.5))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Linien-Chart mit Fläche, gestrichelter Durchschnittslinie und Punkt-Marker am letzten Wert.
private struct TrendChartView: View {
    let points: [Double]
    let color: Color

    var body: some View {
        Canvas { context, size in
            guard points.count >= 2 else { return }
            let minV = points.min()!
            let maxV = points.max()!
            let span = maxV - minV == 0 ? 1 : (maxV - minV)
            let padding = span * 0.18
            let lo = minV - padding
            let hi = maxV + padding
            let avg = points.reduce(0, +) / Double(points.count)

            func y(_ value: Double) -> CGFloat {
                size.height * (1 - CGFloat((value - lo) / (hi - lo)))
            }
            func point(_ index: Int) -> CGPoint {
                let x = size.width * CGFloat(index) / CGFloat(points.count - 1)
                return CGPoint(x: x, y: y(points[index]))
            }

            var avgLine = Path()
            avgLine.move(to: CGPoint(x: 0, y: y(avg)))
            avgLine.addLine(to: CGPoint(x: size.width, y: y(avg)))
            context.stroke(avgLine, with: .color(AppPalette.borderAccent), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            var linePath = Path()
            var areaPath = Path()
            areaPath.move(to: CGPoint(x: 0, y: size.height))
            for i in 0..<points.count {
                let p = point(i)
                if i == 0 { linePath.move(to: p) } else { linePath.addLine(to: p) }
                areaPath.addLine(to: p)
            }
            areaPath.addLine(to: CGPoint(x: size.width, y: size.height))
            areaPath.closeSubpath()

            context.fill(areaPath, with: .color(color.opacity(0.13)))
            context.stroke(linePath, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // Größerer Kreis in Hintergrundfarbe zuerst, kleinerer Punkt in der Metrikfarbe darüber –
            // ergibt einen sauberen umrandeten Marker (Reihenfolge in Canvas bestimmt, was oben liegt).
            let last = point(points.count - 1)
            context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(AppPalette.surface))
            context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(color))
        }
    }
}

#Preview {
    TrendCard(recoveryHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
