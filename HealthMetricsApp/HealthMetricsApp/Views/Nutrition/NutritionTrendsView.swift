import SwiftUI

/// Teil 16 · Ernährung · Trends (`7_trends.png`): Kalorien je Tag gegen das Ziel, Durchschnitts-Kacheln,
/// Makro-Verteilung, "Dein echter Verbrauch" mit Trendgewicht und die größten Kalorienquellen.
struct NutritionTrendsView: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    let recoveryHistory: [RecoveryMetrics]
    let onClose: () -> Void

    enum Range: Int, CaseIterable {
        case week = 7
        case month = 30
        case quarter = 90

        var title: String {
            switch self {
            case .week: return "7 Tage"
            case .month: return "30 Tage"
            case .quarter: return "3 Monate"
            }
        }
    }

    private struct Day: Identifiable {
        let key: String
        let date: Date
        let totals: NutritionTotals
        let target: NutritionTargets
        let tracked: Bool
        let isToday: Bool
        var id: String { key }
        var over: Bool { totals.kcal > target.kcal * 1.05 }
        var inRange: Bool { abs(totals.kcal - target.kcal) <= target.kcal * 0.05 }
    }

    @State private var range: Range = .week
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var days: [Day] {
        let todayKey = NutritionStore.dayKey(for: Date())
        guard let today = CheckInDay.date(todayKey) else { return [] }
        let calendar = Calendar.current
        return (0..<range.rawValue).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let key = CheckInDay.key(date)
            return Day(
                key: key, date: date, totals: store.totals(on: key), target: goals.targets(on: key),
                tracked: !store.entries(on: key).isEmpty, isToday: key == todayKey
            )
        }
    }

    var body: some View {
        let days = self.days
        let complete = days.filter { $0.tracked && !$0.isToday }
        ZStack {
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    rangePicker
                    caloriesCard(days, complete: complete)
                    tiles(complete)
                    macroCard(complete)
                    expenditureCard
                    sourcesCard(days)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            guard !grown else { return }
            if reduceMotion { grown = true } else { withAnimation(VelaMotion.standard(VelaMotion.slow).delay(0.1)) { grown = true } }
        }
    }

    // MARK: Kopf

    private var header: some View {
        ZStack {
            Text("Ernährung · Trends")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onClose)
                Spacer()
            }
        }
    }

    private var rangePicker: some View {
        HStack(spacing: 4) {
            ForEach(Range.allCases, id: \.self) { option in
                Button {
                    withAnimation(.premium(0.35)) { range = option }
                    Feedback.play(.select)
                } label: {
                    Text(option.title)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(range == option ? VelaColor.textPrimary : VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(range == option ? VelaColor.bgOverlay : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(VelaColor.bgRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }

    // MARK: Kalorien

    private func caloriesCard(_ days: [Day], complete: [Day]) -> some View {
        let average = complete.isEmpty ? nil : complete.reduce(0) { $0 + $1.totals.kcal } / Double(complete.count)
        let goal = goals.baseTarget
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Kalorien")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                if let average {
                    (Text("Ø ").foregroundColor(VelaColor.textSecondary)
                     + Text(PremiumFormat.num(average)).foregroundColor(VelaColor.textPrimary).bold()
                     + Text(" kcal").foregroundColor(VelaColor.textSecondary))
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                }
            }
            barChart(days, goal: goal)
                .frame(height: 190)
            Text(rangeSentence(complete))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .nutritionCard(padding: 20)
    }

    private func barChart(_ days: [Day], goal: Double) -> some View {
        let peak = max(days.map(\.totals.kcal).max() ?? 0, days.map(\.target.kcal).max() ?? goal, 1) * 1.1
        let labelHeight: CGFloat = 24
        return GeometryReader { proxy in
            let chartHeight = proxy.size.height - labelHeight
            let count = CGFloat(max(days.count, 1))
            let gap: CGFloat = days.count > 40 ? 1.5 : (days.count > 10 ? 3 : 10)
            let barWidth = max(1, (proxy.size.width - gap * (count - 1)) / count)
            let goalY = chartHeight * (1 - CGFloat(goal / peak))
            ZStack(alignment: .topLeading) {
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(days) { day in
                        let fraction = CGFloat(day.totals.kcal / peak)
                        RoundedRectangle(cornerRadius: min(8, barWidth / 2), style: .continuous)
                            .fill(color(day))
                            .frame(width: barWidth, height: day.tracked ? max(4, chartHeight * fraction * (grown ? 1 : 0)) : 3)
                            .opacity(day.tracked ? 1 : 0.25)
                    }
                }
                .frame(height: chartHeight, alignment: .bottom)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: goalY))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: goalY))
                }
                .stroke(VelaColor.textTertiary, style: StrokeStyle(lineWidth: 1.2, dash: [5, 5]))
                Text("Ziel \(PremiumFormat.num(goal))")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .padding(.horizontal, 4)
                    .background(VelaColor.bgSurface.opacity(0.8))
                    .position(x: proxy.size.width - 42, y: max(8, goalY - 12))

                axisLabels(days, barWidth: barWidth, gap: gap)
                    .offset(y: chartHeight + 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kalorien je Tag, Ziel \(Int(goal)) kcal")
    }

    private func color(_ day: Day) -> Color {
        if day.isToday { return VelaColor.stateLowTint }
        return day.over ? VelaColor.statusCritical : VelaColor.accentStrain
    }

    private func axisLabels(_ days: [Day], barWidth: CGFloat, gap: CGFloat) -> some View {
        let step = days.count <= 7 ? 1 : (days.count <= 30 ? 7 : 30)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                if index % step == (days.count - 1) % step || days.count <= 7 {
                    Text(days.count <= 7 ? PremiumFormat.weekdayShort(day.date) : PremiumFormat.dayMonth(day.date))
                        .font(VelaFont.sized(12, day.isToday ? .heavy : .bold))
                        .foregroundStyle(day.isToday ? VelaColor.textPrimary : VelaColor.textSecondary)
                        .fixedSize()
                        .frame(width: max(barWidth, 40))
                        .position(x: CGFloat(index) * (barWidth + gap) + barWidth / 2, y: 8)
                }
            }
        }
    }

    private func rangeSentence(_ complete: [Day]) -> String {
        guard !complete.isEmpty else { return "Noch keine abgeschlossenen Tage mit Einträgen in diesem Zeitraum." }
        let hits = complete.filter(\.inRange).count
        let over = complete.filter(\.over)
        let under = complete.filter { $0.totals.kcal < $0.target.kcal * 0.95 }
        var text = "\(hits) von \(complete.count) Tagen im Zielbereich (± 5 %)."
        if range == .week, !over.isEmpty, over.count <= 3 {
            let names = over.map { PremiumFormat.weekdayLong($0.date) }
            let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " und " + names.last!
            text += " \(list) \(names.count == 1 ? "lag" : "lagen") darüber."
        } else if !over.isEmpty || !under.isEmpty {
            text += " \(over.count) darüber, \(under.count) darunter."
        }
        return text
    }

    // MARK: Kacheln

    private func tiles(_ complete: [Day]) -> some View {
        let count = Double(max(complete.count, 1))
        let protein = complete.reduce(0) { $0 + $1.totals.protein } / count
        let fiber = complete.reduce(0) { $0 + $1.totals.fiber } / count
        let sugar = complete.reduce(0) { $0 + $1.totals.sugar } / count
        let salt = complete.reduce(0) { $0 + $1.totals.salt } / count
        let target = goals.targets(on: NutritionStore.dayKey(for: Date()))
        let proteinHits = complete.filter { $0.totals.protein >= $0.target.protein * 0.95 }.count
        let empty = complete.isEmpty
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tile(
                "Ø Protein", value: empty ? "–" : "\(PremiumFormat.num(protein)) g",
                caption: "Ziel \(PremiumFormat.num(target.protein)) · \(proteinHits)/\(complete.count) Tage erreicht",
                color: empty ? VelaColor.textSecondary : (protein >= target.protein * 0.9 ? NutritionPalette.protein : NutritionPalette.estimate)
            )
            tile(
                "Ø Ballaststoffe", value: empty ? "–" : "\(PremiumFormat.num(fiber)) g",
                caption: "Ziel \(PremiumFormat.num(target.fiber)) g" + (empty ? "" : (fiber < target.fiber * 0.7 ? " · zu wenig" : (fiber < target.fiber * 0.9 ? " · knapp" : " · gut"))),
                color: empty ? VelaColor.textSecondary : (fiber < target.fiber * 0.7 ? NutritionPalette.over : (fiber < target.fiber * 0.9 ? NutritionPalette.estimate : NutritionPalette.protein))
            )
            tile(
                "Ø Zucker", value: empty ? "–" : "\(PremiumFormat.num(sugar)) g",
                caption: sugar <= target.sugarMax ? "unter \(PremiumFormat.num(target.sugarMax)) g – gut" : "unter \(PremiumFormat.num(target.sugarMax)) g wäre ideal",
                color: empty ? VelaColor.textSecondary : (sugar <= target.sugarMax ? NutritionPalette.protein : (sugar <= target.sugarMax * 1.3 ? NutritionPalette.estimate : NutritionPalette.over))
            )
            tile(
                "Ø Salz", value: empty ? "–" : "\(NutritionFormat.grams(salt)) g",
                caption: "höchstens \(PremiumFormat.num(target.salt)) g",
                color: empty ? VelaColor.textSecondary : (salt <= target.salt ? NutritionPalette.protein : (salt <= target.salt * 1.3 ? NutritionPalette.estimate : NutritionPalette.over))
            )
        }
    }

    private func tile(_ title: String, value: String, caption: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: title, size: 10)
            Text(value)
                .font(VelaFont.titleM)
                .foregroundStyle(color)
                .monospacedDigit()
            Text(caption)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .nutritionCard(padding: 16)
    }

    // MARK: Makro-Verteilung

    private func macroCard(_ complete: [Day]) -> some View {
        let sum = complete.reduce(NutritionTotals()) { $0 + $1.totals }
        let actual = Self.shares(protein: sum.protein, carbs: sum.carbs, fat: sum.fat)
        let target = goals.targets(on: NutritionStore.dayKey(for: Date()))
        let planned = Self.shares(protein: target.protein, carbs: target.carbs, fat: target.fat)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Makro-Verteilung")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            VStack(spacing: 6) {
                shareBar(complete.isEmpty ? planned : actual, height: 10, opacity: complete.isEmpty ? 0.3 : 1)
                shareBar(planned, height: 5, opacity: 0.4)
            }
            HStack {
                legend(complete.isEmpty ? nil : actual.0, "Protein", NutritionPalette.protein)
                Spacer()
                legend(complete.isEmpty ? nil : actual.1, "Kohlenhydr.", NutritionPalette.carbs)
                Spacer()
                legend(complete.isEmpty ? nil : actual.2, "Fett", NutritionPalette.fat)
            }
            Text("Oben: tatsächlich · unten blass: dein Ziel")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
        }
        .nutritionCard(padding: 20)
    }

    private static func shares(protein: Double, carbs: Double, fat: Double) -> (Double, Double, Double) {
        let total = protein * 4 + carbs * 4 + fat * 9
        guard total > 0 else { return (0.3, 0.4, 0.3) }
        return (protein * 4 / total, carbs * 4 / total, fat * 9 / total)
    }

    private func shareBar(_ shares: (Double, Double, Double), height: CGFloat, opacity: Double) -> some View {
        GeometryReader { proxy in
            HStack(spacing: 3) {
                Capsule().fill(NutritionPalette.protein).frame(width: max(0, proxy.size.width * shares.0 - 2))
                Capsule().fill(NutritionPalette.carbs).frame(width: max(0, proxy.size.width * shares.1 - 2))
                Capsule().fill(NutritionPalette.fat)
            }
            .opacity(opacity)
        }
        .frame(height: height)
        .animation(.premium(0.5), value: shares.0)
    }

    private func legend(_ share: Double?, _ title: String, _ color: Color) -> some View {
        (Text(share.map { "\(Int(($0 * 100).rounded())) %" } ?? "– %").foregroundColor(color).bold()
         + Text(" \(title)").foregroundColor(VelaColor.textSecondary))
            .font(VelaFont.labelRegular)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: Echter Verbrauch

    private var expenditureCard: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let estimate = goals.estimate(endingBefore: today)
        let points = WeightTrend.series(recoveryHistory)
        let start = Calendar.current.date(byAdding: .day, value: -28, to: today) ?? today
        let recent = points.filter { $0.date >= start }
        let twoWeeksAgo = Calendar.current.date(byAdding: .day, value: -14, to: today) ?? today
        let value = estimate.value ?? (goals.settings.smartAdjust ? goals.settings.learnedExpenditure : nil)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Dein echter Verbrauch")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Label("AyriAI", systemImage: "sparkles")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.actionPrimary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(value.map { PremiumFormat.num(($0 / 10).rounded() * 10) } ?? "–")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .monospacedDigit()
                if let plan = goals.plan {
                    Text("kcal / Tag · berechnet waren \(PremiumFormat.num(plan.computedExpenditure))")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if recent.count >= 2 {
                weightChart(recent)
                    .frame(height: 96)
                HStack {
                    if let past = WeightTrend.value(points, at: twoWeeksAgo) {
                        Text("vor 14 Tagen · \(PremiumFormat.fix(past)) kg")
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    Spacer()
                    if let now = points.last?.trend {
                        (Text("Trend heute · ").foregroundColor(VelaColor.textSecondary)
                         + Text("\(PremiumFormat.fix(now)) kg").foregroundColor(NutritionPalette.protein).bold())
                    }
                }
                .font(VelaFont.labelRegular)
                .monospacedDigit()
            }
            Text(PremiumFormat.markdown(expenditureSentence(estimate, value: value)))
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .nutritionCard(padding: 20)
    }

    private func expenditureSentence(_ estimate: NutritionGoals.ExpenditureEstimate, value: Double?) -> String {
        if goals.settings.smartAdjust, let note = goals.settings.adjustmentNote, estimate.value != nil || goals.settings.learnedExpenditure != nil {
            return note
        }
        if estimate.value == nil {
            return "Für eine Berechnung brauche ich in 14 Tagen mindestens 10 erfasste Tage und 6 Gewichtsmessungen – "
                + "bisher \(estimate.trackedDays) und \(estimate.weighIns)."
        }
        return "Nach deinem Essen und dem Gewichtstrend liegt dein Verbrauch bei etwa **\(PremiumFormat.num(value ?? 0)) kcal** am Tag."
    }

    private func weightChart(_ points: [WeightTrend.Point]) -> some View {
        let values = points.map(\.trend) + points.compactMap(\.actual)
        let low = (values.min() ?? 0) - 0.2
        let high = (values.max() ?? 1) + 0.2
        let span = max(high - low, 0.5)
        let first = points.first?.date ?? Date()
        let last = points.last?.date ?? Date()
        let total = max(last.timeIntervalSince(first), 1)
        return GeometryReader { proxy in
            let size = proxy.size
            let x: (Date) -> CGFloat = { CGFloat($0.timeIntervalSince(first) / total) * size.width }
            let y: (Double) -> CGFloat = { size.height * CGFloat(1 - ($0 - low) / span) }
            ZStack {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    if let actual = point.actual {
                        Circle()
                            .fill(VelaColor.textDisabled)
                            .frame(width: 5, height: 5)
                            .position(x: x(point.date), y: y(actual))
                    }
                }
                Path { path in
                    for (index, point) in points.enumerated() {
                        let p = CGPoint(x: x(point.date), y: y(point.trend))
                        if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                }
                .trim(from: 0, to: grown ? 1 : 0)
                .stroke(NutritionPalette.protein, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityLabel("Trendgewicht der letzten vier Wochen")
    }

    // MARK: Quellen

    private func sourcesCard(_ days: [Day]) -> some View {
        var sums: [String: (name: String, kcal: Double)] = [:]
        var total = 0.0
        for day in days {
            for entry in store.entries(on: day.key) where entry.imported != true {
                let key = entry.foodId ?? entry.name.lowercased()
                sums[key, default: (entry.name, 0)].kcal += entry.kcal
                total += entry.kcal
            }
        }
        let top = sums.values.sorted { $0.kcal > $1.kcal }.prefix(5)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Größte Kalorienquellen")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            if top.isEmpty {
                Text("Noch keine Einträge in diesem Zeitraum.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            ForEach(Array(top.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 14) {
                    Text("\(index + 1)")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 16)
                    Text(item.name)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Text("\(PremiumFormat.num(item.kcal)) kcal")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .monospacedDigit()
                    Text("\(Int((item.kcal / max(total, 1) * 100).rounded())) %")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                        .monospacedDigit()
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
        .nutritionCard(padding: 20)
    }
}
