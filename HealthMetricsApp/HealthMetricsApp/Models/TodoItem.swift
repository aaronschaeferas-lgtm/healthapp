import Foundation

struct TodoItem: Identifiable, Codable {
    var id = UUID()
    var text: String
    var isDone: Bool = false
}

/// Persistiert eine einfache, freie Tages-Prioritätenliste ("Top 3 heute") in UserDefaults,
/// geschlüsselt nach Kalendertag – jeder neue Tag startet automatisch leer.
@MainActor
final class TodoStore: ObservableObject {
    @Published private(set) var items: [TodoItem]

    private let defaults: UserDefaults
    private let dayKey: String

    init(defaults: UserDefaults = .standard, referenceDate: Date = Date(), calendar: Calendar = .current) {
        self.defaults = defaults
        let day = calendar.startOfDay(for: referenceDate)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        self.dayKey = "todos.\(formatter.string(from: day))"

        if let data = defaults.data(forKey: dayKey),
           let decoded = try? JSONDecoder().decode([TodoItem].self, from: data) {
            self.items = decoded
        } else {
            self.items = []
        }
    }

    func add(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items.append(TodoItem(text: trimmed))
        persist()
    }

    func toggle(_ item: TodoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isDone.toggle()
        persist()
    }

    func delete(_ item: TodoItem) {
        items.removeAll { $0.id == item.id }
        persist()
    }

    private func persist() {
        if let encoded = try? JSONEncoder().encode(items) {
            defaults.set(encoded, forKey: dayKey)
        }
    }
}
