import Foundation

/// Kennzahlen eines beendeten Trainings für den Abschluss (Teil 14) und den gesicherten Eintrag.
struct WorkoutSummaryStats {
    let workout: ActiveWorkout
    let end: Date
    let activeSeconds: TimeInterval
    let avgHeartRate: Double?
    let maxHeartRate: Double?
    let calories: Double
    /// Sekunden je Zone 1…5.
    let zoneDurations: [TimeInterval]
    let maxHR: Double

    init(workout: ActiveWorkout, maxHeartRate: Double, profile: UserProfile, weightKg: Double?) {
        self.workout = workout
        let end = workout.endedAt ?? Date()
        self.end = end
        activeSeconds = workout.activeTime(at: end)
        let beats = workout.heartRate.map(\.bpm)
        avgHeartRate = beats.isEmpty ? nil : Double(beats.reduce(0, +)) / Double(beats.count)
        self.maxHeartRate = beats.max().map(Double.init)
        calories = TrainingMath.calories(workout.heartRate, weightKg: weightKg ?? 75, age: Double(profile.age ?? 30), sex: profile.biologicalSex)
        zoneDurations = TrainingMath.zoneDurations(workout.heartRate, maxHeartRate: maxHeartRate)
        maxHR = maxHeartRate
    }

    var type: WorkoutType { workout.type }

    // MARK: Cardio

    /// Distanz in km für Arten mit Strecke (Schwimmen aus Bahnen).
    var distanceKm: Double? {
        guard type.measuresDistance || type == .schwimmen else { return nil }
        let km = workout.distanceKm
        return km > 0 ? km : nil
    }

    /// Ø Pace (s/km) – Laufen, Gehen.
    var averagePace: Double? {
        guard type.usesPace, let distanceKm, distanceKm > 0.05 else { return nil }
        return activeSeconds / distanceKm
    }

    /// Ø km/h – Rad.
    var averageSpeed: Double? {
        guard type == .rad, let distanceKm, activeSeconds > 0 else { return nil }
        return distanceKm / (activeSeconds / 3600)
    }

    /// Schwimmen: Pace pro 100 m.
    var pacePer100: Double? {
        guard type == .schwimmen, let distanceKm, distanceKm > 0 else { return nil }
        return activeSeconds / (distanceKm * 10)
    }

    /// Ø Kadenz (Schritte/min) aus den Schritten über die aktive Zeit.
    var cadence: Int? {
        guard [.laufen, .gehen].contains(type), workout.steps > 0, activeSeconds > 60 else { return workout.cadence }
        return Int((Double(workout.steps) / (activeSeconds / 60)).rounded())
    }

    /// Splits mit dem schnellsten markiert.
    var fastestSplitIndex: Int? {
        workout.splits.min { $0.pace < $1.pace }?.index
    }

    var isNegativeSplit: Bool {
        let paces = workout.splits.map(\.pace)
        guard paces.count >= 3 else { return false }
        return zip(paces, paces.dropFirst()).allSatisfy { $1 < $0 }
    }

    /// Laufen: schnellste Zeit über 1/5/10 km aus aufeinanderfolgenden Kilometer-Splits.
    var bestEfforts: [Int: Double] {
        guard type == .laufen else { return [:] }
        let seconds = workout.splits.map(\.seconds)
        var result: [Int: Double] = [:]
        for km in [1, 5, 10] where seconds.count >= km {
            var best = Double.infinity
            for start in 0...(seconds.count - km) {
                best = min(best, seconds[start..<(start + km)].reduce(0, +))
            }
            result[km] = best
        }
        return result
    }

    /// HIIT: Pulsspitze je Runde (Arbeitsphase + folgende Pause).
    var roundPeaks: [Int] {
        guard let goal = workout.prefs?.goal, goal.kind == .intervals else { return [] }
        let cycle = TimeInterval(goal.workSeconds + goal.restSeconds)
        guard cycle > 0 else { return [] }
        var peaks: [Int] = []
        for round in 0..<goal.rounds {
            let from = workout.startedAt.addingTimeInterval(Double(round) * cycle)
            let to = from.addingTimeInterval(cycle)
            guard from < end else { break }
            if let peak = workout.heartRate.filter({ $0.t >= from && $0.t < to }).map(\.bpm).max() { peaks.append(peak) }
        }
        return peaks
    }

    // MARK: Ziel

    var goalReached: Bool {
        guard let goal = workout.prefs?.goal else { return false }
        switch goal.kind {
        case .distance: return workout.distanceKm >= goal.distanceKm
        case .time: return activeSeconds >= Double(goal.minutes * 60)
        case .laps: return workout.poolLaps >= goal.laps
        case .pace:
            guard let averagePace else { return false }
            return averagePace <= Double(goal.paceSeconds)
        case .zone:
            let total = zoneDurations.reduce(0, +)
            return total > 0 && zoneDurations[min(max(goal.zone - 1, 0), 4)] / total >= 0.5
        case .intervals:
            return TrainingMath.intervalState(activeSeconds: activeSeconds, work: goal.workSeconds, rest: goal.restSeconds, rounds: goal.rounds).finished
        case .open:
            return false
        }
    }

    // MARK: Kraft

    var volume: Double { workout.volume }
    var setCount: Int { workout.doneSetCount }
    var reps: Int { workout.totalReps }

    // MARK: Bestwerte

    /// Bestwert-Pillen ("Schnellste 5 km seit Juli", "Längster Lauf bisher", "Bestwert: Latzug 65 kg").
    @MainActor
    func records(store: TrainingAvatarStore) -> [String] {
        let earlier = store.history.filter { $0.id != workout.id && $0.date < workout.startedAt }
        var result: [String] = []
        if type == .laufen {
            let efforts = bestEfforts
            for km in [10, 5, 1] {
                guard let current = efforts[km] else { continue }
                let previous = earlier.filter { $0.type == .laufen }.compactMap { entry in entry.bestEfforts?[String(km)].map { (entry.date, $0) } }
                guard !previous.isEmpty else { continue }
                let faster = previous.filter { $0.1 <= current }
                if faster.isEmpty {
                    result.append("Schnellste \(km) km bisher")
                    break
                }
                if let lastFaster = faster.map({ $0.0 }).max(), workout.startedAt.timeIntervalSince(lastFaster) > 28 * 86_400 {
                    result.append("Schnellste \(km) km seit \(Self.monthFormatter.string(from: lastFaster))")
                    break
                }
            }
        }
        if let distanceKm, type.measuresDistance {
            let previous = earlier.filter { $0.type == type }.compactMap(\.distanceKm)
            if !previous.isEmpty, distanceKm > (previous.max() ?? 0) + 0.05 {
                switch type {
                case .laufen: result.append("Längster Lauf bisher")
                case .rad: result.append("Längste Radtour bisher")
                default: result.append("Längste Strecke bisher")
                }
            }
        }
        if type.isStrength {
            for exercise in workout.exercises {
                guard let top = exercise.sets.filter(\.isDone).max(by: { ($0.kg ?? 0) < ($1.kg ?? 0) }),
                      ActiveWorkoutController.isRecord(name: exercise.name, set: top, store: store) else { continue }
                let kg = top.kg ?? 0
                result.append(kg > 0 ? "Bestwert: \(exercise.name) \(TrainingMath.kgText(kg)) kg" : "Bestwert: \(exercise.name)")
            }
        }
        return result
    }

    /// Übungen mit Bestwert (für die Markierung in der Übungsliste).
    @MainActor
    func recordExercises(store: TrainingAvatarStore) -> Set<String> {
        Set(workout.exercises.compactMap { exercise in
            guard let top = exercise.sets.filter(\.isDone).max(by: { ($0.kg ?? 0) < ($1.kg ?? 0) }),
                  ActiveWorkoutController.isRecord(name: exercise.name, set: top, store: store) else { return nil }
            return exercise.name
        })
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "LLLL"
        return formatter
    }()

    // MARK: Einordnung

    /// Regeltext ohne Netz (2–3 Sätze).
    var ruleText: String {
        var sentences: [String] = []
        let total = zoneDurations.reduce(0, +)
        if type.isStrength {
            sentences.append("\(setCount) Sätze mit zusammen \(Int(volume.rounded())) kg Volumen.")
            let drops = workout.exercises.flatMap(\.sets).compactMap { set -> Int? in
                guard let peak = set.peak, let end = set.completedAt else { return nil }
                let low = workout.heartRate.filter { $0.t > end && $0.t <= end.addingTimeInterval(60) }.map(\.bpm).min()
                return low.map { peak - $0 }
            }
            if !drops.isEmpty {
                sentences.append("In den Pausen fiel dein Puls im Schnitt um \(drops.reduce(0, +) / drops.count) bpm.")
            }
        } else {
            if isNegativeSplit, let last = workout.splits.last {
                sentences.append("Negativer Split: jeder Kilometer schneller als der vorige, der letzte in \(TrainingMath.pace(last.pace)).")
            } else if let averagePace {
                sentences.append("Ø Pace \(TrainingMath.pace(averagePace)) /km über \(TrainingMath.decimal(distanceKm ?? 0, 2)) km.")
            }
        }
        if total > 60 {
            let easy = zoneDurations[0] + zoneDurations[1]
            let tempo = zoneDurations[2] + zoneDurations[3]
            if easy / total > 0.7 {
                sentences.append("Überwiegend locker in Zone 1–2 – gut für die Grundlage und eine schnelle Erholung.")
            } else if tempo / total >= 0.4 {
                sentences.append("\(Int((tempo / 60).rounded())) Minuten lagen in Zone 3–4 – genau der Bereich, der deine Ausdauer am stärksten verbessert.")
            }
            if zoneDurations[4] > 5 * 60 {
                sentences.append("Viel Zeit in Zone 5 – plane morgen etwas Lockeres ein.")
            }
        }
        if sentences.isEmpty { sentences.append("Gut gemacht – jede Einheit zählt.") }
        return sentences.prefix(3).joined(separator: " ")
    }

    /// Prompt für die AyriAI-Einordnung (JSON `{text}`).
    var aiPrompt: String {
        var facts: [String] = ["Art: \(workout.title)"]
        if let mode = workout.modeLabel { facts.append("Modus: \(mode)") }
        facts.append("Aktive Zeit: \(TrainingMath.clock(activeSeconds))")
        if let distanceKm { facts.append("Distanz: \(TrainingMath.decimal(distanceKm, 2)) km") }
        if let averagePace { facts.append("Ø Pace: \(TrainingMath.pace(averagePace)) /km") }
        if let averageSpeed { facts.append("Ø Tempo: \(TrainingMath.decimal(averageSpeed, 1)) km/h") }
        if !workout.splits.isEmpty { facts.append("Splits (Pace): " + workout.splits.map { TrainingMath.pace($0.pace) }.joined(separator: ", ")) }
        if let avgHeartRate { facts.append("Ø Puls: \(Int(avgHeartRate)) bpm, max \(Int(maxHeartRate ?? 0)) bpm (Max-HF \(Int(maxHR)))") }
        facts.append("Minuten je Zone 1–5: " + zoneDurations.map { String(Int(($0 / 60).rounded())) }.joined(separator: ", "))
        if type.isStrength {
            facts.append("Sätze: \(setCount), Wiederholungen: \(reps), Volumen: \(Int(volume)) kg")
            facts.append("Übungen: " + workout.exercises.map { exercise in
                let done = exercise.sets.filter(\.isDone)
                return "\(exercise.name) \(done.count)×\(done.compactMap(\.reps).max() ?? 0) bis \(TrainingMath.kgText(done.compactMap(\.kg).max() ?? 0)) kg"
            }.joined(separator: "; "))
        }
        if goalReached { facts.append("Ziel erreicht") }
        return """
        Du bist AyriAI, ein ruhiger, kompetenter Trainingscoach. Ordne diese gerade beendete Trainingseinheit in 2–3 kurzen Sätzen auf Deutsch ein: was gut war, was der Wert für Ausdauer/Kraft bedeutet, ggf. ein Hinweis für die Erholung. Keine Begrüßung, keine Emojis, Du-Form, konkrete Zahlen aus den Daten.
        Daten:
        \(facts.joined(separator: "\n"))
        Antworte nur als JSON: {"text": "..."}
        """
    }
}
