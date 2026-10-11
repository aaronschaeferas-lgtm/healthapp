import EventKit
import Foundation

/// Teil 22 · Überfällige Erinnerungen (Erinnerungen-App) als Quelle für den Top-3-Stapel von "Tag planen".
/// Gefragt wird erst, wenn du in "Tag planen" auf "Erinnerungen einbeziehen" tippst.
@MainActor
final class RemindersService: ObservableObject {
    static let shared = RemindersService()

    struct Item: Equatable, Sendable {
        let id: String
        let title: String
        let due: Date?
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
