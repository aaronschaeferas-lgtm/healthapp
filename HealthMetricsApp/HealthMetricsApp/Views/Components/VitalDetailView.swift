import SwiftUI

// MARK: - VitalDetailView (Vela · Seite „Vitalwert“)

/// Vela · Seite je Vitalwert (Ruhepuls, HRV, VO₂max, Atemfrequenz, SpO₂, Hauttemperatur) im einheitlichen
/// Detail-Gerüst: Zeitraum Woche/Monat/Jahr, Readout mit Status gegen den Normalbereich, Diagramm mit Scrubbing und
/// Normalbereich der letzten 30 Nächte; darunter Einordnung, Kennzahlen, die letzten Nächte und eine Erklärung.
/// Als Seite über `onClose` (Tab Körper), sonst als Vollbild mit Schließen über `dismiss`.
struct VitalDetailView: View {
    let metric: VitalzeichenCard.TrendMetricKey
    let recoveryHistory: [RecoveryMetrics]
    var parentTitle = "Körper"
    var onClose: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    private var title: String { metric.label == "Hauttemp." ? "Hauttemperatur" : metric.label }

    private var todayValue: Double? { recoveryHistory.last?[keyPath: metric.keyPath()] }
    private var baselineValues: [Double] { recoveryHistory.dropLast().suffix(30).compactMap { $0[keyPath: metric.keyPath()] } }
    private var baselineStatus: VitalBaselineStatus? { vitalBaselineStatus(values: baselineValues) }

    private var closeAction: () -> Void {
        if let onClose { return onClose }
        let action = dismiss
        return { action() }
    }

    var body: some View {
        VelaDetailPage(
            title: title, parentTitle: parentTitle, rangeKey: "vital." + metric.rawValue,
            info: .vital(metric), infoValues: infoValues, series: series, onClose: closeAction
        ) {
            Text(einordnungText)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            statsSection
            nightsSection
            VelaDetailSection("Über diesen Wert") {
                Text(metric.aboutText)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(VelaSpace.s4)
            }
        }
    }

    // MARK: - Reihe

    private var series: VelaDetailSeries {
        let status = baselineStatus
        let higher = metric.higherIsBetter
        return VelaDetailSeries(
            daily: recoveryHistory.map { VelaDailyValue(date: $0.date, value: $0[keyPath: metric.keyPath()]) },
            unit: metric.unit,
            decimals: metric.decimals,
            state: { value in
                guard let status else { return nil }
                let state = status.state(for: value)
                return (text: Self.stateText(state), color: Self.stateColor(state, higherIsBetter: higher))
            },
            higherIsBetter: higher,
            customNormalBand: status?.band
        )
    }

    private var infoValues: [InfoValue] {
        guard let todayValue else { return [] }
        var values = [InfoValue(label: title, value: format(todayValue) + " " + metric.unit)]
        if let baselineStatus {
            values.append(InfoValue(label: "Normalbereich", value: rangeText(baselineStatus.band)))
        }
        return values
    }

    // MARK: - Status (Farbe + Zeichen + Wort)

    static func stateText(_ state: VitalStatusState) -> String {
        switch state {
        case .typical: return "Typisch"
        case .high: return "↑ Über Normal"
        case .low: return "↓ Unter Normal"
        }
    }

    /// Tide, wenn die Abweichung für diesen Wert günstig ist, Ember, wenn ungünstig (ohne Richtung jede Abweichung).
    static func stateColor(_ state: VitalStatusState, higherIsBetter: Bool?) -> Color {
        switch state {
        case .typical: return VelaColor.textSecondary
        case .high: return higherIsBetter == true ? VelaColor.stateHighText : VelaColor.stateLowText
        case .low: return higherIsBetter == false ? VelaColor.stateHighText : VelaColor.stateLowText
        }
    }

    // MARK: - Einordnung

    private var einordnungText: String {
        guard let todayValue else { return "Für die letzte Nacht liegt noch kein Wert vor." }
        guard let status = baselineStatus else {
            return "Für einen persönlichen Normalbereich braucht es mindestens 5 Nächte mit Werten."
        }
        let position: String
        switch status.state(for: todayValue) {
        case .typical: position = "innerhalb deines Normalbereichs von " + rangeText(status.band)
        case .high: position = "über deinem Normalbereich von " + rangeText(status.band)
        case .low: position = "unter deinem Normalbereich von " + rangeText(status.band)
        }
        var text = "Letzte Nacht lag der Wert " + position + ". Der Bereich kommt aus deinen letzten 30 Nächten."
        let week = recoveryHistory.suffix(7).compactMap { $0[keyPath: metric.keyPath()] }
        if !week.isEmpty {
            let weekAverage = Statistics.mean(week)
            let weekText = format(weekAverage) + " " + metric.unit
            let monthText = format(status.mean)
            if abs(weekAverage - status.mean) < status.stdDev * 0.15 {
                text += " Dein 7-Tage-Schnitt liegt mit " + weekText + " etwa auf Höhe des 30-Tage-Schnitts (" + monthText + ")."
            } else if weekAverage > status.mean {
                text += " Dein 7-Tage-Schnitt liegt mit " + weekText + " über dem 30-Tage-Schnitt (" + monthText + ")."
            } else {
                text += " Dein 7-Tage-Schnitt liegt mit " + weekText + " unter dem 30-Tage-Schnitt (" + monthText + ")."
            }
        }
        return text
    }

    // MARK: - Kennzahlen

    @ViewBuilder
    private var statsSection: some View {
        let values = baselineValues
        if values.count >= 2 {
            let status = baselineStatus
            let inRange = status.map { band in values.filter { band.band.contains($0) }.count }
            VelaDetailSection("Letzte 30 Nächte") {
                statRow("Durchschnitt", value: format(Statistics.mean(values)), unit: metric.unit)
                VelaListDivider()
                if let inRange {
                    statRow("Im Normalbereich", value: "\(inRange) von \(values.count)", unit: "Nächten")
                    VelaListDivider()
                }
                statRow("Tiefstwert", value: format(values.min() ?? 0), unit: metric.unit)
                VelaListDivider()
                statRow("Höchstwert", value: format(values.max() ?? 0), unit: metric.unit)
            }
        }
    }

    private func statRow(_ label: String, value: String, unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
            Text(label).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
            Spacer(minLength: VelaSpace.s2)
            Text(value).font(VelaFont.bodyM).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
            Text(unit).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Letzte Nächte

    private struct Night: Identifiable {
        let id: Int
        let date: Date
        let value: Double
    }

    private var nights: [Night] {
        let recent = Array(recoveryHistory.suffix(7).reversed())
        var result: [Night] = []
        for (index, entry) in recent.enumerated() {
            guard let value = entry[keyPath: metric.keyPath()] else { continue }
            result.append(Night(id: index, date: entry.date, value: value))
        }
        return result
    }

    @ViewBuilder
    private var nightsSection: some View {
        let list = nights
        if !list.isEmpty {
            VelaDetailSection("Letzte Nächte") {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, night in
                    nightRow(night)
                    if index < list.count - 1 { VelaListDivider() }
                }
            }
        }
    }

    private func nightRow(_ night: Night) -> some View {
        let state = baselineStatus?.state(for: night.value)
        return HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
            Text(nightLabel(night.date))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(width: 76, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(format(night.value)).font(VelaFont.bodyM).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
                Text(metric.unit).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
            }
            Spacer(minLength: VelaSpace.s2)
            if let state {
                Text(Self.stateText(state))
                    .font(VelaFont.label)
                    .foregroundStyle(Self.stateColor(state, higherIsBetter: metric.higherIsBetter))
            }
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    private func nightLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Heute" }
        if calendar.isDateInYesterday(date) { return "Gestern" }
        return PremiumFormat.dayMonth(date)
    }

    // MARK: - Texte

    private func format(_ value: Double) -> String {
        VelaFormat.decimal(value, metric.decimals)
    }

    private func rangeText(_ band: ClosedRange<Double>) -> String {
        format(band.lowerBound) + "–" + format(band.upperBound) + " " + metric.unit
    }
}
