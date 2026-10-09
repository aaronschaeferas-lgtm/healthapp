import SwiftUI

/// Wochenplanung mit AyriAI (Teil 10): Trainingsverteilung einer Kalenderwoche (Mo–So) mit Begründungen.
/// Gespeichert je Woche unter `hm.weekPlan.<Jahr-W##>` (JSON in UserDefaults).
struct WeekPlan: Codable, Equatable {
    struct Session: Codable, Identifiable, Equatable {
        enum Status: String, Codable { case planned, done, moved, missed }
        enum Intensity: String, Codable { case hoch, mittel, locker }

        var id = UUID()
        /// Tagesbeginn des Trainingstags.
        var date: Date
        /// Startzeit in Minuten seit Mitternacht.
        var startMinutes: Int
        var durationMin: Int
        var type: WorkoutType
        /// Vorlagenname bzw. Bezeichnung ("Push", "Laufen locker").
        var template: String
        var intensity: Intensity
        var reason: String
        var status: Status = .planned
        var calendarEventID: String?
        /// Teil 20: Einheit aus einem Ziel-Plan – fest im Wochenplan (Schloss); Schlüssel-Einheiten lassen
        /// sich nicht verschieben, lockere schon.
        var goal: GoalLink?

        var start: Date { date.addingTimeInterval(Double(startMinutes) * 60) }
        var end: Date { start.addingTimeInterval(Double(durationMin) * 60) }
        var endMinutes: Int { startMinutes + durationMin }
        var startText: String { WeekPlan.timeText(startMinutes) }

        /// Harte Einheit: Kraft (nicht locker), HIIT oder eine Schlüssel-Einheit aus dem Ziel-Plan – nie an
        /// zwei Tagen hintereinander.
        var isHard: Bool {
            (type == .kraft && intensity != .locker) || type == .hiit || goal?.key == true
        }

        /// Schlüssel-Einheit eines Ziels: bleibt, wo sie ist.
        var isLockedKey: Bool { goal?.key == true }

        /// Symbol wie in der Vorlage: Hantel, Läufer, Mobility.
        var icon: String {
            switch type {
            case .kraft: return "dumbbell.fill"
            case .yoga: return "figure.cooldown"
            default: return type.systemImage
            }
        }
    }

    /// Verbindung einer Einheit zum Ziel-Plan (Teil 20).
    struct GoalLink: Codable, Equatable {
        var goalID: UUID
        /// `GoalPlanSession.id` – dieselbe Einheit wird nicht doppelt eingeplant.
        var sessionID: UUID
        /// Plan-Woche (1 …).
        var week: Int
        /// easy, interval, tempo, long, test, race, strength.
        var kind: String
        var key: Bool
        /// "Zone 2 · ca. 6:20 /km".
        var detail: String
        var km: Double?
    }

    struct RestDay: Codable, Equatable {
        var date: Date
        var reason: String
    }

    struct Extra: Codable, Identifiable, Equatable {
        var id = UUID()
        var date: Date
        /// Bisher nur "walk" (Spaziergang für das Schritte-Ziel).
        var kind: String
        var startMinutes: Int
        var durationMin: Int
        var calendarEventID: String?

        var start: Date { date.addingTimeInterval(Double(startMinutes) * 60) }
        var title: String { kind == "walk" ? "Spaziergang" : kind.capitalized }
    }

    var weekStart: Date
    var headline: String
    var sessions: [Session]
    var restDays: [RestDay]
    var extras: [Extra]
    var rules: [String]
    /// Geplante Belastung je Tag (Mo…So, Skala 0–21).
    var plannedLoad: [Double]
    /// Vom regelbasierten Fallback erstellt (keine Verbindung / Fehler).
    var offline = false
    var adoptedAt: Date?
    /// Teil 20: nur aus dem Ziel-Plan angelegt (noch keine Wochenplanung) – "Woche planen" bleibt offen.
    var goalOnly: Bool?

    // Optionen aus "Anpassen"
    var writesCalendar = true
    var reminds = true
    var preparesPlanner = true

    var key: String { WeekPlan.storageKey(weekStart) }
    var weekNumber: Int { Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart) }
    var days: [Date] {
        (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) }
    }
    var activeSessions: [Session] { sessions.filter { $0.status != .moved }.sorted { $0.start < $1.start } }
    var totalMinutes: Int { activeSessions.reduce(0) { $0 + $1.durationMin } }

    func sessions(on day: Date) -> [Session] {
        activeSessions.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    func restDay(on day: Date) -> RestDay? {
        restDays.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    func extras(on day: Date) -> [Extra] {
        extras.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    /// Nächste noch offene Einheit ab `now`.
    func nextSession(after now: Date = Date()) -> Session? {
        activeSessions.first { $0.end > now && $0.status == .planned }
    }

    // MARK: Hilfen

    static func storageKey(_ weekStart: Date) -> String { "hm.weekPlan." + WeeklyReview.weekKey(for: weekStart) }

    static func timeText(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    /// "18:00" → 1080.
    static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return parts[0] * 60 + parts[1]
    }

    /// Montag der Woche, in der `date` liegt.
    static func weekStart(of date: Date) -> Date {
        let calendar = DateHelpers.mondayFirstCalendar
        return calendar.dateInterval(of: .weekOfYear, for: date).map { Calendar.current.startOfDay(for: $0.start) }
            ?? Calendar.current.startOfDay(for: date)
    }

    static let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    /// "Mo" … "So" für einen Tag.
    static func weekdayShort(_ date: Date) -> String {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 = So
        return weekdaySymbols[(weekday + 5) % 7]
    }
}

/// Belegte Zeiten eines Tages aus dem Kalender (Minuten seit Mitternacht).
struct BusySlot: Equatable {
    var start: Int
    var end: Int
    var title: String
}

struct BusyDay: Equatable {
    var date: Date
    var slots: [BusySlot]
    /// Ganztägige Termine (z.B. Umzug, Urlaub) – zählen als Alltagsbelastung.
    var allDayTitles: [String] = []

    var busyMinutes: Int { slots.reduce(0) { $0 + max(0, $1.end - $1.start) } }
    /// Abend belegt: ein Termin reicht über 18:30 hinaus.
    var eveningBusy: Bool { slots.contains { $0.end > 18 * 60 + 30 } }
}

// MARK: - Speicher (ohne Actor – auch aus Strukturen wie `PlannerDayContext` lesbar)

enum WeekPlanStorage {
    /// Bereits gelesene Wochen (auch "kein Plan") – der Planer fragt bei jedem Zeichnen nach, das JSON
    /// wird so nur einmal dekodiert. `save` aktualisiert den Eintrag.
    private static var cache: [String: WeekPlan?] = [:]
    private static let lock = NSLock()

    static func load(weekStart: Date) -> WeekPlan? {
        let key = WeekPlan.storageKey(weekStart)
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[key] { return cached }
        let plan = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(WeekPlan.self, from: $0) }
        cache[key] = .some(plan)
        return plan
    }

    static func load(containing date: Date) -> WeekPlan? {
        load(weekStart: WeekPlan.weekStart(of: date))
    }

    static func save(_ plan: WeekPlan) {
        guard let data = try? JSONEncoder().encode(plan) else { return }
        UserDefaults.standard.set(data, forKey: plan.key)
        lock.lock()
        cache[plan.key] = .some(plan)
        lock.unlock()
    }

    /// Übernommene Einheiten eines Tages als Planer-Termine (Art "Training").
    static func plannedEvents(on date: Date) -> [PlannerEvent] {
        guard let plan = load(containing: date), plan.adoptedAt != nil else { return [] }
        return plan.sessions(on: date).map { session in
            PlannerEvent(
                id: "weekplan-" + session.id.uuidString,
                title: "\(session.template) · Training",
                start: session.start,
                end: session.end,
                location: nil,
                isAllDay: false,
                kind: .training
            )
        }
    }

    /// Kalendertermine plus geplante Einheiten – ohne Doppelung, falls die Einheit schon im Kalender steht.
    static func merged(_ events: [PlannerEvent], on date: Date) -> [PlannerEvent] {
        let planned = plannedEvents(on: date).filter { plannedEvent in
            !events.contains { $0.kind == .training && $0.start < plannedEvent.end && $0.end > plannedEvent.start }
        }
        guard !planned.isEmpty else { return events }
        return (events + planned).sorted { $0.start < $1.start }
    }
}

// MARK: - Store

/// Beobachtbarer Zugriff für Views (Startseiten-Karte, Training-Karte, Wochenrückblick).
@MainActor
final class WeekPlanStore: ObservableObject {
    static let shared = WeekPlanStore()

    /// Wird bei jeder Änderung erhöht, damit abhängige Views neu zeichnen.
    @Published private(set) var revision = 0

    func plan(weekStart: Date) -> WeekPlan? {
        _ = revision
        return WeekPlanStorage.load(weekStart: weekStart)
    }

    func plan(containing date: Date) -> WeekPlan? { plan(weekStart: WeekPlan.weekStart(of: date)) }

    func save(_ plan: WeekPlan) {
        WeekPlanStorage.save(plan)
        revision += 1
    }

    /// Woche, die gerade geplant werden kann: sonntags ab 17:00 die kommende, montags bis 12:00 die
    /// laufende – `nil` außerhalb dieses Fensters.
    static func planningWeekStart(now: Date = Date()) -> Date? {
        let calendar = Calendar.current
        // Zum Testen (Startargument "-forceWeekPlan"): immer die kommende Woche planen.
        if ProcessInfo.processInfo.arguments.contains("-forceWeekPlan") {
            return calendar.date(byAdding: .day, value: 7, to: WeekPlan.weekStart(of: now))
        }
        let weekday = calendar.component(.weekday, from: now)
        let hour = calendar.component(.hour, from: now)
        if weekday == 1, hour >= 17 {
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
        }
        if weekday == 2, hour < 12 {
            return calendar.startOfDay(for: now)
        }
        return nil
    }

    /// Karte "Nächste Woche planen" zeigen: im Zeitfenster und noch kein Plan übernommen.
    func needsPlanning(now: Date = Date()) -> Date? {
        guard let weekStart = Self.planningWeekStart(now: now) else { return nil }
        guard let plan = plan(weekStart: weekStart) else { return weekStart }
        return plan.adoptedAt == nil || plan.goalOnly == true ? weekStart : nil
    }

    /// Status der vergangenen Einheiten aus den tatsächlich absolvierten Workouts ableiten: am selben Tag
    /// ein Workout derselben Gruppe (Kraft/Ausdauer/Mobility) → erledigt, sonst nach Tagesende verpasst.
    func refreshStatuses(workouts: [WorkoutDisplayEntry], now: Date = Date()) {
        for weekStart in [WeekPlan.weekStart(of: now), Calendar.current.date(byAdding: .day, value: -7, to: WeekPlan.weekStart(of: now))].compactMap({ $0 }) {
            guard var plan = WeekPlanStorage.load(weekStart: weekStart), plan.adoptedAt != nil else { continue }
            var changed = false
            for index in plan.sessions.indices where plan.sessions[index].status != .moved {
                let session = plan.sessions[index]
                let done = workouts.contains {
                    Calendar.current.isDate($0.date, inSameDayAs: session.date) && $0.type.group == session.type.group
                }
                let newStatus: WeekPlan.Session.Status
                if done {
                    newStatus = .done
                } else if Calendar.current.startOfDay(for: now) > session.date {
                    newStatus = .missed
                } else {
                    newStatus = .planned
                }
                if newStatus != session.status {
                    plan.sessions[index].status = newStatus
                    changed = true
                }
            }
            if changed { save(plan) }
        }
    }
}
