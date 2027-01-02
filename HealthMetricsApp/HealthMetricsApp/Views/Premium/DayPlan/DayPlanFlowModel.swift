import SwiftUI

/// Teil 22 · Zustand von "Tag planen": 1 Energie & Termine → 2 Top 3 wischen → 3 Tagesvorschlag →
/// 4 "Dein Tag steht". Übernommen wird beim Schritt von 3 nach 4; "Später" merkt sich den Stand.
@MainActor
final class DayPlanFlowModel: ObservableObject {
    struct Inputs {
        var now: Date
        /// Heutiges Aufwachen (gemessen, sonst geplant).
        var wake: Date
        var bed: Date
        var recovery: Double?
        var asleep: TimeInterval?
        var dayForm: Int?
        var weather: DayWeather?
    }

    let inputs: Inputs
    let planner: PlannerStore
    let calendar: CalendarService
    let trainingNames: [String]
    let curve: [DayPlanner.EnergyPoint]
    let high: (start: Int, end: Int)?

    @Published var step: Int
    @Published private(set) var events: [PlannerEvent]

    // Schritt 2
    @Published private(set) var stack: [DayCard] = []
    @Published private(set) var picked: [DayCard] = []
    @Published private(set) var deferred: [DayCard] = []
    @Published private(set) var deferredDates: [String: Date] = [:]
    @Published private(set) var reminderAccess: RemindersService.Access
    private var reminders: [RemindersService.Item] = []

    // Schritt 3
    @Published var blocks: [DayBlock] = []
    @Published var adjusting = false

    // Schritt 4
    @Published private(set) var losCheck: DayLosCheck?

    init(inputs: Inputs, planner: PlannerStore, calendar: CalendarService, trainingNames: [String], startStep: Int? = nil) {
        self.inputs = inputs
        self.planner = planner
        self.calendar = calendar
        self.trainingNames = trainingNames
        let curve = DayPlanner.energyCurve(wake: inputs.wake, bed: inputs.bed, recovery: inputs.recovery)
        self.curve = curve
        high = DayPlanner.high(curve)
        events = PlannerDayContext(date: inputs.now, events: calendar.today, weather: inputs.weather, routines: planner.routines).timedEvents
        reminderAccess = RemindersService.shared.access
        let draft = startStep == nil ? DayPlanStore.shared.plan(for: inputs.now).draft : nil
        step = startStep ?? min(3, max(1, draft?.step ?? 1))
        if let draft {
            picked = draft.picked
            deferred = draft.deferred
            deferredDates = draft.deferredDates ?? [:]
            blocks = draft.blocks ?? []
        }
        rebuildStack()
        if step == 3, blocks.isEmpty { buildSuggestions() }
    }

    // MARK: Schritt 1

    var headline: String { DayPlanner.headline(dayForm: inputs.dayForm) }
    var formLine: String { DayPlanner.formLine(dayForm: inputs.dayForm, recovery: inputs.recovery, asleep: inputs.asleep) }
    var eventRows: [DayPlanner.EventRow] { DayPlanner.eventRows(events, commuteMinutes: planner.routines.commuteMinutes) }
    var insight: String {
        DayPlanner.insight(high: high, dayForm: inputs.dayForm, events: events, commuteMinutes: planner.routines.commuteMinutes)
    }
    var highText: String? {
        high.map { "Hoch \(String(format: "%02d", $0.start))–\(String(format: "%02d", $0.end)) Uhr" }
    }

    /// Kalender verbinden (fragt beim ersten Mal) und Termine neu lesen.
    func refreshEvents() async {
        await calendar.refresh(trainingNames: trainingNames)
        events = PlannerDayContext(date: inputs.now, events: calendar.today, weather: inputs.weather, routines: planner.routines).timedEvents
    }

    // MARK: Schritt 2 · Top 3

    var canPick: Bool { picked.count < 3 }

    /// Anzahl je Quelle für die Chips unten.
    func count(_ source: DayCard.Source) -> Int {
        (stack + picked + deferred).filter { $0.source == source }.count
    }

    func rebuildStack() {
        let handled = Set((picked + deferred).map(\.id))
        stack = DayPlanner.cards(planner: planner, today: inputs.now, reminders: reminders).filter { !handled.contains($0.id) }
    }

    /// Erinnerungen laden (nur mit Zugriff) und in der App erledigte vorher dort abhaken.
    func loadReminders() async {
        syncCompletedReminders()
        reminderAccess = RemindersService.shared.access
        guard reminderAccess == .granted else { return }
        reminders = await RemindersService.shared.overdue(now: inputs.now)
        rebuildStack()
    }

    func connectReminders() async {
        await RemindersService.shared.requestAccess()
        await loadReminders()
        reminderAccess = RemindersService.shared.access
    }

    private func syncCompletedReminders() {
        let calendar = Calendar.current
        var days = [inputs.now]
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: inputs.now) { days.append(yesterday) }
        let ids = days.flatMap { planner.state(for: $0).top3.filter(\.done).compactMap(\.reminderID) }
        RemindersService.shared.complete(ids)
    }

    /// Nach rechts: auf den nächsten freien Platz.
    func pick(_ card: DayCard) {
        guard canPick else { return }
        stack.removeAll { $0.id == card.id }
        picked.append(card)
    }

    /// Nach links: später (morgen wieder im Stapel bzw. am gewählten Tag).
    func postpone(_ card: DayCard, until date: Date? = nil) {
        stack.removeAll { $0.id == card.id }
        deferred.append(card)
        if let date { deferredDates[card.id] = date }
    }

    /// Platz wieder freigeben – die Karte liegt oben auf dem Stapel.
    func unpick(_ card: DayCard) {
        picked.removeAll { $0.id == card.id }
        stack.insert(card, at: 0)
    }

    /// "+ Eigene".
    func addOwn(_ title: String) {
        let text = title.trimmed
        guard !text.isEmpty else { return }
        let card = DayCard(id: "own:" + UUID().uuidString, title: text, source: .own)
        if canPick { picked.append(card) } else { stack.insert(card, at: 0) }
    }

    // MARK: Schritt 3 · Tagesvorschlag

    func buildSuggestions() {
        let context = PlannerDayContext(date: inputs.now, events: calendar.today, weather: inputs.weather, routines: planner.routines)
        blocks = DayPlanner.suggestions(DayPlanner.SuggestionInput(
            now: Date(),
            events: events,
            top: picked.map(\.title),
            wake: inputs.wake,
            bed: inputs.bed,
            high: high,
            morningRoutine: !context.allEntries.isEmpty
        ))
        adjusting = false
    }

    var acceptedCount: Int { blocks.filter(\.accepted).count }

    func toggle(_ id: UUID) {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        blocks[index].accepted.toggle()
        adjusting = true
    }

    func remove(_ id: UUID) {
        blocks.removeAll { $0.id == id }
    }

    /// Früher/später in 15-Minuten-Schritten.
    func shift(_ id: UUID, minutes: Int) {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        let delta = TimeInterval(minutes * 60)
        blocks[index].start = blocks[index].start.addingTimeInterval(delta)
        blocks[index].end = blocks[index].end.addingTimeInterval(delta)
    }

    /// Länger/kürzer (mindestens 15 Min.).
    func resize(_ id: UUID, minutes: Int) {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        let end = blocks[index].end.addingTimeInterval(TimeInterval(minutes * 60))
        guard end.timeIntervalSince(blocks[index].start) >= 15 * 60 else { return }
        blocks[index].end = end
    }

    func acceptAll() {
        for index in blocks.indices { blocks[index].accepted = true }
    }

    // MARK: Weiter, Übernehmen, Später

    func next() {
        switch step {
        case 1:
            step = 2
        case 2:
            buildSuggestions()
            step = 3
        case 3:
            apply()
            step = 4
        default:
            break
        }
    }

    /// Geplante Uhrzeit des Top-3-Platzes (1…3) – "flexibel" ohne Block.
    func timeText(slot: Int) -> String {
        guard let block = blocks.first(where: { $0.slot == slot && $0.accepted }) else { return "flexibel" }
        return PremiumFormat.time(block.start)
    }

    /// Top 3, Verschobenes, Blöcke, Los-Check und "geplant" speichern.
    private func apply() {
        let today = inputs.now
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        let state = planner.state(for: today)
        var newTop: [PlannerTask] = []
        var sources: [String: DayCard.Source] = [:]
        var slotTasks: [Int: UUID] = [:]
        var usedTaskIDs = Set<UUID>()

        for (index, card) in picked.enumerated() {
            var task = PlannerTask(title: card.title)
            if let id = Self.taskID(card), let existing = state.top3.first(where: { $0.id == id }) {
                task = existing
                usedTaskIDs.insert(id)
            } else if let reminderID = Self.reminderID(card) {
                task.reminderID = reminderID
            }
            if let thought = Self.thoughtRef(card) {
                planner.update(thought.day) { $0.thoughts.removeAll { $0.id == thought.id } }
            }
            if let brain = Self.brainRef(card) {
                DayPlanStore.shared.updateBrainItem(day: brain.day, id: brain.id)
            }
            newTop.append(task)
            sources[task.id.uuidString] = card.source
            slotTasks[index + 1] = task.id
        }

        for card in deferred {
            let target = deferredDates[card.id] ?? tomorrow
            if let reminderID = Self.reminderID(card) {
                DayPlanner.snoozeReminder(reminderID, until: target)
                continue
            }
            // Aus "Kopf leeren": bleibt dort und kommt am gewählten Tag wieder in den Stapel.
            if let brain = Self.brainRef(card) {
                DayPlanStore.shared.updateBrainItem(day: brain.day, id: brain.id, movedTo: Calendar.current.startOfDay(for: target))
                continue
            }
            var moved = PlannerTask(title: card.title, fromYesterday: true)
            if let id = Self.taskID(card) {
                usedTaskIDs.insert(id)
                moved.reminderID = state.top3.first(where: { $0.id == id })?.reminderID
            }
            if let thought = Self.thoughtRef(card) {
                planner.update(thought.day) { $0.thoughts.removeAll { $0.id == thought.id } }
            }
            planner.update(target) { $0.top3.append(moved) }
        }

        let rest = state.top3.filter { !usedTaskIDs.contains($0.id) }
        planner.update(today) { $0.top3 = newTop + rest }

        let accepted = blocks.filter(\.accepted).map { block -> DayBlock in
            var copy = block
            if let slot = copy.slot { copy.taskID = slotTasks[slot] }
            return copy
        }
        let los = DayPlanner.losCheck(events: events, routines: planner.routines, now: Date()) { DayPlanStore.shared.bring(for: $0) }
        losCheck = los
        DayPlanStore.shared.update(today) { plan in
            plan.planned = true
            plan.plannedAt = Date()
            plan.sources = sources
            plan.blocks = accepted
            plan.losCheck = los
            plan.draft = nil
        }
        Task { await DayPlanner.scheduleLosReminder(los) }
        if UserDefaults.standard.bool(forKey: AppSettings.focusToCalendarKey) {
            let focus = accepted.filter { $0.kind == .focus }
            let calendar = self.calendar
            Task { await calendar.writeFocusBlocks(focus, day: today) }
        }
    }

    /// Mitnehmen-Chips des Los-Checks (für diese Termin-Art gemerkt).
    func setBring(_ items: [String]) {
        guard var los = losCheck else { return }
        los.bring = items
        losCheck = los
        DayPlanStore.shared.setBring(items, for: los.title)
        DayPlanStore.shared.update(inputs.now) { $0.losCheck = los }
        Task { await DayPlanner.scheduleLosReminder(los) }
    }

    /// "Später": Stand merken (nicht nach dem Übernehmen).
    func saveDraft() {
        guard step < 4 else { return }
        let draft = DayPlanDraft(
            step: step, picked: picked, deferred: deferred,
            deferredDates: deferredDates.isEmpty ? nil : deferredDates,
            blocks: step >= 3 ? blocks : nil
        )
        DayPlanStore.shared.update(inputs.now) { $0.draft = draft }
    }

    // MARK: Karten-IDs

    static func taskID(_ card: DayCard) -> UUID? {
        guard card.id.hasPrefix("task:") else { return nil }
        return UUID(uuidString: String(card.id.dropFirst(5)))
    }

    static func reminderID(_ card: DayCard) -> String? {
        guard card.id.hasPrefix("reminder:") else { return nil }
        return String(card.id.dropFirst(9))
    }

    /// "thought:<Tag>|<UUID>".
    static func thoughtRef(_ card: DayCard) -> (day: Date, id: UUID)? {
        guard card.id.hasPrefix("thought:") else { return nil }
        let parts = card.id.dropFirst(8).split(separator: "|")
        guard parts.count == 2, let day = CheckInDay.date(String(parts[0])), let id = UUID(uuidString: String(parts[1])) else { return nil }
        return (day: day, id: id)
    }

    /// Teil 22 · "brain:<Tag>|<UUID>" (Aufgabe aus "Kopf leeren", gespeichert beim Abend-Tag).
    static func brainRef(_ card: DayCard) -> (day: Date, id: UUID)? {
        guard card.id.hasPrefix("brain:") else { return nil }
        let parts = card.id.dropFirst(6).split(separator: "|")
        guard parts.count == 2, let day = CheckInDay.date(String(parts[0])), let id = UUID(uuidString: String(parts[1])) else { return nil }
        return (day: day, id: id)
    }
}
