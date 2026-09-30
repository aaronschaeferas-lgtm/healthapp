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

    var id: String { day }
}

/// Auswahlmöglichkeiten der vier Check-in-Schritte.
enum CheckInOptions {
    static let fitWords = ["Erschöpft", "Müde", "Okay", "Gut", "Top"]
    static let moodWords = ["Gereizt", "Gedrückt", "Neutral", "Gut", "Super"]
    static let sleepWords = ["Mies", "Unruhig", "Okay", "Gut", "Tief"]
    static let tensionWords = ["Gar nicht", "Etwas", "Deutlich", "Stark"]

    static let soreNone = "Keiner"
    static let sore = [soreNone, "Beine", "Oberkörper", "Rücken", "Ganzkörper"]
    static let dayAhead = ["Wichtiger Termin", "Viel Arbeit", "Ruhiger Tag", "Frei"]
    static let yesterdayGroups: [(title: String, tags: [String])] = [
        ("Konsum", ["Alkohol", "Koffein nach 14 Uhr", "Spät gegessen", "Nikotin"]),
        ("Abend", ["Bildschirm im Bett", "Sauna", "Dehnen / Mobility", "Lesen"]),
        ("Zustand", ["Stressiger Tag", "Angeschlagen / krank", "Reise", "Nickerchen"]),
    ]
    static let sleepNone = "Nichts"
    static let sleepNotes = ["Schwer eingeschlafen", "Nachts aufgewacht", "Zu früh wach", "Unruhig geträumt", sleepNone]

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

/// Speichert die Check-ins (`hm.checkins`) und merkt sich, ob heute schon automatisch gefragt wurde
/// (`hm.lastCheckinPrompt`). Jeder Zugriff auf UserDefaults ist unkritisch – ohne Speicher funktioniert
/// alles für die laufende Sitzung.
@MainActor
final class CheckInStore: ObservableObject {
    @Published private(set) var entries: [CheckInEntry] = []

    private let defaults: UserDefaults
    private static let entriesKey = "hm.checkins"
    private static let lastPromptKey = "hm.lastCheckinPrompt"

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

    /// Aufeinanderfolgende Tage mit Check-in bis einschließlich `date` (fehlt `date` selbst, ab dem Vortag).
    func streak(until date: Date = Date(), calendar: Calendar = .current) -> Int {
        let keys = Set(entries.map(\.day))
        var day = calendar.startOfDay(for: date)
        if !keys.contains(Self.dayKey(day)) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while keys.contains(Self.dayKey(day)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    // MARK: - Automatischer Start / Banner

    /// Beim ersten Öffnen pro Kalendertag im Morgen-Fenster automatisch starten – nur einmal pro Tag.
    func shouldAutoPrompt(now: Date = Date()) -> Bool {
        guard CheckInDay.isMorningWindow(now), todayEntry == nil else { return false }
        return defaults.string(forKey: Self.lastPromptKey) != Self.dayKey(now)
    }

    func markPrompted(now: Date = Date()) {
        defaults.set(Self.dayKey(now), forKey: Self.lastPromptKey)
    }

    /// Banner auf der Startseite: morgens, solange der heutige Check-in fehlt.
    func showsBanner(now: Date = Date()) -> Bool {
        CheckInDay.isMorningWindow(now) && todayEntry == nil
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

/// Texte aus den Check-in-Antworten (Briefing-Satz, Abschluss-Satz, Zusammenfassung für den KI-Coach).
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

    /// Personalisierter Satz auf dem Abschluss-Screen, z.B. "…dass du dich gut fühlst, die Beine aber noch spürst."
    static func completionSentence(for entry: CheckInEntry) -> String {
        var clauses: [String] = []
        if let fit = entry.fit {
            clauses.append("dass du dich \(CheckInOptions.fitWords[fit - 1].lowercased()) fühlst")
        }
        let sore = entry.sore.filter { $0 != CheckInOptions.soreNone }
        if !sore.isEmpty {
            let parts = sore.map { part -> String in
                switch part {
                case "Beine": return "die Beine"
                case "Oberkörper": return "den Oberkörper"
                case "Rücken": return "den Rücken"
                default: return "den ganzen Körper"
                }
            }
            let joined = parts.count > 1 ? parts.dropLast().joined(separator: ", ") + " und " + parts.last! : parts[0]
            clauses.append(clauses.isEmpty ? "dass du \(joined) noch spürst" : "\(joined) aber noch spürst")
        }
        if let tension = entry.tension, tension >= 2 {
            clauses.append("dass du heute angespannt bist")
        }
        guard !clauses.isEmpty else {
            return "Dein Briefing berücksichtigt jetzt deine Antworten von heute."
        }
        var text = "Dein Briefing berücksichtigt jetzt, " + clauses[0]
        if clauses.count > 1 { text += ", " + clauses[1] }
        if clauses.count > 2 { text += " – und " + clauses[2] }
        return text + "."
    }
}

/// Kleine, dauerhaft gemerkte UI-Einstellungen des Premium-Updates: Erinnerung zum Runterfahren,
/// zuletzt geöffneter Wochenrückblick und das gesetzte Wochenziel.
@MainActor
final class PremiumPreferences: ObservableObject {
    @Published var windDownReminder: Bool {
        didSet { defaults.set(windDownReminder, forKey: Self.reminderKey) }
    }
    /// Kennung der zuletzt geöffneten Rückblick-Woche (z.B. "2026-W40").
    @Published var reviewSeenWeek: String? {
        didSet { defaults.set(reviewSeenWeek, forKey: Self.reviewSeenKey) }
    }
    @Published var weekFocus: String? {
        didSet { defaults.set(weekFocus, forKey: Self.weekFocusKey) }
    }

    private let defaults: UserDefaults
    private static let reminderKey = "hm.windReminder"
    private static let reviewSeenKey = "hm.reviewSeen"
    private static let weekFocusKey = "hm.weekFocus"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        windDownReminder = defaults.bool(forKey: Self.reminderKey)
        reviewSeenWeek = defaults.string(forKey: Self.reviewSeenKey)
        weekFocus = defaults.string(forKey: Self.weekFocusKey)
    }
}
