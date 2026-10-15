import SwiftUI

/// Zustand des Wochenplanungs-Ablaufs (Teil 10): Analyse (Kalender lesen, AyriAI fragen – max. 20 s,
/// sonst regelbasierter Fallback), Plan, Begründung, Anpassen (Ändern, Tauschen, Wünsche) und Übernehmen.
@MainActor
final class WeekPlanFlowModel: ObservableObject {
    enum Step: Int, CaseIterable {
        case analysis, plan, why, adjust, done
    }

    @Published var step: Step = .analysis
    @Published private(set) var input: WeekPlanInput
    @Published private(set) var facts: [WeekPlanner.Fact]
    /// Kalender gelesen (Zeile 3 hakt ab).
    @Published private(set) var calendarReadyAt: Date?
    /// Plan liegt vor (Scan-Ring blendet aus, "Plan ansehen" erscheint).
    @Published private(set) var planReadyAt: Date?
    @Published private(set) var plan: WeekPlan?
    @Published private(set) var issues: [UUID: String] = [:]
    /// Läuft gerade ein Wunsch ("Mehr Ausdauer" …)?
    @Published private(set) var pendingWish: WeekPlanWish?
    /// Nach einem Wunsch fallen nur diese Einheiten neu ein (`nil` = alle animieren).
    @Published private(set) var changedIDs: Set<UUID>?
    /// Zählt neu erzeugte Pläne – der Plan-Schritt startet seine Animation damit neu.
    @Published private(set) var planGeneration = 0
    @Published var writesCalendar = true
    @Published var reminds = true
    @Published var preparesPlanner = true
    @Published private(set) var adopting = false

    let weekStart: Date
    private let calendar: CalendarService
    private let planner: PlannerStore
    private let apiKey: String
    private var started = false

    init(input: WeekPlanInput, calendar: CalendarService, planner: PlannerStore, apiKey: String) {
        self.input = input
        self.weekStart = input.weekStart
        self.facts = WeekPlanner.facts(input)
        self.calendar = calendar
        self.planner = planner
        self.apiKey = apiKey
    }

    var weekNumber: Int { Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart) }

    /// "5. – 11. Oktober"
    var rangeText: String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "de_DE")
        dayFormatter.dateFormat = "d."
        let monthFormatter = DateFormatter()
        monthFormatter.locale = Locale(identifier: "de_DE")
        monthFormatter.dateFormat = "d. MMMM"
        return "\(dayFormatter.string(from: weekStart)) – \(monthFormatter.string(from: end))"
    }

    // MARK: Ablauf

    func start() {
        guard !started else { return }
        started = true
        Task {
            input.busy = await calendar.busyDays(weekStart: weekStart)
            facts = WeekPlanner.facts(input)
            calendarReadyAt = Date()
            let result = await makePlan(wish: nil)
            plan = result
            changedIDs = nil
            planGeneration += 1
            refreshIssues()
            planReadyAt = Date()
        }
    }

    /// AyriAI mit 20-s-Grenze (mit Claude als Ersatz 50 s); bei fehlendem Schlüssel, Fehler oder
    /// Zeitüberschreitung der Fallback.
    private func makePlan(wish: WeekPlanWish?) async -> WeekPlan {
        let input = self.input
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard APIKeySettingsStore.hasAnyKey else { return WeekPlanner.fallback(input, wish: wish) }
        let limit: UInt64 = APIKeySettingsStore.currentClaudeKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 20 : 50
        do {
            return try await withThrowingTaskGroup(of: WeekPlan.self) { group in
                group.addTask { try await WeekPlanner.requestPlan(input, wish: wish, apiKey: key) }
                group.addTask {
                    try await Task.sleep(nanoseconds: limit * 1_000_000_000)
                    throw CancellationError()
                }
                guard let first = try await group.next() else { throw CancellationError() }
                group.cancelAll()
                return first
            }
        } catch {
            return WeekPlanner.fallback(input, wish: wish)
        }
    }

    func go(to next: Step) {
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.38)) { step = next }
    }

    // MARK: Anpassen

    func refreshIssues() {
        guard let plan else { issues = [:]; return }
        issues = WeekPlanner.issues(plan, input: input)
    }

    /// Wunsch an AyriAI: neuer Plan, danach Schritt 2 – nur geänderte Blöcke fallen neu ein.
    func apply(_ wish: WeekPlanWish) {
        guard pendingWish == nil, let old = plan else { return }
        pendingWish = wish
        Task {
            let fresh = await makePlan(wish: wish)
            changedIDs = Set(fresh.activeSessions.filter { session in
                !old.activeSessions.contains {
                    Calendar.current.isDate($0.date, inSameDayAs: session.date) && $0.startMinutes == session.startMinutes
                        && $0.durationMin == session.durationMin && $0.template == session.template
                }
            }.map(\.id))
            plan = fresh
            planGeneration += 1
            refreshIssues()
            pendingWish = nil
            go(to: .plan)
        }
    }

    /// Einheit ändern (Tag, Zeit, Dauer, Vorlage).
    func update(_ session: WeekPlan.Session) {
        guard var plan, let index = plan.sessions.firstIndex(where: { $0.id == session.id }) else { return }
        // Teil 20: Schlüssel-Einheiten aus dem Ziel-Plan bleiben, wo sie sind.
        guard !plan.sessions[index].isLockedKey else {
            Feedback.play(.error)
            return
        }
        plan.sessions[index] = session
        commit(plan)
    }

    /// Per Ziehen auf eine andere Einheit: beide tauschen ihre Tage (Uhrzeiten bleiben).
    func swapDays(_ first: UUID, _ second: UUID) {
        guard first != second, var plan,
              let a = plan.sessions.firstIndex(where: { $0.id == first }),
              let b = plan.sessions.firstIndex(where: { $0.id == second }) else { return }
        guard !plan.sessions[a].isLockedKey, !plan.sessions[b].isLockedKey else {
            Feedback.play(.error)
            return
        }
        let date = plan.sessions[a].date
        plan.sessions[a].date = plan.sessions[b].date
        plan.sessions[b].date = date
        commit(plan)
    }

    private func commit(_ edited: WeekPlan) {
        var plan = edited
        plan.sessions.sort { $0.start < $1.start }
        plan.restDays.removeAll()
        plan.plannedLoad = []
        WeekPlanner.complete(&plan, input: input)
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) {
            self.plan = plan
        }
        refreshIssues()
    }

    /// Freie Startzeiten an einem Tag als Vorschläge (bevorzugte Fenster zuerst).
    func freeStarts(on day: Date, duration: Int, excluding id: UUID) -> [Int] {
        let busy = input.busyDay(day)
        let others = plan?.activeSessions.filter { $0.id != id && Calendar.current.isDate($0.date, inSameDayAs: day) } ?? []
        func fits(_ start: Int) -> Bool {
            guard start >= 6 * 60, start + duration <= 22 * 60 else { return false }
            let blocked = (busy?.slots ?? []).contains { start < $0.end + input.bufferMin && start + duration > $0.start - input.bufferMin }
            let clash = others.contains { start < $0.endMinutes && start + duration > $0.startMinutes }
            return !blocked && !clash
        }
        var result: [Int] = []
        let candidates = input.preferredTimes.flatMap { stride(from: $0.lowerBound, through: $0.upperBound, by: 30) }
            + Array(stride(from: 6 * 60, through: 21 * 60, by: 30))
        for start in candidates where fits(start) && !result.contains(start) {
            result.append(start)
            if result.count == 4 { break }
        }
        return result
    }

    // MARK: Übernehmen

    func adopt() async {
        guard var plan, !adopting else { return }
        adopting = true
        plan.writesCalendar = writesCalendar
        plan.reminds = reminds
        plan.preparesPlanner = preparesPlanner
        plan.adoptedAt = Date()
        plan.goalOnly = nil
        Feedback.play(.plan)
        // Neu übernommen (z.B. nach erneutem Planen): alte Kalendereinträge derselben Woche ersetzen.
        if let previous = WeekPlanStorage.load(weekStart: plan.weekStart) {
            _ = calendar.removePlanEvents(previous)
        }
        if writesCalendar {
            plan = await calendar.writePlan(plan)
        }
        if reminds {
            await WeekPlanReminders.schedule(plan)
        } else {
            await WeekPlanReminders.removeAll()
        }
        if preparesPlanner {
            ensurePackRules()
        }
        WeekPlanStore.shared.save(plan)
        self.plan = plan
        adopting = false
        go(to: .done)
    }

    /// Los-Check: Sporttasche und Trinkflasche an Trainingstagen (falls in den Routinen entfernt).
    private func ensurePackRules() {
        var rules = planner.routines.rules
        if !rules.contains(where: { $0.condition == .training && $0.label.localizedCaseInsensitiveContains("sporttasche") }) {
            rules.append(PackItem(icon: "bag", label: "Sporttasche", subtitle: "Schuhe, Handtuch, Shirt", condition: .training))
        }
        if !rules.contains(where: { $0.condition == .training && $0.label.localizedCaseInsensitiveContains("flasche") }) {
            rules.append(PackItem(icon: "waterbottle", label: "Trinkflasche", condition: .training))
        }
        if rules != planner.routines.rules {
            planner.routines.rules = rules
        }
    }

    /// Anzahl der Kalendereinträge nach dem Übernehmen.
    var calendarEntryCount: Int {
        guard let plan else { return 0 }
        return plan.sessions.filter { $0.calendarEventID != nil }.count + plan.extras.filter { $0.calendarEventID != nil }.count
    }
}
