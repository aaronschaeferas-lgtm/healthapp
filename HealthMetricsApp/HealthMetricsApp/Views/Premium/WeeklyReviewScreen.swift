import SwiftUI

/// Unterseite "Wochenrückblick" (Briefing 6.5): Einstieg mit Headline, vier Kennzahlen gegen die Vorwoche,
/// Belastung & Erholung, Training, Schlaf-Regelmäßigkeit, Höhepunkte, Check-in-Tags und ein Fokus für die
/// nächste Woche. Alle Werte kommen aus `WeeklyReview`.
struct WeeklyReviewScreen: View {
    let review: WeeklyReview
    @ObservedObject var preferences: PremiumPreferences
    let onSetFocus: () -> Void
    let onClose: () -> Void
    /// Tage dieser Woche mit Journal-Eintrag (Planer, Tagesrückblick).
    var journalDays: Int = 0
    /// Woche noch nicht geplant → am Ende direkt "Nächste Woche planen" (ein Sonntagsablauf statt zwei).
    var onPlanWeek: (() -> Void)? = nil

    var body: some View {
        PremiumFocusScaffold(glow: .review, onClose: onClose) {
            DetailHeader(title: "Wochenrückblick", dateText: PremiumFormat.headerDate(review.weekEnd), onBack: onClose)
        } sections: {
            let color = AppPalette.fillSuccess
            FocusSection("Überblick", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    intro.fadeUp(0)
                    metricsGrid.fadeUp(1)
                }
            }
            FocusSection("Belastung", color: color) { strainRecoveryCard.fadeUp(2) }
            FocusSection("Training", color: color) { trainingCard.fadeUp(3) }
            FocusSection("Schlaf", color: color) { bedtimeCard.fadeUp(4) }
            FocusSection("Höhepunkte", color: color) { highlightsCard.fadeUp(5) }
            if !review.checkInTags.isEmpty || journalDays > 0 {
                FocusSection("Check-ins", color: color) { checkInCard.fadeUp(6) }
            }
            FocusSection("Fokus", color: AppPalette.accentBlue) { focusCard.fadeUp(6) }
        }
    }

    // MARK: - Einstieg

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(
                text: "KW \(review.weekNumber) · \(PremiumFormat.dayMonth(review.weekStart)) – \(PremiumFormat.dayMonth(review.weekEnd))",
                color: AppPalette.fillSuccess, size: 11
            )
            Text(review.headline)
                .font(AppPalette.font(32, .semibold))
                .tracking(-0.96)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(review.summary)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    // MARK: - Kennzahlen

    private var metricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            comparisonTile(
                label: "Erholung Ø", value: review.recoveryAverage.map { "\(Int($0.rounded())) %" },
                color: AppPalette.fillSuccess,
                change: difference(review.recoveryAverage, review.previousRecoveryAverage).map { ($0, "\(PremiumFormat.signed($0)) zur Vorwoche", $0 >= 0) }
            )
            comparisonTile(
                label: "Schlaf Ø", value: review.sleepAverage.map { PremiumFormat.duration($0) + " h" },
                color: AppPalette.accentBlue,
                change: difference(review.sleepAverage, review.previousSleepAverage).map { diff in
                    let text = (diff >= 0 ? "+" : "−") + PremiumFormat.duration(abs(diff)) + " zur Vorwoche"
                    return (diff, text, diff >= 0)
                }
            )
            comparisonTile(
                label: "Belastung Σ", value: review.strainSum.map { PremiumFormat.fix($0) },
                color: AppPalette.accentCoral,
                change: percentChange(review.strainSum, review.previousStrainSum).map { ($0, "\(PremiumFormat.signed($0)) % zur Vorwoche", $0 >= 0) }
            )
            comparisonTile(
                label: "Stress Ø", value: review.stressAverage.map { PremiumFormat.fix($0) },
                color: AppPalette.lilac,
                change: difference(review.stressAverage, review.previousStressAverage).map { ($0, "\(PremiumFormat.signed($0, decimals: 1)) zur Vorwoche", $0 <= 0) }
            )
        }
    }

    private func difference(_ current: Double?, _ previous: Double?) -> Double? {
        guard let current, let previous else { return nil }
        return current - previous
    }

    private func percentChange(_ current: Double?, _ previous: Double?) -> Double? {
        guard let current, let previous, previous > 0 else { return nil }
        return (current - previous) / previous * 100
    }

    /// `change`: (Differenz, Text, ist gut?) – gut = grün, schlecht = gold (bei Stress ist weniger gut).
    private func comparisonTile(label: String, value: String?, color: Color, change: (Double, String, Bool)?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: label, size: 10)
            Text(value ?? "–")
                .font(AppPalette.font(24, .regular))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let change {
                HStack(alignment: .top, spacing: 4) {
                    Image(systemName: change.0 >= 0 ? "arrow.up" : "arrow.down")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.top, 2)
                    Text(change.1)
                        .font(AppPalette.font(12, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(change.2 ? AppPalette.fillSuccess : AppPalette.gold)
            } else {
                Text("Keine Vorwoche")
                    .font(AppPalette.font(12, .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .subTile(padding: 16)
    }

    // MARK: - Belastung & Erholung

    private var strainRecoveryCard: some View {
        let pairs = review.days.enumerated().map { index, day in
            DualColumnChart.Pair(
                id: index, first: day.strain, second: day.recovery,
                label: PremiumFormat.weekdayShort(day.date), isHighlighted: true,
                tooltipTitle: "\(PremiumFormat.weekdayLong(day.date)), \(PremiumFormat.dayMonth(day.date))",
                firstText: "Belastung \(day.strain.map { PremiumFormat.fix($0) } ?? "–")",
                secondText: "Erholung \(day.recovery.map { "\(Int($0.rounded())) %" } ?? "–")"
            )
        }
        return VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Belastung & Erholung")
            DualColumnChart(pairs: pairs, firstMax: 21, secondMax: 100, firstColor: AppPalette.accentCoral.opacity(0.8), secondColor: AppPalette.fillSuccess.opacity(0.8))
            ChartLegend(items: [("Belastung", AppPalette.accentCoral), ("Erholung", AppPalette.fillSuccess)])
            if let insight = review.strainRecoveryInsight {
                InsightBox(text: insight, color: AppPalette.fillSuccess)
            }
        }
        .playfulCard()
    }

    // MARK: - Training

    private var trainingCard: some View {
        let reached = review.trainingDone >= review.trainingGoal
        let progress = review.trainingGoal > 0 ? Double(review.trainingDone) / Double(review.trainingGoal) : 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(min(progress, 1)))
                        .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(review.trainingDone)/\(review.trainingGoal)")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 4) {
                    PremiumLabel(text: reached ? "Wochenziel erreicht" : "Wochenziel", color: reached ? AppPalette.fillSuccess : AppPalette.textSecondary)
                    Text("\(PremiumFormat.duration(Double(review.trainingMinutes) * 60)) h Training")
                        .font(AppPalette.font(22, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            // Wochenplan (Teil 10): wie viele der geplanten Einheiten wirklich stattfanden.
            if let plan = WeekPlanStorage.load(weekStart: review.weekStart), plan.adoptedAt != nil, !plan.activeSessions.isEmpty {
                let planned = plan.activeSessions
                let done = planned.filter { $0.status == .done }.count
                HStack(spacing: 10) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppPalette.lilac)
                        .frame(width: 36, height: 36)
                        .background(AppPalette.lilac.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Text("Plan eingehalten: \(done) von \(planned.count) Einheiten")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer(minLength: 0)
                }
            }
            ForEach(review.trainingByType) { share in
                HStack(spacing: 14) {
                    Image(systemName: share.type.systemImage)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(share.type.color)
                        .frame(width: 36, height: 36)
                        .background(share.type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Text(share.type.label)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("· \(share.count)×")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textMuted)
                    Spacer()
                    Text(PremiumFormat.duration(Double(share.minutes) * 60) + " h")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .monospacedDigit()
                }
            }
        }
        .playfulCard()
    }

    // MARK: - Schlaf-Regelmäßigkeit

    private var bedtimeCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            CardHeader(title: "Schlaf-Regelmäßigkeit", trailing: review.bedtimeSpreadMinutes.map { "Bettzeit ± \($0) Min." })
            if review.days.contains(where: { $0.bedtimeHours != nil }), let median = review.bedtimeMedian {
                BedtimeDotsChart(days: review.days, median: median)
            } else {
                Text("Für diese Woche liegen keine Bettzeiten vor.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }

    // MARK: - Höhepunkte

    private var highlightsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Höhepunkte")
            HStack(spacing: 8) {
                highlight(label: "Erholt", day: review.mostRecovered, value: review.mostRecovered?.recovery.map { "\(Int($0.rounded())) %" }, color: AppPalette.fillSuccess)
                highlight(label: "Härtester", day: review.hardest, value: review.hardest?.strain.map { PremiumFormat.fix($0) }, color: AppPalette.accentCoral)
                highlight(label: "Ruhigster", day: review.calmest, value: review.calmest?.stress.map { "Stress \(PremiumFormat.fix($0))" }, color: AppPalette.lilac)
            }
        }
        .playfulCard()
    }

    private func highlight(label: String, day: WeeklyReview.Day?, value: String?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(day.map { PremiumFormat.weekdayLong($0.date) } ?? "–")
                .font(AppPalette.font(15.5, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value ?? "–")
                .font(AppPalette.font(13.5, .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subTile(padding: 12)
    }

    // MARK: - Check-ins

    private var checkInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(title: "Aus deinen Check-ins", trailing: "\(review.checkInDays) von 7 Tagen")
            ForEach(review.checkInTags) { tag in
                HStack(spacing: 10) {
                    Text(tag.tag)
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(index < tag.count ? tagColor(tag.tag) : Color.white.opacity(0.07))
                                .frame(width: 10, height: 10)
                        }
                    }
                    Text("\(tag.count)×")
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .frame(width: 28, alignment: .trailing)
                }
            }
            if journalDays > 0 {
                HStack(spacing: 10) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppPalette.age)
                    Text("Journal: \(journalDays) von 7 Tagen")
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                }
                .padding(.top, 2)
            }
        }
        .playfulCard()
    }

    private func tagColor(_ tag: String) -> Color {
        switch CheckInOptions.polarity(of: tag) {
        case .positive: return AppPalette.fillSuccess
        case .negative: return AppPalette.gold
        case .strongNegative: return AppPalette.accentRed
        case .neutral: return AppPalette.accentBlue
        }
    }

    // MARK: - Fokus

    private var focusCard: some View {
        let isSet = preferences.activeWeekFocus() == review.focus.title
        return VStack(alignment: .leading, spacing: 14) {
            PremiumLabel(text: "Fokus für nächste Woche", color: AppPalette.accentBlue, size: 11)
            Text(review.focus.title)
                .font(AppPalette.font(22, .bold))
                .tracking(-0.4)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(review.focus.reason)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onSetFocus) {
                HStack(spacing: 8) {
                    if isSet {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                    }
                    Text(isSet ? "Als Wochenfokus gesetzt" : "Als Wochenfokus setzen")
                        .font(AppPalette.font(16, .bold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppPalette.textPrimary.opacity(isSet ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .padding(.top, 4)
            if let onPlanWeek {
                Button(action: onPlanWeek) {
                    HStack(spacing: 8) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 14, weight: .bold))
                        Text("Nächste Woche planen")
                            .font(AppPalette.font(16, .bold))
                    }
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(22)
        .background(
            LinearGradient(colors: [AppPalette.accentBlue.opacity(0.1), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.16), lineWidth: 1))
    }
}

/// Bettzeit je Nacht als Punkt auf einer Zeitachse; Zielfenster (Median ± 30 Min.) gestrichelt hinterlegt,
/// Punkte darin blau, außerhalb gold.
private struct BedtimeDotsChart: View {
    let days: [WeeklyReview.Day]
    let median: Double

    /// Antippen/Wischen (senkrecht über die Tage) zeigt die genaue Bettzeit der Zeile.
    @State private var scrub: Double?
    private var selected: Int? { scrubIndex(scrub, count: days.count) }

    private var axis: ClosedRange<Double> {
        let values = days.compactMap(\.bedtimeHours) + [median - 0.5, median + 0.5]
        let lower = ((values.min() ?? median) * 2).rounded(.down) / 2 - 0.25
        let upper = ((values.max() ?? median) * 2).rounded(.up) / 2 + 0.25
        return lower...max(upper, lower + 2)
    }

    var body: some View {
        let axis = self.axis
        let window = (median - 0.5)...(median + 0.5)
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let labelWidth: CGFloat = 36
                let width = proxy.size.width - labelWidth
                let rowHeight: CGFloat = 28
                let x: (Double) -> CGFloat = { hours in
                    labelWidth + width * CGFloat((hours - axis.lowerBound) / (axis.upperBound - axis.lowerBound))
                }
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AppPalette.accentBlue.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(AppPalette.accentBlue.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        )
                        .frame(width: x(window.upperBound) - x(window.lowerBound), height: rowHeight * CGFloat(days.count))
                        .offset(x: x(window.lowerBound))
                    ForEach(days.indices, id: \.self) { index in
                        row(index: index, rowHeight: rowHeight, width: width, labelWidth: labelWidth, window: window, x: x)
                    }
                }
            }
            .frame(height: 28 * CGFloat(days.count))
            .chartScrub($scrub, axis: .vertical)
            .appHaptic(.selection, trigger: selected)
            .animation(.easeOut(duration: 0.18), value: selected)

            HStack {
                Text(WeeklyReview.clockText(axis.lowerBound))
                Spacer()
                Text(WeeklyReview.clockText((axis.lowerBound + axis.upperBound) / 2))
                Spacer()
                Text(WeeklyReview.clockText(axis.upperBound))
            }
            .font(AppPalette.font(11.5))
            .foregroundStyle(AppPalette.textMuted)
            .padding(.leading, 36)
        }
    }

    private func row(index: Int, rowHeight: CGFloat, width: CGFloat, labelWidth: CGFloat, window: ClosedRange<Double>, x: (Double) -> CGFloat) -> some View {
        let day = days[index]
        let isSelected = selected == index
        let isDimmed = selected != nil && !isSelected
        return ZStack(alignment: .leading) {
            Text(PremiumFormat.weekdayShort(day.date))
                .font(AppPalette.font(12.5, isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? AppPalette.textPrimary : AppPalette.textMuted)
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(width: width, height: 2)
                .offset(x: labelWidth)
            if let hours = day.bedtimeHours {
                let color = window.contains(hours) ? AppPalette.accentBlue : AppPalette.gold
                Circle()
                    .fill(color)
                    .frame(width: isSelected ? 18 : 14, height: isSelected ? 18 : 14)
                    .shadow(color: color.opacity(isSelected ? 0.6 : 0), radius: 8)
                    .opacity(isDimmed ? 0.35 : 1)
                    .offset(x: x(hours) - (isSelected ? 9 : 7))
                if isSelected {
                    Text(WeeklyReview.clockText(hours))
                        .font(AppPalette.font(12.5, .bold))
                        .foregroundStyle(color)
                        .monospacedDigit()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(AppPalette.surfaceAlt, in: Capsule())
                        .fixedSize()
                        .offset(x: x(hours) > labelWidth + width * 0.65 ? x(hours) - 62 : x(hours) + 14)
                }
            } else if isSelected {
                Text("keine Daten")
                    .font(AppPalette.font(12, .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                    .offset(x: labelWidth + 8)
            }
        }
        .frame(height: rowHeight)
        .offset(y: CGFloat(index) * rowHeight)
    }
}
