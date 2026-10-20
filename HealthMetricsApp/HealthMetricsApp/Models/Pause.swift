import Foundation
import SwiftUI

// Teil 19 · Pausenmodus: Wochenende (wiederkehrend), Urlaub, Krank, Eigene. Ziele, Erinnerungen und
// Vorschläge pausieren, gemessen wird weiter. Alle Module fragen nur über `PauseCenter.pauseAt(_:)` ab.

enum PauseType: String, Codable, CaseIterable, Identifiable {
    case weekend, vacation, sick, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekend: return "Wochenende"
        case .vacation: return "Urlaub"
        case .sick: return "Krank"
        case .custom: return "Eigene"
        }
    }

    var subtitle: String {
        switch self {
        case .weekend: return "jede Woche"
        case .vacation: return "Zeitraum"
        case .sick: return "bis du fit bist"
        case .custom: return "frei wählbar"
        }
    }

    var icon: String {
        switch self {
        case .weekend: return "sofa"
        case .vacation: return "suitcase"
        case .sick: return "thermometer.medium"
        case .custom: return "pause"
        }
    }

    var color: Color {
        switch self {
        case .weekend: return VelaColor.accentRecovery
        case .vacation: return VelaColor.mood
        case .sick: return VelaColor.stateLowText
        case .custom: return VelaColor.accentStrain
        }
    }

    /// Urlaub/Krank haben Vorrang (Wochenende liegt darunter).
    var priority: Int {
        switch self {
        case .sick: return 3
        case .vacation: return 2
        case .custom: return 1
        case .weekend: return 0
        }
    }
}

/// Was eine Pause pausiert. Die Bedeutung hängt von der Art ab (siehe `PauseCenter`-Hilfen).
struct PauseEffects: Codable, Equatable {
    /// Wochenziel/Wochenplan ausgesetzt (Krank: geplante Einheiten gestrichen).
    var trainingGoal = false
    /// Kalorienziel: Wochenende → Wochenschnitt, Urlaub → nur protokollieren, Krank → Erhaltung + Protein.
    var calorieGoal = false
    /// Tage zählen nicht für den lernenden Verbrauch.
    var adaptiveTdee = false
    /// Erinnerungen gedämpft: Wochenende → Los-Check aus, Urlaub → nur Abendroutine, Krank → keine.
    var reminders = false
    /// Eigene Schlafzeiten: Wochenende → eigene Weckzeit, Krank → Bettzeit −30 Min.
    var sleepTimes = false
    /// Trainingserkennung: Urlaub → still (nur Karte), Krank → aus.
    var detection = false
    /// Morgen-Tour: Urlaub → kurz ohne Fragen, Krank → Krank-Karte statt Tour.
    var tour = false
    /// Trends/AyriAge markieren, Mittelwerte ohne diese Tage.
    var trends = false

    /// Standards je Art (Briefing, Abschnitt 2) – die einzige Stelle dafür.
    static func defaults(for type: PauseType) -> PauseEffects {
        switch type {
        case .weekend:
            return PauseEffects(trainingGoal: false, calorieGoal: true, adaptiveTdee: false, reminders: true,
                                sleepTimes: true, detection: false, tour: false, trends: false)
        case .vacation:
            return PauseEffects(trainingGoal: true, calorieGoal: true, adaptiveTdee: true, reminders: true,
                                sleepTimes: false, detection: false, tour: true, trends: true)
        case .sick:
            return PauseEffects(trainingGoal: true, calorieGoal: true, adaptiveTdee: true, reminders: true,
                                sleepTimes: true, detection: true, tour: true, trends: true)
        case .custom:
            return PauseEffects()
        }
    }
}

/// Wiederkehrender Wochenend-Modus.
struct WeekendSchedule: Codable, Equatable {
    var enabled = false
    /// Kalender-Wochentage (1 = So … 7 = Sa), Standard Sa + So.
    var days: [Int] = [7, 1]
    /// Beginn am Vorabend des ersten Tages, Ende am letzten Tag (Minuten seit Mitternacht).
    var startMinutes = 18 * 60
    var endMinutes = 20 * 60
    var wakeMinutes = 8 * 60 + 30
    var effects = PauseEffects.defaults(for: .weekend)
    /// "Beenden" auf dem Band: dieser Block ist bis zu diesem Zeitpunkt übersprungen.
    var skippedUntil: Date?

    private static func next(_ weekday: Int) -> Int { weekday % 7 + 1 }
    private static func previous(_ weekday: Int) -> Int { (weekday + 5) % 7 + 1 }

    /// Läuft das Wochenende zu diesem Zeitpunkt?
    func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        guard enabled, !days.isEmpty else { return false }
        if let skippedUntil, date < skippedUntil { return false }
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = components.weekday else { return false }
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let set = Set(days)
        if set.contains(weekday) {
            // Letzter Tag eines Blocks endet um `endMinutes`.
            if !set.contains(Self.next(weekday)), minute >= endMinutes { return false }
            return true
        }
        // Vorabend des ersten Tages ab `startMinutes`.
        return set.contains(Self.next(weekday)) && minute >= startMinutes
    }

    /// Beginn des laufenden bzw. nächsten Blocks und dessen Ende (für Band und Texte).
    func window(around date: Date, calendar: Calendar = .current) -> (start: Date, end: Date)? {
        guard enabled, !days.isEmpty else { return nil }
        let set = Set(days)
        let today = calendar.startOfDay(for: date)
        for offset in -7...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            // Erster Tag eines Blocks.
            guard set.contains(weekday), !set.contains(Self.previous(weekday)) else { continue }
            var length = 1
            var current = weekday
            while set.contains(Self.next(current)), length < 7 {
                current = Self.next(current)
                length += 1
            }
            let start = day.addingTimeInterval(Double(startMinutes - 1440) * 60)
            guard let lastDay = calendar.date(byAdding: .day, value: length - 1, to: day) else { continue }
            let end = lastDay.addingTimeInterval(Double(endMinutes) * 60)
            if end > date { return (start, end) }
        }
        return nil
    }

    /// Kurznamen je Kalender-Wochentag (1 = So).
    static let dayNames = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

    /// Tage in Wochenreihenfolge (Mo zuerst).
    private var orderedDays: [Int] { days.sorted { (($0 + 5) % 7) < (($1 + 5) % 7) } }

    /// Vorabend des ersten Tages ("Fr") und letzter Tag ("So").
    var startDayName: String { orderedDays.first.map { Self.dayNames[Self.previous($0) - 1] } ?? "–" }
    var endDayName: String { orderedDays.last.map { Self.dayNames[$0 - 1] } ?? "–" }

    var summary: String {
        guard !days.isEmpty else { return "" }
        return "\(startDayName) \(WeekPlan.timeText(startMinutes)) – \(endDayName) \(WeekPlan.timeText(endMinutes))"
    }
}

/// Eine Pause mit Zeitraum (Urlaub, Krank, Eigene).
struct Pause: Codable, Identifiable, Equatable {
    var id = UUID()
    var type: PauseType
    var name: String?
    var start: Date
    /// Ende (exklusiv); `nil` = offen (Krank bis "Wieder fit").
    var end: Date?
    var effects: PauseEffects
    /// "Willkommen zurück" schon gezeigt.
    var welcomeShown: Bool?

    func contains(_ date: Date) -> Bool {
        date >= start && (end.map { date < $0 } ?? true)
    }

    var title: String {
        if type == .custom, let name, !name.isEmpty { return name }
        return type.title
    }
}

/// Aktive Pause zu einem Zeitpunkt.
struct ActivePause: Equatable {
    var type: PauseType
    var title: String
    var effects: PauseEffects
    var start: Date
    var end: Date?
    var pauseID: UUID?
    /// Eigene Weckzeit (Wochenende).
    var wakeMinutes: Int?

    /// Tag x (ab 1) …
    func day(at date: Date, calendar: Calendar = .current) -> Int {
        (calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0) + 1
    }

    /// … von y (nur mit Ende).
    var dayCount: Int? {
        guard let end else { return nil }
        let calendar = Calendar.current
        let last = end.addingTimeInterval(-1)
        return (calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: last)).day ?? 0) + 1
    }
}

/// Gespeicherter Stand (UserDefaults, `hm.pauses`).
struct PauseSnapshot: Codable, Equatable {
    var pauses: [Pause] = []
    var weekend = WeekendSchedule()
}

/// Lesender Zugriff von überall (auch außerhalb des Main-Threads, z. B. Schlafplan und Planer-Phasen).
enum PauseCenter {
    static let storageKey = "hm.pauses"

    private static let lock = NSLock()
    private nonisolated(unsafe) static var snapshot: PauseSnapshot = {
        UserDefaults.standard.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode(PauseSnapshot.self, from: $0) } ?? PauseSnapshot()
    }()

    static var current: PauseSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    static func update(_ new: PauseSnapshot) {
        lock.lock()
        snapshot = new
        lock.unlock()
    }

    /// Aktive Pause zum Zeitpunkt oder `nil`. Urlaub/Krank/Eigene haben Vorrang vor dem Wochenende.
    static func pauseAt(_ date: Date = Date()) -> ActivePause? {
        let state = current
        if let pause = state.pauses.filter({ $0.contains(date) }).max(by: { $0.type.priority < $1.type.priority }) {
            return ActivePause(type: pause.type, title: pause.title, effects: pause.effects,
                               start: pause.start, end: pause.end, pauseID: pause.id, wakeMinutes: nil)
        }
        if state.weekend.isActive(at: date), let window = state.weekend.window(around: date) {
            return ActivePause(type: .weekend, title: PauseType.weekend.title, effects: state.weekend.effects,
                               start: window.start, end: window.end, pauseID: nil,
                               wakeMinutes: state.weekend.effects.sleepTimes ? state.weekend.wakeMinutes : nil)
        }
        return nil
    }

    /// Pause, die den Tag (Mittag) betrifft.
    static func pause(onDay day: Date) -> ActivePause? {
        pauseAt(Calendar.current.startOfDay(for: day).addingTimeInterval(12 * 3600))
    }

    static func pause(onDayKey key: String) -> ActivePause? {
        CheckInDay.date(key).flatMap { pause(onDay: $0) }
    }

    // MARK: Wirkungen

    /// Wochenziel unter Pausen: anteilig weniger, bei voller Pausenwoche `nil` (ausgesetzt).
    static func weeklyGoal(base: Int, weekContaining date: Date = Date()) -> Int? {
        let calendar = DateHelpers.mondayFirstCalendar
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return base }
        let paused = (0..<7).filter { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return false }
            return pause(onDay: day)?.effects.trainingGoal == true
        }.count
        guard paused > 0 else { return base }
        guard paused < 7 else { return nil }
        return max(1, Int((Double(base) * Double(7 - paused) / 7).rounded()))
    }

    /// Trainingsziel gerade ausgesetzt?
    static var trainingGoalPausedNow: Bool { pauseAt()?.effects.trainingGoal == true }

    /// Kalorien an diesem Tag nur protokollieren (Urlaub/Eigene mit Schalter)?
    static func caloriesLogOnly(dayKey: String) -> Bool {
        guard let pause = pause(onDayKey: dayKey), pause.effects.calorieGoal else { return false }
        return pause.type == .vacation || pause.type == .custom
    }

    /// Tag zählt nicht für den lernenden Verbrauch.
    static func excludedFromAdaptive(day: Date) -> Bool {
        pause(onDay: day)?.effects.adaptiveTdee == true
    }

    /// Trainingserkennung in der Pause: Urlaub/Eigene still (nur Karte), Krank aus.
    enum DetectionMode { case normal, quiet, off }

    static func detectionMode(at date: Date = Date()) -> DetectionMode {
        guard let pause = pauseAt(date), pause.effects.detection else { return .normal }
        return pause.type == .sick ? .off : .quiet
    }

    /// Erinnerung zu diesem Zeitpunkt unterdrücken? `kind`: departure (Los-Check), evening (Abendroutine,
    /// Rückblick, Runterfahren), training (Einheiten, Wochenplanung).
    enum ReminderKind { case departure, evening, training }

    static func suppresses(_ kind: ReminderKind, at date: Date) -> Bool {
        guard let pause = pauseAt(date), pause.effects.reminders else { return false }
        switch pause.type {
        case .weekend: return kind == .departure
        case .vacation, .custom: return kind != .evening
        case .sick: return true
        }
    }
}

// MARK: - Store

/// Beobachtbarer Zugriff für Views und Einstellungen. Speichert unter `hm.pauses` und reicht den Stand an
/// `PauseCenter` weiter; `revision` steigt bei jeder Änderung (Erinnerungen, Schlafplan neu planen).
@MainActor
final class PauseStore: ObservableObject {
    static let shared = PauseStore()

    @Published private(set) var state: PauseSnapshot
    @Published private(set) var revision = 0

    private init() {
        state = PauseCenter.current
    }

    var pauses: [Pause] { state.pauses }
    var weekend: WeekendSchedule { state.weekend }

    /// Nächste geplante Pause (beginnt in der Zukunft).
    func upcoming(after date: Date = Date()) -> Pause? {
        state.pauses.filter { $0.start > date }.min { $0.start < $1.start }
    }

    func pause(_ id: UUID) -> Pause? { state.pauses.first { $0.id == id } }

    /// Neue Pause anlegen bzw. bestehende ersetzen. Es läuft immer nur eine: überlappende werden gekürzt
    /// (begannen vorher) oder entfernt (begännen danach).
    func save(_ pause: Pause) {
        var pauses = state.pauses.filter { $0.id != pause.id }
        pauses = pauses.compactMap { other -> Pause? in
            var other = other
            let overlaps = (other.end.map { $0 > pause.start } ?? true) && (pause.end.map { other.start < $0 } ?? true)
            guard overlaps else { return other }
            guard other.start < pause.start else { return nil }
            other.end = pause.start
            return other
        }
        pauses.append(pause)
        // Alte Pausen nach einem Jahr verwerfen (Trends reichen nicht weiter zurück).
        let cutoff = Date().addingTimeInterval(-370 * 86_400)
        pauses.removeAll { ($0.end ?? .distantFuture) < cutoff }
        pauses.sort { $0.start < $1.start }
        commit(PauseSnapshot(pauses: pauses, weekend: state.weekend))
    }

    /// Pause jetzt beenden (eine noch nicht begonnene wird gelöscht).
    func end(_ id: UUID, at date: Date = Date()) {
        guard let index = state.pauses.firstIndex(where: { $0.id == id }) else { return }
        var pauses = state.pauses
        if pauses[index].start >= date {
            pauses.remove(at: index)
        } else {
            pauses[index].end = date
        }
        commit(PauseSnapshot(pauses: pauses, weekend: state.weekend))
    }

    func saveWeekend(_ weekend: WeekendSchedule) {
        commit(PauseSnapshot(pauses: state.pauses, weekend: weekend))
    }

    /// Laufendes Wochenende nur für diese Woche beenden: die Pause "Wochenende" endet, indem der Block
    /// übersprungen wird (gemerkt bis zu dessen Ende).
    func skipWeekend(until end: Date) {
        var weekend = state.weekend
        weekend.skippedUntil = end
        saveWeekend(weekend)
    }

    private func commit(_ new: PauseSnapshot) {
        state = new
        PauseCenter.update(new)
        if let data = try? JSONEncoder().encode(new) {
            UserDefaults.standard.set(data, forKey: PauseCenter.storageKey)
        }
        revision += 1
    }
}
