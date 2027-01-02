import Foundation

/// Antworten eines Morgen-Check-ins (Briefing Abschnitt 7). Ein Eintrag pro Kalendertag – erneutes
/// Ausfüllen überschreibt. Bleibt ausschließlich lokal auf dem Gerät (UserDefaults).
struct CheckInEntry: Codable, Identifiable, Equatable {
    /// "yyyy-MM-dd" des Check-in-Tags.
    var day: String
    var savedAt: Date
    /// 1 (Erschöpft) … 5 (Top).
    var fit: Int?
    var sore: [String] = []
    /// 1 (Gereizt) … 5 (Super).
    var mood: Int?
    /// 0 (Gar nicht) … 3 (Stark).
    var tension: Int?
    var dayAhead: [String] = []
    /// Tags, die auf den VORTAG zutreffen (Konsum/Abend/Zustand).
    var yesterday: [String] = []
    /// 1 (Mies) … 5 (Tief).
    var sleepFeel: Int?
    var sleepNotes: [String] = []
    /// Teil 17: Woher die Antworten kommen ("tour", "nachholen").
    var source: String?

    var id: String { day }

    var hasAnswers: Bool {
        fit != nil || mood != nil || tension != nil || sleepFeel != nil
            || !sore.isEmpty || !yesterday.isEmpty || !dayAhead.isEmpty || !sleepNotes.isEmpty
    }
}

/// Auswahlmöglichkeiten der vier Check-in-Schritte.
enum CheckInOptions {
    static let fitWords = ["Erschöpft", "Müde", "Okay", "Gut", "Top"]
    static let moodWords = ["Gereizt", "Gedrückt", "Neutral", "Gut", "Super"]
    static let sleepWords = ["Mies", "Unruhig", "Okay", "Gut", "Tief"]
    static let tensionWords = ["Gar nicht", "Etwas", "Deutlich", "Stark"]

    static let soreNone = "Keiner"
    static let sore = [soreNone, "Beine", "Oberkörper", "Rücken"]
    static let dayAhead = ["Wichtiger Termin", "Viel Arbeit", "Ruhiger Tag", "Frei"]
    static let yesterdayGroups: [(title: String, tags: [String])] = [
        ("Konsum", ["Alkohol", "Koffein nach 14 Uhr", "Spät gegessen", "Nikotin"]),
        ("Abend", ["Bildschirm im Bett", "Sauna", "Dehnen / Mobility", "Lesen"]),
        ("Zustand", ["Stressiger Tag", "Angeschlagen / krank", "Reise", "Nickerchen"]),
    ]
    static let sleepNone = "Nichts"
    static let sleepNotes = ["Nachts aufgewacht", "Schwer eingeschlafen", "Zu früh wach"]

    /// Kurzform eines Gestern-Tags für Chips ("Dehnen / Mobility" → "Dehnen").
    static func shortTag(_ tag: String) -> String {
        tag.components(separatedBy: " / ").first ?? tag
    }

    /// Teil 17: Schlüssel für das Feld `checkin` der Briefing-API.
    static func apiKey(_ tag: String) -> String {
        switch tag {
        case "Nachts aufgewacht": return "woke"
        case "Schwer eingeschlafen": return "lateSleep"
        case "Zu früh wach": return "earlyWake"
        case "Beine": return "legs"
        case "Oberkörper": return "upper"
        case "Rücken": return "back"
        case "Ganzkörper": return "full"
        case "Alkohol": return "alcohol"
        case "Koffein nach 14 Uhr": return "lateCaffeine"
        case "Spät gegessen": return "lateMeal"
        case "Nikotin": return "nicotine"
        case "Bildschirm im Bett": return "screenInBed"
        case "Sauna": return "sauna"
        case "Dehnen / Mobility": return "stretching"
        case "Lesen": return "reading"
        case "Stressiger Tag": return "stress"
        case "Angeschlagen / krank": return "sick"
        case "Reise": return "travel"
        case "Nickerchen": return "nap"
        default: return tag
        }
    }

    /// Aus den Schlafdaten abgeleiteter Tag für "Dein Einfluss".
    static let longInBedTag = "8+ Std. im Bett"

    /// Wie ein Tag im Wochenrückblick eingefärbt wird: eher förderlich, eher ungünstig, deutlich ungünstig.
    enum Polarity { case positive, negative, strongNegative, neutral }

    static func polarity(of tag: String) -> Polarity {
        switch tag {
        case "Dehnen / Mobility", "Lesen", "Sauna", longInBedTag: return .positive
        case "Alkohol", "Angeschlagen / krank", "Nikotin": return .strongNegative
        case "Spät gegessen", "Bildschirm im Bett", "Koffein nach 14 Uhr", "Stressiger Tag": return .negative
        default: return .neutral
        }
    }
}

/// Speichert die Check-ins (`hm.checkins`). Jeder Zugriff auf UserDefaults ist unkritisch – ohne Speicher
/// funktioniert alles für die laufende Sitzung.
@MainActor
final class CheckInStore: ObservableObject {
    @Published private(set) var entries: [CheckInEntry] = []

    private let defaults: UserDefaults
    private static let entriesKey = "hm.checkins"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.entriesKey),
           let decoded = try? JSONDecoder().decode([CheckInEntry].self, from: data) {
            entries = decoded.sorted { $0.day < $1.day }
        }
    }

    static func dayKey(_ date: Date) -> String { CheckInDay.key(date) }

    func entry(for date: Date) -> CheckInEntry? {
        let key = Self.dayKey(date)
        return entries.first { $0.day == key }
    }

    var todayEntry: CheckInEntry? { entry(for: Date()) }

    func save(_ entry: CheckInEntry) {
        entries.removeAll { $0.day == entry.day }
        entries.append(entry)
        entries.sort { $0.day < $1.day }
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: Self.entriesKey)
        }
    }

    // MARK: - Banner

    /// Teil 17: Die Fragen kamen heute schon in der Morgen-Tour vor (dann kein "Check-in nachholen", auch
    /// wenn alle übersprungen wurden).
    private static let askedKey = "hm.checkinAsked"

    func markAsked(now: Date = Date()) {
        defaults.set(Self.dayKey(now), forKey: Self.askedKey)
    }

    /// Zeile "Check-in nachholen" auf der Startseite: bis 12:00 (Ende der Phase Morgen), solange heute weder
    /// geantwortet noch die Fragen in der Tour gesehen wurden.
    func showsBanner(now: Date = Date()) -> Bool {
        CheckInDay.isMorningWindow(now) && todayEntry == nil && defaults.string(forKey: Self.askedKey) != Self.dayKey(now)
    }
}

/// Tageskennung "yyyy-MM-dd" der Check-ins und das Morgen-Fenster – bewusst außerhalb des
/// `@MainActor`-Stores, damit auch die Auswertungen (`CheckInInfluence`, `WeeklyReview`) sie nutzen können.
enum CheckInDay {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func key(_ date: Date) -> String { formatter.string(from: date) }
    static func date(_ key: String) -> Date? { formatter.date(from: key) }

    /// Morgen-Fenster des Check-ins: 04:00 bis 11:59.
    static func isMorningWindow(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 4 && hour < 12
    }
}

/// Texte aus den Check-in-Antworten (Briefing-Satz, "Deine Angaben", Zusammenfassung und `checkin` für den KI-Coach).
enum CheckInText {
    /// Satz, der dem Fitness-Briefing vorangestellt wird (Briefing 7.3) – greift die heutigen Antworten auf.
    static func briefingSentence(for entry: CheckInEntry) -> String? {
        var sentences: [String] = []
        let sore = Set(entry.sore)
        if sore.contains("Ganzkörper") {
            sentences.append("Muskelkater am ganzen Körper – heute eher Mobility oder ein lockerer Spaziergang.")
        } else if sore.contains("Beine") {
            sentences.append("Deine Beine spürst du noch – setz heute eher auf Oberkörper oder lockeres Cardio.")
        } else if sore.contains("Oberkörper") {
            sentences.append("Dein Oberkörper ist noch müde – heute passen Beine oder lockeres Cardio besser.")
        } else if sore.contains("Rücken") {
            sentences.append("Dein Rücken meldet sich – heute lieber keine schweren Hebeübungen.")
        }
        if let fit = entry.fit, fit <= 2 {
            sentences.append("Du fühlst dich \(CheckInOptions.fitWords[fit - 1].lowercased()) – gönn dir heute eher eine lockere Einheit.")
        }
        if let tension = entry.tension, tension >= 2 {
            sentences.append("Du bist heute angespannt – behalte deinen Stresswert im Blick und plane kurze Pausen ein.")
        }
        if let sleepFeel = entry.sleepFeel, sleepFeel <= 2, sentences.count < 2 {
            sentences.append("Die Nacht fühlte sich \(sleepFeel == 1 ? "mies" : "unruhig") an – früher ins Bett zu gehen lohnt sich heute besonders.")
        }
        guard !sentences.isEmpty else { return nil }
        return sentences.prefix(2).joined(separator: " ")
    }

    /// Teil 17: Antworten als JSON-Feld `checkin` für die Briefing-API, z.B.
    /// `{"sleep":4,"sleepNotes":["woke"],"body":4,"soreness":["legs"],"mood":4,"tension":2,"yesterday":["alcohol"]}`.
    static func apiJSON(for entry: CheckInEntry) -> String {
        var object: [String: Any] = [:]
        if let sleepFeel = entry.sleepFeel { object["sleep"] = sleepFeel }
        let notes = entry.sleepNotes.filter { $0 != CheckInOptions.sleepNone }
        if !notes.isEmpty { object["sleepNotes"] = notes.map(CheckInOptions.apiKey) }
        if let fit = entry.fit { object["body"] = fit }
        let sore = entry.sore.filter { $0 != CheckInOptions.soreNone }
        if !sore.isEmpty { object["soreness"] = sore.map(CheckInOptions.apiKey) }
        if let mood = entry.mood { object["mood"] = mood }
        // 1 (gar nicht) … 4 (stark), wie die übrigen Skalen ab 1.
        if let tension = entry.tension { object["tension"] = tension + 1 }
        if !entry.yesterday.isEmpty { object["yesterday"] = entry.yesterday.map(CheckInOptions.apiKey) }
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    /// Teil 17: "Deine Angaben" in der AyriAI-Einschätzung (Schlaf, Körper, Kopf, Gestern).
    static func answerChips(for entry: CheckInEntry) -> [(icon: String, color: String, text: String)] {
        var chips: [(icon: String, color: String, text: String)] = []
        if let sleepFeel = entry.sleepFeel {
            chips.append(("moon", "blue", "Schlaf: \(CheckInOptions.sleepWords[sleepFeel - 1].lowercased())"))
        }
        let sore = entry.sore.filter { $0 != CheckInOptions.soreNone }
        if entry.fit != nil || !sore.isEmpty {
            var text = "Körper: " + (entry.fit.map { CheckInOptions.fitWords[$0 - 1].lowercased() } ?? "–")
            if !sore.isEmpty { text += " · " + sore.joined(separator: ", ") }
            chips.append(("heart", "green", text))
        }
        if entry.mood != nil || entry.tension != nil {
            var text = "Kopf: " + (entry.mood.map { CheckInOptions.moodWords[$0 - 1].lowercased() } ?? "–")
            if let tension = entry.tension, tension > 0 {
                text += " · " + CheckInOptions.tensionWords[tension].lowercased() + " angespannt"
            }
            chips.append(("sparkle", "lilac", text))
        }
        if !entry.yesterday.isEmpty {
            let tags = entry.yesterday.map(CheckInOptions.shortTag)
            let text = tags.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercased() }.joined(separator: ", ")
            chips.append(("moon", "gold", "Gestern: " + text))
        }
        return chips
    }

    /// Kurzfassung der Antworten für den KI-Coach (Fitness-Briefing-Prompt).
    static func promptSummary(for entry: CheckInEntry) -> String {
        var parts: [String] = []
        if let fit = entry.fit { parts.append("Körpergefühl: \(CheckInOptions.fitWords[fit - 1])") }
        let sore = entry.sore.filter { $0 != CheckInOptions.soreNone }
        if !sore.isEmpty { parts.append("Muskelkater: \(sore.joined(separator: ", "))") }
        if let mood = entry.mood { parts.append("Stimmung: \(CheckInOptions.moodWords[mood - 1])") }
        if let tension = entry.tension { parts.append("Anspannung: \(CheckInOptions.tensionWords[tension])") }
        if !entry.dayAhead.isEmpty { parts.append("Heute steht an: \(entry.dayAhead.joined(separator: ", "))") }
        if !entry.yesterday.isEmpty { parts.append("Gestern: \(entry.yesterday.joined(separator: ", "))") }
        if let sleepFeel = entry.sleepFeel { parts.append("Schlafgefühl: \(CheckInOptions.sleepWords[sleepFeel - 1])") }
        let notes = entry.sleepNotes.filter { $0 != CheckInOptions.sleepNone }
        if !notes.isEmpty { parts.append("Schlafnotizen: \(notes.joined(separator: ", "))") }
        return parts.joined(separator: "; ")
    }
}

/// Kleine, dauerhaft gemerkte UI-Einstellungen des Premium-Updates: Erinnerung zum Runterfahren,
/// zuletzt geöffneter Wochenrückblick und der Wochenfokus (aus Wochenrückblick oder AyriAge).
@MainActor
final class PremiumPreferences: ObservableObject {
    @Published var windDownReminder: Bool {
        didSet { defaults.set(windDownReminder, forKey: Self.reminderKey) }
    }
    /// Kennung der zuletzt geöffneten Rückblick-Woche (z.B. "2026-W40").
    @Published var reviewSeenWeek: String? {
        didSet { defaults.set(reviewSeenWeek, forKey: Self.reviewSeenKey) }
    }
    /// Zuletzt gesetzter Wochenfokus – angezeigt wird er nur in seiner Woche (`activeWeekFocus`).
    @Published private(set) var weekFocus: String? {
        didSet { defaults.set(weekFocus, forKey: Self.weekFocusKey) }
    }
    /// Woche ("2026-W41"), für die der Fokus gilt.
    @Published private(set) var weekFocusWeek: String? {
        didSet { defaults.set(weekFocusWeek, forKey: Self.weekFocusWeekKey) }
    }

    private let defaults: UserDefaults
    private static let reminderKey = "hm.windReminder"
    private static let reviewSeenKey = "hm.reviewSeen"
    private static let weekFocusKey = "hm.weekFocus"
    private static let weekFocusWeekKey = "hm.weekFocusWeek"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        windDownReminder = defaults.bool(forKey: Self.reminderKey)
        reviewSeenWeek = defaults.string(forKey: Self.reviewSeenKey)
        weekFocus = defaults.string(forKey: Self.weekFocusKey)
        weekFocusWeek = defaults.string(forKey: Self.weekFocusWeekKey)
        // Früher ohne Woche gespeichert: gilt noch für die laufende Woche, danach läuft er aus.
        if weekFocus != nil, weekFocusWeek == nil {
            let week = Self.focusWeekKey(Date())
            weekFocusWeek = week
            defaults.set(week, forKey: Self.weekFocusWeekKey)
        }
    }

    /// Sonntags gilt ein neuer Fokus schon für die kommende Woche.
    static func focusWeekKey(_ now: Date) -> String {
        let isSunday = Calendar.current.component(.weekday, from: now) == 1
        let reference = isSunday ? now.addingTimeInterval(86_400) : now
        return WeeklyReview.weekKey(for: WeekPlan.weekStart(of: reference))
    }

    /// Wochenrückblick und AyriAge teilen sich EINEN Wochenfokus; der neuere ersetzt den älteren.
    /// Rückgabe: der ersetzte Fokus (für den Hinweis).
    @discardableResult
    func setWeekFocus(_ focus: String, now: Date = Date()) -> String? {
        let previous = activeWeekFocus(now: now)
        weekFocus = focus
        weekFocusWeek = Self.focusWeekKey(now)
        return previous == focus ? nil : previous
    }

    /// Fokus der laufenden Woche (sonntags auch schon der für die kommende).
    func activeWeekFocus(now: Date = Date()) -> String? {
        guard let weekFocus, let weekFocusWeek else { return nil }
        let current = WeeklyReview.weekKey(for: WeekPlan.weekStart(of: now))
        return weekFocusWeek == current || weekFocusWeek == Self.focusWeekKey(now) ? weekFocus : nil
    }
}
