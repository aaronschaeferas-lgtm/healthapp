import SwiftUI

/// Vela · Seite „Wochenrückblick“ in Kapiteln: Einstieg (Woche, Titel, Satz), Körper (Erholung/Belastung/Schlaf Ø
/// gegen die Vorwoche, Stress, Belastung & Erholung je Tag), Training (Einheiten als Segmente, Arten), Plan (Wochenplan,
/// Journal, Check-in-Tags), Schlaf (Schlafenszeiten mit Streuung), Höhepunkte und Fokus nächste Woche; unten
/// „Nächste Woche planen“. Alle Werte kommen aus `WeeklyReview`.
struct WeeklyReviewScreen: View {
    let review: WeeklyReview
    @ObservedObject var preferences: PremiumPreferences
    let onSetFocus: () -> Void
    let onClose: () -> Void
    /// Tage dieser Woche mit Journal-Eintrag (Planer, Tagesrückblick).
    var journalDays: Int = 0
    /// Woche noch nicht geplant → am Ende direkt "Nächste Woche planen" (ein Sonntagsablauf statt zwei).
    var onPlanWeek: (() -> Void)? = nil
    var parentTitle = "Körper"

    @Environment(\.askAyri) private var askAyri

    private var ayriAction: (() -> Void)? {
        guard let action = askAyri else { return nil }
        let text = "Wochenrückblick KW \(review.weekNumber): " + review.headline + " " + review.summary
        return { action(.briefing(text)) }
    }

    var body: some View {
        VStack(spacing: 0) {
            VelaCompactHeader(
                title: "Wochenrückblick", showsTitle: false, backTitle: parentTitle, onBack: onClose,
                onAyri: ayriAction, showsDivider: false
            )
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s6) {
                    intro
                    divider
                    bodyChapter
                    divider
                    trainingChapter
                    planChapter
                    sleepChapter
                    highlightsCard
                    focusChapter
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s10)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onPlanWeek {
                Button("Nächste Woche planen", action: onPlanWeek)
                    .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s3)
                    .padding(.bottom, VelaSpace.s2)
                    .background(
                        LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.85)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea()
                    )
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(VelaColor.borderDefault).frame(height: 1)
    }

    // MARK: - Einstieg

    private var intro: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text("Woche \(review.weekNumber) · " + Self.rangeText(review.weekStart, review.weekEnd))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            Text("Wochenrückblick")
                .font(VelaFont.titleL)
                .tracking(VelaFont.tracking(forSize: 30))
                .foregroundStyle(VelaColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(review.headline)
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, VelaSpace.s3)
            Text(review.summary)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Körper

    private var strainAverage: Double? {
        let values = review.days.compactMap(\.strain)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    private var bodyChapter: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s5) {
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                statColumn(
                    label: "Erholung Ø",
                    value: review.recoveryAverage.map { VelaFormat.integer($0) },
                    delta: Self.difference(review.recoveryAverage, review.previousRecoveryAverage),
                    deltaText: { VelaFormat.integer(abs($0)) }, higherIsBetter: true
                )
                statColumn(
                    label: "Belastung Ø",
                    value: strainAverage.map { VelaFormat.decimal($0, 1) },
                    delta: Self.difference(strainAverage, review.previousStrainAverage),
                    deltaText: { VelaFormat.decimal(abs($0), 1) }, higherIsBetter: nil
                )
                statColumn(
                    label: "Schlaf Ø",
                    value: review.sleepAverage.map { PremiumFormat.duration($0) },
                    delta: Self.difference(review.sleepAverage, review.previousSleepAverage),
                    deltaText: { PremiumFormat.duration(abs($0)) }, higherIsBetter: true,
                    threshold: 10 * 60
                )
            }
            if let stress = review.stressAverage {
                stressLine(stress)
            }
            if review.days.contains(where: { $0.strain != nil || $0.recovery != nil }) {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    HStack {
                        Text("Belastung & Erholung").font(VelaFont.label).foregroundStyle(VelaColor.textPrimary)
                        Spacer()
                        legendItem("Belastung", color: VelaColor.accentStrain)
                        legendItem("Erholung", color: VelaColor.accentRecovery)
                    }
                    WeeklyStrainRecoveryBars(days: review.days)
                    if let insight = review.strainRecoveryInsight {
                        Text(insight)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// Spalte „Wert + Delta“: Pfeil + Zahl; Tide, wenn die Richtung günstig ist, Ember, wenn ungünstig, sonst neutral.
    private func statColumn(label: String, value: String?, delta: Double?, deltaText: (Double) -> String,
                            higherIsBetter: Bool?, threshold: Double = 0.5) -> some View {
        let color: Color
        let line: String
        if let delta {
            if abs(delta) < threshold {
                color = VelaColor.textTertiary
                line = "± normal"
            } else {
                line = (delta > 0 ? "↑ " : "↓ ") + deltaText(delta)
                if let higherIsBetter {
                    color = (delta > 0) == higherIsBetter ? VelaColor.stateHighText : VelaColor.stateLowText
                } else {
                    color = VelaColor.textSecondary
                }
            }
        } else {
            color = VelaColor.textTertiary
            line = "Keine Vorwoche"
        }
        return VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
            Text(value ?? "– –")
                .font(VelaFont.displayS)
                .monospacedDigit()
                .foregroundStyle(value == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(line)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func stressLine(_ stress: Double) -> some View {
        let delta = Self.difference(stress, review.previousStressAverage)
        let deltaText: String
        let color: Color
        if let delta, abs(delta) >= 0.05 {
            deltaText = (delta > 0 ? "↑ " : "↓ ") + VelaFormat.decimal(abs(delta), 1) + " zur Vorwoche"
            color = delta > 0 ? VelaColor.stateLowText : VelaColor.stateHighText
        } else {
            deltaText = delta == nil ? "" : "± wie Vorwoche"
            color = VelaColor.textTertiary
        }
        return HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
            Text("Stress Ø").font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
            Text(VelaFormat.decimal(stress, 1) + " / 3")
                .font(VelaFont.bodyM)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
            Text(StressLevel(value: stress).label).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
            Spacer(minLength: VelaSpace.s2)
            Text(deltaText).font(VelaFont.labelRegular).monospacedDigit().foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }

    private func legendItem(_ title: String, color: Color) -> some View {
        HStack(spacing: VelaSpace.s1) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
        }
    }

    // MARK: - Training

    private var trainingChapter: some View {
        let goal = max(review.trainingGoal, 1)
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Training").font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Text("\(review.trainingDone) von \(review.trainingGoal)")
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                Text("· " + PremiumFormat.duration(Double(review.trainingMinutes) * 60) + " h")
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: VelaSpace.s1) {
                ForEach(0..<goal, id: \.self) { index in
                    RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
                        .fill(index < review.trainingDone ? VelaColor.accentRecovery : VelaColor.bgPressed)
                        .frame(height: 8)
                }
            }
            .accessibilityHidden(true)
            if review.trainingDone > review.trainingGoal {
                Text("\(review.trainingDone - review.trainingGoal) mehr als geplant")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.stateHighText)
            }
            if !review.trainingByType.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(review.trainingByType.enumerated()), id: \.element.id) { index, share in
                        HStack(spacing: VelaSpace.s3) {
                            Text(share.type.label).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                            Text("\(share.count)×").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
                            Spacer(minLength: VelaSpace.s2)
                            Text(PremiumFormat.duration(Double(share.minutes) * 60) + " h")
                                .font(VelaFont.bodyM)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .frame(minHeight: 48)
                        .accessibilityElement(children: .combine)
                        if index < review.trainingByType.count - 1 { VelaListDivider() }
                    }
                }
                .velaSurface()
                .padding(.top, VelaSpace.s2)
            }
        }
    }

    // MARK: - Plan

    private var planProgress: (done: Int, planned: Int)? {
        guard let plan = WeekPlanStorage.load(weekStart: review.weekStart), plan.adoptedAt != nil, !plan.activeSessions.isEmpty else {
            return nil
        }
        let planned = plan.activeSessions
        return (done: planned.filter { $0.status == .done }.count, planned: planned.count)
    }

    @ViewBuilder
    private var planChapter: some View {
        let progress = planProgress
        if progress != nil || journalDays > 0 || !review.checkInTags.isEmpty {
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                VelaSectionTitle(title: "Plan & Check-ins", trailing: review.checkInDays > 0 ? "Check-in \(review.checkInDays) von 7" : nil)
                VStack(spacing: 0) {
                    if let progress {
                        planRow("Wochenplan eingehalten", value: "\(progress.done) von \(progress.planned)")
                        if journalDays > 0 || !review.checkInTags.isEmpty { VelaListDivider() }
                    }
                    if journalDays > 0 {
                        planRow("Journal", value: "\(journalDays) von 7 Tagen")
                        if !review.checkInTags.isEmpty { VelaListDivider() }
                    }
                    ForEach(Array(review.checkInTags.enumerated()), id: \.element.id) { index, tag in
                        tagRow(tag)
                        if index < review.checkInTags.count - 1 { VelaListDivider() }
                    }
                }
                .velaSurface()
            }
        }
    }

    private func planRow(_ title: String, value: String) -> some View {
        HStack(spacing: VelaSpace.s3) {
            Text(title).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
            Spacer(minLength: VelaSpace.s2)
            Text(value).font(VelaFont.bodyM).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    private func tagRow(_ tag: WeeklyReview.TagCount) -> some View {
        let color = tagColor(tag.tag)
        return HStack(spacing: VelaSpace.s3) {
            Text(tag.tag)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: VelaSpace.s2)
            HStack(spacing: 3) {
                ForEach(0..<7, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(index < tag.count ? color : VelaColor.bgPressed)
                        .frame(width: 8, height: 8)
                }
            }
            .accessibilityHidden(true)
            Text("\(tag.count)×")
                .font(VelaFont.bodyM)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 28, alignment: .trailing)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tag.tag), \(tag.count) von 7 Tagen")
    }

    private func tagColor(_ tag: String) -> Color {
        switch CheckInOptions.polarity(of: tag) {
        case .positive: return VelaColor.accentRecovery
        case .negative: return VelaColor.stateMid
        case .strongNegative: return VelaColor.accentStrain
        case .neutral: return VelaColor.dataNeutral
        }
    }

    // MARK: - Schlaf

    private var sleepChapter: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Schlafenszeiten").font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                Spacer()
                if let spread = review.bedtimeSpreadMinutes {
                    Text("Streuung ± \(spread) min")
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            if review.days.contains(where: { $0.bedtimeHours != nil }), let median = review.bedtimeMedian {
                WeeklyBedtimeChart(days: review.days, median: median)
            } else {
                Text("Für diese Woche liegen keine Schlafenszeiten vor.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
    }

    // MARK: - Höhepunkte

    private struct Highlight: Identifiable {
        let id: String
        let label: String
        let text: String
    }

    private var highlights: [Highlight] {
        var result: [Highlight] = []
        if let day = review.mostRecovered, let value = day.recovery {
            result.append(Highlight(id: "rec", label: "Erholtester Tag", text: PremiumFormat.weekdayLong(day.date) + " · " + VelaFormat.integer(value)))
        }
        if let day = review.hardest, let value = day.strain {
            result.append(Highlight(id: "strain", label: "Härtester Tag", text: PremiumFormat.weekdayLong(day.date) + " · " + VelaFormat.decimal(value, 1)))
        }
        if let day = review.calmest, let value = day.stress {
            result.append(Highlight(id: "calm", label: "Ruhigster Tag", text: PremiumFormat.weekdayLong(day.date) + " · Stress " + VelaFormat.decimal(value, 1)))
        }
        return result
    }

    @ViewBuilder
    private var highlightsCard: some View {
        let list = highlights
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s4) {
                        Text(item.label)
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.stateHighText)
                            .frame(width: 112, alignment: .leading)
                        Text(item.text)
                            .font(VelaFont.bodyL)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, VelaSpace.s5)
                    .frame(minHeight: 56)
                    .accessibilityElement(children: .combine)
                    if index < list.count - 1 {
                        Rectangle().fill(VelaColor.borderSubtle).frame(height: 1).padding(.leading, VelaSpace.s5)
                    }
                }
            }
            .background(VelaColor.stateHighTint, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
    }

    // MARK: - Fokus

    private var focusChapter: some View {
        let isSet = preferences.activeWeekFocus() == review.focus.title
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                VelaIcon(name: .orbit, size: 20)
                    .foregroundStyle(VelaColor.accentRecovery)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
                (Text("Fokus nächste Woche: ").foregroundColor(VelaColor.textPrimary)
                    + Text(review.focus.title + ". ").foregroundColor(VelaColor.textPrimary)
                    + Text(review.focus.reason).foregroundColor(VelaColor.textSecondary))
                    .font(VelaFont.bodyL)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: onSetFocus) {
                HStack(spacing: VelaSpace.s2) {
                    if isSet { VelaIcon(name: .check, size: 16) }
                    Text(isSet ? "Als Wochenfokus gesetzt" : "Als Wochenfokus setzen")
                }
            }
            .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
            .padding(.leading, 32)
        }
    }

    // MARK: - Hilfen

    private static func difference(_ current: Double?, _ previous: Double?) -> Double? {
        guard let current, let previous else { return nil }
        return current - previous
    }

    private static var germanLocale: Locale { Locale(identifier: "de_DE") }

    /// „12.–18. Oktober“ bzw. „29. September – 5. Oktober“.
    static func rangeText(_ start: Date, _ end: Date) -> String {
        let calendar = Calendar.current
        let startDay = calendar.component(.day, from: start)
        let endText = end.formatted(.dateTime.day().month(.wide).locale(germanLocale))
        if calendar.component(.month, from: start) == calendar.component(.month, from: end) {
            return "\(startDay).–" + endText
        }
        return start.formatted(.dateTime.day().month(.wide).locale(germanLocale)) + " – " + endText
    }
}

// MARK: - Belastung & Erholung je Tag

/// Je Tag zwei schmale Balken: Belastung (Ember, 0–21) und Erholung (Tide, 0–100), darunter der Wochentag.
private struct WeeklyStrainRecoveryBars: View {
    let days: [WeeklyReview.Day]

    private let height: CGFloat = 72

    var body: some View {
        HStack(alignment: .bottom, spacing: VelaSpace.s2) {
            ForEach(days) { day in
                VStack(spacing: VelaSpace.s1) {
                    HStack(alignment: .bottom, spacing: 3) {
                        bar(fraction: day.strain.map { $0 / 21 }, color: VelaColor.accentStrain)
                        bar(fraction: day.recovery.map { $0 / 100 }, color: VelaColor.accentRecovery)
                    }
                    .frame(height: height, alignment: .bottom)
                    Text(WeekPlan.weekdayShort(day.date))
                        .font(VelaFont.micro)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibility(day))
            }
        }
    }

    private func bar(fraction: Double?, color: Color) -> some View {
        let value = min(max(fraction ?? 0, 0), 1)
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(fraction == nil ? VelaColor.bgPressed : color)
            .frame(width: 8, height: fraction == nil ? 2 : max(height * CGFloat(value), 2))
    }

    private func accessibility(_ day: WeeklyReview.Day) -> String {
        let strain = day.strain.map { "Belastung " + VelaFormat.decimal($0, 1) } ?? "Belastung keine Daten"
        let recovery = day.recovery.map { "Erholung " + VelaFormat.integer($0) } ?? "Erholung keine Daten"
        return PremiumFormat.weekdayLong(day.date) + ", " + strain + ", " + recovery
    }
}

// MARK: - Schlafenszeiten

/// Schlafenszeit je Nacht als Punkt auf der Zeitachse (senkrecht nach Wochentag versetzt); das Fenster Median ± 30 min
/// ist gestrichelt hinterlegt. Punkte darin hell, außerhalb Ember. Streichen zeigt Tag und Uhrzeit.
private struct WeeklyBedtimeChart: View {
    let days: [WeeklyReview.Day]
    let median: Double

    @State private var selected: Int?

    private let plotHeight: CGFloat = 112

    private var axis: ClosedRange<Double> {
        let values = days.compactMap(\.bedtimeHours) + [median - 0.5, median + 0.5]
        let lower = (values.min() ?? median).rounded(.down)
        let upper = (values.max() ?? median).rounded(.up)
        return lower...max(upper, lower + 3)
    }

    private var tickHours: [Double] {
        let range = axis
        let count = Int(range.upperBound - range.lowerBound)
        return (0...count).map { range.lowerBound + Double($0) }
    }

    var body: some View {
        let range = axis
        let window = (median - 0.5)...(median + 0.5)
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(caption)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(selected == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                .animation(.easeInOut(duration: VelaMotion.fast), value: selected)
            GeometryReader { proxy in
                let inset: CGFloat = VelaSpace.s3
                let width = proxy.size.width - inset * 2
                plot(range: range, window: window, width: width, inset: inset)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in select(at: value.location.x, range: range, width: width, inset: inset) }
                            .onEnded { _ in
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    withAnimation(VelaMotion.standard) { selected = nil }
                                }
                            }
                    )
            }
            .frame(height: plotHeight)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
            .sensoryFeedback(.selection, trigger: selected)
            HStack {
                ForEach(Array(tickHours.enumerated()), id: \.offset) { index, hour in
                    if index > 0 { Spacer(minLength: 0) }
                    Text(WeeklyReview.clockText(hour))
                        .font(VelaFont.micro)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .padding(.horizontal, VelaSpace.s1)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private func plot(range: ClosedRange<Double>, window: ClosedRange<Double>, width: CGFloat, inset: CGFloat) -> some View {
        let span = range.upperBound - range.lowerBound
        let x: (Double) -> CGFloat = { hours in inset + width * CGFloat((hours - range.lowerBound) / span) }
        let rowStep = (plotHeight - 32) / CGFloat(max(days.count - 1, 1))
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous)
                .fill(VelaColor.bgRaised)
                .overlay(
                    RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous)
                        .strokeBorder(VelaColor.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                )
                .frame(width: max(x(window.upperBound) - x(window.lowerBound), 0), height: plotHeight - 16)
                .offset(x: x(window.lowerBound), y: 8)
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                if let hours = day.bedtimeHours {
                    let isSelected = selected == index
                    let size: CGFloat = isSelected ? 14 : 10
                    Circle()
                        .fill(window.contains(hours) ? VelaColor.textPrimary : VelaColor.accentStrain)
                        .frame(width: size, height: size)
                        .opacity(selected == nil || isSelected ? 1 : 0.35)
                        .offset(x: x(hours) - size / 2, y: 16 + rowStep * CGFloat(index) - size / 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func select(at location: CGFloat, range: ClosedRange<Double>, width: CGFloat, inset: CGFloat) {
        let span = range.upperBound - range.lowerBound
        guard width > 0, span > 0 else { return }
        let hours = range.lowerBound + Double((location - inset) / width) * span
        var best: Int?
        var bestDistance = Double.greatestFiniteMagnitude
        for (index, day) in days.enumerated() {
            guard let value = day.bedtimeHours else { continue }
            let distance = abs(value - hours)
            if distance < bestDistance {
                bestDistance = distance
                best = index
            }
        }
        if selected != best { selected = best }
    }

    private var caption: String {
        guard let selected, days.indices.contains(selected), let hours = days[selected].bedtimeHours else {
            return "Fenster " + WeeklyReview.clockText(median - 0.5) + "–" + WeeklyReview.clockText(median + 0.5) + " · zum Ansehen streichen"
        }
        return PremiumFormat.weekdayLong(days[selected].date) + " · " + WeeklyReview.clockText(hours) + " Uhr"
    }

    private var accessibilitySummary: String {
        let entries = days.compactMap { day in
            day.bedtimeHours.map { PremiumFormat.weekdayShort(day.date) + " " + WeeklyReview.clockText($0) }
        }
        return "Schlafenszeiten: " + entries.joined(separator: ", ")
    }
}
