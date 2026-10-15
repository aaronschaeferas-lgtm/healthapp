import SwiftUI

// MARK: - VitalDetailView (Vollbild-Unterseite je Vitalzeichen-Kachel)

/// Vollbild-Detailansicht für eine einzelne Vitalkennzahl, 1:1 nach Referenzvorlage: aktueller Wert +
/// Status + horizontale Normalbereichs-Anzeige, ein "Verlauf"-Abschnitt (7/30 Tage) mit Chart und
/// Ø/Normalbereichs-Trefferquote/Min/Max, eine Einordnung in Fließtext, eine Liste der letzten Nächte und
/// ein statischer Erklärtext. Analog zu `GoalDetailView` (`.fullScreenCover`, Zurück-Button im Header),
/// aber pro Vitalkennzahl eigenständig statt geteilt, da Inhalt/Struktur deutlich abweichen.
struct VitalDetailView: View {
    let metric: VitalzeichenCard.TrendMetricKey
    let recoveryHistory: [RecoveryMetrics]

    @Environment(\.dismiss) private var dismiss
    @State private var range: DetailRange = .week
    /// Die Normalbereich-Zahlen über dem Balken (`horizontalRangeBar`) sollen den Blick nicht dauerhaft
    /// ablenken – erst beim Antippen/Ziehen mit dem Finger auf dem Balken einblenden, danach wieder
    /// ausblenden, statt permanent sichtbar zu sein.
    @State private var isRangeBarTouched = false
    /// "Letzte Nächte" im Verlauf – standardmäßig zugeklappt.
    @State private var showsNights = false

    enum DetailRange: String, CaseIterable, Identifiable {
        case week, month
        var id: String { rawValue }
        var label: String { self == .week ? "7 T" : "30 T" }
        var days: Int { self == .week ? 7 : 30 }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter
    }()

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

    private var todayValue: Double? { recoveryHistory.last?[keyPath: metric.keyPath()] }
    private var yesterdayValue: Double? { recoveryHistory.dropLast().last?[keyPath: metric.keyPath()] }
    private var baselineValues: [Double] { recoveryHistory.dropLast().suffix(30).compactMap { $0[keyPath: metric.keyPath()] } }
    private var baselineStatus: VitalBaselineStatus? { vitalBaselineStatus(values: baselineValues) }
    private var currentState: VitalStatusState? {
        guard let todayValue, let baselineStatus else { return nil }
        return baselineStatus.state(for: todayValue)
    }
    private var rangePoints: [(date: Date, value: Double)] {
        recoveryHistory.suffix(range.days).compactMap { entry in
            guard let value = entry[keyPath: metric.keyPath()] else { return nil }
            return (entry.date, value)
        }
    }
    /// Wie viele der Nächte, aus denen der aktuelle Normalbereich berechnet wurde, selbst innerhalb dieses
    /// Bereichs liegen – eine Näherung an eine "Nächte im Normalbereich"-Trefferquote ohne für jede
    /// einzelne Nacht rückwirkend einen eigenen rollierenden Normalbereich zu berechnen.
    private var normalNightsCount: Int {
        guard let baselineStatus else { return 0 }
        return baselineValues.filter { baselineStatus.band.contains($0) }.count
    }

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                PulseSectionScroll(bottomReserve: 32, showsLabels: false) {
                    let color = AppPalette.accentBlue
                    FocusSection("Letzte Nacht", color: color) {
                        VStack(alignment: .leading, spacing: 14) {
                            lastNightCard
                            einordnungCard
                        }
                    }
                    // Verlauf mit den letzten Nächten als aufklappbarem Teil (zugeklappt).
                    FocusSection("Verlauf", color: color) {
                        VStack(alignment: .leading, spacing: 14) {
                            verlaufCard
                            lastNightsListCard
                        }
                    }
                }
            }
        }
    }

    private var header: some View {
        ZStack {
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: Date()).uppercased())
                    .font(AppPalette.font(11, .semibold))
                    .tracking(0.8)
                    .foregroundStyle(GoalCardPalette.textMuted)
                Text(metric.label)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(GoalCardPalette.textPrimary)
            }
            HStack {
                IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück") { dismiss() }
                Spacer()
                InfoButton(info: .vital(metric), size: 44)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var lastNightCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("LETZTE NACHT")
                .font(AppPalette.font(10.5, .bold))
                .tracking(0.6)
                .foregroundStyle(GoalCardPalette.textMuted)
                .padding(.bottom, 8)

            if let todayValue {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(trendFormat(todayValue, decimals: metric.decimals))
                        .font(AppPalette.font(36, .heavy))
                        .foregroundStyle(GoalCardPalette.textPrimary)
                    Text(metric.unit)
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(GoalCardPalette.textMuted)
                }

                if let currentState {
                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: currentState.icon).font(.system(size: 12, weight: .heavy))
                            Text(currentState.label).font(AppPalette.font(13.5, .heavy))
                        }
                        .foregroundStyle(currentState.color(higherIsBetter: metric.higherIsBetter))

                        if let yesterdayValue {
                            let delta = todayValue - yesterdayValue
                            Text("\(delta > 0 ? "+" : delta < 0 ? "−" : "±")\(trendFormat(abs(delta), decimals: metric.decimals)) \(metric.unit) zu gestern")
                                .font(AppPalette.font(12))
                                .foregroundStyle(GoalCardPalette.textMuted)
                        }
                    }
                    .padding(.top, 6)
                }

                if let baselineStatus {
                    horizontalRangeBar(status: baselineStatus, value: todayValue)
                }
            } else {
                Text("Noch keine Daten für heute Nacht.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(GoalCardPalette.textMuted)
            }
        }
        .goalGlassCard()
    }

    @ViewBuilder
    private func horizontalRangeBar(status: VitalBaselineStatus, value: Double) -> some View {
        let axis = metric.axisRange
        let span = axis.upperBound - axis.lowerBound
        let fraction: (Double) -> Double = { v in
            guard span > 0 else { return 0.5 }
            return Statistics.clamp((v - axis.lowerBound) / span, 0, 1)
        }
        let bandLo = fraction(status.band.lowerBound)
        let bandHi = fraction(status.band.upperBound)
        let valueFraction = fraction(value)
        let color = status.state(for: value).color(higherIsBetter: metric.higherIsBetter)

        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.07))
                        Capsule()
                            .fill(AppPalette.fillSuccess.opacity(0.32))
                            .frame(width: proxy.size.width * max(bandHi - bandLo, 0))
                            .offset(x: proxy.size.width * bandLo)
                        Circle()
                            .strokeBorder(color, lineWidth: 4)
                            .background(Circle().fill(GoalCardPalette.background))
                            .frame(width: 22, height: 22)
                            .shadow(color: color.opacity(0.7), radius: 6)
                            .offset(x: proxy.size.width * valueFraction - 11)
                    }
                }
                .frame(height: 14)
                .padding(.top, 20)

                GeometryReader { proxy in
                    ZStack(alignment: .topLeading) {
                        if isRangeBarTouched {
                            Text(trendFormat(status.band.lowerBound, decimals: metric.decimals))
                                .font(AppPalette.font(10.5, .bold))
                                .foregroundStyle(Color(hex: "#D4D4DC"))
                                .position(x: proxy.size.width * bandLo, y: 8)
                            Text(trendFormat(status.band.upperBound, decimals: metric.decimals))
                                .font(AppPalette.font(10.5, .bold))
                                .foregroundStyle(Color(hex: "#D4D4DC"))
                                .position(x: proxy.size.width * bandHi, y: 8)
                        }
                    }
                }
                .frame(height: 16)
                .animation(.playfulQuick, value: isRangeBarTouched)
            }
            .contentShape(Rectangle())
            .scrubGesture { _ in
                isRangeBarTouched = true
            } onEnd: {
                isRangeBarTouched = false
            }

            HStack {
                Text("Niedriger")
                    .font(AppPalette.font(11))
                    .foregroundStyle(GoalCardPalette.textFaint)
                Spacer()
                HStack(spacing: 6) {
                    Capsule().fill(AppPalette.fillSuccess.opacity(0.5)).frame(width: 12, height: 6)
                    Text("Dein Normalbereich")
                        .font(AppPalette.font(11))
                }
                .foregroundStyle(Color(hex: "#B4B4C0"))
                Spacer()
                Text("Höher")
                    .font(AppPalette.font(11))
                    .foregroundStyle(GoalCardPalette.textFaint)
            }
        }
    }

    @ViewBuilder
    private var verlaufCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Verlauf")
                    .font(AppPalette.font(15, .heavy))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(DetailRange.allCases) { r in
                        Button { range = r } label: {
                            Text(r.label)
                                .font(AppPalette.font(11, .bold))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(r == range ? Color.white.opacity(0.16) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.08), in: Capsule())
            }

            if rangePoints.count >= 2 {
                VitalHistoryChartView(points: rangePoints, band: baselineStatus?.band, decimals: metric.decimals)
                    .frame(height: 150)

                HStack {
                    Text(rangePoints.first.map { Self.shortDateFormatter.string(from: $0.date) } ?? "")
                    Spacer()
                    Text("Heute")
                }
                .font(AppPalette.font(10))
                .foregroundStyle(GoalCardPalette.textMuted)

                let values = rangePoints.map(\.value)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                    GoalStatTile(label: "DURCHSCHNITT", value: trendFormat(Statistics.mean(values), decimals: metric.decimals) + " " + metric.unit)
                    GoalStatTile(label: "IM NORMALBEREICH", value: "\(normalNightsCount) von \(baselineValues.count) Nächten")
                    GoalStatTile(label: "TIEFSTWERT", value: trendFormat(values.min() ?? 0, decimals: metric.decimals) + " " + metric.unit)
                    GoalStatTile(label: "HÖCHSTWERT", value: trendFormat(values.max() ?? 0, decimals: metric.decimals) + " " + metric.unit)
                }
            } else {
                Text("Noch nicht genug Daten für diesen Zeitraum.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
            }
        }
        .goalGlassCard()
    }

    @ViewBuilder
    private var einordnungCard: some View {
        if let baselineStatus, let todayValue, let currentState {
            VStack(alignment: .leading, spacing: 8) {
                Text("EINORDNUNG")
                    .font(AppPalette.font(10.5, .bold))
                    .tracking(0.6)
                    .foregroundStyle(currentState.color(higherIsBetter: metric.higherIsBetter))
                Text(einordnungText(status: baselineStatus, value: todayValue, state: currentState))
                    .font(AppPalette.font(13))
                    .foregroundStyle(Color(hex: "#D4D4DC"))
                    .lineSpacing(4)
            }
            .goalGlassCard()
        }
    }

    private func einordnungText(status: VitalBaselineStatus, value: Double, state: VitalStatusState) -> String {
        let rangeText = "\(trendFormat(status.band.lowerBound, decimals: metric.decimals))–\(trendFormat(status.band.upperBound, decimals: metric.decimals)) \(metric.unit)"
        let positionText: String
        switch state {
        case .typical: positionText = "innerhalb deines persönlichen Normalbereichs von \(rangeText)"
        case .high: positionText = "über deinem persönlichen Normalbereich von \(rangeText)"
        case .low: positionText = "unter deinem persönlichen Normalbereich von \(rangeText)"
        }

        var text = "Der aktuelle Wert liegt \(positionText). Er wird fortlaufend aus deinen letzten 30 Nächten berechnet."

        let week = Array(recoveryHistory.suffix(7)).compactMap { $0[keyPath: metric.keyPath()] }
        if !week.isEmpty {
            let weekAvg = Statistics.mean(week)
            let weekAvgText = trendFormat(weekAvg, decimals: metric.decimals)
            let monthAvgText = trendFormat(status.mean, decimals: metric.decimals)
            if abs(weekAvg - status.mean) < status.stdDev * 0.15 {
                text += " Dein 7-Tage-Schnitt liegt mit \(weekAvgText) \(metric.unit) etwa auf Höhe des 30-Tage-Schnitts von \(monthAvgText)."
            } else if weekAvg > status.mean {
                text += " Dein 7-Tage-Schnitt liegt mit \(weekAvgText) \(metric.unit) über dem 30-Tage-Schnitt von \(monthAvgText)."
            } else {
                text += " Dein 7-Tage-Schnitt liegt mit \(weekAvgText) \(metric.unit) unter dem 30-Tage-Schnitt von \(monthAvgText)."
            }
        }
        return text
    }

    @ViewBuilder
    private var lastNightsListCard: some View {
        let nights = Array(recoveryHistory.suffix(7).reversed())
        if !nights.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) { showsNights.toggle() }
                } label: {
                    HStack {
                        Text("Letzte Nächte")
                            .font(AppPalette.font(15, .heavy))
                            .foregroundStyle(GoalCardPalette.textPrimary)
                        Spacer()
                        Text("\(nights.count)")
                            .font(AppPalette.font(13, .semibold))
                            .foregroundStyle(GoalCardPalette.textMuted)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(GoalCardPalette.textMuted)
                            .rotationEffect(.degrees(showsNights ? 180 : 0))
                    }
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showsNights ? "Letzte Nächte zuklappen" : "Letzte Nächte aufklappen")

                if showsNights {
                ForEach(Array(nights.enumerated()), id: \.offset) { index, entry in
                    if let value = entry[keyPath: metric.keyPath()] {
                        let state = baselineStatus?.state(for: value)
                        VStack(spacing: 0) {
                            HStack(spacing: 10) {
                                Text(nightLabel(for: entry.date, index: index))
                                    .font(AppPalette.font(12.5))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .frame(width: 64, alignment: .leading)
                                Text(trendFormat(value, decimals: metric.decimals) + " " + metric.unit)
                                    .font(AppPalette.font(14, .bold))
                                    .foregroundStyle(GoalCardPalette.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if let state {
                                    HStack(spacing: 4) {
                                        Image(systemName: state.icon).font(.system(size: 10, weight: .heavy))
                                        Text(state.label).font(AppPalette.font(12, .bold))
                                    }
                                    .foregroundStyle(state.color(higherIsBetter: metric.higherIsBetter))
                                }
                            }
                            .padding(.vertical, 10)
                            if index < nights.count - 1 { DashedDivider() }
                        }
                    }
                }
                .transition(.opacity)
                }
            }
            .goalGlassCard()
        }
    }

    private func nightLabel(for date: Date, index: Int) -> String {
        if index == 0 { return "Heute" }
        if index == 1 { return "Gestern" }
        return Self.shortDateFormatter.string(from: date)
    }
}

/// Linien-Chart für die "Verlauf"-Karte in `VitalDetailView`: optional mit grün getöntem Band (persönlicher
/// Normalbereich) im Hintergrund plus zwei gestrichelten Grenzlinien; scrubbar wie alle Diagramme.
private struct VitalHistoryChartView: View {
    let points: [(date: Date, value: Double)]
    let band: ClosedRange<Double>?
    let decimals: Int

    @State private var hoverIndex: Int?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

    private var values: [Double] { points.map(\.value) }

    private var bounds: (lo: Double, hi: Double) {
        var allValues = values
        if let band { allValues += [band.lowerBound, band.upperBound] }
        let minV = allValues.min() ?? 0
        let maxV = allValues.max() ?? 1
        let span = maxV - minV == 0 ? 1 : maxV - minV
        let padding = span * 0.15
        return (minV - padding, maxV + padding)
    }

    private func yPosition(_ value: Double, height: CGFloat) -> CGFloat {
        let (lo, hi) = bounds
        let denom = hi - lo == 0 ? 1 : hi - lo
        return height * (1 - CGFloat((value - lo) / denom))
    }

    private func point(_ index: Int, size: CGSize) -> CGPoint {
        let x = size.width * CGFloat(index) / CGFloat(max(values.count - 1, 1))
        return CGPoint(x: x, y: yPosition(values[index], height: size.height))
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    guard values.count >= 2 else { return }

                    if let band {
                        let topY = yPosition(band.upperBound, height: canvasSize.height)
                        let bottomY = yPosition(band.lowerBound, height: canvasSize.height)
                        let rect = CGRect(x: 0, y: topY, width: canvasSize.width, height: max(bottomY - topY, 0))
                        context.fill(Path(rect), with: .color(AppPalette.fillSuccess.opacity(0.1)))

                        var topLine = Path()
                        topLine.move(to: CGPoint(x: 0, y: topY))
                        topLine.addLine(to: CGPoint(x: canvasSize.width, y: topY))
                        var bottomLine = Path()
                        bottomLine.move(to: CGPoint(x: 0, y: bottomY))
                        bottomLine.addLine(to: CGPoint(x: canvasSize.width, y: bottomY))
                        context.stroke(topLine, with: .color(AppPalette.fillSuccess.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        context.stroke(bottomLine, with: .color(AppPalette.fillSuccess.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    var linePath = Path()
                    for i in 0..<values.count {
                        let p = point(i, size: canvasSize)
                        if i == 0 { linePath.move(to: p) } else { linePath.addLine(to: p) }
                    }
                    context.stroke(linePath, with: .color(AppPalette.accentBlue), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    if let hoverIndex, values.indices.contains(hoverIndex) {
                        let hp = point(hoverIndex, size: canvasSize)
                        var guideLine = Path()
                        guideLine.move(to: CGPoint(x: hp.x, y: 0))
                        guideLine.addLine(to: CGPoint(x: hp.x, y: canvasSize.height))
                        context.stroke(guideLine, with: .color(GoalCardPalette.textFaint.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 6, y: hp.y - 6, width: 12, height: 12)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 5, y: hp.y - 5, width: 10, height: 10)), with: .color(AppPalette.accentBlue))
                    } else {
                        let last = point(values.count - 1, size: canvasSize)
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(AppPalette.accentBlue))
                    }
                }

                if let hoverIndex, points.indices.contains(hoverIndex) {
                    tooltip(for: hoverIndex, size: size)
                }
            }
            .appHaptic(.selection, trigger: hoverIndex)
            .contentShape(Rectangle())
            .scrubGesture { location in
                guard values.count >= 2, size.width > 0 else { return }
                let fraction = Statistics.clamp(Double(location.x / size.width), 0, 1)
                let index = Int((fraction * Double(values.count - 1)).rounded())
                if hoverIndex != index {
                    hoverIndex = index
                }
            } onEnd: {
                withAnimation(.playfulQuick) {
                    hoverIndex = nil
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let anchor = point(index, size: size)

        VStack(alignment: .leading, spacing: 1) {
            Text(Self.dateFormatter.string(from: entry.date))
                .font(AppPalette.font(9.5, .semibold))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(trendFormat(entry.value, decimals: decimals))
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.accentBlue)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchor.x, 34), max(size.width - 34, 34)), y: max(anchor.y - 24, 16))
        .allowsHitTesting(false)
    }
}
