import Foundation

/// Kraft-Rechenregeln für die Trainingsentwicklung: geschätztes Maximalgewicht (e1RM) nach Epley,
/// Rückrechnung auf Wiederholungszahlen und Formatierung ("57.5").
enum StrengthMath {
    /// e1RM nach Epley: Gewicht × (1 + Wdh./30). Bei einer Wiederholung ist es das Gewicht selbst.
    static func e1RM(kg: Double, reps: Int) -> Double {
        guard kg > 0, reps > 0 else { return 0 }
        return reps == 1 ? kg : kg * (1 + Double(reps) / 30)
    }

    /// Umkehrung: welches Gewicht ist bei `reps` Wiederholungen zu erwarten.
    static func weight(forReps reps: Int, e1RM: Double) -> Double {
        reps <= 1 ? e1RM : e1RM / (1 + Double(reps) / 30)
    }

    static func roundToHalf(_ value: Double) -> Double { (value * 2).rounded() / 2 }

    /// "57.5" bzw. "60" – Punkt als Dezimaltrenner wie in der Vorlage.
    static func kg(_ value: Double) -> String {
        let rounded = roundToHalf(value)
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded)
    }

    /// Gewichtssteigerung beim nächsten Schritt: 2,5 kg, ab 80 kg 5 kg.
    static func increment(for kg: Double) -> Double { kg >= 80 ? 5 : 2.5 }
}

/// Ein abgeschlossener Satz (nur Sätze mit Häkchen und Wiederholungen zählen).
struct DoneSet: Hashable {
    let kg: Double
    let reps: Int

    var e1RM: Double { StrengthMath.e1RM(kg: kg, reps: reps) }

    /// "57.5 × 8" bzw. "10 Wdh." ohne Gewicht.
    var shortText: String { kg > 0 ? "\(StrengthMath.kg(kg)) × \(reps)" : "\(reps) Wdh." }
    /// "57.5 kg × 8" bzw. "10 Wdh.".
    var longText: String { kg > 0 ? "\(StrengthMath.kg(kg)) kg × \(reps)" : "\(reps) Wdh." }
}

/// Eine Übung in einer Trainingseinheit, verdichtet auf die Kennzahlen der Entwicklung.
struct ExerciseSessionStat: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let sets: [DoneSet]
    /// Neuer Bestwert gegenüber allen früheren Einheiten dieser Übung (e1RM bzw. Wdh. ohne Gewicht).
    var isPR = false

    var isBodyweight: Bool { sets.allSatisfy { $0.kg <= 0 } }
    var e1RM: Double { sets.map(\.e1RM).max() ?? 0 }
    var maxReps: Int { sets.map(\.reps).max() ?? 0 }
    var totalReps: Int { sets.reduce(0) { $0 + $1.reps } }
    var volume: Double { sets.reduce(0) { $0 + $1.kg * Double($1.reps) } }
    var heaviest: Double { sets.map(\.kg).max() ?? 0 }

    /// Bester Satz: höchstes e1RM, ohne Gewicht die meisten Wiederholungen.
    var topSet: DoneSet {
        if isBodyweight { return sets.max { $0.reps < $1.reps } ?? DoneSet(kg: 0, reps: 0) }
        return sets.max { ($0.e1RM, $0.kg) < ($1.e1RM, $1.kg) } ?? DoneSet(kg: 0, reps: 0)
    }

    /// Hauptkennzahl für Bestwerte und Trends.
    var primaryValue: Double { isBodyweight ? Double(maxReps) : e1RM }
}

/// Kennzahl der Fortschritts-Diagramme.
enum ProgressMetric: String, CaseIterable, Identifiable {
    case e1rm, topSet, volume, reps
    var id: String { rawValue }

    var label: String {
        switch self {
        case .e1rm: return "e1RM"
        case .topSet: return "Top-Satz"
        case .volume: return "Volumen"
        case .reps: return "Wdh."
        }
    }

    func value(_ stat: ExerciseSessionStat) -> Double {
        switch self {
        case .e1rm: return stat.primaryValue
        case .topSet: return stat.isBodyweight ? Double(stat.maxReps) : stat.topSet.kg
        case .volume: return stat.isBodyweight ? Double(stat.totalReps) : stat.volume
        case .reps: return Double(stat.maxReps)
        }
    }

    /// Einheit hinter dem großen Wert ("kg e1RM").
    func unit(bodyweight: Bool) -> String {
        if bodyweight || self == .reps { return "Wdh." }
        switch self {
        case .e1rm: return "kg e1RM"
        case .topSet: return "kg"
        case .volume: return "kg Volumen"
        case .reps: return "Wdh."
        }
    }

    func format(_ value: Double, bodyweight: Bool) -> String {
        if bodyweight || self == .reps { return "\(Int(value.rounded()))" }
        if self == .volume { return PremiumFormat.num(value) }
        return StrengthMath.kg(value)
    }
}

/// Empfehlung für die nächste Einheit (Doppelte Progression: erst Wiederholungen, dann Gewicht).
struct NextStepSuggestion: Equatable {
    /// "57.5 kg × 9–10"
    let headline: String
    /// Ein Satz für die Übersichtskarte.
    let short: String
    /// Ausführliche Begründung für die Detailseite.
    let detail: String
    let target: ExerciseTarget
}

/// Für die nächste Einheit gemerktes Ziel einer Übung (aus "In Vorlage übernehmen") – füllt beim Eintragen
/// Gewicht und Wiederholungen vor, bis die Übung das nächste Mal gespeichert wird.
struct ExerciseTarget: Codable, Equatable {
    var kg: Double?
    var repsLow: Int
    var repsHigh: Int

    var text: String {
        let reps = repsLow == repsHigh ? "\(repsLow)" : "\(repsLow)–\(repsHigh)"
        if let kg, kg > 0 { return "\(StrengthMath.kg(kg)) kg × \(reps)" }
        return "\(reps) Wdh."
    }
}

/// Status einer Übung in der Liste.
enum ExerciseTrendStatus {
    case best, rising, stagnant, falling, new

    var badge: String? {
        switch self {
        case .best: return "Bestwert"
        case .stagnant: return "Stagniert"
        case .falling: return "Rückläufig"
        case .rising, .new: return nil
        }
    }
}

/// Entwicklung einer Übung über alle gespeicherten Krafteinheiten.
struct ExerciseProgress: Identifiable {
    let name: String
    /// Vorlage, zu der die Übung gehört ("Push"), sonst `nil`.
    let group: String?
    /// Chronologisch, älteste zuerst.
    let sessions: [ExerciseSessionStat]

    var id: String { name }
    var isBodyweight: Bool { sessions.last?.isBodyweight ?? true }
    var last: ExerciseSessionStat? { sessions.last }
    /// Letzte 8 Einheiten (Grundlage der Diagramme und Trends).
    var recent: [ExerciseSessionStat] { Array(sessions.suffix(8)) }

    /// Veränderung der Hauptkennzahl über die letzten 8 Einheiten.
    var change: (absolute: Double, percent: Double)? {
        guard recent.count >= 2, let first = recent.first?.primaryValue, let last = recent.last?.primaryValue, first > 0 else { return nil }
        return (last - first, (last - first) / first * 100)
    }

    var status: ExerciseTrendStatus {
        guard sessions.count >= 2, let last else { return .new }
        if last.isPR { return .best }
        let lastThree = sessions.suffix(3)
        let before = sessions.dropLast(3)
        if lastThree.count == 3, let bestBefore = before.map(\.primaryValue).max() {
            let values = lastThree.map(\.primaryValue)
            let spread = (values.max() ?? 0) - (values.min() ?? 0)
            if (values.max() ?? 0) <= bestBefore, spread <= max(bestBefore * 0.02, 0.5) { return .stagnant }
        }
        if let change, change.percent > 0.5 { return .rising }
        if let change, change.percent < -0.5 { return .falling }
        return .stagnant
    }

    func prCount(since date: Date) -> Int { sessions.filter { $0.isPR && $0.date >= date }.count }

    /// Schwerster Satz (bei Gleichstand mehr Wiederholungen) mit Datum.
    var heaviestSet: (set: DoneSet, date: Date)? {
        allSets.max { ($0.set.kg, $0.set.reps) < ($1.set.kg, $1.set.reps) }
    }

    private var allSets: [(set: DoneSet, date: Date)] {
        sessions.flatMap { session -> [(set: DoneSet, date: Date)] in
            session.sets.map { (set: $0, date: session.date) }
        }
    }

    /// Satz mit den meisten Wiederholungen (bei Gleichstand mehr Gewicht) mit Datum.
    var mostRepsSet: (set: DoneSet, date: Date)? {
        allSets.max { ($0.set.reps, $0.set.kg) < ($1.set.reps, $1.set.kg) }
    }

    var maxVolumeSession: ExerciseSessionStat? { sessions.max { $0.volume < $1.volume } }

    /// Üblichster Wiederholungsbereich (häufigste Wdh.-Zahl der letzten 8 Einheiten).
    var usualReps: Int {
        let reps = recent.flatMap { $0.sets.map(\.reps) }
        let counts = Dictionary(grouping: reps, by: { $0 }).mapValues(\.count)
        return counts.max { ($0.value, -$0.key) < ($1.value, -$1.key) }?.key ?? 8
    }

    /// Lineare Prognose der Kennzahl 4 Wochen nach der letzten Einheit (nur bei steigendem Trend).
    func forecast(_ metric: ProgressMetric, days: Double = 28) -> Double? {
        let points = recent
        guard points.count >= 3, let lastDate = points.last?.date else { return nil }
        let xs = points.map { $0.date.timeIntervalSince(lastDate) / 86_400 }
        let ys = points.map { metric.value($0) }
        let meanX = xs.reduce(0, +) / Double(xs.count)
        let meanY = ys.reduce(0, +) / Double(ys.count)
        let denominator = xs.reduce(0) { $0 + ($1 - meanX) * ($1 - meanX) }
        guard denominator > 0 else { return nil }
        let slope = zip(xs, ys).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) } / denominator
        guard slope > 0 else { return nil }
        let intercept = meanY - slope * meanX
        return intercept + slope * days
    }

    /// Doppelte Progression: im üblichen Bereich (L…L+2 Wdh.) erst die Wiederholungen steigern, wenn alle
    /// Sätze mit dem Top-Gewicht die Obergrenze schaffen, das Gewicht erhöhen.
    var suggestion: NextStepSuggestion? {
        guard let last, !last.sets.isEmpty else { return nil }
        if last.isBodyweight {
            let next = last.maxReps + 1
            return NextStepSuggestion(
                headline: "\(next) Wdh.",
                short: "Nächstes Mal \(next) Wdh. im besten Satz.",
                detail: "Du hast zuletzt \(last.maxReps) Wiederholungen geschafft. Versuch eine mehr – so wächst die Kraft Schritt für Schritt.",
                target: ExerciseTarget(kg: nil, repsLow: next, repsHigh: next)
            )
        }
        let weight = last.heaviest
        let topSets = last.sets.filter { $0.kg == weight }
        let count = max(1, topSets.count)
        let minReps = topSets.map(\.reps).min() ?? last.maxReps
        let low = min(max(usualReps, 5), 15)
        let high = low + 2
        let increment = StrengthMath.increment(for: weight)
        let w = StrengthMath.kg(weight)
        let next = StrengthMath.kg(weight + increment)

        if minReps >= high {
            return NextStepSuggestion(
                headline: "\(next) kg × \(low)",
                short: "Nächstes Mal \(next) kg × \(low). Du hast \(count) × \(minReps) mit \(w) kg geschafft.",
                detail: "Du hast \(count) × \(minReps) mit \(w) kg sauber geschafft – Zeit für mehr Gewicht. Starte mit \(low) Wiederholungen und arbeite dich wieder auf \(high) hoch.",
                target: ExerciseTarget(kg: weight + increment, repsLow: low, repsHigh: low)
            )
        }
        let from = min(minReps + 1, high)
        let range = from < high ? "\(from)–\(high)" : "\(high)"
        return NextStepSuggestion(
            headline: "\(w) kg × \(range)",
            short: "Nächstes Mal \(w) kg × \(range). Bei \(count) × \(high) auf \(next) kg erhöhen.",
            detail: "Du hast \(count) × \(minReps) sauber geschafft. Steigere zuerst die Wiederholungen – bei \(count) × \(high) geht es auf \(next) kg.",
            target: ExerciseTarget(kg: weight, repsLow: from, repsHigh: high)
        )
    }

    /// "Push · Brust · Schulter"
    var subtitle: String {
        ([group].compactMap { $0 } + Self.muscles(for: name)).joined(separator: " · ")
    }

    // MARK: Aufbau

    /// Alle Übungen mit mindestens einer abgeschlossenen Einheit – in der Reihenfolge der Vorlagen,
    /// Übungen ohne Vorlage danach (alphabetisch).
    static func build(history: [WorkoutSessionEntry], templates: [WorkoutTemplate]) -> [ExerciseProgress] {
        var byName: [String: [ExerciseSessionStat]] = [:]
        for session in history where session.type.isStrength {
            for exercise in session.exercises {
                let sets = exercise.sets.compactMap { set -> DoneSet? in
                    guard set.isDone, let reps = set.reps, reps > 0 else { return nil }
                    return DoneSet(kg: max(0, set.kg ?? 0), reps: reps)
                }
                guard !sets.isEmpty else { continue }
                byName[exercise.name, default: []].append(ExerciseSessionStat(id: session.id, date: session.date, sets: sets))
            }
        }

        var groupOf: [String: String] = [:]
        var order: [String] = []
        for template in templates where template.type.isStrength {
            for name in template.exerciseNames where groupOf[name] == nil {
                groupOf[name] = template.name
                order.append(name)
            }
        }
        let extra = byName.keys.filter { groupOf[$0] == nil }.sorted()

        return (order + extra).compactMap { name -> ExerciseProgress? in
            guard var stats = byName[name], !stats.isEmpty else { return nil }
            stats.sort { $0.date < $1.date }
            var best = 0.0
            for index in stats.indices {
                let value = stats[index].primaryValue
                stats[index].isPR = index > 0 && value > best + 0.01
                best = max(best, value)
            }
            return ExerciseProgress(name: name, group: groupOf[name], sessions: stats)
        }
    }

    // MARK: Muskelgruppen

    static func muscles(for name: String) -> [String] {
        let n = name.lowercased()
        func has(_ keys: String...) -> Bool { keys.contains { n.contains($0) } }
        if has("reverse fly", "reverse flys", "face pull") { return ["Hintere Schulter"] }
        if has("schrägbank", "bankdrück", "bench") { return ["Brust", "Schulter"] }
        if has("butterfly", "fly", "brustpresse") { return ["Brust"] }
        if has("dips") { return ["Trizeps", "Brust"] }
        if has("trizeps", "french press") { return ["Trizeps"] }
        if has("seitheben", "schulterdrück", "military", "frontheben") { return ["Schulter"] }
        if has("latzug", "klimmz", "pull-up", "pullup") { return ["Rücken", "Bizeps"] }
        if has("rudern", "row") { return ["Rücken"] }
        if has("kreuzheben", "deadlift") { return ["Rücken", "Beine"] }
        if has("beinbeuger", "leg curl") { return ["Beinbeuger"] }
        if has("bizeps", "curl") { return ["Bizeps"] }
        if has("beinstrecker", "leg extension") { return ["Quadrizeps"] }
        if has("beinpresse", "kniebeuge", "squat", "ausfallschritt", "lunge") { return ["Beine", "Po"] }
        if has("schenkel", "adduk", "abduk") { return ["Adduktoren"] }
        if has("wade") { return ["Waden"] }
        if has("crunch", "bauch", "plank", "sit-up") { return ["Bauch"] }
        return []
    }
}

extension ExerciseProgress {
    /// Wie `build`, aber zwischengespeichert und app-weit geteilt (Trainingsentwicklung, Frag AyriAI,
    /// Wochenplanung): neu berechnet nur, wenn sich Einheiten oder Vorlagen geändert haben.
    @MainActor
    static func cached(store: TrainingAvatarStore) -> [ExerciseProgress] {
        ExerciseProgressCache.shared.progress(store: store)
    }
}

@MainActor
private final class ExerciseProgressCache {
    static let shared = ExerciseProgressCache()

    private var key: (store: ObjectIdentifier, history: Int, templates: Int)?
    private var cached: [ExerciseProgress] = []

    func progress(store: TrainingAvatarStore) -> [ExerciseProgress] {
        let id = ObjectIdentifier(store)
        if let key, key.store == id, key.history == store.historyRevision, key.templates == store.templatesRevision {
            return cached
        }
        cached = ExerciseProgress.build(history: store.history, templates: store.templates)
        key = (id, store.historyRevision, store.templatesRevision)
        return cached
    }
}
