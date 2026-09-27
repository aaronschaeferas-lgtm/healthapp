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
    /// Für Körperzusammensetzung/Grundumsatz in der Gewichts-/Kalorien-Detailansicht (siehe
    /// `GoalDetailView`) – nur dort gebraucht, hier nur durchgereicht.
    let userProfile: UserProfile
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
                userProfile: userProfile,
                goalsStore: goalsStore,
                nutritionGoalStore: nutritionGoalStore,
                onSaveWeight: onSaveWeight
            )
        }
    }
}

// MARK: - VitalzeichenCard (eigenständige Karte)

/// Zwei eigenständige Karten (1:1 nach Referenzvorlage): oben ein Kachel-Grid mit dem aktuellen Wert
/// jeder Vitalkennzahl plus Einordnung gegen den persönlichen Normalbereich (Mittelwert ± 1
/// Standardabweichung der letzten 30 Tage vor heute, siehe `Statistics`) statt eines simplen
/// Gestern-Vergleichs; darunter eine separate "Verlauf"-Karte mit Zeitraum- (7 Tage/4 Wochen/6 Monate)
/// und Metrik-Auswahl. Nur HRV/Ruhepuls/Gewicht haben in der Vorlage einen Verlaufs-Chart – die übrigen
/// Kacheln (Atemfrequenz/SpO₂/Hauttemperatur/VO₂max) bleiben reine Statusanzeigen ohne Drill-down.
/// Tippen auf die Ruhepuls- oder HRV-Kachel wählt dieselbe Metrik unten in der Verlauf-Karte an.
struct VitalzeichenCard: View {
    let recoveryHistory: [RecoveryMetrics]

    @State private var verlaufRange: VerlaufRange = .week
    @State private var verlaufMetric: VerlaufMetric = .hrv

    /// Reihenfolge im Kachel-Grid (2 Spalten) – 1:1 nach Referenz-Screenshot.
    static let gridOrder: [TrendMetricKey] = [.rhr, .hrv, .respiratoryRate, .bloodOxygen, .skinTemperature, .vo2max]

    enum TrendMetricKey: String, CaseIterable, Identifiable {
        case rhr, hrv, vo2max, respiratoryRate, bloodOxygen, skinTemperature
        var id: String { rawValue }
        var label: String {
            switch self {
            case .rhr: return "Ruhepuls"
            case .hrv: return "HRV"
            case .vo2max: return "VO₂max"
            case .respiratoryRate: return "Atemfrequenz"
            case .bloodOxygen: return "SpO₂"
            case .skinTemperature: return "Hauttemp."
            }
        }
        /// Kompakte Einheit neben der großen Zahl in der Kachel.
        var unit: String {
            switch self {
            case .rhr: return "bpm"
            case .hrv: return "ms"
            case .vo2max: return "ml/kg/min"
            case .respiratoryRate: return "br/min"
            case .bloodOxygen: return "%"
            case .skinTemperature: return "°C"
            }
        }
        var decimals: Int {
            switch self {
            case .rhr, .bloodOxygen, .hrv: return 0
            case .vo2max, .respiratoryRate, .skinTemperature: return 1
            }
        }
        /// Plausibler physiologischer Wertebereich für die Positionsanzeige (Band + Punkt) der Kachel –
        /// bewusst kein exakter klinischer Grenzwert, sondern ein realistischer Rahmen, in dem sich
        /// Wearable-Messwerte üblicherweise bewegen (analog zur Achsen-Skalierung in der Referenzvorlage).
        var axisRange: ClosedRange<Double> {
            switch self {
            case .rhr: return 40...100
            case .hrv: return 20...160
            case .vo2max: return 20...65
            case .respiratoryRate: return 8...22
            case .bloodOxygen: return 90...100
            case .skinTemperature: return 30...38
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

    /// Zeitraum-Auswahl für die "Verlauf"-Karte – eigenständig statt des geteilten `TrendRange` (das
    /// bleibt week/month-only für den Gewichtsverlauf in `GoalDetailView`), da hier zusätzlich
    /// "6 Monate" gebraucht wird.
    enum VerlaufRange: String, CaseIterable, Identifiable {
        case week, month, sixMonths
        var id: String { rawValue }
        var label: String {
            switch self {
            case .week: return "7 T"
            case .month: return "4 W"
            case .sixMonths: return "6 M"
            }
        }
        var longLabel: String {
            switch self {
            case .week: return "Letzte 7 Tage"
            case .month: return "Letzte 4 Wochen"
            case .sixMonths: return "Letzte 6 Monate"
            }
        }
    }

    /// Die drei Metriken, für die es in der Referenzvorlage einen Verlaufs-Chart gibt.
    enum VerlaufMetric: String, CaseIterable, Identifiable {
        case hrv, rhr, weight
        var id: String { rawValue }
        var label: String {
            switch self {
            case .hrv: return "HRV"
            case .rhr: return "Ruhepuls"
            case .weight: return "Gewicht"
            }
        }
        var unit: String {
            switch self {
            case .hrv: return "MS"
            case .rhr: return "BPM"
            case .weight: return "KG"
            }
        }
        var decimals: Int { self == .weight ? 1 : 0 }
        var color: Color {
            switch self {
            case .hrv: return AppPalette.purple
            case .rhr: return AppPalette.accentBlue
            case .weight: return AppPalette.fillSuccess
            }
        }
        var higherIsBetter: Bool? {
            switch self {
            case .hrv: return true
            case .rhr: return false
            case .weight: return nil
            }
        }
        func keyPath() -> KeyPath<RecoveryMetrics, Double?> {
            switch self {
            case .hrv: return \.heartRateVariability
            case .rhr: return \.restingHeartRate
            case .weight: return \.bodyWeightKg
            }
        }
        func note(delta: Double) -> String {
            switch self {
            case .hrv:
                if delta > 3.0 { return "Deine Herzfrequenzvariabilität steigt in diesem Zeitraum – ein gutes Zeichen für deine Erholung." }
                if delta < -3.0 { return "Deine Herzfrequenzvariabilität sinkt in diesem Zeitraum. Das deutet oft auf Stress oder unzureichende Erholung hin." }
                return "Deine Herzfrequenzvariabilität bleibt in diesem Zeitraum weitgehend stabil."
            case .rhr:
                if delta < -1.0 { return "Dein Ruhepuls sinkt in diesem Zeitraum – ein Zeichen guter Erholung." }
                if delta > 1.0 { return "Dein Ruhepuls steigt in diesem Zeitraum. Einzelne Ausschläge folgen oft auf harte Tage." }
                return "Dein Ruhepuls bleibt in diesem Zeitraum weitgehend stabil."
            case .weight:
                if abs(delta) < 0.3 { return "Dein Gewicht bleibt in diesem Zeitraum weitgehend stabil." }
                return "Dein Gewicht hat sich in diesem Zeitraum um \(trendFormat(abs(delta), decimals: 1)) kg verändert."
            }
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            tileGridCard
            verlaufCard
        }
    }

    private var tileGridCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("LETZTE NACHT · PERSÖNLICHER NORMALBEREICH")
                    .font(AppPalette.body(10.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(AppPalette.textMuted)
                Text("Vitalzeichen")
                    .font(AppPalette.display(18, weight: .heavy))
                    .foregroundStyle(AppPalette.textPrimary)
            }

            let today = recoveryHistory.last
            let baselineHistory = Array(recoveryHistory.dropLast().suffix(30))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach(Self.gridOrder) { key in
                    VitalTileView(
                        key: key,
                        today: today?[keyPath: key.keyPath()],
                        baselineValues: baselineHistory.compactMap { $0[keyPath: key.keyPath()] }
                    )
                    .onTapGesture {
                        switch key {
                        case .rhr: verlaufMetric = .rhr
                        case .hrv: verlaufMetric = .hrv
                        default: break
                        }
                    }
                }
            }
        }
        .playfulCard()
    }

    private var verlaufCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verlaufRange.longLabel.uppercased())
                        .font(AppPalette.body(10.5, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(AppPalette.textMuted)
                    Text("Verlauf")
                        .font(AppPalette.display(18, weight: .heavy))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer()
                HStack(spacing: 4) {
                    ForEach(VerlaufRange.allCases) { r in
                        Button {
                            verlaufRange = r
                        } label: {
                            Text(r.label)
                                .font(AppPalette.body(10.5, weight: .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(r == verlaufRange ? Color.white.opacity(0.18) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(AppPalette.fillControl, in: Capsule())
            }
            .padding(.bottom, 14)

            HStack(spacing: 6) {
                ForEach(VerlaufMetric.allCases) { metric in
                    Button {
                        verlaufMetric = metric
                    } label: {
                        Text(metric.label)
                            .font(AppPalette.body(11.5, weight: .bold))
                            .foregroundStyle(metric == verlaufMetric ? AppPalette.textPrimary : Color(hex: "#9A9AA8"))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(metric == verlaufMetric ? metric.color.opacity(0.165) : Color.white.opacity(0.05), in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
            .padding(.bottom, 16)

            verlaufDetailBody(
                data: verlaufComputed(recoveryHistory: recoveryHistory, keyPath: verlaufMetric.keyPath(), range: verlaufRange),
                color: verlaufMetric.color,
                decimals: verlaufMetric.decimals,
                unit: verlaufMetric.unit,
                higherIsBetter: verlaufMetric.higherIsBetter,
                range: verlaufRange,
                note: { delta in verlaufMetric.note(delta: delta) }
            )
        }
        .playfulCard()
    }
}

/// Eine Kachel im Vitalzeichen-Grid: Label, großer aktueller Wert, Status gegen den persönlichen
/// Normalbereich (✓ Typisch/↑ Über Normal/↓ Unter Normal) sowie eine vertikale Positionsanzeige (Band =
/// persönlicher Normalbereich, Punkt = heutiger Wert) – 1:1 nach dem Referenz-Screenshot. Bewusst keine
/// Gut/Schlecht-Einfärbung nach Richtung (anders als `trendDeltaColor` in der Verlauf-Karte): die Vorlage
/// färbt hier rein nach "innerhalb/außerhalb des eigenen Normalbereichs".
private struct VitalTileView: View {
    let key: VitalzeichenCard.TrendMetricKey
    let today: Double?
    /// Werte der letzten 30 Tage VOR heute (siehe `VitalzeichenCard.tileGridCard`) für den persönlichen
    /// Normalbereich – mindestens 5 Werte nötig, sonst bleibt der Status leer statt einen unsicheren
    /// Bereich aus zu wenigen Datenpunkten zu zeigen.
    let baselineValues: [Double]

    private enum Status {
        case typical, high, low

        var label: String {
            switch self {
            case .typical: return "Typisch"
            case .high: return "Über Normal"
            case .low: return "Unter Normal"
            }
        }
        var icon: String {
            switch self {
            case .typical: return "checkmark"
            case .high: return "arrow.up"
            case .low: return "arrow.down"
            }
        }
        var color: Color {
            switch self {
            case .typical: return AppPalette.fillSuccess
            case .high: return AppPalette.accentBlue
            case .low: return AppPalette.accentCoral
            }
        }
    }

    private var baselineMean: Double? { baselineValues.count >= 5 ? Statistics.mean(baselineValues) : nil }
    private var baselineStdDev: Double? { baselineValues.count >= 5 ? Statistics.standardDeviation(baselineValues) : nil }

    private var band: ClosedRange<Double>? {
        guard let mean = baselineMean, let stdDev = baselineStdDev, stdDev > 0 else { return nil }
        return (mean - stdDev)...(mean + stdDev)
    }

    private var status: Status? {
        guard let today, let band else { return nil }
        if today > band.upperBound { return .high }
        if today < band.lowerBound { return .low }
        return .typical
    }

    /// Position auf der vertikalen Achse (0 = oben/höchster Wert, 1 = unten/niedrigster Wert).
    private func position(_ value: Double) -> Double {
        let range = key.axisRange
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0.5 }
        let fraction = (value - range.lowerBound) / span
        return 1 - Statistics.clamp(fraction, 0, 1)
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                Text(key.label)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(today.map { trendFormat($0, decimals: key.decimals) } ?? "–")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(key.unit)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(AppPalette.textMuted)
                }

                if let status {
                    HStack(spacing: 5) {
                        Image(systemName: status.icon)
                            .font(.system(size: 10, weight: .heavy))
                        Text(status.label)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(status.color)
                } else {
                    Text("Noch keine Daten")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            GeometryReader { proxy in
                ZStack(alignment: .top) {
                    Capsule().fill(Color.white.opacity(0.07))
                    if let band {
                        Capsule()
                            .fill(AppPalette.fillSuccess.opacity(0.32))
                            .frame(height: max(proxy.size.height * abs(position(band.lowerBound) - position(band.upperBound)), 4))
                            .offset(y: proxy.size.height * min(position(band.lowerBound), position(band.upperBound)))
                    }
                    if let today {
                        Circle()
                            .strokeBorder(status?.color ?? AppPalette.textMuted, lineWidth: 3.5)
                            .background(Circle().fill(AppPalette.bgApp))
                            .frame(width: 16, height: 16)
                            .shadow(color: (status?.color ?? .clear).opacity(0.7), radius: 5)
                            .offset(y: proxy.size.height * position(today) - 8)
                    }
                }
            }
            .frame(maxHeight: .infinity)
            .frame(width: 14)
        }
        .padding(14)
        .frame(minHeight: 96, alignment: .leading)
        .background(AppPalette.fillControl, in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Verlauf-Hilfsfunktionen (nur für VitalzeichenCard – eigenständig von den `trend*`-Funktionen
// oben, da diese zusätzlich "6 Monate" unterstützen müssen, was TrendCard/GoalDetailView nicht brauchen)

private func verlaufSeries(
    recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: VitalzeichenCard.VerlaufRange
) -> [(date: Date, value: Double)] {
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
    case .sixMonths:
        let recent = Array(recoveryHistory.suffix(182))
        let calendar = Calendar.current
        var valuesByMonth: [DateComponents: [Double]] = [:]
        var order: [DateComponents] = []
        for entry in recent {
            guard let value = entry[keyPath: keyPath] else { continue }
            let comps = calendar.dateComponents([.year, .month], from: entry.date)
            if valuesByMonth[comps] == nil { order.append(comps) }
            valuesByMonth[comps, default: []].append(value)
        }
        return order.compactMap { comps -> (Date, Double)? in
            guard let values = valuesByMonth[comps], let date = calendar.date(from: comps) else { return nil }
            return (date, Statistics.mean(values))
        }
    }
}

private func verlaufComputed(
    recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: VitalzeichenCard.VerlaufRange
) -> TrendComputed? {
    let points = verlaufSeries(recoveryHistory: recoveryHistory, keyPath: keyPath, range: range)
    guard points.count >= 2 else { return nil }
    let values = points.map(\.value)
    return TrendComputed(
        points: points, current: values.last!, delta: values.last! - values.first!,
        avg: Statistics.mean(values), min: values.min()!, max: values.max()!
    )
}

private func verlaufAxisLabel(for date: Date, range: VitalzeichenCard.VerlaufRange) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "de_DE")
    switch range {
    case .week:
        formatter.dateFormat = "EE"
        return formatter.string(from: date)
    case .month:
        let week = Calendar.current.component(.weekOfYear, from: date)
        return "KW \(week)"
    case .sixMonths:
        formatter.dateFormat = "MMM"
        return formatter.string(from: date)
    }
}

/// Aufbau der "Verlauf"-Karte (Kennzahl+Delta, Chart, Achsenbeschriftung, Ø/Min/Max, Hinweistext) –
/// eigenständig von `trendDetailBody` (leicht andere Texte/Größen, 1:1 nach Referenzvorlage: "SEIT
/// START" statt "GEGENÜBER START", "MIN"/"MAX" statt "MINIMUM"/"MAXIMUM", kein Trennstrich vor der
/// Ø/Min/Max-Zeile, kein Einheiten-Suffix unter der großen Zahl).
@ViewBuilder
private func verlaufDetailBody(
    data: TrendComputed?, color: Color, decimals: Int, unit: String, higherIsBetter: Bool?,
    range: VitalzeichenCard.VerlaufRange, note: (Double) -> String
) -> some View {
    if let data {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom) {
                Text(trendFormat(data.current, decimals: decimals))
                    .font(AppPalette.display(36, weight: .heavy))
                    .foregroundStyle(color)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text((data.delta > 0 ? "+" : data.delta < 0 ? "−" : "±") + trendFormat(abs(data.delta), decimals: decimals) + " " + unit.lowercased())
                        .font(AppPalette.body(13, weight: .bold))
                        .foregroundStyle(trendDeltaColor(data.delta, higherIsBetter: higherIsBetter))
                    Text("SEIT START")
                        .font(AppPalette.body(9.5, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(.bottom, 12)

            TrendChartView(points: data.points, color: color, decimals: decimals, unit: unit)
                .frame(height: 110)

            HStack {
                ForEach(Array(data.points.enumerated()), id: \.offset) { _, point in
                    Text(verlaufAxisLabel(for: point.date, range: range))
                        .font(AppPalette.body(10.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 8)

            HStack {
                trendStatTile(value: trendFormat(data.avg, decimals: decimals), label: "Ø SCHNITT")
                trendStatTile(value: trendFormat(data.min, decimals: decimals), label: "MIN")
                trendStatTile(value: trendFormat(data.max, decimals: decimals), label: "MAX")
            }
            .padding(.top, 18)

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
    let userProfile: UserProfile
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    let onSaveWeight: (Double) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var range: TrendRange = .month
    @State private var showingWeightEntry = false
    @State private var weightInputText = ""
    @State private var isSavingWeight = false

    /// Nur einmal pro Öffnen der Detailansicht abgefragte HealthKit-Werte (siehe
    /// `HealthKitManager.fetchBodyFatPercentage`/`.fetchLeanBodyMass`/`.fetchExerciseMinutes`/
    /// `.fetchFlightsClimbed`/`.fetchHourlySteps`/`.fetchMacros`) – bewusst nicht Teil des täglichen
    /// 30-Tage-Verlaufs in `DashboardViewModel`, da sie nur hier gebraucht werden.
    @State private var activityMode: ActivityMode = .week
    @State private var hourlySteps: [(hour: Int, steps: Double)] = []
    @State private var exerciseMinutes: Double?
    @State private var flightsClimbed: Double?
    @State private var bodyFatPercent: Double?
    @State private var leanBodyMassKg: Double?
    @State private var macros: (protein: Double?, carbs: Double?, fat: Double?) = (nil, nil, nil)

    enum ActivityMode: String, CaseIterable, Identifiable {
        case day = "Tag", week = "Woche", month = "Monat"
        var id: String { rawValue }
    }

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

    /// Vier wochenweise aufsummierte Schritt-Werte aus den letzten 28 Tagen (für den "Monat"-Modus der
    /// "Aktivität"-Karte) – bewusst aus `strainHistory` berechnet statt einer eigenen HealthKit-Abfrage,
    /// da die letzten 30 Tage dort schon vorliegen.
    private var monthlyStepBuckets: [(date: Date, value: Double)] {
        let recent = Array(strainHistory.suffix(28))
        guard !recent.isEmpty else { return [] }
        var buckets: [(date: Date, value: Double)] = []
        var index = 0
        while index < recent.count {
            let chunk = recent[index..<min(index + 7, recent.count)]
            guard let firstDate = chunk.first?.date else { break }
            buckets.append((firstDate, chunk.reduce(0) { $0 + ($1.steps ?? 0) }))
            index += 7
        }
        return buckets
    }

    /// Anzahl aufeinanderfolgender Tage (rückwärts vom letzten erfassten Tag) mit erreichtem Schritteziel.
    private var currentStreak: Int {
        var streak = 0
        for day in strainHistory.reversed() {
            guard let steps = day.steps, steps >= Double(goalsStore.targetSteps) else { break }
            streak += 1
        }
        return streak
    }

    private var bmi: Double? {
        guard let weight = currentWeightKg, let heightCm = userProfile.heightCm, heightCm > 0 else { return nil }
        let heightM = heightCm / 100
        return weight / (heightM * heightM)
    }

    /// Alle Gewichtsmessungen (neueste zuerst) aus `recoveryHistory` für die "Messungen"-Liste.
    private var measurements: [(date: Date, weight: Double)] {
        recoveryHistory
            .compactMap { entry in entry.bodyWeightKg.map { (entry.date, $0) } }
            .sorted { $0.date > $1.date }
    }

    private var macroTargets: (protein: Double, carbs: Double, fat: Double) {
        let calories = nutritionGoalStore.calorieGoal
        return (calories * 0.30 / 4, calories * 0.40 / 4, calories * 0.30 / 9)
    }

    private static let weekLabelFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d.M."
        return formatter
    }()

    private static let measurementDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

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
                        targetWeightCard
                        bodyCompositionCard
                        measurementsCard
                    case .steps:
                        weeklySummaryCard(
                            points: weeklySteps, goal: Double(goalsStore.targetSteps), decimals: 0, unit: "",
                            subtitle: stepsSubtitle
                        )
                        activityCard
                        streakCard
                        stepsStatTileRow
                    case .calories:
                        weeklySummaryCard(
                            points: weeklyCalories, goal: nutritionGoalStore.calorieGoal, decimals: 0, unit: "kcal",
                            subtitle: caloriesSubtitle
                        )
                        weeklyChartCard(points: weeklyCalories, goal: nutritionGoalStore.calorieGoal, decimals: 0, unit: "kcal", note: caloriesNote)
                        energyBalanceCard
                        macrosCard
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
        .task(id: accent) {
            await loadOnDemandData()
        }
    }

    /// Lädt die für den jeweiligen Bereich benötigten Zusatzwerte aus Apple Health nach, sobald diese
    /// Detailansicht geöffnet wird (siehe die `@State`-Felder oben) – sequenziell statt über eine
    /// `TaskGroup`, da `HealthKitManager` nicht `Sendable` ist und diese lokalen Abfragen ohnehin schnell
    /// genug sind.
    private func loadOnDemandData() async {
        let manager = HealthKitManager.shared
        let todayStart = Calendar.current.startOfDay(for: Date())
        switch accent {
        case .weight:
            let start = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? .distantPast
            bodyFatPercent = (try? await manager.fetchBodyFatPercentage(from: start, to: Date())) ?? nil
            leanBodyMassKg = (try? await manager.fetchLeanBodyMass(from: start, to: Date())) ?? nil
        case .steps:
            hourlySteps = (try? await manager.fetchHourlySteps(for: Date())) ?? []
            exerciseMinutes = (try? await manager.fetchExerciseMinutes(from: todayStart, to: Date())) ?? nil
            flightsClimbed = (try? await manager.fetchFlightsClimbed(from: todayStart, to: Date())) ?? nil
        case .calories:
            macros = (try? await manager.fetchMacros(from: todayStart, to: Date())) ?? (nil, nil, nil)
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

    /// Editierbares Zielgewicht direkt in der Detailansicht (dieselbe Auf/Ab-Logik wie
    /// `APIKeySettingsSheet.GoalStepperRow`, hier bewusst separat statt einer geteilten Komponente, da nur
    /// ein einzelnes Feld benötigt wird).
    private var targetWeightCard: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(accent.tint)
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(accent.tintBorder, lineWidth: 1))
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent.bright)
            }
            .frame(width: 32, height: 32)

            Text("Zielgewicht")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(GoalCardPalette.textPrimary)

            Spacer()

            Button { goalsStore.adjustTargetWeight(by: -0.5) } label: { stepperIcon("minus") }
                .buttonStyle(PlayfulPressStyle())
            Text(trendFormat(goalsStore.targetWeightKg, decimals: 1) + " kg")
                .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                .foregroundStyle(GoalCardPalette.textPrimary)
                .frame(minWidth: 66)
                .multilineTextAlignment(.center)
            Button { goalsStore.adjustTargetWeight(by: 0.5) } label: { stepperIcon("plus") }
                .buttonStyle(PlayfulPressStyle())
        }
        .goalGlassCard()
    }

    private func stepperIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(GoalCardPalette.textPrimary)
            .frame(width: 26, height: 26)
            .background(Color.white.opacity(0.08), in: Circle())
    }

    /// Körperfett/Muskelmasse (`HealthKitManager.fetchBodyFatPercentage`/`.fetchLeanBodyMass`) und BMI
    /// (aus Gewicht + `userProfile.heightCm`) – blendet sich komplett aus, solange keiner der drei Werte
    /// vorliegt, statt drei leere Kacheln zu zeigen.
    @ViewBuilder
    private var bodyCompositionCard: some View {
        if bodyFatPercent != nil || leanBodyMassKg != nil || bmi != nil {
            VStack(alignment: .leading, spacing: 16) {
                Text("Körperzusammensetzung")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                HStack(spacing: 10) {
                    GoalStatTile(label: "KÖRPERFETT", value: bodyFatPercent.map { trendFormat($0, decimals: 1) + " %" } ?? "–")
                    GoalStatTile(label: "MUSKELMASSE", value: leanBodyMassKg.map { trendFormat($0, decimals: 1) + " kg" } ?? "–")
                    GoalStatTile(label: "BMI", value: bmi.map { trendFormat($0, decimals: 1) } ?? "–")
                }
            }
            .goalGlassCard()
        }
    }

    /// Reverse-chronologische Liste aller Gewichtsmessungen mit Differenz zur jeweils vorherigen
    /// Messung – bewusst ohne Farbwertung (grün/rot), da Zunahme je nach individuellem Ziel gut oder
    /// schlecht sein kann.
    @ViewBuilder
    private var measurementsCard: some View {
        if !measurements.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("Messungen")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                VStack(spacing: 0) {
                    ForEach(Array(measurements.prefix(10).enumerated()), id: \.offset) { index, entry in
                        let previous: Double? = index + 1 < measurements.count ? measurements[index + 1].weight : nil
                        let delta = previous.map { entry.weight - $0 }

                        HStack {
                            Text(Self.measurementDateFormatter.string(from: entry.date))
                                .font(.system(size: 13.5, design: .rounded))
                                .foregroundStyle(GoalCardPalette.textMuted)
                            Spacer()
                            Text(trendFormat(entry.weight, decimals: 1) + " kg")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                            if let delta, abs(delta) > 0.05 {
                                Text("\(delta > 0 ? "+" : "−")\(trendFormat(abs(delta), decimals: 1))")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .frame(minWidth: 44, alignment: .trailing)
                            }
                        }
                        .padding(.vertical, 9)

                        if index < min(measurements.count, 10) - 1 {
                            DashedDivider()
                        }
                    }
                }
            }
            .goalGlassCard()
        }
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

    // MARK: Schritte (Aktivität/Serie/Statistik-Kacheln)

    /// "Aktivität"-Karte mit Tag/Woche/Monat-Umschalter: Tag zeigt Schritte pro Stunde
    /// (`HealthKitManager.fetchHourlySteps`), Woche/Monat dieselbe `WeeklyBarChartView` wie die
    /// Kalorien-Wochenübersicht, nur mit wochenweise aufsummierten Werten im Monats-Modus.
    @ViewBuilder
    private var activityCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Aktivität")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(ActivityMode.allCases) { mode in
                        Button { activityMode = mode } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(mode == activityMode ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(mode == activityMode ? Color.white.opacity(0.1) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.05), in: Capsule())
            }

            switch activityMode {
            case .day:
                if hourlySteps.contains(where: { $0.steps > 0 }) {
                    HourlyStepsChartView(points: hourlySteps, accent: accent)
                        .frame(height: 130)
                } else {
                    Text("Noch keine stündlichen Schrittdaten für heute.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(GoalCardPalette.textMuted)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                }
            case .week:
                WeeklyBarChartView(points: weeklySteps, goal: Double(goalsStore.targetSteps), accent: accent, decimals: 0)
                    .frame(height: 150)
            case .month:
                if monthlyStepBuckets.isEmpty {
                    Text("Noch nicht genug Daten für diesen Zeitraum.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(GoalCardPalette.textMuted)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                } else {
                    WeeklyBarChartView(
                        points: monthlyStepBuckets, goal: Double(goalsStore.targetSteps) * 7, accent: accent, decimals: 0,
                        labelFormatter: { Self.weekLabelFormatter.string(from: $0) }
                    )
                    .frame(height: 150)
                }
            }
        }
        .goalGlassCard()
    }

    /// Anzahl aufeinanderfolgender Tage mit erreichtem Schritteziel (siehe `currentStreak`).
    private var streakCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(accent.tint)
                Image(systemName: "flame.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent.bright)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(currentStreak == 1 ? "1 Tag in Folge" : "\(currentStreak) Tage in Folge")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Text("Tagesziel von \(goalsStore.targetSteps) Schritten erreicht")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
            }
            Spacer()
        }
        .goalGlassCard()
    }

    /// Distanz/Aktiv-Minuten/Etagen/Kalorien des Tages – Distanz und Kalorien liegen bereits im täglichen
    /// Verlauf (`StrainMetrics`), Aktiv-Minuten und Etagen sind auf Abruf geladene HealthKit-Werte.
    private var stepsStatTileRow: some View {
        let distanceKm = (strainHistory.last?.totalDistance ?? 0) / 1000
        let kcal = strainHistory.last?.activeEnergyBurned ?? 0

        return HStack(spacing: 10) {
            GoalStatTile(label: "DISTANZ", value: trendFormat(distanceKm, decimals: 1) + " km")
            GoalStatTile(label: "AKTIV", value: exerciseMinutes.map { "\(Int($0.rounded())) min" } ?? "–")
            GoalStatTile(label: "ETAGEN", value: flightsClimbed.map { "\(Int($0.rounded()))" } ?? "–")
            GoalStatTile(label: "KCAL", value: "\(Int(kcal.rounded()))")
        }
    }

    // MARK: Kalorien (Energiebilanz/Makros/Mahlzeiten)

    /// Grundumsatz (`EnergyBalanceCalculator`) + Aktivkalorien vs. Aufnahme – blendet sich aus, solange
    /// Körpergröße oder Geburtsdatum in Apple Health fehlen (siehe `UserProfile.heightCm`/`.age`).
    @ViewBuilder
    private var energyBalanceCard: some View {
        if let weight = currentWeightKg, let heightCm = userProfile.heightCm, let age = userProfile.age {
            let bmr = EnergyBalanceCalculator.basalMetabolicRate(weightKg: weight, heightCm: heightCm, age: age, biologicalSex: userProfile.biologicalSex)
            let activeEnergy = strainHistory.last?.activeEnergyBurned ?? 0
            let verbrauch = bmr + activeEnergy
            let aufnahme = weeklyCalories.last?.value ?? 0
            let balance = aufnahme - verbrauch

            VStack(alignment: .leading, spacing: 16) {
                Text("Energiebilanz")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                HStack(spacing: 10) {
                    GoalStatTile(label: "GRUNDUMSATZ", value: "\(Int(bmr.rounded())) kcal")
                    GoalStatTile(label: "VERBRAUCH", value: "\(Int(verbrauch.rounded())) kcal")
                    GoalStatTile(label: "AUFNAHME", value: "\(Int(aufnahme.rounded())) kcal")
                }

                Text(balance > 0
                    ? "Überschuss von \(Int(balance.rounded())) kcal heute."
                    : "Defizit von \(Int(abs(balance).rounded())) kcal heute.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .lineSpacing(3)
            }
            .goalGlassCard()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Energiebilanz")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Text("Für die Energiebilanz fehlen Angaben in Apple Health (Körpergröße und/oder Geburtsdatum).")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .lineSpacing(3)
            }
            .goalGlassCard()
        }
    }

    /// Protein/Kohlenhydrate/Fett des Tages (`HealthKitManager.fetchMacros`) gegen Zielwerte aus einem
    /// 30/40/30-kcal-Split des Kalorienziels.
    private var macrosCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Makros")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(GoalCardPalette.textPrimary)

            VStack(spacing: 14) {
                macroRow(label: "Protein", current: macros.protein, target: macroTargets.protein, color: AppPalette.fillSuccess)
                macroRow(label: "Kohlenhydrate", current: macros.carbs, target: macroTargets.carbs, color: AppPalette.accentBlue)
                macroRow(label: "Fett", current: macros.fat, target: macroTargets.fat, color: AppPalette.accentCoral)
            }
        }
        .goalGlassCard()
    }

    private func macroRow(label: String, current: Double?, target: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 13.5, weight: .medium, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                Text("\(Int((current ?? 0).rounded()))g / \(Int(target.rounded()))g")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundStyle(GoalCardPalette.textMuted)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(GoalCardPalette.track)
                    Capsule()
                        .fill(color)
                        .frame(width: proxy.size.width * Statistics.clamp((current ?? 0) / max(target, 1), 0, 1))
                }
            }
            .frame(height: 6)
        }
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

    /// Per Finger-Drag ausgewählter Punkt (siehe `TrendChartView`, dieselbe Interaktion, hier aber
    /// bewusst eigenständig implementiert statt geteilt, da `TrendChartView` an `AppPalette.theme`
    /// gekoppelt bleibt).
    @State private var hoverIndex: Int?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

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
            let size = proxy.size

            ZStack(alignment: .topLeading) {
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

                    // Größerer Kreis in Hintergrundfarbe zuerst, kleinerer Punkt in der Akzentfarbe darüber
                    // (siehe `TrendChartView`) – beim Ziehen an der aktuell berührten Stelle, sonst am
                    // letzten (aktuellsten) Punkt.
                    if let hoverIndex, values.indices.contains(hoverIndex) {
                        let hp = point(hoverIndex, size: canvasSize)
                        var guideLine = Path()
                        guideLine.move(to: CGPoint(x: hp.x, y: 0))
                        guideLine.addLine(to: CGPoint(x: hp.x, y: canvasSize.height))
                        context.stroke(guideLine, with: .color(GoalCardPalette.textFaint.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 6, y: hp.y - 6, width: 12, height: 12)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 5, y: hp.y - 5, width: 10, height: 10)), with: .color(accent.bright))
                    } else {
                        let last = point(values.count - 1, size: canvasSize)
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(accent.bright))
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
        let entry = points[index]
        let anchor = point(index, size: size)

        VStack(alignment: .leading, spacing: 1) {
            Text(Self.dateFormatter.string(from: entry.date))
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(trendFormat(entry.value, decimals: 1) + " kg")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(accent.bright)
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

/// Balkendiagramm für die Wochenübersicht (Schritte/Kalorien) in `GoalDetailView`: ein Balken pro Tag,
/// gestrichelte Ziellinie. Bewusst kein Linien-Chart wie beim Gewicht – Tageswerte gegen ein festes
/// Tagesziel lassen sich als Balken intuitiver vergleichen als als Linie.
private struct WeeklyBarChartView: View {
    let points: [(date: Date, value: Double)]
    let goal: Double?
    let accent: GoalCardPalette.Accent
    let decimals: Int
    /// Ersetzt das Standard-Wochentagskürzel unter den Balken, z.B. für den "Monat"-Modus der
    /// "Aktivität"-Karte (dort steht das Startdatum jeder Wochen-Kachel statt eines Wochentags).
    var labelFormatter: ((Date) -> String)? = nil

    /// Per Finger-Drag ausgewählter Balken (analog `GoalWeightChartView`/`TrendChartView`) – ohne
    /// Berührung ist standardmäßig der letzte (aktuellste) Balken hervorgehoben.
    @State private var hoverIndex: Int?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let tooltipDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private var maxValue: Double {
        max(points.map(\.value).max() ?? 0, goal ?? 0, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let size = proxy.size
                // 18pt oben für die kleinen Wert-Labels über den Balken reserviert, damit die
                // gestrichelte Ziellinie sich exakt auf die tatsächliche Balkenhöhe bezieht (die Balken
                // selbst sind unten an der ganzen Canvas ausgerichtet, nicht an diesem Teilbereich).
                let barAreaHeight = max(size.height - 18, 1)
                ZStack(alignment: .bottom) {
                    if let goal, goal > 0 {
                        let y = size.height - barAreaHeight * CGFloat(goal / maxValue)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        .stroke(GoalCardPalette.textFaint, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                            let fraction = maxValue > 0 ? point.value / maxValue : 0
                            let isHighlighted = hoverIndex.map { $0 == index } ?? (index == points.count - 1)
                            VStack(spacing: 4) {
                                Text(point.value > 0 ? trendFormat(point.value, decimals: decimals) : "")
                                    .font(.system(size: 9, weight: .medium, design: .rounded))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .fixedSize()
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isHighlighted ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(accent.bright.opacity(0.35)))
                                    .frame(height: max(barAreaHeight * CGFloat(fraction), point.value > 0 ? 3 : 0))
                            }
                            .frame(maxWidth: .infinity)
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
                            guard !points.isEmpty, size.width > 0 else { return }
                            let fraction = Statistics.clamp(Double(drag.location.x / size.width), 0, 1)
                            let index = min(points.count - 1, Int(fraction * Double(points.count)))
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

            HStack(spacing: 10) {
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    Text(labelFormatter?(point.date) ?? Self.dayFormatter.string(from: point.date))
                        .font(.system(size: 10, weight: hoverIndex == index ? .bold : .regular, design: .rounded))
                        .foregroundStyle(hoverIndex == index ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let slot = size.width / CGFloat(points.count)
        let anchorX = slot * (CGFloat(index) + 0.5)

        VStack(alignment: .leading, spacing: 1) {
            Text(labelFormatter == nil ? Self.tooltipDateFormatter.string(from: entry.date) : Self.dayFormatter.string(from: entry.date))
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(trendFormat(entry.value, decimals: decimals))
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(accent.bright)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchorX, 34), max(size.width - 34, 34)), y: 16)
        .allowsHitTesting(false)
    }
}

/// Schmales Balkendiagramm für Schritte pro Stunde (Tag-Modus der "Aktivität"-Karte, siehe
/// `HealthKitManager.fetchHourlySteps`) – bewusst ein eigener, einfacherer Chart statt einer
/// Wiederverwendung von `WeeklyBarChartView` (24 statt 7 Balken, keine Ziellinie/Wert-Labels nötig).
private struct HourlyStepsChartView: View {
    let points: [(hour: Int, steps: Double)]
    let accent: GoalCardPalette.Accent

    /// Per Finger-Drag ausgewählte Stunde (analog `WeeklyBarChartView`).
    @State private var hoverIndex: Int?

    private var maxValue: Double { max(points.map(\.steps).max() ?? 0, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, entry in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(AnyShapeStyle(
                                    hoverIndex == index ? accent.bright : accent.bright.opacity(entry.steps > 0 ? 0.75 : 0.12)
                                ))
                                .frame(height: max(size.height * CGFloat(entry.steps / maxValue), entry.steps > 0 ? 2 : 1))
                        }
                    }
                    .frame(height: size.height, alignment: .bottom)

                    if let hoverIndex, points.indices.contains(hoverIndex) {
                        tooltip(for: hoverIndex, size: size)
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard !points.isEmpty, size.width > 0 else { return }
                            let fraction = Statistics.clamp(Double(drag.location.x / size.width), 0, 1)
                            let index = min(points.count - 1, Int(fraction * Double(points.count)))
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
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text("\(hour) Uhr")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(GoalCardPalette.textMuted)
                    if hour != 18 { Spacer() }
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let slot = size.width / CGFloat(points.count)
        let anchorX = slot * (CGFloat(index) + 0.5)

        VStack(alignment: .leading, spacing: 1) {
            Text("\(entry.hour):00 Uhr")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text("\(Int(entry.steps.rounded())) Schritte")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(accent.bright)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchorX, 34), max(size.width - 34, 34)), y: 16)
        .allowsHitTesting(false)
    }
}

#Preview("Ziele") {
    ZStack {
        GoalCardPalette.background.ignoresSafeArea()
        TrendCard(
            recoveryHistory: [], strainHistory: [], userProfile: .default,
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
