import SwiftUI

/// Teil 20 · Bereich "Mein Ziel" auf Heute (`5_startseite_ziel.png`, `Ziel-Karte.dc.html`): Status-Pille,
/// Titel mit Event und Countdown, Prognose groß, Verlauf der Prognose mit Ziel- und Ideallinie, Phasen-Leiste
/// und die nächste Ziel-Einheit mit Play-Knopf. Antippen öffnet das Ziel-Detail als Unterseite.
struct GoalHomeCard: View {
    let goal: TrainingGoal
    let onOpen: () -> Void
    /// Heutige Ziel-Einheit starten.
    let onStart: (WeekPlan.Session) -> Void

    @ObservedObject private var weekPlans = WeekPlanStore.shared

    private static let peach = AppPalette.accentCoral

    var body: some View {
        let _ = weekPlans.revision
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "flag")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Self.peach)
                PremiumLabel(text: "Mein Ziel", color: Self.peach)
                Spacer(minLength: 8)
                GoalStatusPill(goal: goal)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.title)
                        .font(AppPalette.font(22, .bold))
                        .tracking(-0.4)
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("\(goal.eventName) · \(GoalFormat.dayShort(goal.date)) · \(GoalText.countdown(goal.date))")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    PremiumLabel(text: GoalText.forecastLabel(goal.kind), size: 9.5)
                    Text(goal.prediction.map(goal.formatted) ?? "–")
                        .font(AppPalette.font(32, .light))
                        .monospacedDigit()
                        .foregroundStyle(Self.peach)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            GoalProgressSection(goal: goal, chartHeight: 92)
            if let session = GoalSchedule.upcoming(for: goal) {
                GoalSessionRow(goal: goal, session: session, onStart: onStart)
            }
        }
        .padding(20)
        .background(
            LinearGradient(colors: [Self.peach.opacity(0.10), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: shape
        )
        .background(AppPalette.bgApp.opacity(0.55), in: shape)
        .overlay(shape.strokeBorder(Self.peach.opacity(0.22), lineWidth: 1))
        .contentShape(shape)
        .onTapGesture {
            Feedback.play(.press)
            onOpen()
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Mein Ziel: \(goal.title), \(GoalText.countdown(goal.date))")
    }
}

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

struct GoalStatusPill: View {
    let goal: TrainingGoal

    var body: some View {
        let status = GoalText.paused ? nil : goal.status()
        let title = GoalText.paused ? "Pausiert" : (status?.title ?? (goal.kind == .run ? "Testlauf zuerst" : "Startwert folgt"))
        let color = GoalText.paused ? AppPalette.textSecondary : (status?.color ?? AppPalette.lilac)
        HStack(spacing: 6) {
            Image(systemName: GoalText.paused ? "pause.fill" : (status?.icon ?? "scope"))
                .font(.system(size: 11, weight: .heavy))
            Text(title)
                .font(AppPalette.font(13, .heavy))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(color.opacity(0.14), in: Capsule())
    }
}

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
        .font(AppPalette.font(11, .semibold))
        .monospacedDigit()
        .foregroundStyle(AppPalette.textMuted)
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
        return Color.white.opacity(0.07)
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
    private var lineColor: Color { isStrength ? AppPalette.fillSuccess : AppPalette.accentCoral }
    private var targetColor: Color { isStrength ? AppPalette.age : AppPalette.fillSuccess }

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
                    .fill(Color.white.opacity(0.045))
                    .frame(width: layout.deloads[index].width, height: layout.deloads[index].height)
                    .offset(x: layout.deloads[index].minX, y: layout.deloads[index].minY)
            }
            layout.ideal
                .stroke(Color.white.opacity(isStrength ? 0.35 : 0.22), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: isStrength ? [4, 4] : [2, 4]))
            layout.target
                .stroke(green.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            if let target = goal.targetValue {
                Text(isStrength ? "\(goal.formatted(target)) · \(GoalFormat.dateShort(goal.date))" : "Ziel \(goal.formatted(target))")
                    .font(AppPalette.font(11.5, .heavy))
                    .monospacedDigit()
                    .foregroundStyle(green)
                    .frame(width: size.width, alignment: .trailing)
                    .offset(y: max(0, layout.targetY - 18))
            }
            layout.line
                .trim(from: 0, to: drawn || reduceMotion ? 1 : 0)
                .stroke(lineColor, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .animation(reduceMotion ? nil : .timingCurve(0.4, 0, 0.2, 1, duration: 1.2).delay(0.2), value: drawn)
            if let last = layout.last {
                Circle()
                    .fill(lineColor)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 2))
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

/// "Heute · 4 × 1.000 m" mit Play-Knopf (nur heute; sonst die nächste Einheit ohne Knopf).
struct GoalSessionRow: View {
    let goal: TrainingGoal
    let session: WeekPlan.Session
    let onStart: (WeekPlan.Session) -> Void

    var body: some View {
        let kind = session.goal?.kind ?? "easy"
        let color = GoalPlanSession.color(kind: kind)
        let isToday = Calendar.current.isDateInToday(session.date)
        HStack(spacing: 14) {
            Image(systemName: GoalPlanSession.icon(kind: kind))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(color.opacity(0.22), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(GoalText.dayLabel(session.date)) · \(session.template)")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            if isToday {
                Button {
                    Feedback.play(.press)
                    onStart(session)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 52, height: 52)
                        .background(AppPalette.accentCoral, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityLabel("\(session.template) starten")
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var subtitle: String {
        var parts: [String] = []
        if let detail = session.goal?.detail, !detail.isEmpty { parts.append(detail) }
        if session.goal?.key == true { parts.append(session.goal?.kind == "race" ? "Ziel-Lauf" : "Schlüssel-Einheit") }
        if let week = session.goal?.week { parts.append("Woche \(week)") }
        return parts.joined(separator: " · ")
    }
}
