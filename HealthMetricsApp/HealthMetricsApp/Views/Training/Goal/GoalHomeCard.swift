import SwiftUI

// MARK: - Texte

enum GoalText {
    /// "noch 40 Tage", "morgen", "heute".
    static func countdown(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ..<0: return "vorbei"
        case 0: return "heute"
        case 1: return "morgen"
        default: return "noch \(days) Tage"
        }
    }

    static func forecastLabel(_ kind: GoalKind) -> String {
        switch kind {
        case .run: return "Prognose"
        case .strength: return "1RM"
        case .custom: return "Heute"
        }
    }

    /// "Heute", "Morgen", "Do".
    static func dayLabel(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return "Heute" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) { return "Morgen" }
        return WeekPlan.weekdayShort(date)
    }

    /// Teil 19: In Urlaub, Krankheit oder einer eigenen Pause wird der Status nicht bewertet.
    static var paused: Bool { GoalSchedule.pausesTraining(on: Date()) }
}

// MARK: - Status

// MARK: - Verlauf, Achse, Phasen

/// Prognose-Verlauf mit Achse W1 … Wn und Phasen-Leiste (Startseite und Ziel-Detail).
struct GoalProgressSection: View {
    let goal: TrainingGoal
    var chartHeight: CGFloat = 92

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GoalProgressChart(goal: goal)
                .frame(height: chartHeight)
            axis
            GoalPhaseBar(goal: goal)
        }
    }

    private var axis: some View {
        let weeks = goal.planWeeks
        let current = goal.planWeek(for: Date())
        let test = goal.plan?.milestones.first { $0.kind == "test" }
        let middle: String = {
            if let test {
                let done = (current ?? 0) > test.week
                return "W\(test.week) · Testlauf" + (done ? " ✓" : "")
            }
            return current.map { "W\($0) · heute" } ?? ""
        }()
        return HStack {
            Text("W1")
            Spacer()
            Text(middle)
            Spacer()
            Text("W\(weeks)")
        }
        .font(VelaFont.caption)
        .monospacedDigit()
        .foregroundStyle(VelaColor.textTertiary)
        .lineLimit(1)
    }
}

/// Phasen-Leiste: erledigte Wochen gedämpft, die aktuelle hell, kommende grau.
struct GoalPhaseBar: View {
    let goal: TrainingGoal
    var height: CGFloat = 6

    var body: some View {
        let current = goal.planWeek(for: Date()) ?? 0
        HStack(spacing: 4) {
            ForEach(goal.plan?.weeks ?? []) { week in
                Capsule()
                    .fill(color(week, current: current))
                    .frame(height: height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(current > 0 ? "Woche \(current) von \(goal.planWeeks)" : "\(goal.planWeeks) Wochen")
    }

    private func color(_ week: GoalPlanWeek, current: Int) -> Color {
        if week.n == current { return week.phase.color }
        if week.n < current { return week.phase.color.opacity(0.45) }
        return VelaColor.bgOverlay
    }
}

/// Verlauf der Prognose (zeichnet sich), gestrichelte Ziellinie und blasse Ideallinie vom Start bis zum Ziel.
/// Größere Werte liegen oben – beim Lauf fällt die Linie also auf das Ziel zu, bei Kraft steigt sie.
struct GoalProgressChart: View {
    let goal: TrainingGoal

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    private struct Layout {
        var line = Path()
        var ideal = Path()
        var target = Path()
        var targetY: CGFloat = 0
        var last: CGPoint?
        /// Kraft: Entlastungswochen als blasse Streifen.
        var deloads: [CGRect] = []
    }

    /// Kraft: grüne Linie, gestrichelte Plan-Linie aus den Wochenwerten, Ziellinie in Champagner.
    private var isStrength: Bool { goal.kind == .strength }
    private var lineColor: Color { isStrength ? VelaColor.actionPrimary : VelaColor.accentStrain }
    private var targetColor: Color { isStrength ? VelaColor.mood : VelaColor.actionPrimary }

    var body: some View {
        GeometryReader { proxy in
            chart(layout(size: proxy.size), size: proxy.size)
        }
        .onAppear { drawn = true }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private func chart(_ layout: Layout, size: CGSize) -> some View {
        let green = targetColor
        ZStack(alignment: .topLeading) {
            ForEach(layout.deloads.indices, id: \.self) { index in
                Rectangle()
                    .fill(VelaColor.bgRaised)
                    .frame(width: layout.deloads[index].width, height: layout.deloads[index].height)
                    .offset(x: layout.deloads[index].minX, y: layout.deloads[index].minY)
            }
            layout.ideal
                .stroke((isStrength ? VelaColor.textDisabled : VelaColor.borderStrong), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: isStrength ? [4, 4] : [2, 4]))
            layout.target
                .stroke(green.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            if let target = goal.targetValue {
                Text(isStrength ? "\(goal.formatted(target)) · \(GoalFormat.dateShort(goal.date))" : "Ziel \(goal.formatted(target))")
                    .font(VelaFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(green)
                    .frame(width: size.width, alignment: .trailing)
                    .offset(y: max(0, layout.targetY - 18))
            }
            layout.line
                .trim(from: 0, to: drawn || reduceMotion ? 1 : 0)
                .stroke(lineColor, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .animation(reduceMotion ? nil : VelaMotion.standard(VelaMotion.reveal).delay(0.2), value: drawn)
            if let last = layout.last {
                Circle()
                    .fill(lineColor)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().strokeBorder(VelaColor.bgBase, lineWidth: 2))
                    .position(last)
                    .opacity(drawn || reduceMotion ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3).delay(1.3), value: drawn)
            }
        }
    }

    /// Messpunkte: Start (beim Anlegen), Verlauf, heute (Prognose unverändert, falls nichts Neues kam).
    private var points: [(date: Date, value: Double)] {
        guard let start = goal.startValue else { return [] }
        var result: [(date: Date, value: Double)] = [(date: goal.createdAt, value: start)]
        result += goal.history.map { (date: $0.date, value: $0.value) }
        let now = Date()
        if let last = result.last, now.timeIntervalSince(last.date) > 86_400, now < goal.date, let prediction = goal.prediction {
            result.append((date: now, value: prediction))
        }
        return result
    }

    private func layout(size: CGSize) -> Layout {
        var layout = Layout()
        guard size.width > 0, size.height > 0 else { return layout }
        let start = goal.weekStart(1)
        let end = Calendar.current.startOfDay(for: goal.date).addingTimeInterval(12 * 3600)
        let span = max(end.timeIntervalSince(start), 1)
        let points = self.points
        var values = points.map(\.value)
        if let target = goal.targetValue { values.append(target) }
        // Kraft: Plan-Linie aus den Wochenwerten (geschätztes 1RM je Woche).
        let planWeeks = isStrength ? (goal.plan?.weeks ?? []) : []
        values += planWeeks.map(\.volume)
        guard let low = values.min(), let high = values.max() else { return layout }
        let range = max(high - low, abs(high) * 0.01, 0.0001)
        let bottom = low - range * 0.15
        let top = high + range * 0.15
        let inset: CGFloat = 6
        func x(_ date: Date) -> CGFloat {
            inset + CGFloat(min(max(date.timeIntervalSince(start) / span, 0), 1)) * (size.width - inset * 2)
        }
        func y(_ value: Double) -> CGFloat {
            inset + CGFloat((top - value) / (top - bottom)) * (size.height - inset * 2)
        }
        if let target = goal.targetValue {
            layout.targetY = y(target)
            layout.target.move(to: CGPoint(x: 0, y: layout.targetY))
            layout.target.addLine(to: CGPoint(x: size.width, y: layout.targetY))
            if !planWeeks.isEmpty {
                for (index, week) in planWeeks.enumerated() {
                    let point = CGPoint(x: x(goal.weekStart(week.n).addingTimeInterval(3.5 * 86_400)), y: y(week.volume))
                    if index == 0 { layout.ideal.move(to: point) } else { layout.ideal.addLine(to: point) }
                }
            } else if let first = points.first {
                layout.ideal.move(to: CGPoint(x: x(first.date), y: y(first.value)))
                layout.ideal.addLine(to: CGPoint(x: x(end), y: y(target)))
            }
        }
        for week in planWeeks where week.lighter && week.n != planWeeks.count {
            let from = x(goal.weekStart(week.n))
            let to = x(goal.weekStart(week.n).addingTimeInterval(7 * 86_400))
            layout.deloads.append(CGRect(x: from, y: 0, width: max(2, to - from), height: size.height))
        }
        for (index, point) in points.enumerated() {
            let location = CGPoint(x: x(point.date), y: y(point.value))
            if index == 0 { layout.line.move(to: location) } else { layout.line.addLine(to: location) }
            layout.last = location
        }
        return layout
    }

    private var accessibilityText: String {
        guard let prediction = goal.prediction, let target = goal.targetValue else { return "Noch keine Prognose" }
        return "Prognose \(goal.formatted(prediction)), Ziel \(goal.formatted(target))"
    }
}

// MARK: - Nächste Einheit

