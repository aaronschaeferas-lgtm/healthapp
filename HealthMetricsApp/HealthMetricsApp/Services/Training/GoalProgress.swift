import Foundation

/// Teil 20 · Prognose, Vorgaben und Auswertung der Ziel-Einheiten.
///
/// - Prognose Lauf: Riegel aus der besten passenden Leistung der letzten 42 Tage (`GoalMath.runEstimate`),
///   korrigiert um die Intervalle: gleiche Pace bei niedrigerem Puls → bis zu −30 s, umgekehrt bis +30 s.
/// - Prognose Kraft: Epley aus dem besten Satz der letzten 14 Tage.
/// - Vorgaben: Cardio-Setup (Distanz bzw. Intervalle mit Pace) und Kraft-Live (Topsatz +1,25 kg, wenn letzte
///   Woche alle Wiederholungen saßen, Back-off-Sätze; am Testtag das Aufwärmschema).
@MainActor
enum GoalProgress {
    // MARK: Prognose

    static func prediction(for goal: TrainingGoal, history: [WorkoutSessionEntry], maxHeartRate: Double) -> Double? {
        switch goal.kind {
        case .run:
            let estimate = GoalMath.runEstimate(distanceKm: goal.distanceKm ?? 10, history: history, maxHeartRate: maxHeartRate)
            guard let base = estimate?.seconds ?? goal.prediction else { return nil }
            // Die Korrektur gehört zur Schätzung aus den Läufen, nicht zur alten Prognose (sonst summiert sie sich).
            return estimate == nil ? base : base + intervalCorrection(goal.intervalMarks ?? [])
        case .strength:
            return GoalMath.strengthEstimate(exercise: goal.exercise ?? "", history: history) ?? goal.prediction
        case .custom:
            return goal.prediction
        }
    }

    /// Vergleich der letzten beiden Intervall-Einheiten über Pace × Puls (kleiner = effizienter).
    static func intervalCorrection(_ marks: [GoalIntervalMark]) -> Double {
        guard marks.count >= 2 else { return 0 }
        let before = marks[marks.count - 2]
        let after = marks[marks.count - 1]
        guard before.pace > 0, before.bpm > 0, after.pace > 0, after.bpm > 0 else { return 0 }
        let change = (after.pace * after.bpm - before.pace * before.bpm) / (before.pace * before.bpm)
        // 5 % effizienter → −30 s.
        return min(30, max(-30, change * 600))
    }

    static func intervalMark(_ workout: ActiveWorkout) -> GoalIntervalMark? {
        guard let paces = workout.intervalPaces, !paces.isEmpty,
              let bpms = workout.intervalBPM, !bpms.isEmpty else { return nil }
        return GoalIntervalMark(date: workout.startedAt,
                                pace: paces.reduce(0, +) / Double(paces.count),
                                bpm: Double(bpms.reduce(0, +)) / Double(bpms.count))
    }

    /// Nach dem Sichern eines Trainings: Prognosen der passenden aktiven Ziele neu berechnen (Verlauf, Status,
    /// "Hinter Plan" seit …). Der erste Wert ohne Grundlage (Testlauf in Woche 1) wird zum Startwert.
    static func record(workout: ActiveWorkout, history: [WorkoutSessionEntry], maxHeartRate: Double, now: Date = Date()) {
        for original in GoalStore.shared.active {
            var goal = original
            let relevant = goal.kind == .run ? workout.type == .laufen : (goal.kind == .strength && workout.isStrength)
            guard relevant else { continue }
            if goal.kind == .run, workout.goal?.goalID == goal.id, let mark = intervalMark(workout) {
                goal.intervalMarks = (goal.intervalMarks ?? []) + [mark]
            }
            guard let value = prediction(for: goal, history: history, maxHeartRate: maxHeartRate) else { continue }
            if goal.startValue == nil { goal.startValue = value }
            if goal.history.last?.value != value {
                goal.history.append(GoalPrediction(date: now, value: value))
            }
            goal.behindSince = goal.status(at: now) == .behind ? (goal.behindSince ?? now) : nil
            if goal.behindSince == nil { goal.adjustmentNotified = nil }
            if GoalSchedule.needsAdjustment(goal, now: now), goal.adjustmentNotified != true {
                goal.adjustmentNotified = true
                GoalLifecycle.notifyAdjustment(goal)
            }
            if goal != original { GoalStore.shared.save(goal) }
        }
    }

    // MARK: Vorgaben Lauf

    struct Preset: Equatable {
        let type: WorkoutType
        let prefs: CardioPrefs
        let title: String
        let link: WeekPlan.GoalLink
    }

    /// Cardio-Setup aus einer Ziel-Einheit: lockere/lange Läufe und Tests mit Distanz (lockere ggf. mit
    /// Steigerungen danach), Intervalle und Tempo als Intervall-Timer mit Pace-Vorgabe; Zonen-Hinweis an.
    static func cardioPreset(for session: WeekPlan.Session, goal: TrainingGoal) -> Preset? {
        guard let link = session.goal, goal.kind == .run else { return nil }
        let goalPace = (goal.targetSeconds ?? 3300) / max(goal.distanceKm ?? 10, 1)
        let detailPace = paceSeconds(in: link.detail)
        var prefs = CardioPrefs.load(for: .laufen)
        prefs.zoneHint = true
        if prefs.announcements == .off { prefs.announcements = .everyKm }
        prefs.targetPace = nil
        prefs.strides = nil
        switch link.kind {
        case "interval", "tempo":
            let workPace = detailPace ?? goalPace * (link.kind == "tempo" ? 1 : 0.96)
            let reps = repetitions(in: session.template, pace: workPace)
            prefs.goal.kind = .intervals
            prefs.goal.rounds = reps?.rounds ?? 5
            prefs.goal.workSeconds = reps?.workSeconds ?? 180
            prefs.goal.restSeconds = restSeconds(in: link.detail, pace: goalPace) ?? 120
            prefs.targetPace = Int(workPace.rounded())
        case "race":
            prefs.goal.kind = .distance
            prefs.goal.distanceKm = goal.distanceKm ?? link.km ?? 10
            prefs.targetPace = Int(goalPace.rounded())
        case "test":
            prefs.goal.kind = .distance
            prefs.goal.distanceKm = link.km ?? 5
            prefs.targetPace = Int((detailPace ?? goalPace).rounded())
        default:
            prefs.goal.kind = .distance
            prefs.goal.distanceKm = link.km ?? 5
            // "mit 4 Steigerungen": nach der Strecke Ansage + Timer in Cardio-Live.
            prefs.strides = PlanTerms.stridePlan(in: "\(session.template) · \(link.detail)")
        }
        return Preset(type: .laufen, prefs: prefs, title: session.template, link: link)
    }

    /// "6 × 1 min schnell", "5 × 1.000 m", "Tempolauf 3 × 2 km", "3 × 3 min Zielpace" → Runden + Arbeitszeit.
    static func repetitions(in text: String, pace: Double) -> (rounds: Int, workSeconds: Int)? {
        guard let groups = firstMatch(#"(\d+)\s*[×xX]\s*([\d.,]+)\s*(min|km|m|s)\b"#, in: text), groups.count == 3,
              let rounds = Int(groups[0]) else { return nil }
        let amount = number(groups[1])
        let seconds: Double
        switch groups[2] {
        case "min": seconds = amount * 60
        case "s": seconds = amount
        case "km": seconds = amount * pace
        default: seconds = amount / 1000 * pace
        }
        guard rounds > 0, seconds >= 10 else { return nil }
        return (min(rounds, 30), Int(seconds.rounded()))
    }

    /// "2 min Trabpause", "400 m Trab", "90 s Pause".
    static func restSeconds(in text: String, pace: Double) -> Int? {
        if let groups = firstMatch(#"([\d.,]+)\s*min\s*(Trab|Pause|Geh)"#, in: text) {
            return Int((number(groups[0]) * 60).rounded())
        }
        if let groups = firstMatch(#"([\d.,]+)\s*m\s*(Trab|Geh)"#, in: text) {
            return Int((number(groups[0]) / 1000 * pace * 1.35).rounded())
        }
        if let groups = firstMatch(#"(\d+)\s*s\s*(Trab|Pause|Geh)"#, in: text) {
            return Int(groups[0])
        }
        return nil
    }

    /// Erste Zeitangabe "5:10" als Sekunden.
    static func paceSeconds(in text: String) -> Double? {
        guard let groups = firstMatch(#"(\d{1,2}):(\d{2})"#, in: text), groups.count == 2,
              let minutes = Double(groups[0]), let seconds = Double(groups[1]) else { return nil }
        let total = minutes * 60 + seconds
        return (150...900).contains(total) ? total : nil
    }

    private static func number(_ text: String) -> Double {
        // "1.000" ist ein Tausenderpunkt, "2,5" ein Dezimalkomma.
        let cleaned = text.contains(",") ? text.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            : (text.split(separator: ".").last?.count == 3 ? text.replacingOccurrences(of: ".", with: "") : text)
        return Double(cleaned) ?? 0
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).compactMap { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }

    // MARK: Vorgaben Kraft

    /// Kraft-Live für eine Ziel-Einheit: Topsatz (+1,25 kg zur letzten Woche, wenn alle Wiederholungen saßen)
    /// und Back-off-Sätze; am Testtag 50/70/85/95 % und der Versuch. Eigene Ziele: drei Sätze mit dem
    /// Wochenwert.
    static func strengthExercises(for session: WeekPlan.Session, goal: TrainingGoal, history: [WorkoutSessionEntry]) -> [WorkoutExerciseInput] {
        guard let link = session.goal else { return [] }
        if goal.kind == .custom {
            let value = goal.plan?.weeks.first { $0.n == link.week }?.volume ?? goal.customValue ?? 10
            let reps = String(Int(value.rounded()))
            return [WorkoutExerciseInput(name: goal.customTitle ?? session.template,
                                         sets: (0..<3).map { _ in WorkoutSetInput(repsText: reps) })]
        }
        let name = goal.exercise ?? session.template
        if link.kind == "test" {
            let target = goal.targetKg ?? 100
            let steps: [(Double, Int)] = [(0.5, 5), (0.7, 3), (0.85, 2), (0.95, 1)]
            var sets = steps.map { share, reps in WorkoutSetInput(kgText: kgText(roundKg(target * share)), repsText: String(reps)) }
            sets.append(WorkoutSetInput(kgText: kgText(target), repsText: String(goal.targetReps ?? 1)))
            return [WorkoutExerciseInput(name: name, sets: sets)]
        }
        let prescription = topSet(goal: goal, week: link.week, history: history)
        var sets = [WorkoutSetInput(kgText: kgText(prescription.top), repsText: "3")]
        sets += (0..<3).map { _ in WorkoutSetInput(kgText: kgText(prescription.backoff), repsText: "5") }
        return [WorkoutExerciseInput(name: name, sets: sets)]
    }

    /// Topsatz und Back-off der Woche.
    static func topSet(goal: TrainingGoal, week: Int, history: [WorkoutSessionEntry]) -> (top: Double, backoff: Double) {
        let planned = goal.plan?.weeks.first { $0.n == week }?.volume ?? goal.prediction ?? (goal.targetKg ?? 100) * 0.9
        var top = roundKg(planned * 0.92)
        if let last = lastTopSet(exercise: goal.exercise ?? "", history: history) {
            top = last.reps >= 3 ? last.kg + 1.25 : last.kg
            // Entlastungswoche: −10 %.
            if goal.plan?.weeks.first(where: { $0.n == week })?.lighter == true { top = roundKg(top * 0.9) }
        }
        return (top, roundKg(top * 0.87))
    }

    /// Schwerster erledigter Satz der letzten Kraft-Einheit mit dieser Übung (höchstens 14 Tage alt).
    static func lastTopSet(exercise: String, history: [WorkoutSessionEntry], now: Date = Date()) -> (kg: Double, reps: Int)? {
        let name = exercise.lowercased()
        let cutoff = now.addingTimeInterval(-14 * 86_400)
        guard let session = history.filter({ $0.date >= cutoff && $0.exercises.contains { $0.name.lowercased() == name } })
            .max(by: { $0.date < $1.date }) else { return nil }
        let sets = session.exercises.filter { $0.name.lowercased() == name }.flatMap(\.sets).filter(\.isDone)
        guard let best = sets.compactMap({ set -> (kg: Double, reps: Int)? in
            guard let kg = set.kg, let reps = set.reps, kg > 0 else { return nil }
            return (kg, reps)
        }).max(by: { $0.kg < $1.kg }) else { return nil }
        return best
    }

    static func roundKg(_ kg: Double) -> Double { (kg / 1.25).rounded() * 1.25 }

    private static func kgText(_ kg: Double) -> String { TrainingMath.kgText(kg) }
}
