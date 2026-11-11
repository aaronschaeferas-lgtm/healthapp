import Foundation

// Planer (Teil 3 des Premium-Updates): Tageszustand je Kalendertag (Los-Check, Top 3,
// Supplements, Notiz, Tagesrückblick, Kopf leeren) und die frei bearbeitbaren Routinen & Listen.
// Alles bleibt lokal auf dem Gerät (UserDefaults).

/// Teil 22: Verkehrsmittel zum Termin.
enum CommuteMode: String, Codable, CaseIterable, Identifiable {
    case walk, bike, car, transit
    var id: String { rawValue }

    var label: String {
        switch self {
        case .walk: return "Zu Fuß"
        case .bike: return "Rad"
        case .car: return "Auto"
        case .transit: return "Bus & Bahn"
        }
    }

    /// "16 Min. mit dem Rad".
    var phrase: String {
        switch self {
        case .walk: return "zu Fuß"
        case .bike: return "mit dem Rad"
        case .car: return "mit dem Auto"
        case .transit: return "mit Bus & Bahn"
        }
    }

    var icon: String {
        switch self {
        case .walk: return "figure.walk"
        case .bike: return "bicycle"
        case .car: return "car"
        case .transit: return "tram"
        }
    }
}

/// Eine Aufgabe der "Top 3 für heute".
struct PlannerTask: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done = false
    /// Aus dem Vorabend übernommen ("Was nimmst du dir für morgen vor?" bzw. "Kopf leeren → Morgen").
    var fromYesterday = false
    /// Zeitpunkt des Abhakens (Teil 13: "erledigt 09:40" in der Tag-Phase).
    var doneAt: Date?
    /// Teil 22: aus einer überfälligen Erinnerung (Erinnerungen-App) übernommen – erledigt wird sie dort
    /// beim nächsten "Tag planen" abgehakt.
    var reminderID: String?
}

/// Ein Gedanke aus "Kopf leeren".
struct PlannerThought: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
}

/// Zustand eines Kalendertags im Planer.
struct PlannerDayState: Codable, Equatable {
    /// Abgehakte Gegenstände/Schritte (Los-Check + Abendroutine), Schlüssel = ID des Eintrags.
    var checks: [String: Bool] = [:]
    var top3: [PlannerTask] = []
    var supplements: [String: Bool] = [:]
    var note = ""
    /// Stimmung 1 (Schwer) … 5 (Super).
    var mood: Int?
    var good = ""
    var grateful = ""
    var tomorrow = ""
    var thoughts: [PlannerThought] = []
    /// "Alles dabei – los geht's" gedrückt (Zeitpunkt).
    var departedAt: Date?
    /// "Tag abschließen" gedrückt.
    var closed = false
    /// Vorsatz bereits an den Folgetag übergeben.
    var handedOver = false
    /// Teil 17: "Was hat den Tag geprägt?" (Arbeit, Training …) – optional, damit ältere Tage weiter lesbar sind.
    var tags: [String]?
    /// Teil 17: Woher der Tagesrückblick kommt ("intro", "planer", "nacht") und wann er gespeichert wurde.
    var reviewSource: String?
    var reviewSavedAt: Date?

    var hasJournalContent: Bool {
        mood != nil || !good.trimmed.isEmpty || !grateful.trimmed.isEmpty || !tomorrow.trimmed.isEmpty
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

// MARK: - Routinen & Listen

/// Bedingung, unter der ein Gegenstand automatisch in den Los-Check kommt.
enum PackCondition: String, Codable, CaseIterable, Identifiable {
    case training, rain, meeting, travel
    var id: String { rawValue }

    var label: String {
        switch self {
        case .training: return "wenn Training im Kalender"
        case .rain: return "wenn Regen vorhergesagt"
        case .meeting: return "wenn Termin außer Haus"
        case .travel: return "wenn Reise im Kalender"
        }
    }

    var shortLabel: String {
        switch self {
        case .training: return "Training"
        case .rain: return "Regen"
        case .meeting: return "Termin außer Haus"
        case .travel: return "Reise"
        }
    }
}

/// Gegenstand der Packliste ("Immer dabei" oder als Regel mit Bedingung).
struct PackItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var icon: String
    var label: String
    var subtitle: String?
    /// `nil` = immer dabei.
    var condition: PackCondition?
}

/// Automatik eines Abendroutine-Schritts.
enum EveningAuto: String, Codable {
    case alarm, pack, windDown
}

struct EveningStep: Codable, Identifiable, Equatable {
    var id = UUID()
    var icon: String
    var label: String
    var auto: EveningAuto?
}

struct Supplement: Codable, Identifiable, Equatable {
    var id = UUID()
    var label: String
    /// Morgens (true) oder abends (false).
    var morning: Bool
}

/// Einstellungen des Planers (Routinen-Seite).
struct PlannerRoutines: Codable, Equatable {
    /// Standard-Abfahrt in Minuten seit Mitternacht (07:45 = 465).
    var departureMinutes = 7 * 60 + 45
    /// Wegzeit zum ersten Termin außer Haus.
    var commuteMinutes = 30
    /// Teil 22: Verkehrsmittel für den Los-Check ("16 Min. mit dem Rad"); `nil` = nicht festgelegt.
    var commuteMode: CommuteMode?
    var always: [PackItem]
    var rules: [PackItem]
    var evening: [EveningStep]
    var supplements: [Supplement]

    // Erinnerungen
    /// Nachtgold (Tag): Puffer vor dem Losgehen in Minuten (`nil` = 10).
    var bufferMinutes: Int?
    /// Nachtgold (Tag): eigene Morgenliste „Erledigen“ (`nil` = noch nicht angelegt).
    var morning: [PackItem]?
    /// Nachtgold (Tag, E23): Bettzeit in Minuten seit Mitternacht (`nil` = aus dem Schlafplan).
    var bedMinutes: Int?

    var remindDeparture = false
    /// Früherer eigener Schalter der Abendroutine-Erinnerung – wird beim Start in
    /// `PremiumPreferences.windDownReminder` übernommen und danach nicht mehr genutzt.
    var remindEvening = false
    var remindReview = false

    static let `default` = PlannerRoutines(
        always: [
            PackItem(icon: "key", label: "Schlüssel"),
            PackItem(icon: "wallet.pass", label: "Geldbörse"),
            PackItem(icon: "iphone", label: "Handy"),
            PackItem(icon: "headphones", label: "Kopfhörer"),
        ],
        rules: [
            PackItem(icon: "bag", label: "Sporttasche", subtitle: "Schuhe, Handtuch, Shirt", condition: .training),
            PackItem(icon: "waterbottle", label: "Trinkflasche", condition: .training),
            PackItem(icon: "umbrella", label: "Regenschirm", condition: .rain),
            PackItem(icon: "laptopcomputer", label: "Laptop + Ladekabel", condition: .meeting),
            PackItem(icon: "book.closed", label: "Reisepass & Ladeadapter", condition: .travel),
        ],
        evening: [
            EveningStep(icon: "alarm", label: "Wecker stellen", auto: .alarm),
            EveningStep(icon: "tshirt", label: "Kleidung für morgen rauslegen"),
            EveningStep(icon: "pills", label: "Magnesium"),
            EveningStep(icon: "bag", label: "Tasche für morgen packen", auto: .pack),
            EveningStep(icon: "powerplug", label: "Handy & Uhr laden"),
            EveningStep(icon: "iphone", label: "Bildschirm weglegen", auto: .windDown),
        ],
        supplements: [
            Supplement(label: "Vitamin D", morning: true),
            Supplement(label: "Magnesium", morning: false),
        ]
    )
}

// MARK: - Store

@MainActor
final class PlannerStore: ObservableObject {
    @Published private(set) var days: [String: PlannerDayState] = [:]
    @Published var routines: PlannerRoutines {
        didSet { persistRoutines() }
    }

    private let defaults: UserDefaults
    private static let daysKey = "hm.plan.days"
    private static let routinesKey = "hm.plan.routines"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.routinesKey),
           let decoded = try? JSONDecoder().decode(PlannerRoutines.self, from: data) {
            routines = decoded
        } else {
            routines = .default
        }
        if let data = defaults.data(forKey: Self.daysKey),
           let decoded = try? JSONDecoder().decode([String: PlannerDayState].self, from: data) {
            days = decoded
        }
    }

    // MARK: Tageszustand

    /// Zustand eines Tages. Beim ersten Zugriff auf einen Tag wird der Vorsatz des Vorabends übernommen,
    /// falls der Vortag nicht abgeschlossen wurde (beim Abschließen passiert das sofort).
    func state(for date: Date) -> PlannerDayState {
        days[CheckInDay.key(date)] ?? PlannerDayState()
    }

    var today: PlannerDayState { state(for: Date()) }

    func update(_ date: Date = Date(), _ change: (inout PlannerDayState) -> Void) {
        let key = CheckInDay.key(date)
        var state = days[key] ?? PlannerDayState()
        change(&state)
        days[key] = state
        persistDays()
    }

    /// Übernimmt einmalig den Vorsatz des Vortags in die heutigen Top 3 (falls nicht schon beim
    /// Abschließen geschehen). Wird beim Öffnen des Planers aufgerufen.
    func carryOverIfNeeded(now: Date = Date(), calendar: Calendar = .current) {
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now) else { return }
        let previous = state(for: yesterday)
        guard !previous.handedOver, !previous.tomorrow.trimmed.isEmpty else { return }
        handOver(from: yesterday, calendar: calendar)
    }

    private func handOver(from date: Date, calendar: Calendar) {
        guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return }
        let text = state(for: date).tomorrow.trimmed
        update(date) { $0.handedOver = true }
        guard !text.isEmpty else { return }
        update(next) { state in
            if !state.top3.contains(where: { $0.title == text }) {
                state.top3.insert(PlannerTask(title: text, fromYesterday: true), at: 0)
            }
        }
    }

    /// "Tag abschließen": speichert, übergibt den Vorsatz an morgen.
    func closeDay(_ date: Date = Date(), calendar: Calendar = .current) {
        update(date) { $0.closed = true }
        if !state(for: date).handedOver {
            handOver(from: date, calendar: calendar)
        }
    }

    /// Gedanke aus "Kopf leeren" in die Aufgaben von morgen verschieben.
    func moveThoughtToTomorrow(_ thought: PlannerThought, from date: Date = Date(), calendar: Calendar = .current) {
        update(date) { $0.thoughts.removeAll { $0.id == thought.id } }
        guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return }
        update(next) { $0.top3.append(PlannerTask(title: thought.text, fromYesterday: true)) }
    }

    /// Aufgabe auf morgen verschieben (z.B. ab der vierten Aufgabe).
    func moveTaskToTomorrow(_ task: PlannerTask, from date: Date = Date(), calendar: Calendar = .current) {
        update(date) { $0.top3.removeAll { $0.id == task.id } }
        guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return }
        update(next) { $0.top3.append(PlannerTask(title: task.title, fromYesterday: true)) }
    }

    /// Teil 22 · "Tag abschließen": offene Top-3-Aufgabe auf einen anderen Tag legen – dort oben im Stapel von
    /// "Tag planen" (hinter schon Übernommenem). Gibt den Platz am Zieltag zurück (1 …).
    @discardableResult
    func postponeTask(_ task: PlannerTask, from date: Date, to target: Date) -> Int {
        update(date) { $0.top3.removeAll { $0.id == task.id } }
        var position = 1
        update(target) { state in
            if let existing = state.top3.firstIndex(where: { $0.title == task.title && !$0.done }) {
                position = existing + 1
                return
            }
            let index = state.top3.prefix { $0.fromYesterday }.count
            var moved = PlannerTask(title: task.title, fromYesterday: true)
            moved.reminderID = task.reminderID
            state.top3.insert(moved, at: index)
            position = index + 1
        }
        return position
    }

    /// Teil 22 · "Streichen": Aufgabe entfällt.
    func removeTask(_ id: UUID, on date: Date) {
        update(date) { $0.top3.removeAll { $0.id == id } }
    }

    // MARK: Journal

    /// Alle Tage mit Tagesrückblick (Stimmung oder Antworten), neueste zuerst.
    var journalDays: [(key: String, date: Date, state: PlannerDayState)] {
        days.compactMap { (key, state) -> (key: String, date: Date, state: PlannerDayState)? in
            guard state.hasJournalContent, let date = CheckInDay.date(key) else { return nil }
            return (key, date, state)
        }
        .sorted { $0.date > $1.date }
    }

    /// Aufeinanderfolgende Tage mit Journal-Eintrag bis heute (fehlt heute noch, ab gestern).
    func journalStreak(now: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: now)
        if !state(for: day).hasJournalContent {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while state(for: day).hasJournalContent {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    // MARK: Persistenz

    private func persistDays() {
        // Nur die letzten ~400 Tage behalten.
        if days.count > 400 {
            let keep = days.keys.sorted().suffix(400)
            days = days.filter { keep.contains($0.key) }
        }
        if let data = try? JSONEncoder().encode(days) {
            defaults.set(data, forKey: Self.daysKey)
        }
    }

    private func persistRoutines() {
        if let data = try? JSONEncoder().encode(routines) {
            defaults.set(data, forKey: Self.routinesKey)
        }
    }
}
