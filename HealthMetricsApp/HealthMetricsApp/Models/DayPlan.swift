import Foundation

/// Teil 22 · Tagesplan je Kalendertag (`hm.days`, Schlüssel "yyyy-MM-dd"): ob der Tag über "Tag planen"
/// geplant wurde, die angenommenen Blöcke des Tagesvorschlags, der Los-Check und – nach "Später" – der
/// Zwischenstand des Ablaufs. Die Top 3 selbst, Routinen und Journal bleiben in `PlannerStore`.
/// Neue Felder kommen als Optionals dazu, damit ältere Einträge lesbar bleiben.
struct DayPlan: Codable, Equatable {
    var planned = false
    var plannedAt: Date?
    /// Herkunft der Top 3 (Aufgaben-ID → Quelle) für die Farbpunkte.
    var sources: [String: DayCard.Source]?
    /// Angenommene Blöcke des Tagesvorschlags (Fokuszeit, Essen, Routinen).
    var blocks: [DayBlock]?
    var losCheck: DayLosCheck?
    /// "Später" mitten im Ablauf: hier geht es weiter.
    var draft: DayPlanDraft?
    /// Teil 22 · "Kopf leeren" beim Tagesabschluss, von AyriAI sortiert (gespeichert beim Abend-Tag).
    var brainDump: [BrainDumpItem]?
    /// Teil 22 · "Morgen vorbereiten": Wecker für den nächsten Morgen.
    var tomorrow: DayTomorrow?

    /// Geplante Uhrzeit einer Top-3-Aufgabe (Fokus-Block).
    func block(forTask id: UUID) -> DayBlock? {
        blocks?.first { $0.taskID == id && $0.accepted }
    }
}

/// Ein sortierter Gedanke aus "Kopf leeren" (Tag abschließen).
struct BrainDumpItem: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case task, event, training, note

        var label: String {
            switch self {
            case .task: return "Aufgabe"
            case .event: return "Termin"
            case .training: return "Training"
            case .note: return "Notiz"
            }
        }

        var icon: String {
            switch self {
            case .task: return "checklist"
            case .event: return "calendar"
            case .training: return "dumbbell"
            case .note: return "note.text"
            }
        }
    }

    var id = UUID()
    var text: String
    var kind: Kind
    /// Tag, an dem es dran ist (Aufgabe/Termin/Training) – Aufgaben stehen dann im Stapel von "Tag planen".
    var date: Date?
    /// Uhrzeit in Minuten seit Mitternacht (Termin, "09:00 anrufen").
    var minutes: Int?
    /// "diese Woche" statt eines festen Tags (steht ab morgen im Stapel).
    var flexible: Bool?
    /// Kurzer Zusatz von AyriAI ("anrufen").
    var detail: String?
    /// In "Tag planen" übernommen bzw. erledigt.
    var taken: Bool?
}

/// Wecker für den nächsten Morgen ("Morgen vorbereiten").
struct DayTomorrow: Codable, Equatable {
    var alarm: Date
    var alarmOn: Bool
    /// Wozu der Wecker passt ("Laufen 07:30").
    var reason: String?
}

/// Eine Karte im Top-3-Stapel.
struct DayCard: Codable, Equatable, Identifiable {
    enum Source: String, Codable {
        /// Vorhaben und verschobene Top 3 von gestern Abend.
        case yesterday
        /// "Kopf leeren".
        case brain
        /// Überfällige Erinnerung (Erinnerungen-App).
        case reminder
        /// Schon heute eingetragen bzw. "+ Eigene".
        case own
    }

    /// "task:<UUID>", "thought:<Tag>|<UUID>", "reminder:<ID>", "own:<UUID>".
    var id: String
    var title: String
    var source: Source
    /// Zusatz zur Quelle ("seit 5 Tagen").
    var note: String?
}

/// Ein Block der Zeitleiste – Vorschlag von AyriAI oder fest (Kalender, Wochenplan).
struct DayBlock: Codable, Equatable, Identifiable {
    enum Kind: String, Codable { case focus, meal, snack, routine, training, event }
    enum Origin: String, Codable { case ai, calendar, plan }

    var id = UUID()
    var start: Date
    var end: Date
    var title: String
    var kind: Kind
    var origin: Origin
    var accepted: Bool
    /// Fokus-Block einer Top-3-Aufgabe.
    var taskID: UUID?
    /// Top-3-Platz (1…3) für das Etikett "TOP".
    var slot: Int?

    var minutes: Int { max(0, Int(end.timeIntervalSince(start) / 60)) }
}

/// Los-Check für den ersten Termin mit Ort (Teil 22 · "Dein Tag steht").
struct DayLosCheck: Codable, Equatable {
    var eventID: String
    var title: String
    var start: Date
    var leaveAt: Date
    var mode: CommuteMode?
    var minutes: Int
    var bring: [String]
}

/// Zwischenstand von "Tag planen" (nach "Später").
struct DayPlanDraft: Codable, Equatable {
    var step: Int
    /// Für die Top 3 gewählt (Reihenfolge = Platz).
    var picked: [DayCard]
    /// Nach links gewischt ("später"), mit gewähltem Datum (sonst morgen).
    var deferred: [DayCard]
    var deferredDates: [String: Date]?
    var blocks: [DayBlock]?
}

@MainActor
final class DayPlanStore: ObservableObject {
    static let shared = DayPlanStore()
    nonisolated static let storageKey = "hm.days"
    /// Ältere Tage werden beim Speichern entfernt.
    private static let keepDays = 60
    /// "Mitnehmen" je Termin-Art (Titel klein geschrieben).
    private static let bringKey = "hm.plan.bring"

    @Published private(set) var days: [String: DayPlan]

    private init() {
        days = UserDefaults.standard.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([String: DayPlan].self, from: $0) } ?? [:]
    }

    func plan(for date: Date) -> DayPlan {
        days[CheckInDay.key(date)] ?? DayPlan()
    }

    func update(_ date: Date = Date(), _ change: (inout DayPlan) -> Void) {
        let key = CheckInDay.key(date)
        var plan = days[key] ?? DayPlan()
        change(&plan)
        var list = days
        list[key] = plan
        if let cutoff = Calendar.current.date(byAdding: .day, value: -Self.keepDays, to: date) {
            let oldest = CheckInDay.key(cutoff)
            list = list.filter { $0.key >= oldest }
        }
        days = list
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    // MARK: Kopf leeren

    /// Offene Aufgaben aus "Kopf leeren", die bis `day` dran sind (Tag der Speicherung, Eintrag).
    func brainTasks(dueBy day: Date) -> [(day: Date, item: BrainDumpItem)] {
        let end = Calendar.current.startOfDay(for: day).addingTimeInterval(86_400)
        var result: [(day: Date, item: BrainDumpItem)] = []
        for (key, plan) in days {
            guard let stored = CheckInDay.date(key) else { continue }
            for item in plan.brainDump ?? [] where item.kind == .task && item.taken != true {
                if let date = item.date, date < end { result.append((day: stored, item: item)) }
            }
        }
        return result.sorted { ($0.item.date ?? .distantPast) < ($1.item.date ?? .distantPast) }
    }

    /// In "Tag planen" gewählt (`to == nil`) oder auf einen anderen Tag verschoben.
    func updateBrainItem(day: Date, id: UUID, movedTo: Date? = nil) {
        update(day) { plan in
            guard var list = plan.brainDump, let index = list.firstIndex(where: { $0.id == id }) else { return }
            if let movedTo {
                list[index].date = movedTo
                list[index].flexible = nil
            } else {
                list[index].taken = true
            }
            plan.brainDump = list
        }
    }

    // MARK: Mitnehmen

    static func bringKey(for title: String) -> String {
        title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Zuletzt für diese Termin-Art Mitgenommenes (oder leer).
    func bring(for title: String) -> [String] {
        let stored = UserDefaults.standard.dictionary(forKey: Self.bringKey) as? [String: [String]] ?? [:]
        return stored[Self.bringKey(for: title)] ?? []
    }

    func setBring(_ items: [String], for title: String) {
        var stored = UserDefaults.standard.dictionary(forKey: Self.bringKey) as? [String: [String]] ?? [:]
        stored[Self.bringKey(for: title)] = items
        UserDefaults.standard.set(stored, forKey: Self.bringKey)
    }
}
