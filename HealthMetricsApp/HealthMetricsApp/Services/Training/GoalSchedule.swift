import EventKit
import Foundation

/// Teil 20 · Ziel-Plan und Wochenplan (Teil 10). Der Ziel-Plan ist das Gerüst (alle Wochen in `hm.goals`);
/// in den Wochenplan kommt jeweils nur die laufende Woche – beim Übernehmen und beim Öffnen der App,
/// zusammengeführt mit dem, was schon drinsteht: Kraft bleibt, ein anderer offener Lauf am selben Tag weicht
/// dem Ziel-Lauf. Gibt es noch keinen Wochenplan, entsteht einer nur aus den Ziel-Einheiten (`goalOnly`);
/// "Woche planen" bleibt dann offen. Die Sonntags-Planung bekommt die Ziel-Einheiten der nächsten Woche als
/// feste Einheiten (`fixedSessions`) und plant Kraft und Rest drumherum. Pausen (Urlaub, Krank, Eigene)
/// gehen vor: An Pausen-Tagen stehen keine Ziel-Einheiten.
@MainActor
enum GoalSchedule {
    // MARK: Einheiten

    /// Ziel-Einheiten einer Kalenderwoche als Wochenplan-Einheiten (ab `earliest`, ohne Pausen-Tage).
    static func sessions(weekStart: Date, goals: [TrainingGoal], earliest: Date? = nil,
                         around existing: [WeekPlan.Session] = [], preferredStart: Int = 18 * 60) -> [WeekPlan.Session] {
        let calendar = Calendar.current
        let firstDay = earliest.map { calendar.startOfDay(for: $0) }
        var result: [WeekPlan.Session] = []
        for goal in goals {
            guard let plan = goal.plan, let n = goal.planWeek(for: weekStart),
                  let week = plan.weeks.first(where: { $0.n == n }) else { continue }
            for item in week.sessions {
                let day = goal.day(of: item, week: n)
                if let firstDay, day < firstDay { continue }
                if pausesTraining(on: day) { continue }
                let duration = minutes(for: item, goal: goal)
                let taken = (existing + result).filter { calendar.isDate($0.date, inSameDayAs: day) }
                let start = freeStart(preferred: item.kind == "race" ? 9 * 60 : preferredStart, duration: duration, taken: taken)
                result.append(WeekPlan.Session(
                    date: day, startMinutes: start, durationMin: duration,
                    type: goal.kind == .run ? .laufen : .kraft,
                    template: item.title,
                    intensity: intensity(item),
                    reason: item.detail,
                    goal: WeekPlan.GoalLink(goalID: goal.id, sessionID: item.id, week: n, kind: item.kind,
                                            key: item.key, detail: item.detail, km: item.km)
                ))
            }
        }
        return result.sorted { $0.start < $1.start }
    }

    /// Urlaub, Krank oder eigene Pause mit pausiertem Trainingsziel (der Wochenend-Modus zählt nicht).
    nonisolated static func pausesTraining(on day: Date) -> Bool {
        guard let pause = PauseCenter.pause(onDay: day), pause.type != .weekend else { return false }
        return pause.effects.trainingGoal
    }

    /// Dauer aus Kilometern und Ziel-Pace (locker langsamer, Schlüssel-Einheiten mit Ein-/Auslaufen).
    private static func minutes(for item: GoalPlanSession, goal: TrainingGoal) -> Int {
        guard goal.kind == .run else { return 60 }
        let pace = (goal.targetSeconds ?? 3300) / max(goal.distanceKm ?? 10, 1)
        let factor: Double
        switch item.kind {
        case "easy": factor = 1.16
        case "long": factor = 1.2
        case "race": factor = 1
        default: factor = 1.08
        }
        let warmup: Double = item.key && item.kind != "race" ? 15 : 0
        let total = (item.km ?? 5) * pace * factor / 60 + warmup
        return Int((min(max(total, 20), 240) / 5).rounded()) * 5
    }

    private static func intensity(_ item: GoalPlanSession) -> WeekPlan.Session.Intensity {
        if item.key { return .hoch }
        switch item.kind {
        case "long", "strength": return .mittel
        default: return .locker
        }
    }

    /// Erste Startzeit ohne Überschneidung (30 Min. Abstand) mit anderen Einheiten des Tages.
    private static func freeStart(preferred: Int, duration: Int, taken: [WeekPlan.Session]) -> Int {
        for start in [preferred, 7 * 60, 12 * 60, 19 * 60 + 30, 6 * 60] where start + duration <= 23 * 60 {
            if !taken.contains(where: { start < $0.endMinutes + 30 && start + duration > $0.startMinutes - 30 }) {
                return start
            }
        }
        return preferred
    }

    /// Übliche Trainingszeit der Woche (häufigste Startzeit der übrigen Einheiten), sonst 18:00.
    private static func preferredStart(_ sessions: [WeekPlan.Session]) -> Int {
        let starts = sessions.filter { $0.goal == nil }.map(\.startMinutes)
        var counts: [Int: Int] = [:]
        for start in starts { counts[start, default: 0] += 1 }
        return counts.max { $0.value < $1.value }?.key ?? 18 * 60
    }

    // MARK: Wochenplan

    /// Laufende Woche abgleichen: fehlende Ziel-Einheiten ab heute ergänzen, offene Einheiten beendeter Ziele
    /// und Einheiten an Pausen-Tagen entfernen. Mit `history`: verpasste Schlüssel-Einheiten wandern auf den
    /// nächsten freien Lauftag der Woche, lockere fallen weg. `true`, wenn sich der Wochenplan geändert hat.
    @discardableResult
    static func syncCurrentWeek(now: Date = Date(), history: [WorkoutSessionEntry]? = nil) -> Bool {
        let calendar = Calendar.current
        let weekStart = WeekPlan.weekStart(of: now)
        let today = calendar.startOfDay(for: now)
        let goals = GoalStore.shared.active.filter { $0.plan != nil }
        let activeIDs = Set(goals.map(\.id))
        let stored = WeekPlanStorage.load(weekStart: weekStart).flatMap { $0.adoptedAt == nil ? nil : $0 }
        let existing = stored?.sessions ?? []

        var sessions = existing.filter { session in
            guard let link = session.goal, session.status == .planned, session.date >= today else { return true }
            return activeIDs.contains(link.goalID) && !pausesTraining(on: session.date)
        }
        let linked = Set(sessions.compactMap { $0.goal?.sessionID })
        let fresh = Self.sessions(weekStart: weekStart, goals: goals, earliest: now, around: sessions,
                                  preferredStart: preferredStart(sessions))
            .filter { session in session.goal.map { !linked.contains($0.sessionID) } ?? false }
        for session in fresh {
            // Ein anderer, noch offener Lauf am selben Tag weicht dem Ziel-Lauf.
            if session.type.group == .cardio {
                sessions.removeAll {
                    $0.goal == nil && $0.status == .planned && $0.type.group == .cardio && calendar.isDate($0.date, inSameDayAs: session.date)
                }
            }
            sessions.append(session)
        }
        var rescheduled = false
        if let history { rescheduled = rescheduleMissedKeys(&sessions, goals: goals, history: history, now: now) }
        guard rescheduled || Set(sessions.map(\.id)) != Set(existing.map(\.id)) else { return false }

        let plan: WeekPlan
        if var current = stored {
            current.sessions = sessions.sorted { $0.start < $1.start }
            current.restDays.removeAll { rest in
                sessions.contains { $0.status != .moved && calendar.isDate($0.date, inSameDayAs: rest.date) }
            }
            plan = current
        } else {
            guard !sessions.isEmpty else { return false }
            var created = WeekPlan(
                weekStart: weekStart,
                headline: sessions.count == 1 ? "1 Einheit aus deinem Ziel-Plan" : "\(sessions.count) Einheiten aus deinem Ziel-Plan",
                sessions: sessions.sorted { $0.start < $1.start },
                restDays: [], extras: [], rules: [], plannedLoad: [], offline: true
            )
            created.adoptedAt = now
            created.goalOnly = true
            created.writesCalendar = false
            created.preparesPlanner = false
            plan = created
        }
        WeekPlanStore.shared.save(plan)
        rescheduleReminders(now: now)
        return true
    }

    /// Verpasste Schlüssel-Einheiten (vor heute, nicht erledigt) auf den nächsten freien Tag dieser Woche:
    /// Lauftage zuerst, nicht neben einer anderen Schlüssel-Einheit, nicht in einer Pause. Eine lockere
    /// Ziel-Einheit am neuen Tag weicht.
    private static func rescheduleMissedKeys(_ sessions: inout [WeekPlan.Session], goals: [TrainingGoal],
                                             history: [WorkoutSessionEntry], now: Date) -> Bool {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let weekStart = WeekPlan.weekStart(of: now)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            .filter { WeekPlan.weekStart(of: $0) == weekStart }
        var changed = false
        for index in sessions.indices {
            let session = sessions[index]
            guard let link = session.goal, link.key, link.kind != "race", session.date < today,
                  session.status == .planned || session.status == .missed,
                  let goal = goals.first(where: { $0.id == link.goalID }) else { continue }
            let done = history.contains { calendar.isDate($0.date, inSameDayAs: session.date) && $0.type.group == session.type.group }
            guard !done else { continue }
            let keyDays = sessions.filter { $0.isLockedKey && $0.id != session.id && $0.status != .moved }
                .map { calendar.startOfDay(for: $0.date) }
            let free = days.filter { day in
                !pausesTraining(on: day) && !keyDays.contains { abs($0.timeIntervalSince(day)) < 1.5 * 86_400 }
            }
            guard let target = free.first(where: { goal.runDays.contains(GoalMath.mondayIndex($0)) }) ?? free.first else { continue }
            for other in sessions.indices where calendar.isDate(sessions[other].date, inSameDayAs: target)
                && sessions[other].goal?.goalID == goal.id && sessions[other].goal?.key == false && sessions[other].status == .planned {
                sessions[other].status = .moved
            }
            sessions[index].date = target
            sessions[index].status = .planned
            sessions[index].reason = "verschoben – verpasst am \(WeekPlan.weekdayShort(session.date))"
            changed = true
        }
        return changed
    }

    // MARK: Tausch bei niedriger Erholung

    /// Erholung unter 50 % am Tag einer Schlüssel-Einheit: tauschbar, wenn morgen in derselben Woche liegt und
    /// dort keine andere Schlüssel-Einheit steht (nicht am Ziel-Lauf).
    static func canSwap(_ session: WeekPlan.Session, now: Date = Date()) -> Bool {
        let calendar = Calendar.current
        guard let link = session.goal, link.key, link.kind != "race", calendar.isDate(session.date, inSameDayAs: now),
              session.status == .planned,
              GoalStore.shared.goals.first(where: { $0.id == link.goalID })?.kind == .run,
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
              WeekPlan.weekStart(of: tomorrow) == WeekPlan.weekStart(of: now),
              let plan = WeekPlanStorage.load(containing: now) else { return false }
        return !plan.sessions(on: tomorrow).contains { $0.isLockedKey }
    }

    /// Heute ein lockerer Lauf, die Schlüssel-Einheit morgen (eine lockere Ziel-Einheit von morgen entfällt).
    @discardableResult
    static func swapKeyToTomorrow(_ session: WeekPlan.Session, now: Date = Date()) -> Bool {
        let calendar = Calendar.current
        guard canSwap(session, now: now), var plan = WeekPlanStorage.load(containing: now),
              let index = plan.sessions.firstIndex(where: { $0.id == session.id }), let link = session.goal,
              let goal = GoalStore.shared.goals.first(where: { $0.id == link.goalID }),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return false }
        for other in plan.sessions.indices where calendar.isDate(plan.sessions[other].date, inSameDayAs: tomorrow)
            && plan.sessions[other].goal?.goalID == goal.id && plan.sessions[other].status == .planned {
            plan.sessions[other].status = .moved
        }
        var key = plan.sessions[index]
        key.date = tomorrow
        key.reason = "getauscht – Erholung unter 50 %"

        let easyKm = min(6, max(3, ((link.km ?? 5) * 0.7).rounded()))
        let pace = (goal.targetSeconds ?? 3300) / max(goal.distanceKm ?? 10, 1)
        var easy = plan.sessions[index]
        easy.id = UUID()
        easy.date = calendar.startOfDay(for: now)
        easy.template = "Locker \(GoalFormat.number(easyKm)) km"
        easy.intensity = .locker
        easy.durationMin = Int((easyKm * pace * 1.16 / 60 / 5).rounded()) * 5
        easy.reason = "Zone 2 · statt \(session.template)"
        easy.status = .planned
        easy.calendarEventID = nil
        easy.goal = WeekPlan.GoalLink(goalID: goal.id, sessionID: UUID(), week: link.week, kind: "easy", key: false,
                                      detail: "Zone 2 · ca. \(GoalFormat.time(pace * 1.16)) /km · \(session.template) morgen", km: easyKm)

        plan.sessions[index] = key
        plan.sessions.append(easy)
        plan.sessions.sort { $0.start < $1.start }
        WeekPlanStore.shared.save(plan)
        rescheduleReminders(now: now)
        return true
    }

    // MARK: Anpassen ("Hinter Plan" zwei Wochen)

    /// Zwei Wochen in Folge hinter Plan → AyriAI schlägt eine Anpassung vor.
    static func needsAdjustment(_ goal: TrainingGoal, now: Date = Date()) -> Bool {
        guard let since = goal.behindSince else { return false }
        return now.timeIntervalSince(since) >= 14 * 86_400
    }

    /// Leichteres Ziel: halber Weg vom Ziel zur Prognose.
    static func easeTarget(_ goal: TrainingGoal) {
        guard let prediction = goal.prediction else { return }
        var updated = goal
        switch goal.kind {
        case .run:
            let target = goal.targetSeconds ?? prediction
            updated.targetSeconds = ((target + (prediction - target) / 2) / 30).rounded(.up) * 30
        case .strength:
            let kg = goal.targetKg ?? 100
            let reps = Double(goal.targetReps ?? 1)
            let predictedKg = reps > 1 ? prediction / (1 + reps / 30) : prediction
            updated.targetKg = ((kg + (predictedKg - kg) / 2) / 2.5).rounded(.down) * 2.5
        case .custom:
            let value = goal.customValue ?? prediction
            updated.customValue = (value + (prediction - value) / 2).rounded(.down)
        }
        updated.behindSince = nil
        GoalStore.shared.save(updated)
    }

    /// Eine Woche mehr Umfang: lockere und lange Läufe der nächsten Woche +10 % (nicht im Tapering).
    static func addVolume(_ goal: TrainingGoal, now: Date = Date()) {
        guard var plan = goal.plan else { return }
        let next = (goal.planWeek(for: now) ?? 0) + 1
        guard let w = plan.weeks.firstIndex(where: { $0.n == next }), plan.weeks[w].phase != .taper else { return }
        plan.weeks[w].volume = (plan.weeks[w].volume * 1.1).rounded()
        for s in plan.weeks[w].sessions.indices where ["easy", "long"].contains(plan.weeks[w].sessions[s].kind) {
            guard let km = plan.weeks[w].sessions[s].km else { continue }
            let more = (km * 1.1).rounded()
            plan.weeks[w].sessions[s].km = more
            plan.weeks[w].sessions[s].title = plan.weeks[w].sessions[s].title
                .replacingOccurrences(of: "\(GoalFormat.number(km)) km", with: "\(GoalFormat.number(more)) km")
        }
        var updated = goal
        updated.plan = plan
        updated.behindSince = nil
        GoalStore.shared.save(updated)
    }

    /// Späteres Datum (+2 Wochen): Plan mit denselben Eingaben neu erstellen (AyriAI, sonst Regel-Plan).
    static func extend(_ goal: TrainingGoal, weeks extra: Int = 2, history: [WorkoutSessionEntry]) async {
        var updated = goal
        updated.date = Calendar.current.date(byAdding: .day, value: 7 * extra, to: goal.date) ?? goal.date
        updated.plan = nil
        let input = GoalPlanner.Input(
            goal: updated, weeks: updated.weeks, current: goal.prediction,
            weeklyKm: GoalMath.weeklyRunKm(history: history), strengthDays: GoalMath.strengthDays(history: history)
        )
        updated.plan = await GoalPlanner.makePlan(input)
        updated.behindSince = nil
        clearOpenSessions(goalID: goal.id)
        if let id = goal.calendarEventID {
            removeCalendarEvent(id)
            updated.calendarEventID = await addCalendarEvent(for: updated)
        }
        GoalStore.shared.save(updated)
        syncCurrentWeek()
        GoalLifecycle.scheduleEventMorning(updated)
    }

    /// Offene Einheiten eines Ziels ab heute aus dem Wochenplan nehmen (vor einem neuen Plan).
    private static func clearOpenSessions(goalID: UUID, now: Date = Date()) {
        guard var plan = WeekPlanStorage.load(weekStart: WeekPlan.weekStart(of: now)) else { return }
        let today = Calendar.current.startOfDay(for: now)
        let before = plan.sessions.count
        plan.sessions.removeAll { $0.goal?.goalID == goalID && $0.status == .planned && $0.date >= today }
        if plan.sessions.count != before { WeekPlanStore.shared.save(plan) }
    }

    /// Erinnerungen der laufenden und der kommenden Woche neu planen.
    static func rescheduleReminders(now: Date = Date()) {
        let thisWeek = WeekPlan.weekStart(of: now)
        let plans = [thisWeek, Calendar.current.date(byAdding: .day, value: 7, to: thisWeek)]
            .compactMap { $0 }
            .compactMap { WeekPlanStorage.load(weekStart: $0) }
            .filter { $0.adoptedAt != nil && $0.reminds }
        Task { await WeekPlanReminders.schedule(plans) }
    }

    /// Feste Ziel-Einheiten für die Wochenplanung (Teil 10) – ab jetzt. Stehen sie schon im Wochenplan (evtl.
    /// verschoben), gelten die von dort.
    static func fixedSessions(weekStart: Date, now: Date = Date()) -> [WeekPlan.Session] {
        let today = Calendar.current.startOfDay(for: now)
        if let stored = WeekPlanStorage.load(weekStart: weekStart) {
            let linked = stored.sessions.filter { $0.goal != nil && $0.status != .moved && $0.date >= today }
            if !linked.isEmpty { return linked }
        }
        return sessions(weekStart: weekStart, goals: GoalStore.shared.active.filter { $0.plan != nil }, earliest: now)
    }

    // MARK: Ziel übernehmen / entfernen

    /// "Plan übernehmen": Ziel speichern (ersetzt ein aktives derselben Gruppe), "Mein Ziel" auf der
    /// Startseite einfügen, die laufende Woche abgleichen und – wenn gewünscht – den Kalendertermin anlegen.
    static func adopt(_ goal: TrainingGoal) {
        // Ein aktives Ziel derselben Gruppe wird ersetzt – sein Kalendertermin fällt weg.
        let replaced = GoalStore.shared.active.filter { ($0.kind == .run) == (goal.kind == .run) && $0.id != goal.id }
        for old in replaced {
            if let id = old.calendarEventID { removeCalendarEvent(id) }
        }
        for old in replaced { GoalLifecycle.cancelNotifications(for: old) }
        GoalStore.shared.save(goal)
        LayoutStore.shared.insertGoalSectionIfNeeded()
        syncCurrentWeek()
        GoalLifecycle.scheduleEventMorning(goal)
        guard goal.addToCalendar else { return }
        Task {
            guard let id = await addCalendarEvent(for: goal),
                  var stored = GoalStore.shared.goals.first(where: { $0.id == goal.id }) else { return }
            stored.calendarEventID = id
            GoalStore.shared.save(stored)
        }
    }

    /// Ziel entfernen: offene Einheiten fallen aus dem Wochenplan, der Kalendertermin wird gelöscht.
    static func remove(_ goal: TrainingGoal) {
        GoalLifecycle.cancelNotifications(for: goal)
        GoalStore.shared.delete(goal.id)
        syncCurrentWeek()
        if let id = goal.calendarEventID { removeCalendarEvent(id) }
    }

    // MARK: Anzeige

    /// Nächste offene Ziel-Einheit ab heute (laufende, sonst kommende Woche): aus dem Wochenplan, wenn das
    /// Ziel dort schon steht, sonst aus dem Gerüst.
    static func upcoming(for goal: TrainingGoal, now: Date = Date()) -> WeekPlan.Session? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let thisWeek = WeekPlan.weekStart(of: now)
        for offset in 0..<2 {
            guard let weekStart = calendar.date(byAdding: .day, value: 7 * offset, to: thisWeek) else { continue }
            let linked = WeekPlanStorage.load(weekStart: weekStart)?.sessions.filter { $0.goal?.goalID == goal.id } ?? []
            let candidates = linked.isEmpty
                ? sessions(weekStart: weekStart, goals: [goal], earliest: now)
                : linked.filter { $0.status == .planned }
            if let next = candidates.filter({ $0.date >= today }).min(by: { $0.start < $1.start }) {
                return next
            }
        }
        return nil
    }

    /// Status der Einheiten einer Plan-Woche aus dem Wochenplan (`GoalPlanSession.id` → Status).
    static func statuses(for goal: TrainingGoal, week n: Int) -> [UUID: WeekPlan.Session.Status] {
        guard let plan = WeekPlanStorage.load(weekStart: goal.weekStart(n)) else { return [:] }
        var result: [UUID: WeekPlan.Session.Status] = [:]
        for session in plan.sessions {
            guard let link = session.goal, link.goalID == goal.id else { continue }
            result[link.sessionID] = session.status
        }
        return result
    }

    // MARK: Kalender

    /// Ganztägiger Termin am Ziel-Datum im Standardkalender.
    private static func addCalendarEvent(for goal: TrainingGoal) async -> String? {
        let store = EKEventStore()
        let granted = (try? await store.requestFullAccessToEvents()) ?? false
        guard granted, let target = store.defaultCalendarForNewEvents else { return nil }
        let start = Calendar.current.startOfDay(for: goal.date)
        let event = EKEvent(eventStore: store)
        event.calendar = target
        event.title = "\(goal.eventName) · \(goal.title)"
        event.isAllDay = true
        event.startDate = start
        event.endDate = start
        event.notes = "Dein Ziel – AyriAI plant jede Woche darauf hin."
        do {
            try store.save(event, span: .thisEvent)
        } catch {
            return nil
        }
        return event.eventIdentifier
    }

    private static func removeCalendarEvent(_ id: String) {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let store = EKEventStore()
        if let event = store.event(withIdentifier: id) {
            try? store.remove(event, span: .thisEvent)
        }
    }
}
