import SwiftUI

/// Vollbild-Unterseite "Trainingsentwicklung" (Overhaul nach Vorlage): Zeitraum 4 W / 3 M / 6 M / 1 J,
/// Trends ggü. der Vorperiode (Einheiten, Trainingszeit, Kraftzuwachs, Ø Dauer mit Sparklines), Einheiten
/// pro Woche nach Art mit Ziel-Linie und Einordnung, Kraft-Fortschritt pro Übung (Bestwerte, steigend,
/// stagniert, Filter nach Vorlage, ausgewählte Übung mit e1RM-Verlauf und Empfehlung fürs nächste Mal,
/// Übungsliste mit Sparklines), neue Bestwerte und Herzfrequenzzonen. Antippen von "Details" oder eines
/// Bestwerts öffnet die Übungs-Detailseite (`ExerciseDetailView`). Alles aus echten Werten berechnet.
struct TrainingDevelopmentView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]

    @Environment(\.dismiss) private var dismiss
    @State private var period: Period = .fourWeeks
    /// Antippen/Wischen im Diagramm "Einheiten pro Woche".
    @State private var weeklyScrub: Double?
    /// Vorlagen-Filter der Übungsliste (`nil` = Alle).
    @State private var groupFilter: String?
    @State private var selectedExercise: String?
    @State private var cardMetric: ProgressMetric = .e1rm
    /// Geöffnete Übungs-Detailseite.
    @State private var detailExercise: String?
    /// Eigene Seite "Kraft · Fortschritt pro Übung".
    @State private var showingStrength = false
    /// Teil 12: Bildschirm-Rahmen der angetippten Karte/Zeile ("Karte wird Seite").
    @State private var strengthSource: CGRect?
    @State private var detailSource: CGRect?
    /// Zwischengespeicherter Kraft-Fortschritt – neu nur, wenn sich Einheiten oder Vorlagen ändern.
    @State private var progressMemo = ExerciseProgressMemo()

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
            case .threeMonths: return 91
            case .sixMonths: return 182
            case .oneYear: return 365
            }
        }
        var caption: String {
            switch self {
            case .fourWeeks: return "Letzte 4 Wochen"
            case .threeMonths: return "Letzte 3 Monate"
            case .sixMonths: return "Letzte 6 Monate"
            case .oneYear: return "Letztes Jahr"
            }
        }
        var within: String {
            switch self {
            case .fourWeeks: return "in 4 Wochen"
            case .threeMonths: return "in 3 Monaten"
            case .sixMonths: return "in 6 Monaten"
            case .oneYear: return "in 12 Monaten"
            }
        }
    }

    private var calendar: Calendar { DateHelpers.mondayFirstCalendar }
    private var periodEnd: Date { Date() }
    private var periodStart: Date { calendar.date(byAdding: .day, value: -period.days, to: periodEnd) ?? periodEnd }
    private var previousPeriodStart: Date { calendar.date(byAdding: .day, value: -period.days, to: periodStart) ?? periodStart }

    /// Manuell erfasste Einheiten UND automatisch aus Apple Health erkannte Workouts (siehe
    /// `WorkoutDisplayEntry`), damit z.B. Läufe der Uhr mitzählen.
    private var allEntries: [WorkoutDisplayEntry] {
        WorkoutDisplayEntry.combined(store: store, strainHistory: strainHistory)
    }

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)

            VStack(spacing: 16) {
                VStack(spacing: 16) {
                    DetailHeader(title: "Trainingsentwicklung", dateText: period.caption, info: .development) { dismiss() }
                        .fadeUp(0)
                    FullWidthSegmented(options: Period.allCases.map { (value: $0, label: $0.label) }, selection: $period)
                        .fadeUp(1)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                FocusStackView(sections: sections, bottomReserve: 20)
            }
            .scaleEffect(detailExercise == nil && !showingStrength ? 1 : 0.96)
            .opacity(detailExercise == nil && !showingStrength ? 1 : 0.6)

            if showingStrength {
                strengthPage(progressList: exerciseProgress)
                    .transition(strengthSource.map { AnyTransition.cardReveal(from: $0) } ?? .move(edge: .trailing))
                    .zIndex(1)
            }

            if let name = detailExercise, let progress = exerciseProgress.first(where: { $0.name == name }) {
                ExerciseDetailView(progress: progress, store: store) {
                    withAnimation(detailSource == nil ? PremiumMotion.pop : CardMotion.close) { detailExercise = nil }
                }
                .transition(detailSource.map { AnyTransition.cardReveal(from: $0) } ?? .move(edge: .trailing))
                .zIndex(2)
            }
        }
        .background(AppPalette.bgApp.ignoresSafeArea())
        // Frag AyriAI von der Übungsseite aus (Blatt muss von dieser Vollbild-Seite aus erscheinen).
        .askAyriPresenter()
    }

    /// Bereiche im Fokus-Modus: Trends, Wochen-Diagramm, Einstieg zur Kraft-Seite und Herzfrequenzzonen. Zeitraum-Umschalter und Kopf bleiben fest oben.
    private var sections: [FocusSection] {
        let entries = allEntries
        let current = entries.filter { $0.date >= periodStart && $0.date <= periodEnd }
        let previous = entries.filter { $0.date >= previousPeriodStart && $0.date < periodStart }
        let progressList = exerciseProgress
        let color = AppPalette.fillSuccess

        var list: [FocusSection] = [
            FocusSection("Trends", color: color) {
                trendsSection(current: current, previous: previous, progressList: progressList).fadeUp(2)
            },
            FocusSection("Einheiten", color: color) {
                weeklyCard(entries: entries, current: current, previous: previous).fadeUp(3)
            },
        ]
        // Kraft-Fortschritt pro Übung liegt auf einer eigenen Seite (normales Scrollen).
        list.append(FocusSection("Kraft", color: color) { strengthEntryCard(progressList: progressList).fadeUp(4) })
        list.append(FocusSection("Zonen", color: color) { heartRateZonesCard.fadeUp(5) })
        return list
    }

    // MARK: - Trends

    private func trendsSection(current: [WorkoutDisplayEntry], previous: [WorkoutDisplayEntry], progressList: [ExerciseProgress]) -> some View {
        let buckets = trendBuckets(current)
        let minutes = current.reduce(0) { $0 + $1.durationMinutes }
        let previousMinutes = previous.reduce(0) { $0 + $1.durationMinutes }
        let unitDelta = current.count - previous.count
        let minutesPercent: Int? = previousMinutes > 0
            ? Int(((Double(minutes) - Double(previousMinutes)) / Double(previousMinutes) * 100).rounded()) : nil
        let average = current.isEmpty ? 0 : minutes / current.count
        let previousAverage = previous.isEmpty ? 0 : previousMinutes / previous.count
        let strength = strengthGain(progressList)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Trends")
                    .font(AppPalette.font(22, .bold))
                    .tracking(-0.4)
                    .foregroundStyle(AppPalette.textPrimary)
                Text("\(period.caption) im Vergleich zur Vorperiode")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.horizontal, 4)
            .padding(.top, 8)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                TrendTile(
                    label: "Einheiten", value: "\(current.count)", unit: nil,
                    values: buckets.map { Double($0.count) }, color: AppPalette.fillSuccess,
                    caption: previous.isEmpty && current.isEmpty ? "–" : (unitDelta == 0 ? "wie Vorperiode" : "\(unitDelta > 0 ? "+" : "−")\(abs(unitDelta)) ggü. Vorperiode"),
                    captionColor: deltaColor(Double(unitDelta))
                )
                TrendTile(
                    label: "Trainingszeit", value: DevFormat.hoursMinutes(minutes), unit: "h",
                    values: buckets.map { Double($0.minutes) }, color: AppPalette.accentBlue,
                    caption: minutesPercent.map { DevFormat.signedPercent(Double($0)) } ?? "–",
                    captionColor: deltaColor(Double(minutesPercent ?? 0))
                )
                TrendTile(
                    label: "Kraftzuwachs",
                    value: strength.map { ($0.percent >= 0 ? "+" : "−") + "\(Int(abs($0.percent).rounded()))" } ?? "–",
                    unit: strength == nil ? nil : "%",
                    values: strength?.curve ?? [], color: AppPalette.age,
                    caption: strength == nil ? "Noch keine Kraftdaten" : "Ø e1RM aller Übungen",
                    captionColor: strength == nil ? AppPalette.textMuted : AppPalette.fillSuccess
                )
                TrendTile(
                    label: "Ø Dauer", value: current.isEmpty ? "–" : "\(average)", unit: current.isEmpty ? nil : "min",
                    values: buckets.compactMap { $0.count > 0 ? Double($0.minutes) / Double($0.count) : nil },
                    color: AppPalette.accentCoral,
                    caption: previous.isEmpty || current.isEmpty ? "–" : (average == previousAverage ? "±0 min" : "\(average > previousAverage ? "+" : "−")\(abs(average - previousAverage)) min"),
                    captionColor: deltaColor(Double(average - previousAverage))
                )
            }
        }
    }

    private func deltaColor(_ delta: Double) -> Color {
        if delta > 0 { return AppPalette.fillSuccess }
        if delta < 0 { return AppPalette.accentCoral }
        return AppPalette.textSecondary
    }

    /// Acht gleich lange Abschnitte des Zeitraums (Grundlage der Sparklines).
    private func trendBuckets(_ entries: [WorkoutDisplayEntry]) -> [(count: Int, minutes: Int)] {
        let span = periodEnd.timeIntervalSince(periodStart) / 8
        return (0..<8).map { index -> (count: Int, minutes: Int) in
            let start = periodStart.addingTimeInterval(span * Double(index))
            let end = start.addingTimeInterval(span)
            let inBucket = entries.filter { $0.date >= start && ($0.date < end || (index == 7 && $0.date <= end)) }
            return (inBucket.count, inBucket.reduce(0) { $0 + $1.durationMinutes })
        }
    }

    /// Ø Veränderung des e1RM aller Übungen mit mindestens zwei Einheiten im Zeitraum (erste → letzte),
    /// dazu der Verlauf (je Abschnitt Ø relativer Stand aller Übungen) für die Sparkline.
    private func strengthGain(_ list: [ExerciseProgress]) -> (percent: Double, curve: [Double])? {
        let weighted = list.compactMap { progress -> [ExerciseSessionStat]? in
            let inPeriod = progress.sessions.filter { $0.date >= periodStart && !$0.isBodyweight && $0.e1RM > 0 }
            return inPeriod.count >= 2 ? inPeriod : nil
        }
        guard !weighted.isEmpty else { return nil }
        let changes = weighted.map { ($0.last!.e1RM - $0.first!.e1RM) / $0.first!.e1RM * 100 }
        let percent = changes.reduce(0, +) / Double(changes.count)
        let span = periodEnd.timeIntervalSince(periodStart) / 8
        let curve: [Double] = (0..<8).map { index -> Double in
            let end = periodStart.addingTimeInterval(span * Double(index + 1))
            let ratios = weighted.map { sessions -> Double in
                let base = sessions.first!.e1RM
                let latest = sessions.last { $0.date <= end } ?? sessions.first!
                return latest.e1RM / base
            }
            return ratios.reduce(0, +) / Double(ratios.count)
        }
        return (percent, curve)
    }

    // MARK: - Einheiten pro Woche

    private struct BarBucket: Identifiable {
        let id: Int
        let start: Date
        let label: String
        let kraft: Int
        let cardio: Int
        let mobility: Int
        var total: Int { kraft + cardio + mobility }
    }

    /// 4 W: 4 Wochen, 3 M: 13 Wochen, 6 M: 26 Wochen, 1 J: 12 Monate.
    private func barBuckets(_ entries: [WorkoutDisplayEntry]) -> [BarBucket] {
        let byMonth = period == .oneYear
        let count: Int
        switch period {
        case .fourWeeks: count = 4
        case .threeMonths: count = 13
        case .sixMonths: count = 26
        case .oneYear: count = 12
        }
        let component: Calendar.Component = byMonth ? .month : .weekOfYear
        guard let currentStart = calendar.dateInterval(of: component, for: Date())?.start else { return [] }
        return (0..<count).compactMap { index -> BarBucket? in
            let offset = index - (count - 1)
            guard let start = calendar.date(byAdding: component, value: offset, to: currentStart),
                  let end = calendar.date(byAdding: component, value: 1, to: start) else { return nil }
            let inBucket = entries.filter { $0.date >= start && $0.date < end }
            let label = byMonth ? Self.monthFormatter.string(from: start).replacingOccurrences(of: ".", with: "") : DevFormat.shortDate(start)
            return BarBucket(
                id: index, start: start, label: label,
                kraft: inBucket.filter { $0.type.group == .kraft }.count,
                cardio: inBucket.filter { $0.type.group == .cardio }.count,
                mobility: inBucket.filter { $0.type.group == .mobility }.count
            )
        }
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "MMM"
        return formatter
    }()

    private func weeklyCard(entries: [WorkoutDisplayEntry], current: [WorkoutDisplayEntry], previous: [WorkoutDisplayEntry]) -> some View {
        let buckets = barBuckets(entries)
        let goal = period == .oneYear ? Double(goalsStore.targetWeeklyWorkouts) * 4.35 : Double(goalsStore.targetWeeklyWorkouts)
        let maxValue = max(Double(buckets.map(\.total).max() ?? 0), goal, 1) * 1.1
        let chartHeight: CGFloat = 150
        let selected = scrubIndex(weeklyScrub, count: buckets.count)
        let compact = buckets.count <= 6

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(period == .oneYear ? "Einheiten pro Monat" : "Einheiten pro Woche")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("gestrichelt: Ziel")
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
            }

            GeometryReader { geo in
                let spacing: CGFloat = compact ? 18 : (buckets.count > 20 ? 4 : 8)
                let barWidth = max(4, (geo.size.width - 12 - spacing * CGFloat(max(buckets.count - 1, 0))) / CGFloat(max(buckets.count, 1)))
                let radius = min(8, barWidth / 2)
                let unit = chartHeight / CGFloat(maxValue)
                ZStack(alignment: .bottomLeading) {
                    HStack(alignment: .bottom, spacing: spacing) {
                        ForEach(buckets) { bucket in
                            VStack(spacing: 3) {
                                segment(bucket.mobility, color: AppPalette.accentBlue, unit: unit, radius: radius)
                                segment(bucket.cardio, color: AppPalette.accentCoral, unit: unit, radius: radius)
                                segment(bucket.kraft, color: AppPalette.fillSuccess.opacity(0.85), unit: unit, radius: radius)
                            }
                            .frame(width: barWidth)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .growY()
                            .opacity(selected == nil || selected == bucket.id ? 1 : 0.35)
                        }
                    }
                    .padding(.horizontal, 6)

                    Rectangle()
                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Color.white.opacity(0.35))
                        .frame(height: 1)
                        .offset(y: -CGFloat(goal) * unit)
                }
            }
            .frame(height: chartHeight)
            .chartScrub($weeklyScrub)
            .overlay {
                if let selected, buckets.indices.contains(selected) {
                    let bucket = buckets[selected]
                    TooltipLayer(
                        anchor: (Double(selected) + 0.5) / Double(buckets.count),
                        title: (period == .oneYear ? bucket.label : "Woche ab \(bucket.label)") + " · \(bucket.total)",
                        lines: [
                            TooltipLine(text: "Kraft \(bucket.kraft)", color: AppPalette.fillSuccess),
                            TooltipLine(text: "Cardio \(bucket.cardio)", color: AppPalette.accentCoral),
                            TooltipLine(text: "Mobility \(bucket.mobility)", color: AppPalette.accentBlue),
                        ],
                        yOffset: -10
                    )
                }
            }
            .appHaptic(.selection, trigger: selected)
            .animation(.easeOut(duration: 0.18), value: selected)

            if compact {
                HStack(spacing: 18) {
                    ForEach(buckets) { bucket in
                        VStack(spacing: 2) {
                            Text("\(bucket.total)")
                                .font(AppPalette.font(13, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(bucket.label)
                                .font(AppPalette.font(11))
                                .foregroundStyle(AppPalette.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 6)
                .monospacedDigit()
            } else {
                let picks = [0, buckets.count / 3, 2 * buckets.count / 3, buckets.count - 1]
                HStack {
                    ForEach(Array(picks.enumerated()), id: \.offset) { position, index in
                        if buckets.indices.contains(index) {
                            Text(buckets[index].label)
                                .frame(maxWidth: .infinity, alignment: position == 0 ? .leading : (position == picks.count - 1 ? .trailing : .center))
                        }
                    }
                }
                .font(AppPalette.font(11))
                .foregroundStyle(AppPalette.textMuted)
            }

            HStack(spacing: 16) {
                legend(AppPalette.fillSuccess, "Kraft")
                legend(AppPalette.accentCoral, "Cardio")
                legend(AppPalette.accentBlue, "Mobility")
            }

            InsightBox(text: weeklyInsight(current: current, previous: previous))
        }
        .playfulCard()
    }

    @ViewBuilder
    private func segment(_ count: Int, color: Color, unit: CGFloat, radius: CGFloat) -> some View {
        if count > 0 {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(color)
                .frame(height: max(CGFloat(count) * unit - 3, 6))
        }
    }

    private func legend(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 8, height: 8)
            Text(label).font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
        }
    }

    private func weeklyInsight(current: [WorkoutDisplayEntry], previous: [WorkoutDisplayEntry]) -> String {
        guard !current.isEmpty else { return "In diesem Zeitraum gibt es noch keine Einheiten – trag dein nächstes Workout ein." }
        let minutes = current.reduce(0) { $0 + $1.durationMinutes }
        let previousMinutes = previous.reduce(0) { $0 + $1.durationMinutes }
        var parts: [String] = []
        if previousMinutes > 0 {
            let change = Double(minutes - previousMinutes) / Double(previousMinutes)
            if change > 0.05 { parts.append("Mehr Trainingszeit als in der Vorperiode.") }
            else if change < -0.05 { parts.append("Weniger Trainingszeit als in der Vorperiode.") }
            else { parts.append("Trainingszeit stabil zur Vorperiode.") }
        }
        let goal = goalsStore.targetWeeklyWorkouts
        guard let firstWeek = calendar.dateInterval(of: .weekOfYear, for: periodStart)?.start else { return parts.joined(separator: " ") }
        var weeks: [Date] = []
        var cursor = firstWeek
        while cursor <= periodEnd, weeks.count < 60 {
            weeks.append(cursor)
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) else { break }
            cursor = next
        }
        // Die laufende Woche zählt erst, wenn sie das Ziel schon erreicht hat.
        let completed = weeks.filter { week in
            (calendar.dateInterval(of: .weekOfYear, for: week)?.end ?? week) <= Date() || store.doneCount(inWeekOf: week) >= goal
        }
        let met = completed.filter { store.doneCount(inWeekOf: $0) >= goal }.count
        if !completed.isEmpty, goal > 0 {
            if met == completed.count {
                parts.append("Das Wochenziel hast du in allen \(completed.count) Wochen erreicht – stark.")
            } else {
                parts.append("Das Wochenziel hast du in \(met) von \(completed.count) Wochen erreicht – eine kurze Zusatzeinheit pro Woche würde reichen.")
            }
        }
        return parts.joined(separator: " ")
    }

    // MARK: - Kraft · Fortschritt pro Übung

    private var exerciseProgress: [ExerciseProgress] {
        progressMemo.progress(store: store)
    }

    /// Übungs-Detailseite öffnen – sie wächst aus der angetippten Zeile (Teil 12).
    private func openExercise(_ name: String, from sourceID: String) {
        detailSource = CardFrames.shared.frames[sourceID]
        withAnimation(detailSource == nil ? PremiumMotion.push : CardMotion.open) { detailExercise = name }
    }

    /// Übungen mit mindestens einer Einheit im Zeitraum.
    private func activeExercises(_ list: [ExerciseProgress]) -> [ExerciseProgress] {
        list.filter { ($0.last?.date ?? .distantPast) >= periodStart }
    }

    private func groupName(_ progress: ExerciseProgress) -> String { progress.group ?? "Weitere" }

    /// Einstieg in die Kraft-Seite: kompakte Karte mit Kennzahlen, Tippen öffnet die Seite.
    private func strengthEntryCard(progressList: [ExerciseProgress]) -> some View {
        let active = activeExercises(progressList)
        let bests = active.reduce(0) { $0 + $1.prCount(since: periodStart) }
        return Button {
            strengthSource = CardFrames.shared.frames["dev/strength"]
            withAnimation(strengthSource == nil ? PremiumMotion.push : CardMotion.open) { showingStrength = true }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.fillSuccess.opacity(0.14), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Kraft · Fortschritt pro Übung")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(active.isEmpty
                         ? "Noch keine Krafteinheiten \(period.within)"
                         : "\(active.count) Übungen · \(bests) \(bests == 1 ? "neuer Bestwert" : "neue Bestwerte")")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(18)
            .playfulCard(padding: 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .cardFrame("dev/strength")
    }

    /// Eigene Seite "Kraft · Fortschritt pro Übung" mit normalem Scrollen: Kennzahlen, Gruppen-Chips,
    /// gewählte Übung, Übungslisten je Gruppe und neue Bestwerte.
    private func strengthPage(progressList: [ExerciseProgress]) -> some View {
        let active = activeExercises(progressList)
        let groups = active.reduce(into: [String]()) { result, progress in
            let name = groupName(progress)
            if !result.contains(name) { result.append(name) }
        }
        let filtered = active.filter { groupFilter == nil || groupName($0) == groupFilter }
        let selected = filtered.first { $0.name == selectedExercise } ?? filtered.first

        return ZStack {
            ScreenGlow(style: .home)
            VStack(spacing: 0) {
                DetailHeader(title: "Kraft", dateText: period.caption, info: .exercise) {
                    withAnimation(strengthSource == nil ? PremiumMotion.pop : CardMotion.close) { showingStrength = false }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 8)

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Letzte 8 Einheiten je Übung · tippe eine Übung an")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                                .padding(.horizontal, 4)

                            if active.isEmpty {
                                Text("In diesem Zeitraum gibt es noch keine Krafteinheiten mit abgehakten Sätzen.")
                                    .font(AppPalette.font(14))
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .subTile(padding: 16)
                            } else {
                                summaryTiles(active)

                                ScrollView(.horizontal) {
                                    HStack(spacing: 8) {
                                        chip("Alle", isActive: groupFilter == nil) { groupFilter = nil }
                                        ForEach(groups, id: \.self) { group in
                                            chip(group, isActive: groupFilter == group) { groupFilter = group }
                                        }
                                    }
                                    .padding(.horizontal, 1)
                                }
                                .scrollIndicators(.hidden)

                                if let selected {
                                    selectedCard(selected)
                                        .id("exerciseCard")
                                }

                                ForEach(groups.filter { groupFilter == nil || $0 == groupFilter }, id: \.self) { group in
                                    VStack(alignment: .leading, spacing: 10) {
                                        PremiumLabel(text: group)
                                            .padding(.horizontal, 4)
                                            .padding(.top, 6)
                                        GroupList {
                                            let rows = filtered.filter { groupName($0) == group }
                                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, progress in
                                                if index > 0 { GroupDivider(inset: 18) }
                                                exerciseRow(progress, isSelected: progress.name == selected?.name) {
                                                    withAnimation(.premium(0.35)) { selectedExercise = progress.name }
                                                    withAnimation(PremiumMotion.ease(0.6)) { proxy.scrollTo("exerciseCard", anchor: .top) }
                                                }
                                            }
                                        }
                                    }
                                }

                                newBestsSection(active)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 48)
                        .animation(.premium(0.35), value: groupFilter)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .background(AppPalette.bgApp.ignoresSafeArea())
        // Vom linken Rand wischen = zurück (wie bei den übrigen Unterseiten).
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { value in
                    if value.startLocation.x < 30, value.translation.width > 80, abs(value.translation.height) < 90 {
                        withAnimation(strengthSource == nil ? PremiumMotion.pop : CardMotion.close) { showingStrength = false }
                    }
                }
        )
    }

    private func summaryTiles(_ list: [ExerciseProgress]) -> some View {
        let bests = list.reduce(0) { $0 + $1.prCount(since: periodStart) }
        let comparable = list.filter { $0.sessions.count >= 2 }
        let rising = comparable.filter { $0.status == .best || $0.status == .rising }.count
        let stagnant = comparable.filter { $0.status == .stagnant }
        return HStack(spacing: 8) {
            summaryTile(label: "Bestwerte", value: "\(bests)", suffix: nil, color: AppPalette.fillSuccess, caption: period.within)
            summaryTile(label: "Steigend", value: "\(rising)", suffix: " / \(comparable.count)", color: AppPalette.textPrimary, caption: "Übungen")
            summaryTile(label: "Stagniert", value: "\(stagnant.count)", suffix: nil, color: AppPalette.age,
                        caption: stagnant.first.map { $0.name } ?? "keine")
        }
    }

    private func summaryTile(label: String, value: String, suffix: String?, color: Color, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: label, size: 9.5)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value)
                    .font(AppPalette.font(26, .light))
                    .foregroundStyle(color)
                if let suffix {
                    Text(suffix)
                        .font(AppPalette.font(13, .medium))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .monospacedDigit()
            Text(caption)
                .font(AppPalette.font(11.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subTile(padding: 14)
    }

    private func chip(_ title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(isActive ? AppPalette.fillSuccess : AppPalette.textPrimary)
                .padding(.horizontal, 18)
                .frame(height: 40)
                .background(isActive ? AppPalette.fillSuccess.opacity(0.12) : Color.white.opacity(0.05), in: Capsule())
                .overlay(Capsule().strokeBorder(isActive ? AppPalette.fillSuccess.opacity(0.45) : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .appHaptic(.selection, trigger: isActive)
    }

    // MARK: Ausgewählte Übung

    private func selectedCard(_ progress: ExerciseProgress) -> some View {
        let metrics: [ProgressMetric] = progress.isBodyweight ? [.reps, .volume] : [.e1rm, .topSet, .volume]
        let metric = metrics.contains(cardMetric) ? cardMetric : metrics[0]
        let recent = progress.recent
        let values = recent.map { metric.value($0) }
        let first = values.first ?? 0, last = values.last ?? 0
        let delta = last - first
        let percent = first > 0 ? delta / first * 100 : 0

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(progress.name)
                        .font(AppPalette.font(20, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    if !progress.subtitle.isEmpty {
                        Text(progress.subtitle)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
                Spacer()
                Button {
                    openExercise(progress.name, from: "dev/details")
                } label: {
                    HStack(spacing: 4) {
                        Text("Details").font(AppPalette.font(14, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .cardFrame("dev/details")
            }

            FullWidthSegmented(
                options: metrics.map { (value: $0, label: $0.label) },
                selection: Binding(get: { metric }, set: { cardMetric = $0 })
            )

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(metric.format(last, bodyweight: progress.isBodyweight))
                    .font(AppPalette.font(56, .ultraLight))
                    .tracking(-2.5)
                    .foregroundStyle(AppPalette.textPrimary)
                    .contentTransition(.numericText())
                Text(metric.unit(bodyweight: progress.isBodyweight))
                    .font(AppPalette.font(15, .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer(minLength: 4)
                if values.count >= 2 {
                    Text("\(delta >= 0 ? "+" : "−")\(metric.format(abs(delta), bodyweight: progress.isBodyweight))\(progress.isBodyweight || metric == .reps ? "" : " kg") · \(DevFormat.signedPercent(percent))")
                        .font(AppPalette.font(13, .bold))
                        .foregroundStyle(delta > 0 ? AppPalette.fillSuccess : (delta < 0 ? AppPalette.accentCoral : AppPalette.age))
                        .monospacedDigit()
                }
            }

            ProgressLineChart(
                values: values,
                dates: recent.map(\.date),
                prFlags: recent.map(\.isPR),
                height: 150,
                format: { metric.format($0, bodyweight: progress.isBodyweight) },
                unit: metric.unit(bodyweight: progress.isBodyweight)
            )
            .id("\(progress.name)-\(metric.rawValue)")

            HStack(spacing: 6) {
                Circle().fill(AppPalette.fillSuccess).frame(width: 8, height: 8)
                Text("Bestwert erreicht").font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
            }

            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    PremiumLabel(text: "Bester Satz", size: 9.5)
                    if let best = progress.heaviestSet {
                        Text("\(best.set.longText) · \(DevFormat.shortDate(best.date))")
                            .font(AppPalette.font(14.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .subTile(padding: 14)

                VStack(alignment: .leading, spacing: 10) {
                    PremiumLabel(text: "Letzte Einheit", size: 9.5)
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(Array((progress.last?.sets ?? []).enumerated()), id: \.offset) { _, set in
                            Text(set.shortText)
                                .font(AppPalette.font(12.5, .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(.horizontal, 8)
                                .frame(height: 26)
                                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .subTile(padding: 14)
            }

            if let suggestion = progress.suggestion {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppPalette.age)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 5) {
                        PremiumLabel(text: "Nächstes Mal", color: AppPalette.age, size: 10)
                        Text(suggestion.short)
                            .font(AppPalette.font(14.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .background(AppPalette.age.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(AppPalette.age.opacity(0.2), lineWidth: 1))
            }
        }
        .playfulCard()
        .animation(.premium(0.35), value: progress.name)
    }

    // MARK: Übungsliste

    private func exerciseRow(_ progress: ExerciseProgress, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let status = progress.status
        let statusColor: Color = status == .stagnant ? AppPalette.age : (status == .falling ? AppPalette.accentCoral : AppPalette.fillSuccess)
        let percent = progress.change?.percent ?? 0
        let subtitle = progress.last.map { "\($0.topSet.longText) · \(PremiumFormat.weekdayShort($0.date))" } ?? ""

        return Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(progress.name)
                            .font(AppPalette.font(15.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                        if let badge = status.badge {
                            StatusBadge(text: badge, color: statusColor)
                        }
                    }
                    Text(subtitle)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Sparkline(values: progress.recent.map(\.primaryValue), color: statusColor)
                    .frame(width: 76, height: 24)
                Text(progress.sessions.count >= 2 ? DevFormat.signedPercent(percent) : "neu")
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(progress.sessions.count >= 2 ? statusColor : AppPalette.textMuted)
                    .monospacedDigit()
                    .frame(minWidth: 52, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 66)
            .contentShape(Rectangle())
            .overlay(alignment: .leading) {
                if isSelected {
                    Capsule()
                        .fill(AppPalette.fillSuccess)
                        .frame(width: 3)
                        .padding(.vertical, 12)
                        .transition(.opacity)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Neue Bestwerte

    @ViewBuilder
    private func newBestsSection(_ list: [ExerciseProgress]) -> some View {
        let all: [(String, ExerciseSessionStat)] = list.flatMap { progress -> [(String, ExerciseSessionStat)] in
            progress.sessions.filter { $0.isPR && $0.date >= periodStart }.map { (progress.name, $0) }
        }
        let bests = Array(all.sorted { $0.1.date > $1.1.date }.prefix(5))
        if !bests.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                PremiumLabel(text: "Neue Bestwerte")
                    .padding(.horizontal, 4)
                    .padding(.top, 6)
                GroupList {
                    ForEach(Array(bests.enumerated()), id: \.offset) { index, entry in
                        if index > 0 { GroupDivider(inset: 18) }
                        Button {
                            openExercise(entry.0, from: "dev/best-\(index)")
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppPalette.fillSuccess)
                                    .frame(width: 34, height: 34)
                                    .background(AppPalette.fillSuccess.opacity(0.12), in: Circle())
                                Text(entry.0)
                                    .font(AppPalette.font(15, .semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 6)
                                Text(entry.1.topSet.longText)
                                    .font(AppPalette.font(14, .bold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .monospacedDigit()
                                Text(DevFormat.weekdayDate(entry.1.date))
                                    .font(AppPalette.font(12.5))
                                    .foregroundStyle(AppPalette.textMuted)
                                    .frame(minWidth: 62, alignment: .trailing)
                            }
                            .padding(.horizontal, 18)
                            .frame(minHeight: 62)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .cardFrame("dev/best-\(index)")
                    }
                }
            }
        }
    }

    // MARK: - Herzfrequenzzonen

    private static func zoneLabel(_ zone: HeartRateZone) -> String {
        switch zone {
        case .zone1: return "Zone 1 · Regeneration"
        case .zone2: return "Zone 2 · Grundlage"
        case .zone3: return "Zone 3 · Aerob"
        case .zone4: return "Zone 4 · Schwelle"
        case .zone5: return "Zone 5 · Maximal"
        }
    }

    private static func zoneColor(_ zone: HeartRateZone) -> Color {
        switch zone {
        case .zone1: return Color(hex: "#8FA6F0")
        case .zone2: return AppPalette.accentBlue
        case .zone3: return AppPalette.fillSuccess
        case .zone4: return AppPalette.accentCoral
        case .zone5: return Color(hex: "#F59A8F")
        }
    }

    private var heartRateZonesCard: some View {
        var totals: [HeartRateZone: TimeInterval] = [:]
        for day in strainHistory where day.date >= periodStart && day.date <= periodEnd {
            for duration in day.zoneDurations { totals[duration.zone, default: 0] += duration.duration }
        }
        let total = totals.values.reduce(0, +)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Herzfrequenzzonen")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("alle Workouts mit Puls")
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            if total > 0 {
                GeometryReader { geo in
                    let zones = HeartRateZone.allCases.filter { (totals[$0] ?? 0) > 0 }
                    let available = geo.size.width - 3 * CGFloat(max(zones.count - 1, 0))
                    HStack(spacing: 3) {
                        ForEach(zones, id: \.self) { zone in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Self.zoneColor(zone))
                                .frame(width: max(4, available * CGFloat((totals[zone] ?? 0) / total)))
                        }
                    }
                    .growX()
                }
                .frame(height: 14)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                VStack(spacing: 0) {
                    ForEach(HeartRateZone.allCases, id: \.self) { zone in
                        HStack(spacing: 10) {
                            Circle().fill(Self.zoneColor(zone)).frame(width: 8, height: 8)
                            Text(Self.zoneLabel(zone))
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(AppPalette.textPrimary)
                            Spacer()
                            Text(DevFormat.longDuration(totals[zone] ?? 0))
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                                .monospacedDigit()
                        }
                        .frame(minHeight: 32)
                    }
                }
            } else {
                Text("Noch keine Workouts mit Puls in diesem Zeitraum.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }
}

// MARK: - Trend-Kachel

/// Kennzahl mit Sparkline: Label, Wert (dünn) + Einheit, Linie, farbige Veränderung.
private struct TrendTile: View {
    let label: String
    let value: String
    let unit: String?
    let values: [Double]
    let color: Color
    let caption: String
    let captionColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: label, size: 9.5)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(AppPalette.font(28, .light))
                    .tracking(-0.8)
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                if let unit {
                    Text(unit)
                        .font(AppPalette.font(13, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Sparkline(values: values, color: color)
                .frame(height: 34)
            Text(caption)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(captionColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subTile(padding: 14)
    }
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
@MainActor
private final class ExerciseProgressMemo {
    private var key: (history: Int, templates: Int)?
    private var cached: [ExerciseProgress] = []

    func progress(store: TrainingAvatarStore) -> [ExerciseProgress] {
        if let key, key.history == store.historyRevision, key.templates == store.templatesRevision { return cached }
        cached = ExerciseProgress.build(history: store.history, templates: store.templates)
        key = (store.historyRevision, store.templatesRevision)
        return cached
    }
}
