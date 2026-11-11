import SwiftUI

/// Teil 20 · Nach einer Ziel-Einheit (`6_nach_der_einheit.png`, `Ziel-Fortschritt.dc.html`): erscheint direkt
/// nach dem Beenden, vor der Zusammenfassung (Vollbild ohne Tab-Leiste). Bewertung der Einheit, die Prognose
/// rollt vom alten auf den neuen Wert (0,9 s) samt Differenz, der Läufer-Marker wandert auf der Phasen-Leiste,
/// die Einheiten der Woche mit Haken, ein AyriAI-Satz und "Weiter zur Zusammenfassung". Gespeichert wird die
/// neue Prognose erst mit "Training sichern".
struct GoalReviewView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var review: Review?
    @State private var shownValue: Double?
    @State private var markerShare: Double = 0
    @State private var appeared = false

    fileprivate struct Row: Identifiable {
        enum Mark { case done, today, open, missed }
        let id: UUID
        let title: String
        let value: String
        let state: Mark
    }

    fileprivate struct Review {
        var goal: TrainingGoal
        var title: String
        var subtitle: String
        var label: String
        var oldValue: Double?
        var newValue: Double?
        var week: Int
        var weeks: Int
        var oldShare: Double
        var newShare: Double
        var rows: [Row]
        var sentence: String
    }

    var body: some View {
        ZStack {
            if let review {
                ScrollView {
                    VStack(alignment: .leading, spacing: NGSpace.m) {
                        header(review).appearIn(0, appeared, reduceMotion)
                        forecastBlock(review).appearIn(1, appeared, reduceMotion)
                        progressCard(review).appearIn(2, appeared, reduceMotion)
                        noteBox(review.sentence).appearIn(3, appeared, reduceMotion)
                    }
                    .padding(.horizontal, NGLayout.margin)
                    .padding(.top, NGSpace.l)
                    .padding(.bottom, NGSpace.xl)
                }
                .scrollIndicators(.hidden)
            }
        }
        .safeAreaInset(edge: .bottom) { continueButton }
        .onAppear(perform: prepare)
    }

    // MARK: Kopf

    private func header(_ review: Review) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Für dein Ziel")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
            Text(review.title)
                .ngFont(.titleLarge)
                .foregroundStyle(NGColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(review.subtitle)
                .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: true)))
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Prognose

    /// Prognose alt (durchgestrichen) › neu groß in Gold, darunter die Richtung als Kapsel.
    private func forecastBlock(_ review: Review) -> some View {
        let goal = review.goal
        return VStack(alignment: .leading, spacing: 8) {
            Text(review.label)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                if let old = review.oldValue, review.newValue != nil, old != review.newValue {
                    Text(goal.formatted(old))
                        .font(NGFont.fixed(28, weight: 300))
                        .strikethrough(true, color: NGColor.inkMuted)
                        .foregroundStyle(NGColor.inkMuted)
                    NGIcon(name: .chevron, size: 14)
                        .foregroundStyle(NGColor.inkMuted)
                }
                Text(shownValue.map(goal.formatted) ?? "–")
                    .font(NGFont.fixed(84, weight: 200))
                    .tracking(-3)
                    .foregroundStyle(NGColor.goldLight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText(value: shownValue ?? 0))
            }
            if let delta = deltaText(review) {
                NGToneChip(text: delta.text, tone: delta.tone, height: 34)
                    .opacity(shownValue == review.newValue ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "−18 s · Ziel 55:00 rückt näher" / "+2,5 kg · …" / "unverändert".
    private func deltaText(_ review: Review) -> (text: String, tone: NGTone)? {
        guard let old = review.oldValue, let new = review.newValue, let target = review.goal.targetValue else { return nil }
        let goal = review.goal
        let diff = new - old
        let better = goal.lowerIsBetter ? diff < 0 : diff > 0
        let targetText = "Ziel \(goal.formatted(target))"
        let amount: String
        switch goal.kind {
        case .run: amount = "\(Int(abs(diff).rounded())) s"
        case .strength: amount = GoalFormat.kg((abs(diff) * 2).rounded() / 2)
        case .custom: amount = GoalFormat.number(abs(diff))
        }
        if abs(diff) < (goal.kind == .run ? 1 : 0.25) {
            return (text: "unverändert · \(targetText)", tone: .gold)
        }
        let sign = goal.lowerIsBetter ? (diff < 0 ? "−" : "+") : (diff > 0 ? "+" : "−")
        if better {
            return (text: "\(sign)\(amount) · \(targetText) rückt näher", tone: .jade)
        }
        return (text: "\(sign)\(amount) · \(targetText) bleibt im Blick", tone: .copper)
    }

    // MARK: Plan-Fortschritt

    private func progressCard(_ review: Review) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Woche \(review.week) von \(review.weeks)")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    HStack(spacing: 4) {
                        ForEach(review.goal.plan?.weeks ?? []) { week in
                            Capsule(style: .continuous)
                                .fill(week.n < review.week ? NGColor.copper : (week.n == review.week ? NGColor.copperLight : NGColor.fillStrong))
                                .frame(height: 6)
                        }
                    }
                    Circle()
                        .fill(NGColor.goldLight)
                        .overlay(Circle().stroke(NGColor.ground, lineWidth: 2))
                        .frame(width: 12, height: 12)
                        .position(x: max(6, min(proxy.size.width - 6, proxy.size.width * markerShare)), y: proxy.size.height / 2)
                }
            }
            .frame(height: 14)
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(review.rows) { row in
                    HStack(spacing: 12) {
                        Text(row.title)
                            .font(Font(NGFont.uiFont(size: 15, weight: row.state == .today ? 600 : 500, tabular: false)))
                            .foregroundStyle(row.state == .open || row.state == .missed ? NGColor.inkSoft : NGColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 8)
                        rowState(row)
                    }
                    .frame(minHeight: 44)
                    .overlay(alignment: .top) { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    @ViewBuilder
    private func rowState(_ row: Row) -> some View {
        switch row.state {
        case .done, .today:
            HStack(spacing: 4) {
                NGIcon(name: .check, size: 12, strokeWidth: 2.4)
                Text(row.value)
            }
            .ngFont(.meta)
            .foregroundStyle(NGColor.jadeLight)
        case .missed:
            Text(row.value)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        case .open:
            Text(row.value)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        }
    }

    private func noteBox(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                NGAiOrb(size: 20)
                Text("AyriAI")
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.ink)
            }
            Text(text)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    private var continueButton: some View {
        NGGoldButton(title: "Weiter zur Zusammenfassung") {
            withAnimation(NGMotion.luxe(0.45)) { controller.screen = .summary }
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.92)], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    // MARK: Daten

    private func prepare() {
        guard review == nil, let made = makeReview() else {
            if review == nil { controller.screen = .summary }
            return
        }
        review = made
        shownValue = made.oldValue ?? made.newValue
        markerShare = made.oldShare
        if reduceMotion {
            appeared = true
            shownValue = made.newValue
            markerShare = made.newShare
            return
        }
        withAnimation(NGMotion.luxe(0.7)) { appeared = true }
        withAnimation(NGMotion.luxe(0.9).delay(0.6)) { shownValue = made.newValue }
        withAnimation(NGMotion.luxe(1.1).delay(0.9)) { markerShare = made.newShare }
    }

    private func makeReview() -> Review? {
        guard let workout = controller.workout, let link = workout.goal,
              let goal = GoalStore.shared.goals.first(where: { $0.id == link.goalID }),
              let stats = controller.summaryStats() else { return nil }

        // Neue Prognose mit dieser Einheit (noch nicht gesichert).
        var entry = WorkoutSessionEntry(
            id: workout.id, type: workout.type, date: workout.startedAt, name: workout.name,
            durationMinutes: max(1, Int((stats.activeSeconds / 60).rounded())), rpe: workout.rpe,
            exercises: workout.isStrength ? ActiveWorkoutController.exerciseEntries(workout) : [],
            distanceKm: stats.distanceKm, avgHeartRate: stats.avgHeartRate
        )
        entry.activeSeconds = stats.activeSeconds
        let efforts = stats.bestEfforts
        entry.bestEfforts = efforts.isEmpty ? nil : Dictionary(uniqueKeysWithValues: efforts.map { (String($0.key), $0.value) })
        var projected = goal
        if let mark = GoalProgress.intervalMark(workout) { projected.intervalMarks = (goal.intervalMarks ?? []) + [mark] }
        let history = [entry] + store.history.filter { $0.id != workout.id }
        let newValue = GoalProgress.prediction(for: projected, history: history, maxHeartRate: controller.maxHeartRate)

        // Woche im Plan: erledigte Einheiten, diese hier, offene.
        let week = goal.plan?.weeks.first { $0.n == link.week }
        let statuses = GoalSchedule.statuses(for: goal, week: link.week)
        let sessions = week?.sessions ?? []
        var rows: [Row] = []
        var doneBefore = 0
        for session in sessions {
            let day = goal.day(of: session, week: link.week)
            if session.id == link.sessionID {
                rows.append(Row(id: session.id, title: "Heute · \(session.title)", value: valueText(workout: workout, stats: stats), state: .today))
            } else if statuses[session.id] == .done {
                doneBefore += 1
                rows.append(Row(id: session.id, title: "\(session.dayName) · \(session.title)", value: doneValue(on: day, goal: goal), state: .done))
            } else if statuses[session.id] == .missed {
                rows.append(Row(id: session.id, title: "\(session.dayName) · \(session.title)", value: "verpasst", state: .missed))
            } else {
                rows.append(Row(id: session.id, title: "\(session.dayName) · \(session.title)", value: "offen", state: .open))
            }
        }
        let count = Double(max(1, sessions.count))
        let weeks = Double(max(1, goal.planWeeks))
        let base = Double(link.week - 1)

        return Review(
            goal: goal,
            title: title(link: link, workout: workout, stats: stats),
            subtitle: subtitle(link: link, workout: workout, stats: stats, goal: goal),
            label: goal.kind == .run ? "Prognose \(GoalFormat.distance(goal.distanceKm ?? 10))" : (goal.kind == .strength ? "Geschätztes 1RM" : "Stand"),
            oldValue: goal.prediction,
            newValue: newValue,
            week: link.week,
            weeks: goal.planWeeks,
            oldShare: (base + Double(doneBefore) / count) / weeks,
            newShare: (base + Double(min(sessions.count, doneBefore + 1)) / count) / weeks,
            rows: rows,
            sentence: sentence(link: link, workout: workout, goal: goal)
        )
    }

    private func title(link: WeekPlan.GoalLink, workout: ActiveWorkout, stats: WorkoutSummaryStats) -> String {
        if let planned = link.km, let km = stats.distanceKm, link.kind != "interval", link.kind != "tempo", km < planned * 0.6 {
            return "Einheit beendet."
        }
        switch link.kind {
        case "interval", "tempo": return "Schlüssel-Einheit geschafft."
        case "test": return "Test geschafft."
        case "race": return "Ziel-Lauf geschafft."
        case "long": return "Langer Lauf geschafft."
        case "strength": return link.key ? "Topsatz geschafft." : "Einheit geschafft."
        default: return workout.isStrength ? "Einheit geschafft." : "Lauf geschafft."
        }
    }

    /// "4 × 1.000 m · Ø 5:12 /km · Ziel war 5:15".
    private func subtitle(link: WeekPlan.GoalLink, workout: ActiveWorkout, stats: WorkoutSummaryStats, goal: TrainingGoal) -> String {
        var parts = [workout.title]
        if workout.isStrength {
            if let top = workout.exercises.first?.sets.filter(\.isDone).compactMap(\.kg).max() {
                parts.append("Topsatz \(GoalFormat.kg(top))")
            }
            parts.append("\(workout.doneSetCount) Sätze")
        } else {
            if let pace = averagePace(workout: workout, stats: stats) { parts.append("Ø \(TrainingMath.pace(pace)) /km") }
            if let target = workout.prefs?.targetPace { parts.append("Ziel war \(TrainingMath.pace(Double(target)))") }
        }
        return parts.joined(separator: " · ")
    }

    private func averagePace(workout: ActiveWorkout, stats: WorkoutSummaryStats) -> Double? {
        if let paces = workout.intervalPaces, !paces.isEmpty { return paces.reduce(0, +) / Double(paces.count) }
        return stats.averagePace
    }

    private func valueText(workout: ActiveWorkout, stats: WorkoutSummaryStats) -> String {
        if workout.isStrength {
            return workout.exercises.first?.sets.filter(\.isDone).compactMap(\.kg).max().map { GoalFormat.kg($0) } ?? "\(workout.doneSetCount) Sätze"
        }
        return averagePace(workout: workout, stats: stats).map { "\(TrainingMath.pace($0)) /km" } ?? "erledigt"
    }

    /// Pace bzw. Topsatz der erledigten Einheit an einem Tag.
    private func doneValue(on day: Date, goal: TrainingGoal) -> String {
        let entries = store.history.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
        if goal.kind == .run, let run = entries.first(where: { $0.type == .laufen }), let km = run.distanceKm, km > 0.1 {
            let seconds = run.activeSeconds ?? Double(run.durationMinutes) * 60
            return "\(TrainingMath.pace(seconds / km)) /km"
        }
        if goal.kind == .strength, let session = entries.first(where: { $0.type.isStrength }) {
            let name = (goal.exercise ?? "").lowercased()
            let top = session.exercises.filter { $0.name.lowercased() == name }.flatMap(\.sets).filter(\.isDone).compactMap(\.kg).max()
            if let top { return GoalFormat.kg(top) }
        }
        return "erledigt"
    }

    /// AyriAI-Satz ohne Wartezeit: Intervalle (Puls erste vs. letzte Wiederholung, Pace gegen die Vorgabe),
    /// dazu die nächste Einheit und ein Phasenwechsel.
    private func sentence(link: WeekPlan.GoalLink, workout: ActiveWorkout, goal: TrainingGoal) -> String {
        var parts: [String] = []
        if let paces = workout.intervalPaces, !paces.isEmpty, let target = workout.prefs?.targetPace {
            let average = paces.reduce(0, +) / Double(paces.count)
            let deviation = (average - Double(target)) / Double(target)
            if let bpms = workout.intervalBPM, bpms.count >= 2, abs(deviation) <= 0.03 {
                let rise = (bpms.last ?? 0) - (bpms.first ?? 0)
                parts.append(rise <= 6
                    ? "Die Intervalle saßen – Puls in der letzten Wiederholung nur \(max(0, rise)) bpm höher als in der ersten."
                    : "Pace gehalten, aber der Puls stieg um \(rise) bpm – die Pausen dürfen etwas länger sein.")
            } else if deviation < -0.03 {
                parts.append("Etwas zu schnell – Ø \(TrainingMath.pace(average)) statt \(TrainingMath.pace(Double(target))). Ruhiger starten, dann hält die Pace bis zur letzten Wiederholung.")
            } else if deviation > 0.03 {
                parts.append("Ø \(TrainingMath.pace(average)) statt \(TrainingMath.pace(Double(target))) – kein Problem, die Form kommt mit den nächsten Wochen.")
            } else {
                parts.append("Genau auf Zielpace gelaufen.")
            }
        } else if workout.isStrength {
            parts.append("Topsatz eingetragen – nächste Woche geht es mit +1,25 kg weiter, wenn alle Wiederholungen saßen.")
        } else {
            parts.append(link.key ? "Schlüssel-Einheit erledigt." : "Locker gelaufen – genau das baut die Grundlage.")
        }
        if let next = nextSession(after: link, goal: goal) {
            var text = "\(next.day) \(next.title)"
            if next.kind == "easy" || next.kind == "long" { text += " ruhig" }
            if let phase = next.newPhase { text += ", dann beginnt die Phase „\(phase.title)“" }
            parts.append(text + ".")
        }
        return parts.joined(separator: " ")
    }

    private func nextSession(after link: WeekPlan.GoalLink, goal: TrainingGoal) -> (day: String, title: String, kind: String, newPhase: GoalPhase?)? {
        guard let plan = goal.plan else { return nil }
        let today = Calendar.current.startOfDay(for: Date())
        let currentPhase = plan.weeks.first { $0.n == link.week }?.phase
        for week in plan.weeks where week.n >= link.week {
            for session in week.sessions where session.id != link.sessionID {
                let day = goal.day(of: session, week: week.n)
                guard day > today else { continue }
                let label = week.n == link.week ? GoalFormat.weekdayLong[session.weekday - 1] : GoalFormat.dayShort(day)
                let nextWeekPhase = plan.weeks.first { $0.n == week.n + 1 }?.phase
                let changes = week.n == link.week && nextWeekPhase != nil && nextWeekPhase != currentPhase
                let isLastOfWeek = week.sessions.last?.id == session.id
                return (label, session.title, session.kind, changes && isLastOfWeek ? nextWeekPhase : nil)
            }
        }
        return nil
    }
}

private extension View {
    func appearIn(_ index: Int, _ appeared: Bool, _ reduceMotion: Bool) -> some View {
        opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 14)
            .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(Double(index) * 0.08), value: appeared)
    }
}
