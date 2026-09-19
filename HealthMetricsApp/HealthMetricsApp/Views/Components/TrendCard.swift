import SwiftUI

/// "Ziele"-Inhalt: oben die drei Fitness-Ziele (Gewicht/Schlaf/Trainingseinheiten pro Woche, siehe
/// `FitnessGoalsStore`) rein lesend mit Fortschrittsanzeige – bearbeitet werden sie in den
/// Einstellungen (`APIKeySettingsSheet`), nicht mehr hier. Tippen auf die Gewicht-Zeile klappt einen
/// Gewichtsverlauf direkt darunter auf. Darunter aufklappbar "Vitalzeichen": der Trend für Ruheherz-
/// frequenz, VO2max, Atemfrequenz, Sauerstoffsättigung oder Hauttemperatur über die letzten 7 Tage
/// oder 4 Wochen (4-Wochen-Ansicht mittelt je 7-Tage-Block). Nutzt die ohnehin schon geladenen 30 Tage
/// `RecoveryMetrics`-Historie – "6 Monate" wurde bewusst weggelassen, siehe Erklärung im Gespräch.
/// Kein eigenes `.playfulCard()` mehr – wird unten in `MetricSummaryCard` eingebettet (gleiches
/// Prinzip wie `TrainingProgressCard` in `TrainingAvatarCard`), daher auch kein eigener Titel-Header
/// mit Karten-Innenabstand hier, nur der reine Inhalt.
struct TrendCard: View {
    let recoveryHistory: [RecoveryMetrics]
    let sleepHistory: [SleepMetrics]
    let weeklyWorkoutsDone: Int
    @ObservedObject var goalsStore: FitnessGoalsStore

    @State private var range: TrendRange = .week
    @State private var metricKey: TrendMetricKey = .rhr
    @State private var isExpanded = false
    @State private var isWeightExpanded = false

    private var currentWeightKg: Double? {
        recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
    }

    private var currentSleepHours: Double? {
        guard let last = sleepHistory.last, last.timeAsleep > 0 else { return nil }
        return last.timeAsleep / 3600
    }

    enum TrendRange: String, CaseIterable, Identifiable {
        case week, month
        var id: String { rawValue }
        var label: String { self == .week ? "7 T" : "4 W" }
        var longLabel: String { self == .week ? "Letzte 7 Tage" : "Letzte 4 Wochen" }
    }

    /// Die Vitalzeichen-Metriken im Trend-Picker. Gewicht ist bewusst NICHT Teil davon – das hat seinen
    /// eigenen aufklappbaren Verlauf direkt unter der Gewichts-Zielzeile (siehe `weightDetail`).
    enum TrendMetricKey: String, CaseIterable, Identifiable {
        case rhr, vo2max, respiratoryRate, bloodOxygen, skinTemperature
        var id: String { rawValue }
        var label: String {
            switch self {
            case .rhr: return "Ruhepuls"
            case .vo2max: return "VO2max"
            case .respiratoryRate: return "Atemfrequenz"
            case .bloodOxygen: return "Sauerstoff"
            case .skinTemperature: return "Hauttemperatur"
            }
        }
        var unit: String {
            switch self {
            case .rhr: return "BPM"
            case .vo2max: return "ML/KG/MIN"
            case .respiratoryRate: return "ATEMZÜGE/MIN"
            case .bloodOxygen: return "% SPO2"
            case .skinTemperature: return "°C"
            }
        }
        var color: Color {
            switch self {
            case .rhr: return AppPalette.accentBlue
            case .vo2max: return AppPalette.purple
            case .respiratoryRate: return AppPalette.gold
            case .bloodOxygen: return AppPalette.fillSuccess
            case .skinTemperature: return AppPalette.accentCoral
            }
        }
        var decimals: Int {
            switch self {
            case .rhr, .bloodOxygen: return 0
            case .vo2max, .respiratoryRate, .skinTemperature: return 1
            }
        }
        /// Für die Delta-Einfärbung: bei Ruhepuls ist "niedriger" besser, bei VO2max/Sauerstoff
        /// "höher"; Atemfrequenz und Hauttemperatur sind nicht per se "gut" oder "schlecht" – hier
        /// zählt eher die Abweichung von der eigenen Baseline als die Richtung.
        var higherIsBetter: Bool? {
            switch self {
            case .rhr: return false
            case .vo2max, .bloodOxygen: return true
            case .respiratoryRate, .skinTemperature: return nil
            }
        }

        func keyPath() -> KeyPath<RecoveryMetrics, Double?> {
            switch self {
            case .rhr: return \.restingHeartRate
            case .vo2max: return \.vo2Max
            case .respiratoryRate: return \.respiratoryRate
            case .bloodOxygen: return \.bloodOxygen
            case .skinTemperature: return \.skinTemperature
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

    private func series(for keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> [(date: Date, value: Double)] {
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

    private func computed(for keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> Computed? {
        let points = series(for: keyPath, range: range)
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
        switch key {
        case .rhr:
            if delta < -1.0 { return "Dein Ruhepuls sinkt in diesem Zeitraum – ein Zeichen guter Erholung." }
            if delta > 1.0 { return "Dein Ruhepuls steigt in diesem Zeitraum. Einzelne Ausschläge folgen oft auf harte Tage." }
            return "Dein Ruhepuls bleibt in diesem Zeitraum weitgehend stabil."
        case .vo2max:
            if delta > 0.5 { return "Deine VO2max steigt in diesem Zeitraum – deine Ausdauer verbessert sich." }
            if delta < -0.5 { return "Deine VO2max sinkt in diesem Zeitraum." }
            return "Deine VO2max bleibt in diesem Zeitraum weitgehend stabil."
        case .respiratoryRate:
            if abs(delta) < 1.0 { return "Deine Atemfrequenz im Schlaf bleibt in diesem Zeitraum weitgehend stabil." }
            return "Deine Atemfrequenz im Schlaf hat sich in diesem Zeitraum um \(format(abs(delta), decimals: 1)) Atemzüge/Min verändert."
        case .bloodOxygen:
            if delta < -1.0 { return "Deine Sauerstoffsättigung sinkt in diesem Zeitraum leicht." }
            if delta > 1.0 { return "Deine Sauerstoffsättigung steigt in diesem Zeitraum leicht." }
            return "Deine Sauerstoffsättigung bleibt in diesem Zeitraum weitgehend stabil."
        case .skinTemperature:
            if abs(delta) < 0.2 { return "Deine Hauttemperatur im Schlaf bleibt in diesem Zeitraum weitgehend stabil." }
            return "Deine Hauttemperatur im Schlaf hat sich in diesem Zeitraum um \(format(abs(delta), decimals: 1)) °C verändert – z.B. ein früher Hinweis auf beginnende Erkältung oder Zykluseffekte."
        }
    }

    private func weightNote(delta: Double) -> String {
        if abs(delta) < 0.3 { return "Dein Gewicht ist in diesem Zeitraum stabil geblieben." }
        return "Dein Gewicht hat sich in diesem Zeitraum um \(format(abs(delta), decimals: 1)) kg verändert."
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

    private func weightProgress(current: Double?) -> Double {
        guard let current, goalsStore.targetWeightKg > 0 else { return 0 }
        return Statistics.clamp(1 - abs(current - goalsStore.targetWeightKg) / max(goalsStore.targetWeightKg, 1), 0, 1)
    }

    private func sleepProgress(current: Double?) -> Double {
        guard let current, goalsStore.targetSleepHours > 0 else { return 0 }
        return Statistics.clamp(current / goalsStore.targetSleepHours, 0, 1)
    }

    private var workoutsProgress: Double {
        guard goalsStore.targetWeeklyWorkouts > 0 else { return 0 }
        return Statistics.clamp(Double(weeklyWorkoutsDone) / Double(goalsStore.targetWeeklyWorkouts), 0, 1)
    }

    var body: some View {
        let currentWeight = currentWeightKg
        let currentSleep = currentSleepHours

        VStack(alignment: .leading, spacing: 0) {
            Text("Ziele")
                .font(AppPalette.display(20, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.bottom, 16)

            VStack(spacing: 16) {
                Button {
                    withAnimation(.playful) {
                        isWeightExpanded.toggle()
                    }
                } label: {
                    GoalRow(
                        icon: "scalemass",
                        label: "Gewicht",
                        currentText: currentWeight.map { format($0, decimals: 1) } ?? "–",
                        targetValueText: format(goalsStore.targetWeightKg, decimals: 1),
                        unit: "kg",
                        progress: weightProgress(current: currentWeight),
                        color: AppPalette.fillSuccess,
                        showsChevron: true,
                        isExpanded: isWeightExpanded
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle())

                if isWeightExpanded {
                    weightDetail
                        .transition(.playfulExpand)
                }

                GoalRow(
                    icon: "moon.zzz",
                    label: "Schlaf",
                    currentText: currentSleep.map { format($0, decimals: 1) } ?? "–",
                    targetValueText: format(goalsStore.targetSleepHours, decimals: 1),
                    unit: "h",
                    progress: sleepProgress(current: currentSleep),
                    color: AppPalette.accentBlue
                )
                GoalRow(
                    icon: "figure.strengthtraining.traditional",
                    label: "Workouts / Woche",
                    currentText: "\(weeklyWorkoutsDone)",
                    targetValueText: "\(goalsStore.targetWeeklyWorkouts)",
                    unit: "",
                    progress: workoutsProgress,
                    color: AppPalette.purple
                )
            }
            .padding(.bottom, 18)

            DashedDivider()
                .padding(.bottom, 18)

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
                            Text("Vitalzeichen")
                                .font(AppPalette.display(17, weight: .bold))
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

            trendDetailBody(
                data: computed(for: metricKey.keyPath(), range: range),
                color: metricKey.color,
                decimals: metricKey.decimals,
                unit: metricKey.unit,
                higherIsBetter: metricKey.higherIsBetter,
                range: range,
                note: { delta in note(for: metricKey, delta: delta) }
            )
            }
        }
    }

    /// Gewichtsverlauf unter der Gewicht-Zielzeile – nutzt dieselbe `trendDetailBody`-Darstellung wie
    /// die Vitalzeichen-Metriken, nur fest auf `bodyWeightKg` statt eine wählbare Metrik.
    private var weightDetail: some View {
        trendDetailBody(
            data: computed(for: \.bodyWeightKg, range: range),
            color: AppPalette.fillSuccess,
            decimals: 1,
            unit: "KG",
            higherIsBetter: nil,
            range: range,
            note: weightNote(delta:)
        )
        .padding(.top, 4)
    }

    @ViewBuilder
    private func trendDetailBody(
        data: Computed?, color: Color, decimals: Int, unit: String, higherIsBetter: Bool?,
        range: TrendRange, note: (Double) -> String
    ) -> some View {
        if let data {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(format(data.current, decimals: decimals))
                            .font(AppPalette.display(32, weight: .medium))
                            .foregroundStyle(color)
                        Text(unit)
                            .font(AppPalette.body(10.5))
                            .tracking(0.3)
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text((data.delta > 0 ? "+" : data.delta < 0 ? "−" : "±") + format(abs(data.delta), decimals: decimals) + " " + unit.lowercased())
                            .font(AppPalette.body(14, weight: .medium))
                            .foregroundStyle(deltaColor(data.delta, higherIsBetter: higherIsBetter))
                        Text("GEGENÜBER START")
                            .font(AppPalette.body(10.5))
                            .tracking(0.3)
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                .padding(.bottom, 12)

                TrendChartView(points: data.points.map(\.value), color: color)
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
                    statTile(value: format(data.avg, decimals: decimals), label: "Ø SCHNITT")
                    statTile(value: format(data.min, decimals: decimals), label: "MINIMUM")
                    statTile(value: format(data.max, decimals: decimals), label: "MAXIMUM")
                }
                .padding(.top, 18)
                .padding(.top, 16)
                .overlay(alignment: .top) {
                    DashedDivider()
                }

                Text(note(data.delta))
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .padding(.top, 16)
            }
        } else {
            Text("Noch nicht genug Daten für diesen Zeitraum.")
                .font(AppPalette.body(13))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
        }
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

/// Eine reine Anzeige-Zeile für ein Ziel: Icon/Label, aktueller Wert vs. Ziel, Fortschrittsbalken.
/// Bearbeitet wird das Ziel selbst in den Einstellungen (`APIKeySettingsSheet`) – hier nur Lesen, mit
/// optionalem Chevron für die aufklappbare Gewichts-Zeile.
private struct GoalRow: View {
    let icon: String
    let label: String
    let currentText: String
    let targetValueText: String
    let unit: String
    let progress: Double
    let color: Color
    var showsChevron: Bool = false
    var isExpanded: Bool = false

    private var targetText: String {
        unit.isEmpty ? "/ \(targetValueText)" : "/ \(targetValueText) \(unit)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(AppPalette.body(13, weight: .semibold))
                    .foregroundStyle(color)
                Text(label)
                    .font(AppPalette.body(13, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text(currentText)
                    .font(AppPalette.body(14, weight: .semibold))
                    .foregroundStyle(color)
                Text(targetText)
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.textMuted)
                if showsChevron {
                    Image(systemName: "chevron.down")
                        .font(AppPalette.body(11, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
            }

            GoalProgressBar(fraction: progress, color: color)
        }
    }
}

private struct GoalProgressBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(AppPalette.fillControl)
            Capsule().fill(color)
                .scaleEffect(x: Statistics.clamp(fraction, 0, 1), y: 1, anchor: .leading)
        }
        .frame(height: 6)
    }
}

#Preview {
    TrendCard(recoveryHistory: [], sleepHistory: [], weeklyWorkoutsDone: 2, goalsStore: FitnessGoalsStore())
        .playfulCard()
        .padding()
        .background(AppPalette.bgApp)
}
