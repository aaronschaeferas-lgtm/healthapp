import EventKit
import Foundation

/// Teil 22 · Überfällige Erinnerungen (Erinnerungen-App) als Quelle für den Top-3-Stapel von "Tag planen".
/// Gefragt wird erst, wenn du in "Tag planen" auf "Erinnerungen einbeziehen" tippst.
@MainActor
final class RemindersService: ObservableObject {
    static let shared = RemindersService()

    struct Item: Equatable, Sendable, Identifiable {
        let id: String
        let title: String
        let due: Date?
        /// Nachtgold (Tag): erledigt (heute abgehakt).
        var done = false
        /// Frist mit Uhrzeit (sonst nur Tag).
        var hasTime = false
    }

    enum Access { case unknown, granted, denied }

    @Published private(set) var access: Access

    private let store = EKEventStore()

    private init() {
        access = Self.currentAccess()
    }

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: return .granted
        case .notDetermined: return .unknown
        default: return .denied
        }
    }

    @discardableResult
    func requestAccess() async -> Bool {
        let granted = (try? await store.requestFullAccessToReminders()) ?? false
        access = granted ? .granted : .denied
        return granted
    }

    /// Offene Erinnerungen, die bis heute fällig sind (älteste zuerst).
    func overdue(now: Date = Date()) async -> [Item] {
        access = Self.currentAccess()
        guard access == .granted else { return [] }
        let calendar = Calendar.current
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: nil)
        let items: [Item] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).map { reminder in
                    Item(
                        id: reminder.calendarItemIdentifier,
                        title: reminder.title ?? "Erinnerung",
                        due: reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
                    )
                }
                continuation.resume(returning: mapped)
            }
        }
        return items.sorted { ($0.due ?? .distantPast) < ($1.due ?? .distantPast) }
    }

    // MARK: Aufgaben im Tab „Tag“ (E6)

    private static let listTitle = "Vela"

    /// Eigene Liste „Vela“ (wird beim ersten Anlegen erzeugt).
    private func taskList(create: Bool) -> EKCalendar? {
        if let existing = store.calendars(for: .reminder).first(where: { $0.title == Self.listTitle }) { return existing }
        guard create else { return nil }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = Self.listTitle
        guard let source = store.defaultCalendarForNewReminders()?.source ?? store.sources.first(where: { $0.sourceType == .local }) else {
            return store.defaultCalendarForNewReminders()
        }
        list.source = source
        do {
            try store.saveCalendar(list, commit: true)
            return list
        } catch {
            return store.defaultCalendarForNewReminders()
        }
    }

    /// Aufgaben des Tages aus der Liste „Vela“: offene mit Frist bis heute (oder ohne Frist) und heute erledigte.
    func tasks(on day: Date) async -> [Item] {
        access = Self.currentAccess()
        guard access == .granted, let list = taskList(create: false) else { return [] }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? day
        let openPredicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: [list])
        let undatedPredicate = store.predicateForReminders(in: [list])
        let donePredicate = store.predicateForCompletedReminders(withCompletionDateStarting: start, ending: end, calendars: [list])
        let open = await fetchItems(openPredicate)
        let undated = await fetchItems(undatedPredicate).filter { !$0.done && $0.due == nil }
        let done = await fetchItems(donePredicate)
        var seen: Set<String> = []
        var items: [Item] = []
        for item in open + undated + done where !seen.contains(item.id) {
            seen.insert(item.id)
            items.append(item)
        }
        return items.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    /// Erinnerungen als `Item` (im Rückruf umgewandelt, damit nichts Nicht-Sendbares die Grenze überquert).
    private func fetchItems(_ predicate: NSPredicate) async -> [Item] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).map { reminder in
                    let components = reminder.dueDateComponents
                    return Item(
                        id: reminder.calendarItemIdentifier,
                        title: reminder.title ?? "Aufgabe",
                        due: components.flatMap { Calendar.current.date(from: $0) },
                        done: reminder.isCompleted,
                        hasTime: components?.hour != nil
                    )
                }
                continuation.resume(returning: mapped)
            }
        }
    }

    /// Neue Aufgabe in „Vela“ (Frist optional, `withTime` = mit Uhrzeit).
    @discardableResult
    func addTask(title: String, due: Date?, withTime: Bool = false) async -> String? {
        if access != .granted { _ = await requestAccess() }
        guard access == .granted, let list = taskList(create: true) else { return nil }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        reminder.title = title
        if let due {
            var parts: Set<Calendar.Component> = [.year, .month, .day]
            if withTime { parts.formUnion([.hour, .minute]) }
            reminder.dueDateComponents = Calendar.current.dateComponents(parts, from: due)
        }
        do {
            try store.save(reminder, commit: true)
            return reminder.calendarItemIdentifier
        } catch {
            return nil
        }
    }

    /// Abhaken bzw. wieder öffnen.
    func setDone(_ id: String, done: Bool) {
        guard Self.currentAccess() == .granted, let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return }
        reminder.isCompleted = done
        try? store.save(reminder, commit: true)
    }

    /// Frist auf einen anderen Tag legen (Uhrzeit bleibt).
    func postpone(_ id: String, to day: Date) {
        guard Self.currentAccess() == .granted, let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return }
        var components = reminder.dueDateComponents ?? DateComponents()
        let target = Calendar.current.dateComponents([.year, .month, .day], from: day)
        components.year = target.year
        components.month = target.month
        components.day = target.day
        reminder.dueDateComponents = components
        try? store.save(reminder, commit: true)
    }

    /// In der App erledigte Aufgaben auch in der Erinnerungen-App abhaken.
    func complete(_ ids: [String]) {
        guard Self.currentAccess() == .granted, !ids.isEmpty else { return }
        for id in ids {
            guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder, !reminder.isCompleted else { continue }
            reminder.isCompleted = true
            try? store.save(reminder, commit: true)
        }
    }
}
