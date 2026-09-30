import SwiftUI

/// Vollbild-Unterseite "Trainingsentwicklung" (1:1 nach Referenzvorlage): Zeitraum-Auswahl, textuelle
/// Einordnung, vier Kennzahlen-Kacheln, wöchentliche Einheiten nach Trainingsart, Trainingsbelastung
/// (akut/chronisch, ACR), Trends ggü. der Vorperiode, Herzfrequenzzonen, Verteilung nach Art und eine
/// Konsistenz-Heatmap – alles aus echten Werten (`TrainingAvatarStore.history`, `strainHistory`,
/// `recoveryHistory`) berechnet, nichts hartkodiert.
struct TrainingDevelopmentView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]

    @Environment(\.dismiss) private var dismiss
    @State private var period: Period = .fourWeeks
    /// Antippen/Wischen im Diagramm "Einheiten pro Woche".
    @State private var weeklyScrub: Double?

    enum Period: String, CaseIterable, Identifiable {
        case fourWeeks = "4w", threeMonths = "3m", sixMonths = "6m", oneYear = "1y"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .fourWeeks: return "4 W"
            case .threeMonths: return "3 M"
            case .sixMonths: return "6 M"
            case .oneYear: return "1 J"
            }
        }
        var days: Int {
            switch self {
            case .fourWeeks: return 28
            case .threeMonths: return 90
            case .sixMonths: return 182
            case .oneYear: return 365
            }
        }
    }

    private var calendar: Calendar { DateHelpers.mondayFirstCalendar }
    private var periodEnd: Date { Date() }
    private var periodStart: Date { calendar.date(byAdding: .day, value: -period.days, to: periodEnd) ?? periodEnd }
    private var previousPeriodStart: Date { calendar.date(byAdding: .day, value: -period.days, to: periodStart) ?? periodStart }

    /// ALLE Aktivitäten im Zeitraum – manuell erfasste Einheiten UND automatisch aus Apple Health erkannte
    /// Workouts zusammengeführt (siehe `WorkoutDisplayEntry`), nicht nur `store.history` (rein manuell).
    /// Sonst zeigt die Trainingsentwicklung z.B. "0 Einheiten", obwohl über Apple Health längst Workouts
    /// erkannt wurden, nur eben nie manuell in der App eingetragen.
    private var allEntries: [WorkoutDisplayEntry] {
        WorkoutDisplayEntry.combined(history: store.history, activities: strainHistory.flatMap(\.workouts))
    }

    private var sessionsInPeriod: [WorkoutDisplayEntry] {
        allEntries.filter { $0.date >= periodStart && $0.date <= periodEnd }
    }
    private var sessionsInPreviousPeriod: [WorkoutDisplayEntry] {
        allEntries.filter { $0.date >= previousPeriodStart && $0.date < periodStart }
    }

    private var unitCount: Int { sessionsInPeriod.count }
    private var previousUnitCount: Int { sessionsInPreviousPeriod.count }
    private var unitDelta: Int { unitCount - previousUnitCount }

    private var totalMinutes: Int { sessionsInPeriod.reduce(0) { $0 + $1.durationMinutes } }
    private var previousTotalMinutes: Int { sessionsInPreviousPeriod.reduce(0) { $0 + $1.durationMinutes } }
    private var minutesDeltaPercent: Int? {
        guard previousTotalMinutes > 0 else { return nil }
        return Int(((Double(totalMinutes) - Double(previousTotalMinutes)) / Double(previousTotalMinutes) * 100).rounded())
    }

    private var weeksInPeriod: Int { max(1, Int((Double(period.days) / 7).rounded(.up))) }
    private var goalTarget: Int { goalsStore.targetWeeklyWorkouts }

    private var periodWeekStarts: [Date] {
        guard let firstWeekStart = calendar.dateInterval(of: .weekOfYear, for: periodStart)?.start else { return [] }
        var starts: [Date] = []
        var cursor = firstWeekStart
        var guardCount = 0
        while cursor <= periodEnd, guardCount < 600 {
            starts.append(cursor)
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) else { break }
            cursor = next
            guardCount += 1
        }
        return starts
    }

    private var goalAchievement: (done: Int, target: Int, percent: Int) {
        let weeks = periodWeekStarts
        let done = weeks.reduce(0) { $0 + store.doneCount(inWeekOf: $1) }
        let target = goalTarget * weeks.count
        let percent = target > 0 ? Int((Double(done) / Double(target) * 100).rounded()) : 0
        return (done, target, percent)
    }

    private var avgDuration: Int { sessionsInPeriod.isEmpty ? 0 : totalMinutes / sessionsInPeriod.count }
    private var avgDurationPrevious: Int { sessionsInPreviousPeriod.isEmpty ? 0 : previousTotalMinutes / sessionsInPreviousPeriod.count }
    private var avgDurationCaption: (text: String, color: Color) {
        guard !sessionsInPreviousPeriod.isEmpty else { return ("unverändert", AppPalette.textSecondary) }
        let diff = avgDuration - avgDurationPrevious
        if abs(diff) < 3 { return ("unverändert", AppPalette.textSecondary) }
        return (diff > 0 ? "+\(diff) min ggü. Vorperiode" : "\(diff) min ggü. Vorperiode", diff > 0 ? AppPalette.fillSuccess : AppPalette.accentCoral)
    }

    private var einordnungHeadline: String {
        guard !sessionsInPeriod.isEmpty else { return "Noch keine Workouts in diesem Zeitraum." }
        if let pct = minutesDeltaPercent, pct > 5 { return "Mehr Trainingszeit, Belastung steigt kontrolliert." }
        if let pct = minutesDeltaPercent, pct < -5 { return "Weniger Trainingszeit als in der Vorperiode." }
        return "Deine Trainingszeit bleibt stabil."
    }

    private var einordnungBody: String {
        guard !sessionsInPeriod.isEmpty else { return "Trage Workouts ein, um hier deine Entwicklung zu sehen." }
        var parts: [String] = []
        if let pct = minutesDeltaPercent {
            parts.append("Deine Trainingszeit liegt \(abs(pct)) % \(pct >= 0 ? "über" : "unter") der Vorperiode.")
        }
        let weeks = periodWeekStarts
        if !weeks.isEmpty {
            let metWeeks = weeks.filter { store.doneCount(inWeekOf: $0) >= goalTarget }.count
            let suffix = metWeeks < weeks.count ? " – eine zusätzliche kurze Einheit pro Woche würde reichen." : "."
            parts.append("Das Wochenziel hast du in \(metWeeks) von \(weeks.count) Wochen erreicht\(suffix)")
        }
        return parts.joined(separator: " ")
    }

    // MARK: - Wöchentliche Einheiten nach Art (feste letzte 4 Kalenderwochen, wie in der Referenz)

    private struct WeekBucket {
        let label: String
        let kraft: Int
        let cardio: Int
        let mobility: Int
        var total: Int { kraft + cardio + mobility }
    }

    private var weeklyBuckets: [WeekBucket] {
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<4).reversed().map { weeksAgo in
            let weekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisWeekStart) ?? thisWeekStart
            let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
            let sessions = allEntries.filter { $0.date >= weekStart && $0.date < weekEnd }
            let kraft = sessions.filter { $0.type.group == .kraft }.count
            let cardio = sessions.filter { $0.type.group == .cardio }.count
            let mobility = sessions.filter { $0.type.group == .mobility }.count
            let weekNum = calendar.component(.weekOfYear, from: weekStart)
            return WeekBucket(label: "KW \(weekNum)", kraft: kraft, cardio: cardio, mobility: mobility)
        }
    }

    private var weeklyChartMaxValue: Int { max(weeklyBuckets.map(\.total).max() ?? 0, goalTarget, 1) }
    private let weeklyChartHeight: CGFloat = 120

    // MARK: - Trainingsbelastung (ACR)

    private func dailyLoad(on day: Date) -> Double {
        allEntries
            .filter { calendar.isDate($0.date, inSameDayAs: day) }
            .reduce(0.0) { $0 + Double($1.durationMinutes) * Double($1.rpe ?? 5) }
    }

    private func acuteLoad(asOf day: Date) -> Double {
        (0..<7).reduce(0.0) { sum, offset in
            sum + dailyLoad(on: calendar.date(byAdding: .day, value: -offset, to: day) ?? day)
        }
    }

    private func chronicLoad(asOf day: Date) -> Double {
        let sum = (0..<28).reduce(0.0) { sum, offset in
            sum + dailyLoad(on: calendar.date(byAdding: .day, value: -offset, to: day) ?? day)
        }
        return sum / 4
    }

    private var acuteLoadToday: Double { acuteLoad(asOf: Date()) }
    private var chronicLoadToday: Double { chronicLoad(asOf: Date()) }
    private var loadRatio: Double {
        chronicLoadToday > 0 ? acuteLoadToday / chronicLoadToday : (acuteLoadToday > 0 ? 2 : 1)
    }
    private var loadBadge: (label: String, color: Color) {
        switch loadRatio {
        case ..<0.8: return ("Reduziert", AppPalette.accentBlue)
        case 0.8...1.3: return ("Optimal", AppPalette.fillSuccess)
        default: return ("Erhöht", AppPalette.accentCoral)
        }
    }

    private var acrSamplePoints: [(acute: Double, chronic: Double)] {
        let today = calendar.startOfDay(for: Date())
        return (0..<8).map { i in
            let daysAgo = (7 - i) * 4
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            return (acuteLoad(asOf: day), chronicLoad(asOf: day))
        }
    }

    // MARK: - Trends

    private func recoveryAverage(_ path: KeyPath<RecoveryMetrics, Double?>, _ start: Date, _ end: Date) -> Double? {
        let values = recoveryHistory.filter { $0.date >= start && $0.date < end }.compactMap { $0[keyPath: path] }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    fileprivate struct TrendRowModel {
        enum Direction { case up, down, stable }
        let title: String
        let previousLabel: String
        let valueLabel: String
        let direction: Direction
        let isFavorable: Bool
    }

    private func trendRow(title: String, current: Double?, previous: Double?, higherIsBetter: Bool, unit: (Double) -> String) -> TrendRowModel? {
        guard let current else { return nil }
        var direction: TrendRowModel.Direction = .stable
        var isFavorable = false
        if let previous {
            let delta = current - previous
            let threshold = max(abs(previous), abs(current), 1) * 0.02
            if abs(delta) < threshold {
                direction = .stable
            } else if delta > 0 {
                direction = .up
                isFavorable = higherIsBetter
            } else {
                direction = .down
                isFavorable = !higherIsBetter
            }
        }
        let previousLabel = previous.map { "vorher \(unit($0))" } ?? "keine Vorperiode"
        return TrendRowModel(title: title, previousLabel: previousLabel, valueLabel: unit(current), direction: direction, isFavorable: isFavorable)
    }

    private var trendRows: [TrendRowModel] {
        var rows: [TrendRowModel] = []

        let currentWeeklyMinutes = Double(totalMinutes) / Double(weeksInPeriod)
        let previousWeeklyMinutes = Double(previousTotalMinutes) / Double(weeksInPeriod)
        if let row = trendRow(
            title: "Trainingszeit / Woche",
            current: currentWeeklyMinutes,
            previous: previousWeeklyMinutes,
            higherIsBetter: true,
            unit: { hoursMinutesLongLabel(Int($0.rounded())) }
        ) { rows.append(row) }

        if let row = trendRow(
            title: "VO₂max",
            current: recoveryAverage(\.vo2Max, periodStart, periodEnd),
            previous: recoveryAverage(\.vo2Max, previousPeriodStart, periodStart),
            higherIsBetter: true,
            unit: { String(format: "%.1f", $0) }
        ) { rows.append(row) }

        if let row = trendRow(
            title: "Ruhepuls",
            current: recoveryAverage(\.restingHeartRate, periodStart, periodEnd),
            previous: recoveryAverage(\.restingHeartRate, previousPeriodStart, periodStart),
            higherIsBetter: false,
            unit: { "\(Int($0.rounded())) bpm" }
        ) { rows.append(row) }

        if let row = trendRow(
            title: "HRV",
            current: recoveryAverage(\.heartRateVariability, periodStart, periodEnd),
            previous: recoveryAverage(\.heartRateVariability, previousPeriodStart, periodStart),
            higherIsBetter: true,
            unit: { "\(Int($0.rounded())) ms" }
        ) { rows.append(row) }

        return rows
    }

    // MARK: - Herzfrequenzzonen

    private var zoneDurationsInPeriod: [HeartRateZone: TimeInterval] {
        var totals: [HeartRateZone: TimeInterval] = [:]
        for day in strainHistory where day.date >= periodStart && day.date <= periodEnd {
            for zd in day.zoneDurations {
                totals[zd.zone, default: 0] += zd.duration
            }
        }
        return totals
    }
    private var totalZoneDuration: TimeInterval { zoneDurationsInPeriod.values.reduce(0, +) }

    private func zoneLabel(_ zone: HeartRateZone) -> String {
        switch zone {
        case .zone1: return "Zone 1 · Regeneration"
        case .zone2: return "Zone 2 · Grundlage"
        case .zone3: return "Zone 3 · Tempo"
        case .zone4: return "Zone 4 · Schwelle"
        case .zone5: return "Zone 5 · Maximal"
        }
    }
    private func zoneColor(_ zone: HeartRateZone) -> Color {
        switch zone {
        case .zone1: return Color(hex: "#5B6B8C")
        case .zone2: return AppPalette.accentBlue
        case .zone3: return AppPalette.fillSuccess
        case .zone4: return AppPalette.accentCoral
        case .zone5: return AppPalette.accentRed
        }
    }

    // MARK: - Verteilung nach Art

    private struct TypeDistributionEntry {
        let type: WorkoutType
        let count: Int
        let minutes: Int
    }
    private var typeDistribution: [TypeDistributionEntry] {
        Dictionary(grouping: sessionsInPeriod, by: \.type)
            .map { TypeDistributionEntry(type: $0.key, count: $0.value.count, minutes: $0.value.reduce(0) { $0 + $1.durationMinutes }) }
            .sorted { $0.minutes > $1.minutes }
    }
    private var typeDistributionMax: Int { max(typeDistribution.map(\.minutes).max() ?? 0, 1) }

    // MARK: - Konsistenz

    private struct ConsistencyWeek {
        let label: String
        let levels: [Int]
    }
    private var consistencyWeeks: [ConsistencyWeek] {
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        var weekStarts: [Date] = []
        var dayLoads: [Date: Double] = [:]
        for weeksAgo in (0..<4).reversed() {
            let weekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisWeekStart) ?? thisWeekStart
            weekStarts.append(weekStart)
            for offset in 0..<7 {
                let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                dayLoads[calendar.startOfDay(for: day)] = dailyLoad(on: day)
            }
        }
        let maxLoad = dayLoads.values.max() ?? 0
        return weekStarts.map { weekStart in
            let weekNum = calendar.component(.weekOfYear, from: weekStart)
            let levels = (0..<7).map { offset -> Int in
                let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                let load = dayLoads[calendar.startOfDay(for: day)] ?? 0
                guard load > 0, maxLoad > 0 else { return 0 }
                let ratio = load / maxLoad
                return ratio > 0.66 ? 3 : (ratio > 0.33 ? 2 : 1)
            }
            return ConsistencyWeek(label: "KW \(weekNum)", levels: levels)
        }
    }
    private func heatColor(_ level: Int) -> Color {
        switch level {
        case 3: return AppPalette.fillSuccess
        case 2: return Color(hex: "#4AA384")
        case 1: return Color(hex: "#2F5A4B")
        default: return Color.white.opacity(0.06)
        }
    }
    private var mostFrequentWeekday: String? {
        let symbols = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
        var counts: [Int: Int] = [:]
        for session in sessionsInPeriod {
            let raw = calendar.component(.weekday, from: session.date)
            let idx = (raw + 5) % 7
            counts[idx, default: 0] += 1
        }
        guard let best = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return symbols[best]
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    Text("Trainingsentwicklung")
                        .font(AppPalette.font(32, .bold))
                        .foregroundStyle(AppPalette.textPrimary)

                    periodPicker
                    einordnungCard
                    statGrid
                    weeklySection
                    loadSection
                    if !trendRows.isEmpty { trendsSection }
                    heartRateZonesSection
                    typeDistributionSection
                    consistencySection
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
    }

    private var header: some View {
        HStack {
            IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück zur Übersicht") { dismiss() }
            Spacer()
        }
    }

    private var periodPicker: some View {
        HStack(spacing: 4) {
            ForEach(Period.allCases) { p in
                Button { period = p } label: {
                    Text(p.label)
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(p == period ? AppPalette.textPrimary : AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(p == period ? AnyShapeStyle(Color.white.opacity(0.12)) : AnyShapeStyle(Color.clear), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(4)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var einordnungCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle().fill(AppPalette.fillSuccess).frame(width: 8, height: 8)
                Text("EINORDNUNG")
                    .font(AppPalette.font(13, .bold))
                    .tracking(1.5)
                    .foregroundStyle(AppPalette.fillSuccess)
            }
            Text(einordnungHeadline)
                .font(AppPalette.font(22, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Text(einordnungBody)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .padding(20)
        .playfulCard()
    }

    private var statGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            DevStatTile(
                label: "Einheiten",
                value: "\(unitCount)",
                valueUnit: nil,
                caption: unitDelta == 0 ? "unverändert" : "\(unitDelta > 0 ? "+" : "")\(unitDelta) ggü. Vorperiode",
                captionColor: unitDelta > 0 ? AppPalette.fillSuccess : (unitDelta < 0 ? AppPalette.accentCoral : AppPalette.textSecondary)
            )
            DevStatTile(
                label: "Trainingszeit",
                value: hoursMinutesLabel(totalMinutes),
                valueUnit: "h",
                caption: minutesDeltaPercent.map { "\($0 > 0 ? "+" : "")\($0) %" } ?? "unverändert",
                captionColor: (minutesDeltaPercent ?? 0) > 0 ? AppPalette.fillSuccess : ((minutesDeltaPercent ?? 0) < 0 ? AppPalette.accentCoral : AppPalette.textSecondary)
            )
            DevStatTile(
                label: "Zielerreichung",
                value: "\(goalAchievement.percent)",
                valueUnit: "%",
                caption: "\(goalAchievement.done) von \(goalAchievement.target) Einheiten",
                captionColor: AppPalette.textSecondary
            )
            DevStatTile(
                label: "Ø Dauer",
                value: "\(avgDuration)",
                valueUnit: "min",
                caption: avgDurationCaption.text,
                captionColor: avgDurationCaption.color
            )
        }
    }

    private var weeklySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Einheiten pro Woche").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text("Nach Art, gestrichelt: dein Wochenziel").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
            }

            let scale = weeklyChartHeight / CGFloat(weeklyChartMaxValue)
            let selectedWeek = scrubIndex(weeklyScrub, count: weeklyBuckets.count)
            VStack(spacing: 8) {
                HStack(alignment: .bottom, spacing: 20) {
                    ForEach(Array(weeklyBuckets.enumerated()), id: \.element.label) { index, bucket in
                        VStack(spacing: 2) {
                            if bucket.mobility > 0 {
                                Rectangle().fill(AppPalette.accentBlue).frame(height: max(CGFloat(bucket.mobility) * scale, 2))
                            }
                            if bucket.cardio > 0 {
                                Rectangle().fill(AppPalette.accentCoral).frame(height: max(CGFloat(bucket.cardio) * scale, 2))
                            }
                            if bucket.kraft > 0 {
                                Rectangle().fill(AppPalette.fillSuccess).frame(height: max(CGFloat(bucket.kraft) * scale, 2))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .opacity(selectedWeek == nil || selectedWeek == index ? 1 : 0.35)
                    }
                }
                .frame(height: weeklyChartHeight, alignment: .bottom)
                .chartScrub($weeklyScrub)
                .overlay {
                    if let selectedWeek, weeklyBuckets.indices.contains(selectedWeek) {
                        let bucket = weeklyBuckets[selectedWeek]
                        TooltipLayer(
                            anchor: (Double(selectedWeek) + 0.5) / Double(weeklyBuckets.count),
                            title: "\(bucket.label) · \(bucket.total) Einheit\(bucket.total == 1 ? "" : "en")",
                            lines: [
                                TooltipLine(text: "Kraft \(bucket.kraft)", color: AppPalette.fillSuccess),
                                TooltipLine(text: "Cardio \(bucket.cardio)", color: AppPalette.accentCoral),
                                TooltipLine(text: "Mobility \(bucket.mobility)", color: AppPalette.accentBlue),
                            ],
                            yOffset: -10
                        )
                    }
                }
                .sensoryFeedback(.selection, trigger: selectedWeek)
                .animation(.easeOut(duration: 0.18), value: selectedWeek)
                .overlay(alignment: .top) {
                    Rectangle()
                        .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .foregroundStyle(Color.white.opacity(0.4))
                        .frame(height: 1.5)
                        .offset(y: max(0, weeklyChartHeight - CGFloat(goalTarget) * scale))
                }

                HStack(spacing: 20) {
                    ForEach(weeklyBuckets, id: \.label) { bucket in
                        VStack(spacing: 2) {
                            Text("\(bucket.total)").font(AppPalette.font(12.5, .bold)).foregroundStyle(AppPalette.textPrimary)
                            Text(bucket.label).font(AppPalette.font(11.5)).foregroundStyle(AppPalette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            HStack(spacing: 16) {
                legendDot(color: AppPalette.fillSuccess, label: "Kraft")
                legendDot(color: AppPalette.accentCoral, label: "Cardio")
                legendDot(color: AppPalette.accentBlue, label: "Mobility")
            }
        }
        .padding(20)
        .playfulCard()
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 10, height: 10)
            Text(label).font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
        }
    }

    private var loadSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trainingsbelastung").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                    Text("Dauer × Intensität (RPE)").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                Text(loadBadge.label)
                    .font(AppPalette.font(13, .bold))
                    .foregroundStyle(loadBadge.color)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(loadBadge.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            TrainingLoadChartView(points: acrSamplePoints)

            HStack(spacing: 8) {
                loadStatChip(label: "Akut (7 T.)", value: "\(Int(acuteLoadToday.rounded()))", color: AppPalette.fillSuccess)
                loadStatChip(label: "Chronisch (28 T.)", value: "\(Int(chronicLoadToday.rounded()))", color: AppPalette.textPrimary)
                loadStatChip(label: "Verhältnis", value: String(format: "%.2f", loadRatio), color: AppPalette.textPrimary)
            }

            Text("Grüner Bereich = 0,8–1,3 × deiner gewohnten Belastung. Darüber steigt das Überlastungsrisiko, darunter baust du eher ab.")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .padding(20)
        .playfulCard()
    }

    private func loadStatChip(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
            Text(value).font(AppPalette.font(18, .bold)).foregroundStyle(color)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var trendsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Trends").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text("Aktueller Zeitraum vs. Vorperiode").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.bottom, 8)

            ForEach(Array(trendRows.enumerated()), id: \.offset) { index, row in
                TrendRow(model: row)
                if index < trendRows.count - 1 {
                    DashedDivider()
                }
            }
        }
        .padding(20)
        .playfulCard()
    }

    private var heartRateZonesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Herzfrequenzzonen").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text("Zeit je Zone, alle Workouts mit Puls").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
            }

            if totalZoneDuration > 0 {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(HeartRateZone.allCases, id: \.self) { zone in
                            let duration = zoneDurationsInPeriod[zone] ?? 0
                            if duration > 0 {
                                Rectangle().fill(zoneColor(zone)).frame(width: geo.size.width * CGFloat(duration / totalZoneDuration))
                            }
                        }
                    }
                }
                .frame(height: 14)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(HeartRateZone.allCases, id: \.self) { zone in
                        let duration = zoneDurationsInPeriod[zone] ?? 0
                        HStack(spacing: 10) {
                            Circle().fill(zoneColor(zone)).frame(width: 10, height: 10)
                            Text(zoneLabel(zone)).font(AppPalette.font(14)).foregroundStyle(AppPalette.textPrimary)
                            Spacer()
                            Text(durationLabel(duration)).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                }
            } else {
                Text("Noch keine Herzfrequenzdaten in diesem Zeitraum.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .padding(20)
        .playfulCard()
    }

    private var typeDistributionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Verteilung nach Art").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)

            if typeDistribution.isEmpty {
                Text("Noch keine Workouts in diesem Zeitraum.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                ForEach(typeDistribution, id: \.type) { entry in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(entry.type.label).font(AppPalette.font(14, .semibold)).foregroundStyle(AppPalette.textPrimary)
                            Spacer()
                            Text("\(entry.count) × · \(durationLabel(entry.minutes))").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.white.opacity(0.06))
                                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(entry.type.color)
                                    .frame(width: geo.size.width * CGFloat(entry.minutes) / CGFloat(typeDistributionMax))
                            }
                        }
                        .frame(height: 8)
                    }
                }
            }
        }
        .padding(20)
        .playfulCard()
    }

    private var consistencySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Konsistenz").font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text("Trainingstage, heller = höhere Belastung").font(AppPalette.font(13)).foregroundStyle(AppPalette.textSecondary)
            }

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text("").frame(width: 40)
                    ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) { symbol in
                        Text(symbol)
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(consistencyWeeks, id: \.label) { week in
                    HStack(spacing: 6) {
                        Text(week.label)
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 40, alignment: .leading)
                        ForEach(Array(week.levels.enumerated()), id: \.offset) { _, level in
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(heatColor(level))
                                .frame(height: 32)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            HStack {
                Text(mostFrequentWeekday.map { "Häufigster Trainingstag: \($0)" } ?? "Noch kein klares Muster")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                HStack(spacing: 4) {
                    Text("weniger").font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(heatColor(1)).frame(width: 12, height: 12)
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(heatColor(2)).frame(width: 12, height: 12)
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(heatColor(3)).frame(width: 12, height: 12)
                    Text("mehr").font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
                }
            }
        }
        .padding(20)
        .playfulCard()
    }
}

// MARK: - Hilfsfunktionen

private func hoursMinutesLabel(_ minutes: Int) -> String {
    let h = minutes / 60
    let m = minutes % 60
    return String(format: "%d:%02d", h, m)
}

private func hoursMinutesLongLabel(_ minutes: Int) -> String {
    let h = minutes / 60
    let m = minutes % 60
    if h == 0 { return "\(m) min" }
    return m == 0 ? "\(h) h" : "\(h) h \(m) min"
}

private func durationLabel(_ interval: TimeInterval) -> String {
    let totalMinutes = Int((interval / 60).rounded())
    return hoursMinutesLongLabel(totalMinutes)
}

private func durationLabel(_ minutes: Int) -> String {
    hoursMinutesLongLabel(minutes)
}

// MARK: - Kleine Bausteine

private struct DevStatTile: View {
    let label: String
    let value: String
    let valueUnit: String?
    let caption: String
    var captionColor: Color = AppPalette.textSecondary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(AppPalette.font(24, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                if let valueUnit {
                    Text(valueUnit)
                        .font(AppPalette.font(14, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Text(caption)
                .font(AppPalette.font(12.5, .semibold))
                .foregroundStyle(captionColor)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

private struct TrendRow: View {
    let model: TrainingDevelopmentView.TrendRowModel

    private var iconName: String {
        switch model.direction {
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .stable: return "arrow.right"
        }
    }
    private var iconColor: Color {
        switch model.direction {
        case .stable: return AppPalette.textSecondary
        default: return model.isFavorable ? AppPalette.fillSuccess : AppPalette.accentRed
        }
    }
    private var iconBackground: Color {
        switch model.direction {
        case .stable: return Color.white.opacity(0.06)
        default: return model.isFavorable ? AppPalette.fillSuccess.opacity(0.14) : AppPalette.accentRed.opacity(0.14)
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(iconBackground)
                Image(systemName: iconName).font(.system(size: 15, weight: .bold)).foregroundStyle(iconColor)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(AppPalette.font(15, .semibold)).foregroundStyle(AppPalette.textPrimary)
                Text(model.previousLabel).font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textSecondary)
            }
            Spacer()
            Text(model.valueLabel).font(AppPalette.font(15.5, .bold)).foregroundStyle(AppPalette.textPrimary)
        }
        .padding(.vertical, 10)
    }
}

/// Einfacher Flächen-/Linien-Chart für die Trainingsbelastung (akut vs. chronisch, 8 Stützpunkte über
/// die letzten 4 Wochen).
private struct TrainingLoadChartView: View {
    let points: [(acute: Double, chronic: Double)]
    private let height: CGFloat = 120

    /// Antippen/Wischen zeigt akute und chronische Belastung am jeweiligen Stützpunkt (alle 4 Tage).
    @State private var scrub: Double?
    private var selected: Int? {
        guard let scrub, points.count > 1 else { return nil }
        return min(points.count - 1, max(0, Int((scrub * Double(points.count - 1)).rounded())))
    }

    private var maxValue: Double {
        max(points.map(\.acute).max() ?? 0, points.map(\.chronic).max() ?? 0, 1)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let stepX = points.count > 1 ? width / CGFloat(points.count - 1) : width
            let acutePoints = points.enumerated().map { index, point in
                CGPoint(x: CGFloat(index) * stepX, y: height - CGFloat(point.acute / maxValue) * height)
            }
            let chronicPoints = points.enumerated().map { index, point in
                CGPoint(x: CGFloat(index) * stepX, y: height - CGFloat(point.chronic / maxValue) * height)
            }

            ZStack {
                if let first = acutePoints.first {
                    Path { path in
                        path.move(to: CGPoint(x: first.x, y: height))
                        for point in acutePoints { path.addLine(to: point) }
                        if let last = acutePoints.last { path.addLine(to: CGPoint(x: last.x, y: height)) }
                        path.closeSubpath()
                    }
                    .fill(AppPalette.fillSuccess.opacity(0.1))
                }

                if let first = chronicPoints.first {
                    Path { path in
                        path.move(to: first)
                        for point in chronicPoints.dropFirst() { path.addLine(to: point) }
                    }
                    .stroke(style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .foregroundStyle(Color.white.opacity(0.35))
                }

                if let first = acutePoints.first {
                    Path { path in
                        path.move(to: first)
                        for point in acutePoints.dropFirst() { path.addLine(to: point) }
                    }
                    .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }

                if let selected, acutePoints.indices.contains(selected) {
                    Rectangle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 1, height: height)
                        .position(x: acutePoints[selected].x, y: height / 2)
                    Circle().fill(Color.white.opacity(0.6)).frame(width: 8, height: 8).position(chronicPoints[selected])
                    Circle()
                        .fill(AppPalette.fillSuccess)
                        .overlay(Circle().stroke(AppPalette.bgApp, lineWidth: 2))
                        .frame(width: 12, height: 12)
                        .position(acutePoints[selected])
                } else if let last = acutePoints.last {
                    Circle().fill(AppPalette.fillSuccess).frame(width: 9, height: 9).position(last)
                }
            }
        }
        .frame(height: height)
        .chartScrub($scrub)
        .overlay {
            if let selected, points.count > 1 {
                let daysAgo = (points.count - 1 - selected) * 4
                TooltipLayer(
                    anchor: Double(selected) / Double(points.count - 1),
                    title: daysAgo == 0 ? "Heute" : "vor \(daysAgo) Tagen",
                    lines: [
                        TooltipLine(text: "Akut \(Int(points[selected].acute.rounded()))", color: AppPalette.fillSuccess),
                        TooltipLine(text: "Chronisch \(Int(points[selected].chronic.rounded()))", color: AppPalette.textSecondary),
                    ],
                    yOffset: -30
                )
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

#Preview {
    TrainingDevelopmentView(store: TrainingAvatarStore(), goalsStore: FitnessGoalsStore(), strainHistory: [], recoveryHistory: [])
}
