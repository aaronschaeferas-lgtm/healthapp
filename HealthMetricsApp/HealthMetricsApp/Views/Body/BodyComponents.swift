import SwiftUI

// Vela · Körper (DESIGN.md §6, redesign-map.md §4): Tagesform 2 × 2, AyriAge mit Maßstab, Vitalwerte als Liste mit
// Sparkline und Normalbereich, Körperdaten (Gewicht, Schritte) und Rückblick mit Archiv der Vorwochen.

// MARK: - Tagesform 2 × 2

/// Kompakte Metrik-Karte im 2 × 2-Raster: Label + Skala 40, Wert (32), Kontext.
struct BodyScoreCard: View {
    let title: String
    let dialValue: Double?
    var scale: VelaDialScale = .score
    var color: Color = VelaColor.accentRecovery
    var target: ClosedRange<Double>?
    let valueText: String?
    var unit: String?
    let context: String
    var contextColor: Color = VelaColor.textTertiary
    /// Auffällig gut bzw. ungünstig gegenüber dem persönlichen Normalbereich.
    var deviation: VelaDeviation?
    let accessibility: String
    let onOpen: () -> Void

    var body: some View {
        VelaCard(compact: true, accessibilityHint: "Details öffnen", action: onOpen) {
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                HStack(alignment: .top) {
                    Text(title).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: 0)
                    VelaDial(value: dialValue, scale: scale, diameter: 40, color: color, target: target,
                             accessibilityText: accessibility)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(valueText ?? "– –")
                        .font(Font.custom(VelaFontName.light, size: 32, relativeTo: .title))
                        .monospacedDigit()
                        .tracking(VelaFont.tracking(forSize: 32))
                        .foregroundStyle(valueText == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let unit, valueText != nil {
                        Text(unit).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                    }
                    if let deviation {
                        VelaDeviationBadge(deviation: deviation, showsText: false)
                    }
                }
                Text(deviation.map { context + " · " + $0.shortText } ?? context)
                    .font(VelaFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(deviation?.color ?? contextColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibility + (deviation.map { ", " + $0.accessibilityText } ?? ""))
    }
}

// MARK: - AyriAge

/// AyriAge-Karte: Wert in Jahren, Abstand zum Kalenderalter und Maßstab (AyriAge vs. Kalenderalter). Leerzustände:
/// Geburtsdatum fehlt bzw. noch keine vier Wochen Daten.
struct BodyAgeCard: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let strengthDates: [Date]
    let onOpen: () -> Void

    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var memo = BodyAgeMemo()

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : dataStore.userProfile.dateOfBirth
    }

    var body: some View {
        let values = currentValues
        VelaCard(accessibilityHint: "AyriAge öffnen", action: onOpen) {
            if let result = values.result {
                filled(result)
            } else {
                empty(available: values.available)
            }
        }
    }

    private func filled(_ result: BodyAgeCalculator.Result) -> some View {
        let delta = result.bodyAge - result.calendarAge
        let younger = delta <= 0
        let low = (result.calendarAge - 12).rounded()
        let high = (result.calendarAge + 13).rounded()
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("AyriAge").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(VelaFormat.decimal(result.bodyAge, 1))
                            .font(Font.custom(VelaFontName.light, size: 32, relativeTo: .title))
                            .monospacedDigit()
                            .tracking(VelaFont.tracking(forSize: 32))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("Jahre").font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                Text(abs(delta) < 0.05 ? "wie dein Kalenderalter"
                     : VelaFormat.decimal(abs(delta), 1) + (younger ? " jünger" : " älter"))
                    .font(VelaFont.label)
                    .monospacedDigit()
                    .foregroundStyle(younger ? VelaColor.stateHighText : VelaColor.stateLowText)
            }
            VelaScaleStrip(
                range: low...high,
                markers: [
                    VelaScaleMarker(value: result.bodyAge, label: "AyriAge", color: VelaColor.accentRecovery),
                    VelaScaleMarker(value: result.calendarAge, label: "Kalenderalter \(Int(result.calendarAge))",
                                    color: VelaColor.stateMid, emphasized: false),
                ],
                tickCount: 25,
                accessibilityText: "AyriAge \(VelaFormat.decimal(result.bodyAge, 1)), Kalenderalter \(Int(result.calendarAge))"
            )
        }
    }

    private func empty(available: Int) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("AyriAge").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
            Text("– –").font(Font.custom(VelaFontName.light, size: 32, relativeTo: .title)).foregroundStyle(VelaColor.textTertiary)
            if birthDate == nil {
                Text("Für dein AyriAge fehlt noch dein Geburtsdatum.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Geburtsdatum eintragen")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textPrimary)
            } else {
                Text("Dein AyriAge berechnen wir, sobald 4 Wochen Daten vorliegen.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                VelaMeterRow(title: "Daten", value: Double(available), goal: Double(BodyAgeCalculator.minimumDays),
                             valueText: "\(available)", goalText: "\(BodyAgeCalculator.minimumDays) Tagen")
            }
        }
    }

    private var currentValues: BodyAgeMemo.Values {
        let cutoff = BodyAgeCalculator.cutoff()
        let key = BodyAgeMemo.Key(birthDate: birthDate, cutoff: cutoff, revision: dataStore.historyRevision,
                                  strengthCount: strengthDates.count)
        if let cached = memo.values, memo.key == key { return cached }
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
                                                        before: cutoff)
        var result: BodyAgeCalculator.Result?
        if let birthDate, available >= BodyAgeCalculator.minimumDays {
            result = BodyAgeCalculator.result(
                birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
                sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
                strainHistory: dataStore.strainHistory, strengthDates: strengthDates
            )
        }
        let values = BodyAgeMemo.Values(available: available, result: result)
        memo.key = key
        memo.values = values
        return values
    }
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
private final class BodyAgeMemo {
    struct Key: Equatable {
        let birthDate: Date?
        let cutoff: Date
        let revision: Int
        let strengthCount: Int
    }

    struct Values {
        let available: Int
        let result: BodyAgeCalculator.Result?
    }

    var key: Key?
    var values: Values?
}

// MARK: - Vitalwerte

/// Vitalwerte als Liste (Wert, Sparkline der letzten 14 Nächte, Normalbereich). Auffällig = Ember-Punkt + Ember-Text,
/// nur wenn die Abweichung für diesen Wert ungünstig ist. Tippen → Vitalwert-Detail (als Seite über `onOpen`,
/// sonst als Vollbild).
struct BodyVitalsSection: View {
    let recoveryHistory: [RecoveryMetrics]
    var onOpen: ((VitalzeichenCard.TrendMetricKey) -> Void)?

    @State private var selected: VitalzeichenCard.TrendMetricKey?

    private static let order: [VitalzeichenCard.TrendMetricKey] = [.rhr, .hrv, .respiratoryRate, .vo2max, .bloodOxygen, .skinTemperature]

    private struct Row: Identifiable {
        let key: VitalzeichenCard.TrendMetricKey
        let value: Double?
        let spark: [Double?]
        let deviation: VelaDeviation?
        let inRange: Bool?

        var id: String { key.rawValue }
    }

    private var rows: [Row] {
        let today = recoveryHistory.last
        let baseline = Array(recoveryHistory.dropLast().suffix(30))
        return Self.order.map { key in
            let path = key.keyPath()
            let value = today?[keyPath: path]
            let history = baseline.compactMap { $0[keyPath: path] }
            let status = vitalBaselineStatus(values: history)
            let inRange = value.flatMap { current in status.map { $0.state(for: current) == .typical } }
            let deviation = VelaDeviation.evaluate(value, history: history, higherIsBetter: key.higherIsBetter)
            let spark = recoveryHistory.suffix(14).map { $0[keyPath: path] }
            return Row(key: key, value: value, spark: Array(spark), deviation: deviation, inRange: inRange)
        }
    }

    var body: some View {
        let all = rows
        let judged = all.filter { $0.inRange != nil }
        let normal = judged.filter { $0.inRange == true }.count
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: judged.isEmpty ? "Vitalwerte" : "Vitalwerte · \(normal) von \(judged.count) im Normalbereich")
            VStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.element.id) { index, row in
                    Button {
                        if let onOpen { onOpen(row.key) } else { selected = row.key }
                    } label: { rowView(row) }
                        .buttonStyle(VelaRowButtonStyle())
                        .cardFrame("body/screen-vital-" + row.key.rawValue)
                    if index < all.count - 1 { VelaListDivider() }
                }
            }
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        }
        .fullScreenCover(item: $selected) { key in
            VitalDetailView(metric: key, recoveryHistory: recoveryHistory)
        }
    }

    private func rowView(_ row: Row) -> some View {
        HStack(spacing: VelaSpace.s3) {
            HStack(spacing: VelaSpace.s2) {
                Text(row.key.label == "Hauttemp." ? "Hauttemperatur" : row.key.label)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                if let deviation = row.deviation {
                    VelaDeviationBadge(deviation: deviation, showsText: false)
                }
            }
            Spacer(minLength: VelaSpace.s2)
            VelaSparkline(values: row.spark).frame(width: 56, height: 16)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(row.value.map { VelaFormat.decimal($0, row.key.decimals) } ?? "– –")
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(row.deviation?.color ?? (row.value == nil ? VelaColor.textTertiary : VelaColor.textPrimary))
                if row.value != nil {
                    Text(Self.unit(row.key)).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
                }
            }
            .frame(minWidth: 84, alignment: .trailing)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private static func unit(_ key: VitalzeichenCard.TrendMetricKey) -> String {
        switch key {
        case .vo2max: return ""
        case .respiratoryRate: return "/min"
        default: return key.unit
        }
    }
}

/// Gedrückte Listenzeile: Raised-Fläche.
struct VelaRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? VelaColor.bgRaised : .clear)
            .animation(.easeOut(duration: VelaMotion.instant), value: configuration.isPressed)
    }
}

// MARK: - Körperdaten

/// Gewicht gegen das Ziel und Schritte-Verlauf → Gewicht- bzw. Schritte-Detail.
struct BodyDataSection: View {
    let recoveryHistory: [RecoveryMetrics]
    let strainHistory: [StrainMetrics]
    let userProfile: UserProfile
    @ObservedObject var goalsStore: FitnessGoalsStore
    let onSaveWeight: (Double) async -> Void

    @State private var detail: GoalCardPalette.Accent?

    var body: some View {
        let weights = recoveryHistory.suffix(30).map(\.bodyWeightKg)
        let weight = recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
        let steps = strainHistory.suffix(14).map(\.steps)
        let todaySteps = strainHistory.last.flatMap { Calendar.current.isDateInToday($0.date) ? $0.steps : nil }
        VelaListGroup(title: "Körperdaten") {
            row(title: "Gewicht", subtitle: "Ziel " + VelaFormat.decimal(goalsStore.targetWeightKg, 1) + " kg",
                spark: weights, value: weight.map { VelaFormat.decimal($0, 1) }, unit: "kg") { detail = .weight }
            VelaListDivider()
            row(title: "Schritte", subtitle: "Ziel " + VelaFormat.integer(Double(goalsStore.targetSteps)),
                spark: steps, value: todaySteps.map { VelaFormat.integer($0) }, unit: nil) { detail = .steps }
        }
        .fullScreenCover(item: $detail) { accent in
            GoalDetailView(accent: accent, recoveryHistory: recoveryHistory, strainHistory: strainHistory,
                           userProfile: userProfile, goalsStore: goalsStore, onSaveWeight: onSaveWeight)
        }
    }

    private func row(title: String, subtitle: String, spark: [Double?], value: String?, unit: String?,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: VelaSpace.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                    Text(subtitle).font(VelaFont.caption).monospacedDigit().foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s2)
                VelaSparkline(values: spark).frame(width: 56, height: 16)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value ?? "– –")
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(value == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                    if let unit, value != nil {
                        Text(unit).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
                    }
                }
                .frame(minWidth: 84, alignment: .trailing)
            }
            .padding(.horizontal, VelaSpace.s4)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaRowButtonStyle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Archiv der Wochenrückblicke

/// Seite „Frühere Wochen“: Wochen mit Daten (bis zu 26), neueste zuerst. Tippen öffnet den Rückblick der Woche.
struct WeeklyReviewArchiveScreen: View {
    let weeks: [Date]
    let summary: (Date) -> String
    let onOpen: (Date) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VelaCompactHeader(title: "Frühere Wochen", backTitle: "Körper", onBack: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    Text("Frühere Wochen")
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.top, VelaSpace.s2)
                    if weeks.isEmpty {
                        VelaEmptyState(title: "Noch keine früheren Wochen",
                                       message: "Sobald eine Woche mit Daten abgeschlossen ist, findest du ihren Rückblick hier.")
                            .velaSurface()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(weeks.enumerated()), id: \.element) { index, week in
                                VelaListRow(Self.title(week), subtitle: summary(week), accessory: .chevron) { onOpen(week) }
                                if index < weeks.count - 1 { VelaListDivider() }
                            }
                        }
                        .velaSurface()
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s8)
            }
            .scrollIndicators(.hidden)
        }
        .background(VelaColor.bgBase.ignoresSafeArea())
    }

    static func title(_ weekStart: Date) -> String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart)
        let end = Calendar.current.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        return "Woche \(week) · \(PremiumFormat.dayMonth(weekStart))–\(PremiumFormat.dayMonth(end))"
    }
}
