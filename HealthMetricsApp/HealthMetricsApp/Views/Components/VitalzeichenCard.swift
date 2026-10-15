import SwiftUI

// MARK: - VitalzeichenCard (eigenständige Karte)

/// Kachel-Grid mit dem aktuellen Wert jeder Vitalkennzahl plus Einordnung gegen den persönlichen
/// Normalbereich (Mittelwert ± 1 Standardabweichung der letzten 30 Tage vor heute, siehe `Statistics`)
/// statt eines simplen Gestern-Vergleichs. Tippen auf eine Kachel öffnet die zugehörige
/// Vollbild-Detailansicht (`VitalDetailView`, 1:1 nach Referenzvorlage) mit Verlauf, Statistiken und
/// Erklärtext für genau diese Metrik.
struct VitalzeichenCard: View {
    let recoveryHistory: [RecoveryMetrics]

    @State private var selectedDetail: TrendMetricKey?
    /// Teil 12: Kachel wächst zur Detailseite (Zoom-Übergang).
    @Namespace private var zoom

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
        /// Kompakte Einheit neben der großen Zahl in der Kachel/Detailansicht.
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
        /// Für die Status-Einfärbung (siehe `VitalStatusState.color(higherIsBetter:)`): bei Ruhepuls ist
        /// "niedriger" besser, bei HRV/VO2max/Sauerstoff "höher"; Atemfrequenz und Hauttemperatur haben
        /// keine inhärent gute/schlechte Richtung – jede Abweichung vom eigenen Normalbereich zählt dort
        /// als auffällig (siehe `VitalStatusState.color`).
        var higherIsBetter: Bool? {
            switch self {
            case .rhr: return false
            case .hrv, .vo2max, .bloodOxygen: return true
            case .respiratoryRate, .skinTemperature: return nil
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
        /// Statischer Erklärtext für den "Über diesen Wert"-Abschnitt der Detailansicht.
        var aboutText: String {
            switch self {
            case .rhr:
                return "Schläge pro Minute in Ruhe, meist im Schlaf gemessen. Ein niedrigerer Ruhepuls gilt allgemein als Zeichen guter kardiovaskulärer Fitness und Erholung."
            case .hrv:
                return "Die Schwankung der Zeit zwischen Herzschlägen – ein zentraler Indikator für die Aktivität deines vegetativen Nervensystems. Höhere Werte sprechen meist für bessere Erholung."
            case .vo2max:
                return "Die maximale Sauerstoffaufnahme deines Körpers unter Belastung – ein etablierter Indikator für deine aerobe Fitness und Ausdauer."
            case .respiratoryRate:
                return "Atemzüge pro Minute im Schlaf. Der Wert ist von Nacht zu Nacht sehr stabil. Eine Abweichung über deinen Normalbereich hinaus tritt häufig ein bis zwei Tage vor Erkältungssymptomen auf."
            case .bloodOxygen:
                return "Der Anteil des mit Sauerstoff gesättigten Hämoglobins im Blut. Werte schwanken im Schlaf nur minimal; auffällige Abweichungen können auf Atemaussetzer oder Höhenlage hindeuten."
            case .skinTemperature:
                return "Die Hauttemperatur am Handgelenk im Schlaf. Sie ist sehr stabil von Nacht zu Nacht – Abweichungen treten oft rund um den Zyklus oder bei beginnenden Infekten auf."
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    PremiumLabel(text: "Letzte Nacht · Persönlicher Normalbereich")
                    Text("Vitalzeichen")
                        .font(AppPalette.headline(18, .bold))
                        .pulseHeadline(18)
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer(minLength: 8)
                InfoButton(info: .vitals, size: 28)
                    .padding(.vertical, -8)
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
                    .onTapGesture { selectedDetail = key }
                    .cardSource("vital-\(key)", in: zoom)
                }
            }
        }
        .playfulCard()
        .fullScreenCover(item: $selectedDetail) { key in
            VitalDetailView(metric: key, recoveryHistory: recoveryHistory)
                .cardDestination("vital-\(key)", in: zoom)
        }
    }
}

/// Persönlicher Normalbereich (Mittelwert ± 1 Standardabweichung) einer Vitalkennzahl, berechnet aus den
/// letzten Tagen VOR heute – geteilt zwischen `VitalTileView` (Kachel) und `VitalDetailView`
/// (Detailansicht), damit beide exakt denselben Bereich/Status zeigen.
struct VitalBaselineStatus {
    let mean: Double
    let stdDev: Double
    var band: ClosedRange<Double> { (mean - stdDev)...(mean + stdDev) }

    func state(for value: Double) -> VitalStatusState {
        if value > band.upperBound { return .high }
        if value < band.lowerBound { return .low }
        return .typical
    }
}

/// Mindestens 5 Werte nötig, sonst bleibt der Status leer statt einen unsicheren Bereich aus zu wenigen
/// Datenpunkten zu zeigen (analog zu den Baseline-Schwellen in `DashboardViewModel.loadRecoveryMetrics`).
func vitalBaselineStatus(values: [Double]) -> VitalBaselineStatus? {
    guard values.count >= 5 else { return nil }
    let stdDev = Statistics.standardDeviation(values)
    guard stdDev > 0 else { return nil }
    return VitalBaselineStatus(mean: Statistics.mean(values), stdDev: stdDev)
}

/// Status eines Werts gegen den persönlichen Normalbereich. Die Farbe folgt NICHT der Abweichungsrichtung
/// allein, sondern der Frage, ob diese Richtung für die jeweilige Metrik gut oder schlecht ist (siehe
/// `VitalzeichenCard.TrendMetricKey.higherIsBetter`): rot wenn schlechter als normal, blau wenn besser als
/// normal. Bei Metriken ohne inhärente Richtung (Atemfrequenz/Hauttemperatur) zählt jede Abweichung als
/// auffällig und wird rot markiert.
enum VitalStatusState {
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
    func color(higherIsBetter: Bool?) -> Color {
        switch self {
        case .typical:
            return AppPalette.fillSuccess
        case .high:
            return higherIsBetter == true ? AppPalette.accentBlue : AppPalette.accentRed
        case .low:
            return higherIsBetter == false ? AppPalette.accentBlue : AppPalette.accentRed
        }
    }
}

/// Eine Kachel im Vitalzeichen-Grid: Label, großer aktueller Wert, Status gegen den persönlichen
/// Normalbereich (✓ Typisch/↑ Über Normal/↓ Unter Normal) sowie eine vertikale Positionsanzeige (Band =
/// persönlicher Normalbereich, Punkt = heutiger Wert) – 1:1 nach dem Referenz-Screenshot.
private struct VitalTileView: View {
    let key: VitalzeichenCard.TrendMetricKey
    let today: Double?
    /// Werte der letzten 30 Tage VOR heute (siehe `VitalzeichenCard.body`) für den persönlichen
    /// Normalbereich.
    let baselineValues: [Double]

    private var baselineStatus: VitalBaselineStatus? { vitalBaselineStatus(values: baselineValues) }

    private var state: VitalStatusState? {
        guard let today, let baselineStatus else { return nil }
        return baselineStatus.state(for: today)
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
                PremiumLabel(text: key.label, size: 10)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(today.map { trendFormat($0, decimals: key.decimals) } ?? "–")
                        .font(AppPalette.font(24, .regular))
                        .foregroundStyle(AppPalette.textPrimary)
                        .monospacedDigit()
                        .rollingNumber(today)
                    Text(key.unit)
                        .font(AppPalette.font(11))
                        .foregroundStyle(AppPalette.textMuted)
                }

                if let state {
                    HStack(spacing: 5) {
                        Image(systemName: state.icon)
                            .font(.system(size: 10, weight: .heavy))
                        Text(state.label)
                            .font(AppPalette.font(12, .bold))
                    }
                    .foregroundStyle(state.color(higherIsBetter: key.higherIsBetter))
                } else {
                    Text("Noch keine Daten")
                        .font(AppPalette.font(12, .medium))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            GeometryReader { proxy in
                ZStack(alignment: .top) {
                    Capsule().fill(Color.white.opacity(0.07))
                        .frame(width: 6)
                    if let band = baselineStatus?.band {
                        Capsule()
                            .fill(AppPalette.fillSuccess.opacity(0.32))
                            .frame(width: 6, height: max(proxy.size.height * abs(position(band.lowerBound) - position(band.upperBound)), 4))
                            .offset(y: proxy.size.height * min(position(band.lowerBound), position(band.upperBound)))
                    }
                    if let today {
                        let color = state?.color(higherIsBetter: key.higherIsBetter) ?? AppPalette.textMuted
                        Circle()
                            .strokeBorder(color, lineWidth: 3)
                            .background(Circle().fill(AppPalette.bgApp))
                            .frame(width: 14, height: 14)
                            .shadow(color: color.opacity(0.53), radius: 5)
                            .offset(y: proxy.size.height * position(today) - 7)
                    }
                }
                .frame(width: proxy.size.width)
            }
            .frame(maxHeight: .infinity)
            .frame(width: 14)
        }
        .padding(14)
        .frame(minHeight: 96, alignment: .leading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .contentShape(Rectangle())
    }
}
