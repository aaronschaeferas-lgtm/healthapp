import SwiftUI

// Teil 20 · Ziel-Event mit Plan: ein Ziel mit Datum ("10 km unter 55:00 am 6. Dezember", "Bankdrücken
// 100 kg bis März"). AyriAI baut einen Plan bis dahin. Gleichzeitig höchstens ein Lauf-Ziel und ein
// Kraft- bzw. eigenes Ziel. Gespeichert unter `hm.goals`.

enum GoalKind: String, Codable, CaseIterable, Identifiable {
    case run, strength, custom
    var id: String { rawValue }

    var title: String {
        switch self {
        case .run: return "Lauf-Event"
        case .strength: return "Kraft-Ziel"
        case .custom: return "Eigenes"
        }
    }

    var subtitle: String {
        switch self {
        case .run: return "Distanz + Zielzeit"
        case .strength: return "Übung + Gewicht"
        case .custom: return "z. B. 10 Klimmzüge"
        }
    }

    var icon: String {
        switch self {
        case .run: return "figure.run"
        case .strength: return "dumbbell"
        case .custom: return "scope"
        }
    }

    var color: Color {
        switch self {
        case .run: return AppPalette.accentCoral
        case .strength: return AppPalette.fillSuccess
        case .custom: return AppPalette.lilac
        }
    }
}

/// Trainingsphasen: Aufbau `B` · Entwicklung `G` · Spezifisch `C` · Tapering `AGE`.
enum GoalPhase: String, Codable, CaseIterable {
    case build, develop, specific, taper

    var title: String {
        switch self {
        case .build: return "Aufbau"
        case .develop: return "Entwicklung"
        case .specific: return "Spezifisch"
        case .taper: return "Tapering"
        }
    }

    var color: Color {
        switch self {
        case .build: return AppPalette.accentBlue
        case .develop: return AppPalette.fillSuccess
        case .specific: return AppPalette.accentCoral
        case .taper: return AppPalette.age
        }
    }

    /// Phase je Woche (1…n), lokal berechnet: etwa ⅓ Aufbau, ⅓ Entwicklung, Rest Spezifisch, letzte Woche
    /// Tapering – dieselbe Regel wie die Leitplanken.
    static func phases(weeks: Int) -> [GoalPhase] {
        guard weeks > 1 else { return [.taper] }
        let body = weeks - 1
        let build = max(1, Int((Double(body) / 3).rounded()))
        let develop = max(1, Int((Double(body) / 3).rounded()))
        return (0..<weeks).map { index in
            if index == weeks - 1 { return .taper }
            if index < build { return .build }
            if index < build + develop { return .develop }
            return .specific
        }
    }
}

/// Eine Einheit im Ziel-Plan.
struct GoalPlanSession: Codable, Identifiable, Equatable {
    var id = UUID()
    /// 1 = Mo … 7 = So.
    var weekday: Int
    /// easy, interval, tempo, long, test, race, strength.
    var kind: String
    var title: String
    var detail: String
    var key: Bool
    var km: Double?

    var isRunning: Bool { kind != "strength" }

    var icon: String { Self.icon(kind: kind) }
    var color: Color { Self.color(kind: kind) }

    static func icon(kind: String) -> String {
        switch kind {
        case "interval", "tempo": return "bolt.fill"
        case "long": return "figure.run"
        case "test": return "scope"
        case "race": return "flag.fill"
        case "strength": return "dumbbell.fill"
        default: return "figure.run"
        }
    }

    static func color(kind: String) -> Color {
        switch kind {
        case "interval", "tempo": return AppPalette.fillSuccess
        case "long": return AppPalette.accentCoral
        case "test", "race": return AppPalette.gold
        case "strength": return AppPalette.fillSuccess
        default: return AppPalette.accentBlue
        }
    }

    static let weekdayNames = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    var dayName: String { Self.weekdayNames[max(0, min(6, weekday - 1))] }
}

struct GoalPlanWeek: Codable, Identifiable, Equatable {
    var n: Int
    var phase: GoalPhase
    /// Lauf: Kilometer der Woche; Kraft: Topsatz in kg; Eigenes: Zielwert der Woche.
    var volume: Double
    /// Leichtere Woche (Entlastung).
    var lighter: Bool
    var sessions: [GoalPlanSession]

    var id: Int { n }
}

struct GoalMilestone: Codable, Identifiable, Equatable {
    var week: Int
    /// test, event.
    var kind: String
    var title: String
    var target: String

    var id: String { "\(week)-\(kind)-\(title)" }
}

struct GoalPlan: Codable, Equatable {
    var weeks: [GoalPlanWeek]
    var milestones: [GoalMilestone]
    /// AyriAI-Satz: wie Kraft und Ziel zusammenpassen.
    var note: String
    /// Ohne AyriAI (kein Schlüssel, keine Verbindung) regelbasiert erstellt.
    var fromRules: Bool

    var testWeeks: Set<Int> { Set(milestones.filter { $0.kind == "test" }.map(\.week)) }
    var peakWeek: GoalPlanWeek? { weeks.max { $0.volume < $1.volume } }
}

struct GoalPrediction: Codable, Equatable {
    var date: Date
    var value: Double
}

/// Ergebnis eines Ziels (Event-Tag, Testtag, eigener Stand).
struct GoalResult: Codable, Equatable {
    var date: Date
    /// Lauf: Sekunden auf die Ziel-Distanz, Kraft: kg (bzw. 1RM), Eigenes: Wert.
    var value: Double
    var achieved: Bool
    /// Neue Bestzeit auf der Distanz.
    var personalBest: Bool
    /// Ø Pace des Laufs (s/km).
    var pace: Double?
    /// Ergebnis-Karte auf Heute gesehen.
    var seen: Bool
}

/// Vorbelegung für "Ziel anlegen" (Frag AyriAI, Einstellungen).
struct GoalPreset: Equatable {
    var kind: GoalKind = .run
    var distanceKm: Double?
    var targetSeconds: Double?
    var date: Date?
    var name: String?
    var exercise: String?
    var targetKg: Double?
}

/// Auftrag an den Tab Training: Ziel anlegen bzw. ein Ziel öffnen (aus Einstellungen, Mitteilungen,
/// Frag AyriAI, der Ergebnis-Karte).
enum GoalRequest: Equatable {
    case create(GoalPreset?)
    case open(UUID)
}

/// Ø Pace (s/km) und Ø Puls der Wiederholungen einer Intervall-Einheit.
struct GoalIntervalMark: Codable, Equatable {
    var date: Date
    var pace: Double
    var bpm: Double
}

/// Ein Ziel mit Datum.
struct TrainingGoal: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: GoalKind
    /// Event-Name ("Stadtlauf"), optional.
    var name: String?
    var date: Date
    var createdAt = Date()

    // Lauf
    var distanceKm: Double?
    var targetSeconds: Double?
    /// Lauftage (1 = Mo … 7 = So).
    var runDays: [Int] = []

    // Kraft
    var exercise: String?
    var targetKg: Double?
    var targetReps: Int?

    // Eigenes
    var customTitle: String?
    var customValue: Double?
    var customUnit: String?

    /// Heute möglich (Lauf: Sekunden, Kraft: geschätztes 1RM in kg, Eigenes: aktueller Wert).
    var startValue: Double?
    var plan: GoalPlan?
    var history: [GoalPrediction] = []
    /// Kalendertermin zum Datum anlegen (beim Übernehmen).
    var addToCalendar = true
    var archived = false
    /// Angelegter Kalendertermin (neue Felder bleiben optional, damit gespeicherte Ziele lesbar bleiben).
    var calendarEventID: String?
    /// Ø Pace und Puls der Intervall-Einheiten (Korrektur der Prognose um bis zu ±30 s).
    var intervalMarks: [GoalIntervalMark]?
    /// Seit wann der Status "Hinter Plan" ist (zwei Wochen → AyriAI schlägt eine Anpassung vor).
    var behindSince: Date?
    /// Mitteilung "Anpassung vorgeschlagen" schon gesendet (für diese Phase "Hinter Plan").
    var adjustmentNotified: Bool?
    /// Ergebnis am Event-Tag bzw. Testtag (danach wandert das Ziel ins Archiv).
    var result: GoalResult?

    /// "10 km unter 55:00", "Bankdrücken 100 kg", "10 Klimmzüge".
    var title: String {
        switch kind {
        case .run:
            return "\(GoalFormat.distance(distanceKm ?? 10)) unter \(GoalFormat.time(targetSeconds ?? 0))"
        case .strength:
            let reps = targetReps ?? 1
            return "\(exercise ?? "Kraft") \(GoalFormat.kg(targetKg ?? 0))" + (reps > 1 ? " × \(reps)" : "")
        case .custom:
            return "\(GoalFormat.number(customValue ?? 0)) \(customTitle ?? "")".trimmingCharacters(in: .whitespaces)
        }
    }

    /// Ziel als Zahl in der Einheit von `startValue`.
    var targetValue: Double? {
        switch kind {
        case .run: return targetSeconds
        case .strength:
            guard let kg = targetKg else { return nil }
            return GoalMath.epley(kg: kg, reps: targetReps ?? 1)
        case .custom: return customValue
        }
    }

    var eventName: String { (name?.trimmingCharacters(in: .whitespaces)).flatMap { $0.isEmpty ? nil : $0 } ?? defaultEventName }

    private var defaultEventName: String {
        switch kind {
        case .run: return "Ziel-Lauf"
        case .strength: return "Testtag"
        case .custom: return "Ziel"
        }
    }

    /// "Dein Weg zum Stadtlauf" / "Dein Weg zu 100 kg".
    var pathTitle: String {
        switch kind {
        case .run: return name?.isEmpty == false ? "Dein Weg zum \(eventName)" : "Dein Weg zu \(GoalFormat.distance(distanceKm ?? 10))"
        case .strength: return "Dein Weg zu \(GoalFormat.kg(targetKg ?? 0))"
        case .custom: return "Dein Weg zu \(title)"
        }
    }

    var weeks: Int { GoalMath.weeks(until: date) }

    /// Plan-Wochen (fest ab dem Anlegen; ohne Plan bis zum Datum).
    var planWeeks: Int { plan?.weeks.count ?? weeks }

    /// Montag der Plan-Woche `n` (1 …): die letzte Woche ist die Woche des Ziel-Datums.
    func weekStart(_ n: Int) -> Date {
        let last = WeekPlan.weekStart(of: date)
        return Calendar.current.date(byAdding: .day, value: -(planWeeks - n) * 7, to: last) ?? last
    }

    /// Tag einer Plan-Einheit (Wochentag 1 = Mo … 7 = So in Plan-Woche `week`).
    func day(of session: GoalPlanSession, week: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: session.weekday - 1, to: weekStart(week)) ?? weekStart(week)
    }

    // MARK: Fortschritt

    /// Aktuelle Prognose: letzter Verlaufswert, sonst der Stand beim Anlegen.
    var prediction: Double? { history.last?.value ?? startValue }

    /// Ideallinie: linear vom Startwert (beim Anlegen) bis zum Ziel am Ziel-Datum.
    func ideal(at day: Date) -> Double? {
        guard let start = startValue, let target = targetValue else { return nil }
        let total = date.timeIntervalSince(createdAt)
        guard total > 0 else { return target }
        let share = min(max(day.timeIntervalSince(createdAt) / total, 0), 1)
        return start + (target - start) * share
    }

    /// Lauf: kleinere Zeit ist besser; Kraft/Eigenes: größerer Wert.
    var lowerIsBetter: Bool { kind == .run }

    /// Status-Pille: Prognose gegen die Ideallinie (> 1 % besser vorne, ± 1 % im Plan, bis 3 % knapp).
    func status(at day: Date = Date()) -> GoalStatus? {
        guard let prediction, let ideal = ideal(at: day), ideal > 0 else { return nil }
        let worse = (lowerIsBetter ? prediction - ideal : ideal - prediction) / ideal * 100
        if worse < -1 { return .ahead }
        if worse <= 1 { return .onTrack }
        if worse <= 3 { return .close }
        return .behind
    }

    /// Wert im Format des Ziels ("57:00", "92,5 kg", "8").
    func formatted(_ value: Double) -> String {
        switch kind {
        case .run: return GoalFormat.time(value)
        case .strength: return GoalFormat.kg((value * 2).rounded() / 2)
        case .custom: return GoalFormat.number(value)
        }
    }

    /// Plan-Woche (1 …) eines Tages, nil vor bzw. nach dem Plan.
    func planWeek(for day: Date) -> Int? {
        let days = Calendar.current.dateComponents([.day], from: WeekPlan.weekStart(of: day), to: WeekPlan.weekStart(of: date)).day ?? 0
        let n = planWeeks - Int((Double(days) / 7).rounded())
        return n >= 1 && n <= planWeeks ? n : nil
    }
}

/// Status-Pille (Teil 20, Abschnitt 8).
enum GoalStatus {
    case ahead, onTrack, close, behind

    var title: String {
        switch self {
        case .ahead: return "Vorne"
        case .onTrack: return "Im Plan"
        case .close: return "Knapp"
        case .behind: return "Hinter Plan"
        }
    }

    var icon: String {
        switch self {
        case .ahead: return "arrow.up.right"
        case .onTrack: return "checkmark"
        case .close: return "minus"
        case .behind: return "arrow.down.right"
        }
    }

    var color: Color {
        switch self {
        case .ahead, .onTrack: return AppPalette.fillSuccess
        case .close: return AppPalette.age
        case .behind: return AppPalette.accentRed
        }
    }
}

// MARK: - Formate

enum GoalFormat {
    private static let months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    private static let monthsShort = ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"]

    /// "55:00" bzw. "1:52:30".
    static func time(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
    }

    /// "5:30 /km".
    static func pace(seconds: Double, km: Double) -> String {
        guard km > 0 else { return "–" }
        return time(seconds / km) + " /km"
    }

    static func distance(_ km: Double) -> String {
        switch km {
        case 21.0975: return "Halbmarathon"
        case 42.195: return "Marathon"
        default: return (km == km.rounded() ? String(Int(km)) : String(format: "%.1f", km).replacingOccurrences(of: ".", with: ",")) + " km"
        }
    }

    static func kg(_ value: Double) -> String {
        (value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")) + " kg"
    }

    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// "So, 6. Dezember".
    static func day(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        return "\(WeekPlan.weekdayShort(date)), \(components.day ?? 1). \(months[max(0, min(11, (components.month ?? 1) - 1))])"
    }

    /// "6. Dez".
    static func dateShort(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        return "\(components.day ?? 1). \(monthsShort[max(0, min(11, (components.month ?? 1) - 1))])"
    }

    static let weekdayLong = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]

    /// "So, 6. Dez".
    static func dayShort(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        return "\(WeekPlan.weekdayShort(date)), \(components.day ?? 1). \(monthsShort[max(0, min(11, (components.month ?? 1) - 1))])"
    }
}

// MARK: - Rechnen

enum GoalMath {
    /// Riegel: `T₂ = T₁ × (D₂ / D₁)^1.06`.
    static func riegel(seconds: Double, fromKm: Double, toKm: Double) -> Double {
        seconds * pow(toKm / fromKm, 1.06)
    }

    /// Epley: `kg × (1 + Wdh./30)` (bei 1 Wdh. das Gewicht selbst).
    static func epley(kg: Double, reps: Int) -> Double {
        reps <= 1 ? kg : kg * (1 + Double(reps) / 30)
    }

    /// Plan-Wochen (Mo–So) bis einschließlich der Woche des Datums: Woche 1 ist die laufende Woche, ab
    /// Samstag die nächste.
    static func weeks(until date: Date, from now: Date = Date()) -> Int {
        let days = Calendar.current.dateComponents([.day], from: WeekPlan.weekStart(of: now), to: WeekPlan.weekStart(of: date)).day ?? 0
        let count = Int((Double(days) / 7).rounded()) + 1 - (mondayIndex(now) >= 6 ? 1 : 0)
        return max(1, count)
    }

    struct RunEstimate {
        var seconds: Double
        /// "Aus deinem letzten 5-km-Lauf (28:41) hochgerechnet."
        var source: String
    }

    /// Bestes hochgerechnetes Ergebnis der letzten 42 Tage: Bestleistungen (5/10 km) und Läufe ≥ 3 km mit
    /// hoher Intensität (Ø-Puls ≥ 80 % des Maximalpulses bzw. RPE ≥ 7).
    static func runEstimate(distanceKm: Double, history: [WorkoutSessionEntry], maxHeartRate: Double, now: Date = Date()) -> RunEstimate? {
        let cutoff = now.addingTimeInterval(-42 * 86_400)
        var best: (seconds: Double, source: String, date: Date)?
        func consider(_ seconds: Double, km: Double, date: Date, label: String) {
            guard seconds > 0, km >= 1 else { return }
            let predicted = riegel(seconds: seconds, fromKm: km, toKm: distanceKm)
            if let current = best, predicted >= current.seconds { return }
            best = (predicted, "Aus deinem \(label) (\(GoalFormat.time(seconds))) hochgerechnet.", date)
        }
        for session in history where session.type == .laufen && session.date >= cutoff {
            if let efforts = session.bestEfforts {
                if let five = efforts["5"] { consider(five, km: 5, date: session.date, label: "schnellsten 5-km-Abschnitt") }
                if let ten = efforts["10"] { consider(ten, km: 10, date: session.date, label: "schnellsten 10-km-Abschnitt") }
            }
            guard let km = session.distanceKm, km >= 3 else { continue }
            let seconds = session.activeSeconds ?? Double(session.durationMinutes) * 60
            let hardHeart = session.avgHeartRate.map { $0 >= maxHeartRate * 0.8 } ?? false
            let hardRPE = (session.rpe ?? 0) >= 7
            guard hardHeart || hardRPE else { continue }
            consider(seconds, km: km, date: session.date, label: "\(GoalFormat.distance(km))-Lauf")
        }
        return best.map { RunEstimate(seconds: $0.seconds, source: $0.source) }
    }

    /// Geschätztes 1RM aus dem besten Satz der letzten 14 Tage.
    static func strengthEstimate(exercise: String, history: [WorkoutSessionEntry], now: Date = Date()) -> Double? {
        let cutoff = now.addingTimeInterval(-14 * 86_400)
        let name = exercise.lowercased()
        var best: Double?
        for session in history where session.date >= cutoff {
            for entry in session.exercises where entry.name.lowercased() == name {
                for set in entry.sets where set.isDone {
                    guard let kg = set.kg, let reps = set.reps, kg > 0, reps > 0, reps <= 12 else { continue }
                    let estimate = epley(kg: kg, reps: reps)
                    if best.map({ estimate > $0 }) ?? true { best = estimate }
                }
            }
        }
        return best
    }

    /// Ø Laufkilometer pro Woche der letzten 4 Wochen.
    static func weeklyRunKm(history: [WorkoutSessionEntry], now: Date = Date()) -> Double {
        let cutoff = now.addingTimeInterval(-28 * 86_400)
        let km = history.filter { $0.type == .laufen && $0.date >= cutoff }.compactMap(\.distanceKm).reduce(0, +)
        return km / 4
    }

    /// Kraft-Tage (1 = Mo … 7 = So): aus dem übernommenen Wochenplan, sonst Tage mit mind. zwei
    /// Krafteinheiten in den letzten 4 Wochen.
    @MainActor
    static func strengthDays(history: [WorkoutSessionEntry], now: Date = Date()) -> [Int] {
        if let plan = WeekPlanStore.shared.plan(containing: now), plan.adoptedAt != nil {
            let days = Set(plan.activeSessions.filter { $0.type.isStrength }.map { mondayIndex($0.date) })
            if !days.isEmpty { return days.sorted() }
        }
        let cutoff = now.addingTimeInterval(-28 * 86_400)
        var counts: [Int: Int] = [:]
        for session in history where session.type.isStrength && session.date >= cutoff {
            counts[mondayIndex(session.date), default: 0] += 1
        }
        return counts.filter { $0.value >= 2 }.map(\.key).sorted()
    }

    /// 1 = Mo … 7 = So.
    static func mondayIndex(_ date: Date) -> Int {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 = So
        return (weekday + 5) % 7 + 1
    }

    enum Rating {
        case easy, ambitious, very

        var title: String {
            switch self {
            case .easy: return "Gut machbar"
            case .ambitious: return "Ambitioniert · machbar"
            case .very: return "Sehr ambitioniert"
            }
        }

        var color: Color {
            switch self {
            case .easy: return AppPalette.fillSuccess
            case .ambitious: return AppPalette.age
            case .very: return AppPalette.accentRed
            }
        }
    }

    /// < 5 % gut machbar, 5–10 % ambitioniert, > 10 % sehr ambitioniert.
    static func rating(neededPercent: Double) -> Rating {
        if neededPercent < 5 { return .easy }
        if neededPercent <= 10 { return .ambitious }
        return .very
    }
}

// MARK: - Speicher

@MainActor
final class GoalStore: ObservableObject {
    static let shared = GoalStore()
    nonisolated static let storageKey = "hm.goals"

    @Published private(set) var goals: [TrainingGoal]
    /// Offener Auftrag an den Tab Training.
    @Published var request: GoalRequest?

    private init() {
        goals = UserDefaults.standard.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([TrainingGoal].self, from: $0) } ?? []
    }

    var active: [TrainingGoal] { goals.filter { !$0.archived } }
    /// Archiv (neueste zuerst).
    var archive: [TrainingGoal] { goals.filter(\.archived).sorted { $0.date > $1.date } }
    /// Ergebnis, dessen Karte auf Heute noch nicht gesehen wurde.
    var unseenResult: TrainingGoal? { goals.first { $0.archived && $0.result.map { !$0.seen } == true } }
    var runGoal: TrainingGoal? { active.first { $0.kind == .run } }
    /// Kraft- bzw. eigenes Ziel (eins neben dem Lauf-Ziel).
    var otherGoal: TrainingGoal? { active.first { $0.kind != .run } }

    /// Speichern; ein neues Ziel ersetzt ein aktives derselben Gruppe (Lauf bzw. Kraft/Eigenes).
    func save(_ goal: TrainingGoal) {
        var list = goals
        if let index = list.firstIndex(where: { $0.id == goal.id }) {
            list[index] = goal
        } else {
            for index in list.indices where !list[index].archived && (list[index].kind == .run) == (goal.kind == .run) {
                list[index].archived = true
            }
            list.append(goal)
        }
        goals = list
        persist()
    }

    func markResultSeen(_ id: UUID) {
        guard let index = goals.firstIndex(where: { $0.id == id }), goals[index].result != nil else { return }
        goals[index].result?.seen = true
        persist()
    }

    func delete(_ id: UUID) {
        goals.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        let snapshot = goals
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
    }
}
