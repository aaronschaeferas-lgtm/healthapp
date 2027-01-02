import Foundation

/// Aufzeichnungsart einer Cardio-Einheit (Teil 14, Tabelle 5.1).
enum CardioMode: String, Codable, CaseIterable, Identifiable {
    case outdoor, treadmill, indoor, pool, intervals, timer, free

    var id: String { rawValue }

    var label: String {
        switch self {
        case .outdoor: return "Draußen"
        case .treadmill: return "Laufband"
        case .indoor: return "Indoor"
        case .pool: return "Becken"
        case .intervals: return "Intervall-Timer"
        case .timer: return "Timer"
        case .free: return "Frei"
        }
    }

    var icon: String {
        switch self {
        case .outdoor: return "location.circle"
        case .treadmill: return "figure.run.treadmill"
        case .indoor: return "figure.indoor.cycle"
        case .pool: return "figure.pool.swim"
        case .intervals, .timer: return "timer"
        case .free: return "questionmark.circle"
        }
    }

    var usesGPS: Bool { self == .outdoor }
    /// Distanz/Kadenz aus dem Schrittzähler (Laufband, Gehen drinnen).
    var usesPedometer: Bool { self == .treadmill }
}

/// Ziel einer Cardio-Einheit samt der Werte aller Editoren (bleiben beim Umschalten erhalten).
struct CardioGoal: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case open, distance, time, pace, zone, intervals, laps

        var id: String { rawValue }

        var label: String {
            switch self {
            case .open: return "Offen"
            case .distance: return "Distanz"
            case .time: return "Zeit"
            case .pace: return "Pace"
            case .zone: return "Zone"
            case .intervals: return "Intervalle"
            case .laps: return "Bahnen"
            }
        }
    }

    var kind: Kind = .open
    var distanceKm: Double = 5
    var minutes: Int = 30
    /// Ziel-Pace in Sekunden pro km.
    var paceSeconds: Int = 345
    /// Zielzone 1…5.
    var zone: Int = 2
    var workSeconds: Int = 40
    var restSeconds: Int = 20
    var rounds: Int = 8
    var laps: Int = 40
}

/// Steigerungen nach einer lockeren Strecke ("mit 4 Steigerungen"): Anzahl × Dauer, dazwischen locker.
struct CardioStrides: Codable, Equatable {
    var count = 4
    var seconds = 20
    var easySeconds = 60

    /// "4 × 20 s Steigerungen".
    var text: String { "\(count) × \(seconds) s Steigerungen" }
}

/// Sprachansagen während Cardio.
enum AnnouncementInterval: String, Codable, CaseIterable, Identifiable {
    case off, everyKm, every5Min

    var id: String { rawValue }

    var label: String {
        switch self {
        case .off: return "Aus"
        case .everyKm: return "jeder km"
        case .every5Min: return "alle 5 Min."
        }
    }
}

/// Einstellungen einer Cardio-Art – je Art gemerkt (`hm.cardioPrefs.<type>`), damit "Wiederholen" und das
/// nächste Setup mit denselben Werten starten.
struct CardioPrefs: Codable, Equatable {
    var mode: CardioMode
    var goal: CardioGoal
    var announcements: AnnouncementInterval = .everyKm
    var zoneHint = true
    var autoPause = true
    var poolLength = 25
    /// Sonstiges: frei gewählter Name.
    var customName = ""
    /// Teil 20: Pace-Vorgabe (s/km) einer Ziel-Einheit – Intervalle bekommen je Wiederholung eine Rückmeldung.
    var targetPace: Int?
    /// Teil 20 · Event-Tag: Pace-Vorgabe je km (s/km) für die Kilometer-Ansagen.
    var pacePlan: [Int]?
    /// Steigerungen nach der lockeren Strecke (Ziel-Einheit "mit 4 Steigerungen").
    var strides: CardioStrides?

    static func key(_ type: WorkoutType) -> String { "hm.cardioPrefs.\(type.rawValue)" }

    static func defaults(for type: WorkoutType) -> CardioPrefs {
        var goal = CardioGoal()
        if type == .hiit { goal.kind = .intervals }
        let announcements: AnnouncementInterval = type.measuresDistance ? .everyKm : .off
        return CardioPrefs(mode: type.cardioModes.first ?? .free, goal: goal, announcements: announcements)
    }

    static func load(for type: WorkoutType) -> CardioPrefs {
        guard let data = UserDefaults.standard.data(forKey: key(type)),
              var prefs = try? JSONDecoder().decode(CardioPrefs.self, from: data) else { return defaults(for: type) }
        // Gemerkter Modus/Ziel könnten für die Art nicht (mehr) gelten.
        if !type.cardioModes.contains(prefs.mode) { prefs.mode = type.cardioModes.first ?? .free }
        if !type.goalKinds.contains(prefs.goal.kind) { prefs.goal.kind = type.goalKinds.first ?? .open }
        return prefs
    }

    func save(for type: WorkoutType) {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key(type))
        }
    }

    /// Zielzonen-Bereich für den Zonen-Hinweis (1…5): Zielzone, sonst Zone 2–4.
    var hintZones: ClosedRange<Int> {
        goal.kind == .zone ? goal.zone...goal.zone : 2...4
    }
}

extension WorkoutType {
    /// Die sieben Cardio-Kacheln der Auswahl (Teil 14), in dieser Reihenfolge.
    static let cardioTypes: [WorkoutType] = [.laufen, .rad, .gehen, .schwimmen, .hiit, .yoga, .sonst]

    var cardioModes: [CardioMode] {
        switch self {
        case .laufen, .gehen: return [.outdoor, .treadmill]
        case .rad: return [.outdoor, .indoor]
        case .schwimmen: return [.pool]
        case .hiit: return [.intervals]
        case .yoga: return [.timer]
        case .sonst: return [.free]
        case .kraft: return []
        }
    }

    /// Untertitel der Kachel ("Draußen · Laufband").
    var modeSubtitle: String {
        switch self {
        case .laufen, .gehen: return "Draußen · Laufband"
        case .rad: return "Draußen · Indoor"
        case .schwimmen: return "Becken"
        case .hiit: return "Intervalle"
        case .yoga: return "Timer"
        case .sonst: return "Zeit + Puls"
        case .kraft: return "Übungen & Sätze"
        }
    }

    var goalKinds: [CardioGoal.Kind] {
        switch self {
        case .laufen: return [.open, .distance, .time, .pace, .zone, .intervals]
        case .rad: return [.open, .distance, .time, .zone]
        case .gehen: return [.open, .distance, .time]
        case .schwimmen: return [.open, .laps, .time]
        case .hiit: return [.intervals]
        case .yoga, .sonst: return [.open, .time]
        case .kraft: return []
        }
    }

    /// Arten mit Distanz (GPS bzw. Schrittzähler).
    var measuresDistance: Bool { [.laufen, .rad, .gehen].contains(self) }
    /// Pace (min/km) statt km/h.
    var usesPace: Bool { self == .laufen || self == .gehen }
    /// Länge eines Splits: Rad 5 km, sonst 1 km.
    var splitMeters: Double { self == .rad ? 5000 : 1000 }
    /// Kalorien anzeigen (laut Tabelle 5.1 nicht bei Mobility und Schwimmen).
    var showsCalories: Bool { ![.yoga, .schwimmen].contains(self) }
}

extension CardioPrefs {
    /// "Ziel 5,0 km", "Ziel 30 Min.", "8 × 40 s / 20 s", "Offen".
    var goalText: String {
        switch goal.kind {
        case .open: return "Offen"
        case .distance: return "Ziel \(TrainingMath.decimal(goal.distanceKm, 1)) km"
        case .time: return "Ziel \(goal.minutes) Min."
        case .pace: return "Ziel \(TrainingMath.pace(Double(goal.paceSeconds))) /km"
        case .zone: return "Ziel Zone \(goal.zone)"
        case .intervals: return "\(goal.rounds) × \(goal.workSeconds) s / \(goal.restSeconds) s"
        case .laps: return "Ziel \(goal.laps) Bahnen"
        }
    }

    /// "LAUFEN · DRAUSSEN".
    func headline(_ type: WorkoutType) -> String {
        type.cardioModes.count > 1 || mode == .pool ? "\(type.label) · \(mode.label)" : type.label
    }
}
