import SwiftUI

// MARK: - Gemeinsamer Zeitraum (je eigener @State in TrendCard/VitalzeichenCard, da getrennte Karten)

enum TrendRange: String, CaseIterable, Identifiable {
    case week, month
    var id: String { rawValue }
    var label: String { self == .week ? "7 T" : "4 W" }
    var longLabel: String { self == .week ? "Letzte 7 Tage" : "Letzte 4 Wochen" }
}

// MARK: - Gemeinsame Serien-/Chart-Hilfsfunktionen (genutzt vom Gewichtsverlauf in TrendCard UND VitalzeichenCard)

struct TrendComputed {
    let points: [(date: Date, value: Double)]
    let current: Double
    let delta: Double
    let avg: Double
    let min: Double
    let max: Double
}

private func trendSeries(recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> [(date: Date, value: Double)] {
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

private func trendComputed(recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> TrendComputed? {
    let points = trendSeries(recoveryHistory: recoveryHistory, keyPath: keyPath, range: range)
    guard points.count >= 2 else { return nil }
    let values = points.map(\.value)
    return TrendComputed(
        points: points,
        current: values.last!,
        delta: values.last! - values.first!,
        avg: Statistics.mean(values),
        min: values.min()!,
        max: values.max()!
    )
}

private func trendFormat(_ value: Double, decimals: Int) -> String {
    String(format: "%.\(decimals)f", value)
}

private func trendDeltaColor(_ delta: Double, higherIsBetter: Bool?) -> Color {
    guard abs(delta) > 0.001, let higherIsBetter else { return AppPalette.textMuted }
    let isImproving = higherIsBetter ? delta > 0 : delta < 0
    return isImproving ? AppPalette.fillSuccess : AppPalette.gold
}

private func trendAxisLabel(for date: Date, range: TrendRange) -> String {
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

/// Gemeinsamer Aufbau (Kennzahl+Delta, Chart, Achsenbeschriftung, Ø/Min/Max, Hinweistext) für den
/// Gewichtsverlauf in `TrendCard` und die Vitalzeichen-Metriken in `VitalzeichenCard`.
@ViewBuilder
private func trendDetailBody(
    data: TrendComputed?, color: Color, decimals: Int, unit: String, higherIsBetter: Bool?,
    range: TrendRange, note: (Double) -> String
) -> some View {
    if let data {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(trendFormat(data.current, decimals: decimals))
                        .font(AppPalette.display(32, weight: .medium))
                        .foregroundStyle(color)
                    Text(unit)
                        .font(AppPalette.body(10.5))
                        .tracking(0.3)
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text((data.delta > 0 ? "+" : data.delta < 0 ? "−" : "±") + trendFormat(abs(data.delta), decimals: decimals) + " " + unit.lowercased())
                        .font(AppPalette.body(14, weight: .medium))
                        .foregroundStyle(trendDeltaColor(data.delta, higherIsBetter: higherIsBetter))
                    Text("GEGENÜBER START")
                        .font(AppPalette.body(10.5))
                        .tracking(0.3)
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(.bottom, 12)

            TrendChartView(points: data.points, color: color, decimals: decimals, unit: unit)
                .frame(height: 110)

            HStack {
                ForEach(Array(data.points.enumerated()), id: \.offset) { _, point in
                    Text(trendAxisLabel(for: point.date, range: range))
                        .font(AppPalette.body(10.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 8)

            HStack {
                trendStatTile(value: trendFormat(data.avg, decimals: decimals), label: "Ø SCHNITT")
                trendStatTile(value: trendFormat(data.min, decimals: decimals), label: "MINIMUM")
                trendStatTile(value: trendFormat(data.max, decimals: decimals), label: "MAXIMUM")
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
private func trendStatTile(value: String, label: String) -> some View {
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

// MARK: - TrendCard ("Ziele"-Karte: Gewicht/Schritte/Kalorien)

/// Eigenständige Karte für die drei Fitness-Ziele (Gewicht/Schritte/Kalorien, siehe `FitnessGoalsStore`/
/// `NutritionGoalStore`) – 1:1 im dunklen Karten-Look einer vom Nutzer bereitgestellten Referenzvorlage
/// umgesetzt (siehe `GoalCardPalette.swift`), bewusst unabhängig vom sonstigen `AppPalette.theme`. Rein
/// lesend mit Fortschrittsanzeige – die Zielwerte selbst bleiben in den Einstellungen editierbar
/// (`APIKeySettingsSheet`), ebenso wie Schlaf-/Workout-Ziel, die HIER bewusst keine eigene Zeile mehr
/// haben (nur noch in den Einstellungen sichtbar). Tippen auf eine Zeile öffnet die zugehörige
/// Vollbild-Detailansicht (`GoalDetailView`).
struct TrendCard: View {
    let recoveryHistory: [RecoveryMetrics]
    let strainHistory: [StrainMetrics]
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    /// Schreibt ein manuell eingetragenes Gewicht nach Apple Health (siehe
    /// `HealthKitManager.saveBodyWeight`/`DashboardViewModel.saveWeight`) und lädt danach neu. Wird nur
    /// in der Vollbild-Detailansicht (`GoalDetailView`) benutzt, nicht direkt hier.
    let onSaveWeight: (Double) async -> Void

    @State private var activeDetail: GoalCardPalette.Accent?

    private var currentWeightKg: Double? {
        recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
    }

    private var todaySteps: Double? { strainHistory.last?.steps }
    private var todayCalories: Double? { strainHistory.last?.dietaryEnergyConsumed }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ziele")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                Text("HEUTE")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(GoalCardPalette.textMuted)
            }

            VStack(spacing: 22) {
                GoalRow(
                    accent: .weight,
                    currentText: currentWeightKg.map { trendFormat($0, decimals: 1) } ?? "–",
                    targetText: "/ \(trendFormat(goalsStore.targetWeightKg, decimals: 1)) kg",
                    progress: weightGoalProgress(current: currentWeightKg, target: goalsStore.targetWeightKg)
                )
                .contentShape(Rectangle())
                .onTapGesture { activeDetail = .weight }

                GoalRow(
                    accent: .steps,
                    currentText: todaySteps.map { "\(Int($0.rounded()))" } ?? "–",
                    targetText: "/ \(goalsStore.targetSteps)",
                    progress: ratioGoalProgress(current: todaySteps, target: Double(goalsStore.targetSteps))
                )
                .contentShape(Rectangle())
                .onTapGesture { activeDetail = .steps }

                GoalRow(
                    accent: .calories,
                    currentText: todayCalories.map { "\(Int($0.rounded()))" } ?? "–",
                    targetText: "/ \(Int(nutritionGoalStore.calorieGoal)) kcal",
                    progress: ratioGoalProgress(current: todayCalories, target: nutritionGoalStore.calorieGoal)
                )
                .contentShape(Rectangle())
                .onTapGesture { activeDetail = .calories }
            }
        }
        .goalGlassCard()
        .fullScreenCover(item: $activeDetail) { accent in
            GoalDetailView(
                accent: accent,
                recoveryHistory: recoveryHistory,
                strainHistory: strainHistory,
                goalsStore: goalsStore,
                nutritionGoalStore: nutritionGoalStore,
                onSaveWeight: onSaveWeight
            )
        }
    }
}

// MARK: - VitalzeichenCard (eigenständige Karte)

/// Eigenständige Karte für den Verlauf von Ruheherzfrequenz, VO2max, Atemfrequenz, Sauerstoffsättigung
/// oder Hauttemperatur über die letzten 7 Tage oder 4 Wochen (4-Wochen-Ansicht mittelt je
/// 7-Tage-Block). Nutzt die ohnehin schon geladenen 30 Tage `RecoveryMetrics`-Historie – "6 Monate"
/// wurde bewusst weggelassen, siehe Erklärung im Gespräch.
struct VitalzeichenCard: View {
    let recoveryHistory: [RecoveryMetrics]

    /// Eigener 3-Wege-Umschalter statt des geteilten `TrendRange` (das bleibt week/month-only für
    /// `TrendCard`s Gewichtsverlauf) – "Heute" hat ein komplett anderes Layout (Kachel-Grid statt
    /// Metrik-Picker+Chart) und startet als Grundzustand.
    enum ViewMode: String, CaseIterable, Identifiable {
        case today, week, month
        var id: String { rawValue }
        var label: String {
            switch self {
            case .today: return "Heute"
            case .week: return "7 T"
            case .month: return "4 W"
            }
        }
        var range: TrendRange? {
            switch self {
            case .today: return nil
            case .week: return .week
            case .month: return .month
            }
        }
    }

    @State private var mode: ViewMode = .today
    @State private var metricKey: TrendMetricKey = .rhr

    /// Reihenfolge im "Heute"-Kachel-Grid (2 Spalten) – bewusst anders sortiert als `allCases`
    /// (VO2max steht hier bewusst zuletzt, siehe Referenz-Screenshot).
    static let gridOrder: [TrendMetricKey] = [.rhr, .hrv, .respiratoryRate, .bloodOxygen, .skinTemperature, .vo2max]

    enum TrendMetricKey: String, CaseIterable, Identifiable {
        case rhr, hrv, vo2max, respiratoryRate, bloodOxygen, skinTemperature
        var id: String { rawValue }
        var label: String {
            switch self {
            case .rhr: return "Ruhepuls"
            case .hrv: return "HRV"
            case .vo2max: return "VO2max"
            case .respiratoryRate: return "Atemfrequenz"
            case .bloodOxygen: return "Sauerstoff"
            case .skinTemperature: return "Hauttemperatur"
            }
        }
        var unit: String {
            switch self {
            case .rhr: return "BPM"
            case .hrv: return "MS"
            case .vo2max: return "ML/KG/MIN"
            case .respiratoryRate: return "ATEMZÜGE/MIN"
            case .bloodOxygen: return "% SPO2"
            case .skinTemperature: return "°C"
            }
        }
        /// Kompakte Einheit fürs "Heute"-Kachel-Grid (klein, klein geschrieben neben der Zahl) – anders
        /// formatiert als `unit` oben (das ist für die große Chart-Detailansicht gedacht).
        var tileUnit: String {
            switch self {
            case .rhr: return "bpm"
            case .hrv: return "ms"
            case .vo2max: return "ml/kg/min"
            case .respiratoryRate: return "/min"
            case .bloodOxygen: return "%"
            case .skinTemperature: return "°C"
            }
        }
        var color: Color {
            switch self {
            case .rhr: return AppPalette.accentBlue
            case .hrv: return AppPalette.yellow
            case .vo2max: return AppPalette.purple
            case .respiratoryRate: return AppPalette.gold
            case .bloodOxygen: return AppPalette.fillSuccess
            case .skinTemperature: return AppPalette.accentCoral
            }
        }
        var decimals: Int {
            switch self {
            case .rhr, .bloodOxygen, .hrv: return 0
            case .vo2max, .respiratoryRate, .skinTemperature: return 1
            }
        }
        /// Für die Delta-Einfärbung: bei Ruhepuls ist "niedriger" besser, bei HRV/VO2max/Sauerstoff
        /// "höher"; Atemfrequenz und Hauttemperatur sind nicht per se "gut" oder "schlecht" – hier
        /// zählt eher die Abweichung von der eigenen Baseline als die Richtung.
        var higherIsBetter: Bool? {
            switch self {
            case .rhr: return false
            case .hrv, .vo2max, .bloodOxygen: return true
            case .respiratoryRate, .skinTemperature: return nil
            }
        }

        func keyPath() -> KeyPath<RecoveryMetrics, Double?> {
            switch self {
            case .rhr: return \.restingHeartRate
            case .hrv: return \.heartRateVariability
            case .vo2max: return \.vo2Max
            case .respiratoryRate: return \.respiratoryRate
            case .bloodOxygen: return \.bloodOxygen
            case .skinTemperature: return \.skinTemperature
            }
        }
    }

    private func note(for key: TrendMetricKey, delta: Double) -> String {
        switch key {
        case .rhr:
            if delta < -1.0 { return "Dein Ruhepuls sinkt in diesem Zeitraum – ein Zeichen guter Erholung." }
            if delta > 1.0 { return "Dein Ruhepuls steigt in diesem Zeitraum. Einzelne Ausschläge folgen oft auf harte Tage." }
            return "Dein Ruhepuls bleibt in diesem Zeitraum weitgehend stabil."
        case .hrv:
            if delta > 3.0 { return "Deine Herzfrequenzvariabilität steigt in diesem Zeitraum – ein gutes Zeichen für deine Erholung." }
            if delta < -3.0 { return "Deine Herzfrequenzvariabilität sinkt in diesem Zeitraum. Das deutet oft auf Stress oder unzureichende Erholung hin." }
            return "Deine Herzfrequenzvariabilität bleibt in diesem Zeitraum weitgehend stabil."
        case .vo2max:
            if delta > 0.5 { return "Deine VO2max steigt in diesem Zeitraum – deine Ausdauer verbessert sich." }
            if delta < -0.5 { return "Deine VO2max sinkt in diesem Zeitraum." }
            return "Deine VO2max bleibt in diesem Zeitraum weitgehend stabil."
        case .respiratoryRate:
            if abs(delta) < 1.0 { return "Deine Atemfrequenz im Schlaf bleibt in diesem Zeitraum weitgehend stabil." }
            return "Deine Atemfrequenz im Schlaf hat sich in diesem Zeitraum um \(trendFormat(abs(delta), decimals: 1)) Atemzüge/Min verändert."
        case .bloodOxygen:
            if delta < -1.0 { return "Deine Sauerstoffsättigung sinkt in diesem Zeitraum leicht." }
            if delta > 1.0 { return "Deine Sauerstoffsättigung steigt in diesem Zeitraum leicht." }
            return "Deine Sauerstoffsättigung bleibt in diesem Zeitraum weitgehend stabil."
        case .skinTemperature:
            if abs(delta) < 0.2 { return "Deine Hauttemperatur im Schlaf bleibt in diesem Zeitraum weitgehend stabil." }
            return "Deine Hauttemperatur im Schlaf hat sich in diesem Zeitraum um \(trendFormat(abs(delta), decimals: 1)) °C verändert – z.B. ein früher Hinweis auf beginnende Erkältung oder Zykluseffekte."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Immer ausgeklappt (kein Ein-/Ausklapp-Mechanismus mehr) – daher hier bewusst kein Button,
            // nur noch statischer Titel.
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode == .today ? "Heute vs. gestern" : (mode.range?.longLabel ?? ""))
                        .font(AppPalette.body(13))
                        .foregroundStyle(AppPalette.textMuted)
                        .textCase(mode == .today ? .uppercase : nil)
                        .tracking(mode == .today ? 0.3 : 0)
                    Text("Vitalzeichen")
                        .font(AppPalette.display(20, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(ViewMode.allCases) { m in
                        Button {
                            mode = m
                        } label: {
                            Text(m.label)
                                .font(AppPalette.body(11.5, weight: .medium))
                                .foregroundStyle(m == mode ? AppPalette.textPrimary : AppPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(m == mode ? AppPalette.fillControl : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(AppPalette.surfaceAlt, in: Capsule())
            }
            .padding(.bottom, 14)

            if let range = mode.range {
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
                    data: trendComputed(recoveryHistory: recoveryHistory, keyPath: metricKey.keyPath(), range: range),
                    color: metricKey.color,
                    decimals: metricKey.decimals,
                    unit: metricKey.unit,
                    higherIsBetter: metricKey.higherIsBetter,
                    range: range,
                    note: { delta in note(for: metricKey, delta: delta) }
                )
            } else {
                let today = recoveryHistory.last
                let yesterday = recoveryHistory.dropLast().last
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(Self.gridOrder) { key in
                        VitalTileView(
                            key: key,
                            today: today?[keyPath: key.keyPath()],
                            yesterday: yesterday?[keyPath: key.keyPath()]
                        )
                    }
                }
            }
        }
        .playfulCard()
    }
}

/// Eine Kachel im "Heute"-Grid der `VitalzeichenCard`: großer aktueller Wert + Delta zu gestern mit
/// Pfeil-Icon. Anders als die Chart-Detailansicht (siehe `trendDeltaColor`) wird hier NICHT nach
/// "gut"/"schlecht" eingefärbt, sondern schlicht nach "verändert" (grün) vs. "unverändert" (grau) – 1:1
/// nach dem Referenz-Screenshot.
private struct VitalTileView: View {
    let key: VitalzeichenCard.TrendMetricKey
    let today: Double?
    let yesterday: Double?

    private var delta: Double? {
        guard let today, let yesterday else { return nil }
        return today - yesterday
    }

    /// Rundungs-Schwelle abhängig von der Nachkommastellen-Genauigkeit der jeweiligen Metrik, damit z.B.
    /// eine Abweichung von 0.04°C (Hauttemperatur, 1 Dezimalstelle) noch als "unverändert" gilt.
    private var isUnchanged: Bool {
        guard let delta else { return true }
        let threshold = 0.5 / pow(10, Double(key.decimals))
        return abs(delta) < threshold
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(key.label)
                .font(AppPalette.body(10.5, weight: .semibold))
                .tracking(0.3)
                .textCase(.uppercase)
                .foregroundStyle(AppPalette.textMuted)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(today.map { trendFormat($0, decimals: key.decimals) } ?? "–")
                    .font(AppPalette.display(28, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(key.tileUnit)
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textMuted)
            }

            if isUnchanged {
                Text("— unverändert")
                    .font(AppPalette.body(12.5, weight: .medium))
                    .foregroundStyle(AppPalette.textMuted)
            } else if let delta {
                HStack(spacing: 4) {
                    Image(systemName: delta > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: 9))
                    Text("\(trendFormat(abs(delta), decimals: key.decimals)) seit gestern")
                }
                .font(AppPalette.body(12.5, weight: .medium))
                .foregroundStyle(AppPalette.fillSuccess)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
    }
}

/// Linien-Chart mit Fläche, gestrichelter Durchschnittslinie und Punkt-Marker. Per Drag/Tap "scrubbar":
/// while man mit dem Finger über den Chart streicht, springt der Marker auf den nächstgelegenen Tag und
/// eine Tooltip-Kachel zeigt Wochentag + Wert; beim Loslassen springt alles zurück auf den Endwert-Marker.
/// `.simultaneousGesture` statt `.gesture`, damit das vertikale Scrollen der umgebenden Karte weiter
/// funktioniert, auch wenn eine Berührung auf dem Chart beginnt.
private struct TrendChartView: View {
    let points: [(date: Date, value: Double)]
    let color: Color
    let decimals: Int
    let unit: String

    @State private var hoverIndex: Int?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private var values: [Double] { points.map(\.value) }

    private var bounds: (lo: Double, hi: Double) {
        let minV = values.min() ?? 0
        let maxV = values.max() ?? 1
        let span = maxV - minV == 0 ? 1 : maxV - minV
        let padding = span * 0.18
        return (minV - padding, maxV + padding)
    }

    private func chartPoint(_ index: Int, size: CGSize) -> CGPoint {
        let (lo, hi) = bounds
        let x = size.width * CGFloat(index) / CGFloat(max(values.count - 1, 1))
        let denominator = hi - lo == 0 ? 1 : hi - lo
        let y = size.height * (1 - CGFloat((values[index] - lo) / denominator))
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    guard values.count >= 2 else { return }
                    let avg = values.reduce(0, +) / Double(values.count)
                    let (lo, hi) = bounds
                    let denominator = hi - lo == 0 ? 1 : hi - lo
                    let avgY = canvasSize.height * (1 - CGFloat((avg - lo) / denominator))

                    var avgLine = Path()
                    avgLine.move(to: CGPoint(x: 0, y: avgY))
                    avgLine.addLine(to: CGPoint(x: canvasSize.width, y: avgY))
                    context.stroke(avgLine, with: .color(AppPalette.borderAccent), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                    var linePath = Path()
                    var areaPath = Path()
                    areaPath.move(to: CGPoint(x: 0, y: canvasSize.height))
                    for i in 0..<values.count {
                        let p = chartPoint(i, size: canvasSize)
                        if i == 0 { linePath.move(to: p) } else { linePath.addLine(to: p) }
                        areaPath.addLine(to: p)
                    }
                    areaPath.addLine(to: CGPoint(x: canvasSize.width, y: canvasSize.height))
                    areaPath.closeSubpath()

                    context.fill(areaPath, with: .color(color.opacity(0.13)))
                    context.stroke(linePath, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    // Größerer Kreis in Hintergrundfarbe zuerst, kleinerer Punkt in der Metrikfarbe darüber –
                    // ergibt einen sauberen umrandeten Marker (Reihenfolge in Canvas bestimmt, was oben liegt).
                    if let hoverIndex, values.indices.contains(hoverIndex) {
                        let hp = chartPoint(hoverIndex, size: canvasSize)
                        var guideLine = Path()
                        guideLine.move(to: CGPoint(x: hp.x, y: 0))
                        guideLine.addLine(to: CGPoint(x: hp.x, y: canvasSize.height))
                        context.stroke(guideLine, with: .color(AppPalette.textMuted.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 6, y: hp.y - 6, width: 12, height: 12)), with: .color(AppPalette.surface))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 5, y: hp.y - 5, width: 10, height: 10)), with: .color(color))
                    } else {
                        let last = chartPoint(values.count - 1, size: canvasSize)
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(AppPalette.surface))
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(color))
                    }
                }

                if let hoverIndex, points.indices.contains(hoverIndex) {
                    tooltip(for: hoverIndex, size: size)
                }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard values.count >= 2, size.width > 0 else { return }
                        let fraction = Statistics.clamp(Double(drag.location.x / size.width), 0, 1)
                        let index = Int((fraction * Double(values.count - 1)).rounded())
                        if hoverIndex != index {
                            hoverIndex = index
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.playfulQuick) {
                            hoverIndex = nil
                        }
                    }
            )
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let point = points[index]
        let anchor = chartPoint(index, size: size)
        let valueText = trendFormat(point.value, decimals: decimals) + (unit.isEmpty ? "" : " " + unit.lowercased())

        VStack(alignment: .leading, spacing: 1) {
            Text(Self.dayFormatter.string(from: point.date))
                .font(AppPalette.body(9.5, weight: .semibold))
                .foregroundStyle(AppPalette.textMuted)
            Text(valueText)
                .font(AppPalette.body(12, weight: .bold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchor.x, 34), max(size.width - 34, 34)), y: max(anchor.y - 24, 16))
        .allowsHitTesting(false)
    }
}

/// Eine Zeile in der "Ziele"-Karte: farbiges Icon-Badge, Label, aktueller Wert vs. Ziel, Verlaufsbalken.
/// Bearbeitet wird das Ziel selbst in den Einstellungen (`APIKeySettingsSheet`) – Tippen auf die Zeile
/// öffnet stattdessen die zugehörige Vollbild-Detailansicht (`GoalDetailView`), daher der immer
/// sichtbare Pfeil rechts.
private struct GoalRow: View {
    let accent: GoalCardPalette.Accent
    let currentText: String
    let targetText: String
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(accent.tint)
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(accent.tintBorder, lineWidth: 1))
                    Image(systemName: accent.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent.bright)
                }
                .frame(width: 32, height: 32)

                Text(accent.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                Spacer()

                Text(currentText)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(accent.bright)
                Text(targetText)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(GoalCardPalette.textFaint)
            }

            AccentProgressBar(fraction: progress, accent: accent)
        }
    }
}

// MARK: - GoalDetailView (Vollbild-Detailansicht für Gewicht/Schritte/Kalorien)

/// Vollbild-Detailansicht (bewusst `.fullScreenCover`, kein `.sheet` – der Nutzer wollte explizit ein
/// eigenes "Fenster" statt eines Ausklapp-Bereichs auf der Startseite), 1:1 im dunklen Karten-Look der
/// Referenzvorlage (siehe `GoalCardPalette.swift`). Bei Gewicht: Wochen-/Monatsverlauf plus direkte
/// Eintragemöglichkeit. Bei Schritten/Kalorien: Wochenübersicht als Balkendiagramm
/// (`WeeklyBarChartView`) gegen das jeweilige Tagesziel – hier interessiert der Tagesvergleich mehr als
/// ein reiner Verlauf. `.fullScreenCover` bietet anders als `.sheet` keinen Wisch-zum-Schließen-
/// Mechanismus, daher der explizite Zurück-Button im Header.
struct GoalDetailView: View {
    let accent: GoalCardPalette.Accent
    let recoveryHistory: [RecoveryMetrics]
    let strainHistory: [StrainMetrics]
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    let onSaveWeight: (Double) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var range: TrendRange = .month
    @State private var showingWeightEntry = false
    @State private var weightInputText = ""
    @State private var isSavingWeight = false

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter
    }()

    private var currentWeightKg: Double? {
        recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
    }

    private var weeklySteps: [(date: Date, value: Double)] {
        strainHistory.suffix(7).map { ($0.date, $0.steps ?? 0) }
    }

    private var weeklyCalories: [(date: Date, value: Double)] {
        strainHistory.suffix(7).map { ($0.date, $0.dietaryEnergyConsumed ?? 0) }
    }

    var body: some View {
        ZStack {
            GoalCardPalette.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    switch accent {
                    case .weight:
                        weightSummaryCard
                        weightChartCard
                    case .steps:
                        weeklySummaryCard(
                            points: weeklySteps, goal: Double(goalsStore.targetSteps), decimals: 0, unit: "",
                            subtitle: stepsSubtitle
                        )
                        weeklyChartCard(points: weeklySteps, goal: Double(goalsStore.targetSteps), decimals: 0, unit: "", note: stepsNote)
                    case .calories:
                        weeklySummaryCard(
                            points: weeklyCalories, goal: nutritionGoalStore.calorieGoal, decimals: 0, unit: "kcal",
                            subtitle: caloriesSubtitle
                        )
                        weeklyChartCard(points: weeklyCalories, goal: nutritionGoalStore.calorieGoal, decimals: 0, unit: "kcal", note: caloriesNote)
                    }
                }
                .padding(20)
                .padding(.bottom, 30)
            }
        }
        .alert("Gewicht eintragen", isPresented: $showingWeightEntry) {
            TextField("z.B. 72,5", text: $weightInputText)
                .keyboardType(.decimalPad)
            Button("Speichern") { saveWeightInput() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wird zusätzlich in Apple Health gespeichert.")
        }
    }

    private var header: some View {
        ZStack {
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: Date()).uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(GoalCardPalette.textMuted)
                Text(accent.title)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
            }
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(GoalCardPalette.textPrimary)
                }
                .buttonStyle(PlayfulPressStyle())
                Spacer()
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    // MARK: Gewicht

    private var weightSummaryCard: some View {
        let monthComputed = trendComputed(recoveryHistory: recoveryHistory, keyPath: \.bodyWeightKg, range: .month)
        let target = goalsStore.targetWeightKg
        let start = monthComputed?.points.first?.value ?? currentWeightKg ?? target
        let remaining = abs((currentWeightKg ?? target) - target)
        let progress = weightGoalProgress(current: currentWeightKg, target: target)

        return VStack(alignment: .leading, spacing: 16) {
            Text("AKTUELL")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .tracking(0.7)
                .foregroundStyle(GoalCardPalette.textMuted)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(currentWeightKg.map { trendFormat($0, decimals: 1) } ?? "–")
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .foregroundStyle(GoalCardPalette.textPrimary)
                        Text("kg")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(GoalCardPalette.textMuted)
                    }
                    if let monthComputed, abs(monthComputed.delta) > 0.05 {
                        Text("\(monthComputed.delta > 0 ? "+" : "−")\(trendFormat(abs(monthComputed.delta), decimals: 1)) kg im letzten Monat")
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(accent.bright)
                    }
                }
                Spacer()
                AccentRingView(progress: progress, accent: accent, diameter: 78, lineWidth: 9)
                    .overlay {
                        VStack(spacing: 0) {
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                            Text("ZUM ZIEL")
                                .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                                .tracking(0.4)
                                .foregroundStyle(GoalCardPalette.textMuted)
                        }
                    }
            }

            HStack(spacing: 10) {
                GoalStatTile(label: "START", value: trendFormat(start, decimals: 1) + " kg")
                GoalStatTile(label: "ZIEL", value: trendFormat(target, decimals: 1) + " kg", valueColor: accent.bright)
                GoalStatTile(label: "NOCH", value: trendFormat(remaining, decimals: 1) + " kg")
            }

            Button {
                weightInputText = currentWeightKg.map { trendFormat($0, decimals: 1) } ?? ""
                showingWeightEntry = true
            } label: {
                HStack(spacing: 6) {
                    if isSavingWeight {
                        ProgressView().tint(GoalCardPalette.background)
                    } else {
                        Image(systemName: "plus")
                    }
                    Text(isSavingWeight ? "Speichert…" : "Gewicht eintragen")
                }
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(GoalCardPalette.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(accent.buttonGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(isSavingWeight)
        }
        .goalGlassCard()
    }

    private var weightChartCard: some View {
        let computed = trendComputed(recoveryHistory: recoveryHistory, keyPath: \.bodyWeightKg, range: range)

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Verlauf")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(TrendRange.allCases) { r in
                        Button { range = r } label: {
                            Text(r.label)
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(r == range ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(r == range ? Color.white.opacity(0.1) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.05), in: Capsule())
            }

            if let computed {
                GoalWeightChartView(points: computed.points, goal: goalsStore.targetWeightKg, accent: accent)
                    .frame(height: 130)

                HStack {
                    ForEach(Array(computed.points.enumerated()), id: \.offset) { _, point in
                        Text(trendAxisLabel(for: point.date, range: range))
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(GoalCardPalette.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }

                HStack(spacing: 10) {
                    GoalStatTile(
                        label: "VERÄNDERUNG",
                        value: (computed.delta > 0 ? "+" : computed.delta < 0 ? "−" : "±") + trendFormat(abs(computed.delta), decimals: 1) + " kg",
                        valueColor: accent.bright
                    )
                    GoalStatTile(label: "Ø SCHNITT", value: trendFormat(computed.avg, decimals: 1) + " kg")
                    GoalStatTile(label: "TIEFSTWERT", value: trendFormat(computed.min, decimals: 1) + " kg")
                }

                Text(abs(computed.delta) < 0.3
                    ? "Dein Gewicht ist in diesem Zeitraum stabil geblieben."
                    : "Dein Gewicht hat sich in diesem Zeitraum um \(trendFormat(abs(computed.delta), decimals: 1)) kg verändert.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .lineSpacing(3)
            } else {
                Text("Noch nicht genug Daten für diesen Zeitraum.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
            }
        }
        .goalGlassCard()
    }

    // MARK: Schritte / Kalorien (Wochenübersicht)

    private var stepsNote: String {
        guard let today = weeklySteps.last?.value else { return "" }
        let remaining = max(0, Double(goalsStore.targetSteps) - today)
        return remaining > 0
            ? "Dir fehlen noch \(Int(remaining.rounded())) Schritte bis zum Tagesziel."
            : "Tagesziel erreicht – weiter so!"
    }

    private var caloriesNote: String {
        guard let today = weeklyCalories.last?.value else { return "" }
        let remaining = nutritionGoalStore.calorieGoal - today
        return remaining > 0
            ? "Noch \(Int(remaining.rounded())) kcal bis zum Tagesziel."
            : "Tagesziel erreicht."
    }

    /// "von 10.000 Schritten" – Ziel als Bezugsgröße, analog zur Referenzvorlage.
    private var stepsSubtitle: String { "von \(goalsStore.targetSteps) Schritten" }
    /// "Noch 945 kcal bis zum Ziel" statt "von X kcal" – bei Kalorien interessiert der Rest bis zum Ziel
    /// mehr als der reine Zielwert (1:1 wie in der Referenzvorlage).
    private var caloriesSubtitle: String {
        let remaining = nutritionGoalStore.calorieGoal - (weeklyCalories.last?.value ?? 0)
        return remaining > 0
            ? "Noch \(Int(remaining.rounded())) kcal bis zum Ziel"
            : "Tagesziel erreicht"
    }

    @ViewBuilder
    private func weeklySummaryCard(points: [(date: Date, value: Double)], goal: Double?, decimals: Int, unit: String, subtitle: String) -> some View {
        let today = points.last?.value ?? 0
        let progress = ratioGoalProgress(current: today, target: goal ?? 0)

        VStack(alignment: .leading, spacing: 16) {
            Text(accent == .calories ? "AUFGENOMMEN" : "HEUTE")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .tracking(0.7)
                .foregroundStyle(GoalCardPalette.textMuted)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(trendFormat(today, decimals: decimals))
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .foregroundStyle(GoalCardPalette.textPrimary)
                        if !unit.isEmpty {
                            Text(unit)
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(GoalCardPalette.textMuted)
                        }
                    }
                    if goal != nil {
                        Text(subtitle)
                            .font(.system(size: 12.5, design: .rounded))
                            .foregroundStyle(GoalCardPalette.textMuted)
                    }
                }
                Spacer()
                if goal != nil {
                    AccentRingView(progress: progress, accent: accent, diameter: 78, lineWidth: 9)
                        .overlay {
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                        }
                }
            }
        }
        .goalGlassCard()
    }

    @ViewBuilder
    private func weeklyChartCard(points: [(date: Date, value: Double)], goal: Double?, decimals: Int, unit: String, note: String) -> some View {
        let values = points.map(\.value)
        let avg = values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
        let total = values.reduce(0, +)
        let best = values.max() ?? 0
        let suffix = unit.isEmpty ? "" : " " + unit

        VStack(alignment: .leading, spacing: 16) {
            Text("Letzte 7 Tage")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(GoalCardPalette.textPrimary)

            WeeklyBarChartView(points: points, goal: goal, accent: accent, decimals: decimals)
                .frame(height: 150)

            HStack(spacing: 10) {
                GoalStatTile(label: "Ø PRO TAG", value: trendFormat(avg, decimals: decimals) + suffix)
                GoalStatTile(label: "GESAMT (7 T)", value: trendFormat(total, decimals: decimals) + suffix)
                GoalStatTile(label: "BESTER TAG", value: trendFormat(best, decimals: decimals) + suffix)
            }

            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .lineSpacing(3)
            }
        }
        .goalGlassCard()
    }

    /// Grobe Plausibilitätsprüfung (20-300 kg) statt eines Fehlers erst beim HealthKit-Schreibversuch –
    /// Tippfehler wie "725" statt "72,5" landen so nicht als Ausreißer im Gewichtsverlauf/in Health.
    private func saveWeightInput() {
        let normalized = weightInputText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(normalized), value >= 20, value <= 300 else { return }
        isSavingWeight = true
        Task {
            await onSaveWeight(value)
            isSavingWeight = false
        }
    }
}

/// Einfacher Flächen-/Linien-Chart für den Gewichtsverlauf in `GoalDetailView` mit gestrichelter
/// Ziellinie. Bewusst unabhängig von `TrendChartView` (die ist an `AppPalette.theme` gekoppelt und wird
/// weiterhin von `VitalzeichenCard` genutzt) – diese Detailansicht behält immer denselben dunklen Look.
private struct GoalWeightChartView: View {
    let points: [(date: Date, value: Double)]
    let goal: Double
    let accent: GoalCardPalette.Accent

    private var values: [Double] { points.map(\.value) }

    private var bounds: (lo: Double, hi: Double) {
        let allValues = values + [goal]
        let minV = allValues.min() ?? 0
        let maxV = allValues.max() ?? 1
        let span = maxV - minV == 0 ? 1 : maxV - minV
        let padding = span * 0.18
        return (minV - padding, maxV + padding)
    }

    private func point(_ index: Int, size: CGSize) -> CGPoint {
        let (lo, hi) = bounds
        let x = size.width * CGFloat(index) / CGFloat(max(values.count - 1, 1))
        let denom = hi - lo == 0 ? 1 : hi - lo
        let y = size.height * (1 - CGFloat((values[index] - lo) / denom))
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, canvasSize in
                guard values.count >= 2 else { return }
                let (lo, hi) = bounds
                let denom = hi - lo == 0 ? 1 : hi - lo
                let goalY = canvasSize.height * (1 - CGFloat((goal - lo) / denom))

                var goalLine = Path()
                goalLine.move(to: CGPoint(x: 0, y: goalY))
                goalLine.addLine(to: CGPoint(x: canvasSize.width, y: goalY))
                context.stroke(goalLine, with: .color(GoalCardPalette.textFaint), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                var linePath = Path()
                var areaPath = Path()
                areaPath.move(to: CGPoint(x: 0, y: canvasSize.height))
                for i in 0..<values.count {
                    let p = point(i, size: canvasSize)
                    if i == 0 { linePath.move(to: p) } else { linePath.addLine(to: p) }
                    areaPath.addLine(to: p)
                }
                areaPath.addLine(to: CGPoint(x: canvasSize.width, y: canvasSize.height))
                areaPath.closeSubpath()

                context.fill(areaPath, with: .color(accent.bright.opacity(0.16)))
                context.stroke(linePath, with: .color(accent.bright), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                let last = point(values.count - 1, size: canvasSize)
                context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(GoalCardPalette.background))
                context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(accent.bright))
            }
        }
    }
}

/// Balkendiagramm für die Wochenübersicht (Schritte/Kalorien) in `GoalDetailView`: ein Balken pro Tag,
/// gestrichelte Ziellinie. Bewusst kein Linien-Chart wie beim Gewicht – Tageswerte gegen ein festes
/// Tagesziel lassen sich als Balken intuitiver vergleichen als als Linie.
private struct WeeklyBarChartView: View {
    let points: [(date: Date, value: Double)]
    let goal: Double?
    let accent: GoalCardPalette.Accent
    let decimals: Int

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private var maxValue: Double {
        max(points.map(\.value).max() ?? 0, goal ?? 0, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                // 18pt oben für die kleinen Wert-Labels über den Balken reserviert, damit die
                // gestrichelte Ziellinie sich exakt auf die tatsächliche Balkenhöhe bezieht (die Balken
                // selbst sind unten an der ganzen Canvas ausgerichtet, nicht an diesem Teilbereich).
                let barAreaHeight = max(proxy.size.height - 18, 1)
                ZStack(alignment: .bottom) {
                    if let goal, goal > 0 {
                        let y = proxy.size.height - barAreaHeight * CGFloat(goal / maxValue)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                        }
                        .stroke(GoalCardPalette.textFaint, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                            let fraction = maxValue > 0 ? point.value / maxValue : 0
                            VStack(spacing: 4) {
                                Text(point.value > 0 ? trendFormat(point.value, decimals: decimals) : "")
                                    .font(.system(size: 9, weight: .medium, design: .rounded))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .fixedSize()
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(index == points.count - 1 ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(accent.bright.opacity(0.35)))
                                    .frame(height: max(barAreaHeight * CGFloat(fraction), point.value > 0 ? 3 : 0))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    Text(Self.dayFormatter.string(from: point.date))
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(GoalCardPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

#Preview("Ziele") {
    ZStack {
        GoalCardPalette.background.ignoresSafeArea()
        TrendCard(
            recoveryHistory: [], strainHistory: [],
            goalsStore: FitnessGoalsStore(), nutritionGoalStore: NutritionGoalStore(),
            onSaveWeight: { _ in }
        )
        .padding()
    }
}

#Preview("Vitalzeichen") {
    VitalzeichenCard(recoveryHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
