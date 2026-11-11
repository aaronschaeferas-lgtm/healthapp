import Foundation
import EventKit
import CoreLocation
import UIKit

// Kontext für den Planer: Termine aus dem iPhone-Kalender (EventKit – enthält auch dort eingebundene
// Google-/Exchange-Kalender) und das Wetter für heute/morgen (Open-Meteo, kostenlos, ohne Schlüssel,
// anhand des ungefähren Standorts).

// MARK: - Kalender

struct PlannerEvent: Identifiable, Equatable {
    enum Kind: Equatable { case training, meeting, travel, other }

    let id: String
    let title: String
    let start: Date
    let end: Date
    let location: String?
    let isAllDay: Bool
    let kind: Kind
    /// Nachtgold (Phase 6): Link und Notiz (Beitreten, E24), Kennung im Kalender, ob er sich ändern lässt
    /// (beschreibbarer Kalender, keine fremde Einladung, E4), Wiederholung und Koordinaten des Orts (Wege, E5).
    var url: URL? = nil
    var notes: String? = nil
    var calendarItemID: String? = nil
    var canEdit = false
    var isRecurring = false
    var latitude: Double? = nil
    var longitude: Double? = nil
    /// Teilnehmende (Namen) und Erinnerung in Minuten vor Beginn.
    var attendees: [String] = []
    var alarmMinutes: Int? = nil

    /// Trainingsart (für Icon/Farbe), nur bei `.training` sinnvoll.
    var workoutType: WorkoutType { EventClassifier.workoutType(for: title) }
}

@MainActor
final class CalendarService: ObservableObject {
    enum Access { case unknown, granted, denied }

    @Published private(set) var access: Access = .unknown
    @Published private(set) var today: [PlannerEvent] = []
    @Published private(set) var tomorrow: [PlannerEvent] = []

    private let store = EKEventStore()
    private var lastTrainingNames: [String] = []

    init() {
        access = Self.currentAccess()
    }

    // MARK: Nachtgold · Termine lesen und ändern (Tag, Kalender)

    /// Felder eines Termins zum Anlegen, Ändern und Wiederherstellen (Rückgängig).
    struct EventDraft: Equatable {
        var title: String
        var start: Date
        var end: Date
        var isAllDay = false
        var location: String?
        var notes: String?
        var alarmMinutes: Int?
        var calendarID: String?
    }

    /// Termine eines Zeitraums (Kalender-Seite).
    func events(from start: Date, to end: Date) -> [PlannerEvent] {
        guard Self.currentAccess() == .granted else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate)
            .filter { $0.status != .canceled && !($0.notes ?? "").hasPrefix(Self.focusMarker) }
            .map { Self.makeEvent($0, trainingNames: lastTrainingNames) }
            .sorted { $0.start < $1.start }
    }

    /// Das Vorkommen im Kalender (bei Wiederholungen das am selben Beginn).
    private func ekEvent(_ event: PlannerEvent) -> EKEvent? {
        guard let id = event.calendarItemID else { return nil }
        let window = store.predicateForEvents(withStart: event.start.addingTimeInterval(-60), end: event.end.addingTimeInterval(60), calendars: nil)
        if let match = store.events(matching: window).first(where: { $0.eventIdentifier == id && abs($0.startDate.timeIntervalSince(event.start)) < 60 }) {
            return match
        }
        return store.event(withIdentifier: id)
    }

    private func apply(_ draft: EventDraft, to target: EKEvent) {
        target.title = draft.title
        target.isAllDay = draft.isAllDay
        target.startDate = draft.start
        target.endDate = max(draft.end, draft.start.addingTimeInterval(15 * 60))
        target.location = draft.location
        target.notes = draft.notes
        target.alarms = draft.alarmMinutes.map { [EKAlarm(relativeOffset: -Double($0) * 60)] }
    }

    /// Neuer Termin (Standardkalender bzw. der des Entwurfs).
    @discardableResult
    func create(_ draft: EventDraft) async -> Bool {
        if access != .granted {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        }
        guard access == .granted else { return false }
        let event = EKEvent(eventStore: store)
        event.calendar = draft.calendarID.flatMap { store.calendar(withIdentifier: $0) } ?? store.defaultCalendarForNewEvents
        guard event.calendar != nil else { return false }
        apply(draft, to: event)
        let saved = (try? store.save(event, span: .thisEvent)) != nil
        if saved { await refresh(trainingNames: lastTrainingNames) }
        return saved
    }

    /// Termin ändern (`allFuture` = auch alle folgenden einer Wiederholung).
    @discardableResult
    func update(_ event: PlannerEvent, with draft: EventDraft, allFuture: Bool = false) async -> Bool {
        guard event.canEdit, let target = ekEvent(event) else { return false }
        apply(draft, to: target)
        let saved = (try? store.save(target, span: allFuture ? .futureEvents : .thisEvent)) != nil
        if saved { await refresh(trainingNames: lastTrainingNames) }
        return saved
    }

    /// Nur Zeit verschieben (Planer); die Dauer bleibt, wenn `end` fehlt.
    @discardableResult
    func move(_ event: PlannerEvent, start: Date, end: Date, allFuture: Bool = false) async -> Bool {
        guard event.canEdit, let target = ekEvent(event) else { return false }
        target.startDate = start
        target.endDate = max(end, start.addingTimeInterval(15 * 60))
        let saved = (try? store.save(target, span: allFuture ? .futureEvents : .thisEvent)) != nil
        if saved { await refresh(trainingNames: lastTrainingNames) }
        return saved
    }

    /// Erinnerung setzen (`nil` = keine).
    func setAlarm(_ event: PlannerEvent, minutes: Int?) async {
        guard event.canEdit, let target = ekEvent(event) else { return }
        target.alarms = minutes.map { [EKAlarm(relativeOffset: -Double($0) * 60)] }
        _ = try? store.save(target, span: .thisEvent)
        await refresh(trainingNames: lastTrainingNames)
    }

    /// Termin löschen; liefert die Felder zum Wiederherstellen.
    func delete(_ event: PlannerEvent, allFuture: Bool = false) async -> EventDraft? {
        guard event.canEdit, let target = ekEvent(event) else { return nil }
        let snapshot = EventDraft(
            title: target.title ?? event.title, start: target.startDate, end: target.endDate, isAllDay: target.isAllDay,
            location: target.location, notes: target.notes,
            alarmMinutes: target.alarms?.first.map { Int((-$0.relativeOffset / 60).rounded()) },
            calendarID: target.calendar?.calendarIdentifier
        )
        guard (try? store.remove(target, span: allFuture ? .futureEvents : .thisEvent)) != nil else { return nil }
        await refresh(trainingNames: lastTrainingNames)
        return snapshot
    }

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return .granted
        case .notDetermined: return .unknown
        default: return .denied
        }
    }

    /// Lädt nur, wenn der Zugriff schon erteilt ist – ohne nachzufragen (Morgen-Tour beim App-Start).
    func refreshIfAuthorized(trainingNames: [String] = []) async {
        guard Self.currentAccess() == .granted else { return }
        await refresh(trainingNames: trainingNames)
    }

    /// Fragt beim ersten Mal nach dem Kalenderzugriff und lädt heute + morgen.
    func refresh(trainingNames: [String] = []) async {
        lastTrainingNames = trainingNames
        if access == .unknown {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        } else {
            access = Self.currentAccess()
        }
        guard access == .granted else { return }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        guard let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: start),
              let end = calendar.date(byAdding: .day, value: 2, to: start) else { return }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        // Teil 22: selbst eingetragene Fokuszeiten stehen schon als Blöcke im Planer.
        let events = store.events(matching: predicate)
            .filter { $0.status != .canceled && !($0.notes ?? "").hasPrefix(Self.focusMarker) }
            .map { Self.makeEvent($0, trainingNames: trainingNames) }
            .sorted { $0.start < $1.start }
        today = events.filter { $0.start < tomorrowStart && $0.end > start }
        tomorrow = events.filter { $0.start >= tomorrowStart || ($0.isAllDay && $0.end > tomorrowStart) }
    }

    // MARK: Fokuszeiten (Teil 22)

    /// Kennzeichnung der von "Tag planen" eingetragenen Fokuszeiten (Notiz).
    static let focusMarker = "Fokuszeit von AyriAI"

    /// Trägt die angenommenen Fokuszeiten des Tages in den Standardkalender ein (vorher eingetragene des
    /// Tages werden ersetzt). Nur mit Einstellung "Fokuszeiten in den Kalender eintragen".
    func writeFocusBlocks(_ blocks: [DayBlock], day: Date) async {
        if access != .granted {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        }
        guard access == .granted, let target = store.defaultCalendarForNewEvents else { return }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return }
        let existing = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { ($0.notes ?? "").hasPrefix(Self.focusMarker) }
        for event in existing { try? store.remove(event, span: .thisEvent, commit: false) }
        for block in blocks {
            let event = EKEvent(eventStore: store)
            event.calendar = target
            event.title = block.title
            event.startDate = block.start
            event.endDate = block.end
            event.notes = Self.focusMarker
            try? store.save(event, span: .thisEvent, commit: false)
        }
        try? store.commit()
    }

    /// Teil 22 · "Kopf leeren": Termin im Standardkalender anlegen (fragt beim ersten Mal nach dem Zugriff).
    /// `false` ohne Zugriff – dann wird daraus eine Aufgabe.
    func addEvent(title: String, start: Date, minutes: Int = 60) async -> Bool {
        if access != .granted {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        }
        guard access == .granted, let target = store.defaultCalendarForNewEvents else { return false }
        let event = EKEvent(eventStore: store)
        event.calendar = target
        event.title = title
        event.startDate = start
        event.endDate = start.addingTimeInterval(Double(max(15, minutes)) * 60)
        return (try? store.save(event, span: .thisEvent)) != nil
    }

    // MARK: Wochenplanung (Teil 10)

    /// Kennzeichnung der von AyriAI eingetragenen Termine (Notiz) – zählen beim Neuplanen nicht als belegt.
    static let planMarker = "Geplant von AyriAI"

    /// Belegte Zeiten Mo–So der Woche ab `weekStart`. Fragt beim ersten Mal nach dem Zugriff; `nil`, wenn
    /// kein Zugriff besteht.
    func busyDays(weekStart: Date, requestAccess: Bool = true) async -> [BusyDay]? {
        if access == .unknown, requestAccess {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        } else {
            access = Self.currentAccess()
        }
        guard access == .granted else { return nil }
        let calendar = Calendar.current
        return (0..<7).compactMap { offset -> BusyDay? in
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: weekStart)),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
            let events = store.events(matching: store.predicateForEvents(withStart: dayStart, end: dayEnd, calendars: nil))
                .filter { $0.status != .canceled && !($0.notes ?? "").hasPrefix(Self.planMarker) }
            var day = BusyDay(date: dayStart, slots: [])
            for event in events {
                let title = event.title ?? "Termin"
                if event.isAllDay {
                    day.allDayTitles.append(title)
                    continue
                }
                let start = max(0, Int(event.startDate.timeIntervalSince(dayStart) / 60))
                let end = min(24 * 60, Int(event.endDate.timeIntervalSince(dayStart) / 60))
                guard end > start else { continue }
                day.slots.append(BusySlot(start: start, end: end, title: title))
            }
            day.slots.sort { $0.start < $1.start }
            return day
        }
    }

    /// Trägt die Einheiten (und Spaziergänge) des Plans in den Standardkalender ein und gibt den Plan mit
    /// den Termin-IDs zurück. Vorher eingetragene Termine desselben Plans werden ersetzt.
    func writePlan(_ plan: WeekPlan) async -> WeekPlan {
        if access != .granted {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            access = granted ? .granted : .denied
        }
        guard access == .granted, let target = store.defaultCalendarForNewEvents else { return plan }
        var result = removePlanEvents(plan)
        for index in result.sessions.indices where result.sessions[index].status != .moved {
            let session = result.sessions[index]
            let event = EKEvent(eventStore: store)
            event.calendar = target
            event.title = "\(session.template) · Training"
            event.startDate = session.start
            event.endDate = session.end
            event.notes = "\(Self.planMarker) · Vorlage \(session.template) · \(session.durationMin) Min.\n\(session.reason)"
            if (try? store.save(event, span: .thisEvent)) != nil {
                result.sessions[index].calendarEventID = event.eventIdentifier
            }
        }
        for index in result.extras.indices {
            let extra = result.extras[index]
            let event = EKEvent(eventStore: store)
            event.calendar = target
            event.title = extra.title
            event.startDate = extra.start
            event.endDate = extra.start.addingTimeInterval(Double(extra.durationMin) * 60)
            event.notes = "\(Self.planMarker) · für dein Schritte-Ziel"
            if (try? store.save(event, span: .thisEvent)) != nil {
                result.extras[index].calendarEventID = event.eventIdentifier
            }
        }
        return result
    }

    /// Entfernt die zuvor eingetragenen Termine eines Plans.
    func removePlanEvents(_ plan: WeekPlan) -> WeekPlan {
        var result = plan
        guard access == .granted else { return result }
        for index in result.sessions.indices {
            if let id = result.sessions[index].calendarEventID, let event = store.event(withIdentifier: id) {
                try? store.remove(event, span: .thisEvent)
            }
            result.sessions[index].calendarEventID = nil
        }
        for index in result.extras.indices {
            if let id = result.extras[index].calendarEventID, let event = store.event(withIdentifier: id) {
                try? store.remove(event, span: .thisEvent)
            }
            result.extras[index].calendarEventID = nil
        }
        return result
    }

    private static func makeEvent(_ event: EKEvent, trainingNames: [String]) -> PlannerEvent {
        let title = event.title ?? "Termin"
        let location = event.location?.trimmed
        var invitedByOthers = false
        if event.hasAttendees, let organizer = event.organizer, !organizer.isCurrentUser { invitedByOthers = true }
        let coordinate = event.structuredLocation?.geoLocation?.coordinate
        return PlannerEvent(
            id: (event.eventIdentifier ?? UUID().uuidString) + "\(event.startDate.timeIntervalSince1970)",
            title: title,
            start: event.startDate,
            end: event.endDate,
            location: (location?.isEmpty ?? true) ? nil : location,
            isAllDay: event.isAllDay,
            kind: EventClassifier.classify(title: title, location: location, trainingNames: trainingNames),
            url: event.url,
            notes: event.notes,
            calendarItemID: event.eventIdentifier,
            canEdit: event.calendar?.allowsContentModifications == true && !invitedByOthers,
            isRecurring: event.hasRecurrenceRules,
            latitude: coordinate?.latitude,
            longitude: coordinate?.longitude,
            attendees: (event.attendees ?? []).compactMap { $0.name },
            alarmMinutes: event.alarms?.first.map { Int((-$0.relativeOffset / 60).rounded()) }
        )
    }

}

/// Ordnet Kalendertermine ein: Training (Schlüsselwörter oder Name einer Trainingsvorlage), Reise,
/// Termin außer Haus (Ort hinterlegt) oder Sonstiges.
enum EventClassifier {
    static let trainingWords: Set<String> = [
        "training", "gym", "fitness", "fitnessstudio", "workout", "push", "pull", "beine", "legday", "laufen", "lauf",
        "run", "running", "joggen", "yoga", "schwimmen", "radfahren", "rad", "spinning", "crossfit", "sport",
        "krafttraining", "hiit", "mobility", "pilates", "boxen", "klettern", "bouldern", "oberkörper", "ganzkörper",
    ]
    static let travelWords: Set<String> = ["reise", "flug", "urlaub", "hotel", "zug", "flight", "trip", "abflug"]

    static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    static func classify(title: String, location: String?, trainingNames: [String]) -> PlannerEvent.Kind {
        let titleWords = words(title)
        let lowered = title.lowercased()
        let templateHit = trainingNames.contains { name in
            let trimmedName = name.trimmed.lowercased()
            return !trimmedName.isEmpty && lowered.contains(trimmedName)
        }
        if templateHit || titleWords.contains(where: { trainingWords.contains($0) }) || lowered.contains("training") {
            return .training
        }
        if titleWords.contains(where: { travelWords.contains($0) }) { return .travel }
        if let location, !location.isEmpty { return .meeting }
        return .other
    }

    static func workoutType(for title: String) -> WorkoutType {
        let titleWords = Set(words(title))
        if !titleWords.isDisjoint(with: ["laufen", "lauf", "run", "running", "joggen"]) { return .laufen }
        if !titleWords.isDisjoint(with: ["rad", "radfahren", "spinning"]) { return .rad }
        if titleWords.contains("schwimmen") { return .schwimmen }
        if !titleWords.isDisjoint(with: ["yoga", "mobility", "pilates"]) { return .yoga }
        if titleWords.contains("hiit") { return .hiit }
        return .kraft
    }
}

// MARK: - Wetter

struct DayWeather: Equatable {
    /// Aktuelle Temperatur (heute) bzw. Tageshöchstwert (morgen), °C.
    let temperature: Int
    /// Erste Stunde mit ≥ 50 % Regenwahrscheinlichkeit (06–22 Uhr, heute ab jetzt).
    let rainFrom: Date?
    let summary: String

    /// Systemsymbol passend zur Lage.
    var symbol: String {
        if rainFrom != nil { return "cloud.rain" }
        switch summary {
        case "sonnig": return "sun.max"
        case "heiter": return "cloud.sun"
        case "Schnee": return "cloud.snow"
        case "Gewitter": return "cloud.bolt"
        case "neblig": return "cloud.fog"
        default: return "cloud"
        }
    }
}

@MainActor
final class WeatherService: NSObject, ObservableObject {
    @Published private(set) var today: DayWeather?
    @Published private(set) var tomorrow: DayWeather?

    private let manager = CLLocationManager()
    private var lastFetch: Date?
    private var pendingLocation: CheckedContinuation<CLLocation?, Never>?

    private static let latitudeKey = "hm.weather.lat"
    private static let longitudeKey = "hm.weather.lon"

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// Wie `refresh`, fragt aber nicht nach der Standortfreigabe (Morgen-Tour beim App-Start).
    func refreshIfAuthorized() async {
        guard manager.authorizationStatus != .notDetermined else { return }
        await refresh()
    }

    /// Höchstens alle 30 Minuten neu laden.
    func refresh(force: Bool = false) async {
        if !force, let lastFetch, Date().timeIntervalSince(lastFetch) < 30 * 60, today != nil { return }
        guard let location = await currentLocation() else { return }
        lastFetch = Date()
        await load(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    private func currentLocation() async -> CLLocation? {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
            // Kurz auf die Antwort warten; die Delegate-Methode fordert danach einen Standort an.
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        case .denied, .restricted:
            return storedLocation()
        default:
            break
        }
        guard manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else {
            return storedLocation()
        }
        if let cached = manager.location, Date().timeIntervalSince(cached.timestamp) < 6 * 3600 {
            store(cached)
            return cached
        }
        let location: CLLocation? = await withCheckedContinuation { continuation in
            pendingLocation?.resume(returning: nil)
            pendingLocation = continuation
            manager.requestLocation()
        }
        if let location { store(location) }
        return location ?? storedLocation()
    }

    private func store(_ location: CLLocation) {
        UserDefaults.standard.set(location.coordinate.latitude, forKey: Self.latitudeKey)
        UserDefaults.standard.set(location.coordinate.longitude, forKey: Self.longitudeKey)
    }

    private func storedLocation() -> CLLocation? {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Self.latitudeKey) != nil else { return nil }
        return CLLocation(latitude: defaults.double(forKey: Self.latitudeKey), longitude: defaults.double(forKey: Self.longitudeKey))
    }

    fileprivate func deliver(_ location: CLLocation?) {
        pendingLocation?.resume(returning: location)
        pendingLocation = nil
    }

    // MARK: Open-Meteo

    private struct Response: Decodable {
        struct Current: Decodable { let temperature_2m: Double? }
        struct Hourly: Decodable {
            let time: [String]
            let precipitation_probability: [Int?]?
        }
        struct Daily: Decodable {
            let weather_code: [Int?]?
            let temperature_2m_max: [Double?]?
        }
        let utc_offset_seconds: Int?
        let current: Current?
        let hourly: Hourly?
        let daily: Daily?
    }

    private func load(latitude: Double, longitude: Double) async {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.3f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.3f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m"),
            URLQueryItem(name: "hourly", value: "precipitation_probability"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "2"),
        ]
        guard let url = components.url,
              let result = try? await URLSession.shared.data(from: url),
              let response = try? JSONDecoder().decode(Response.self, from: result.0) else { return }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: response.utc_offset_seconds ?? TimeZone.current.secondsFromGMT())

        let times = response.hourly?.time.compactMap { formatter.date(from: $0) } ?? []
        let probabilities = response.hourly?.precipitation_probability ?? []
        let calendar = Calendar.current
        let now = Date()

        func rainStart(on day: Date, from earliest: Date) -> Date? {
            for (index, time) in times.enumerated() where index < probabilities.count {
                guard calendar.isDate(time, inSameDayAs: day), time >= earliest else { continue }
                let hour = calendar.component(.hour, from: time)
                guard hour >= 6, hour <= 22 else { continue }
                if (probabilities[index] ?? 0) >= 50 { return time }
            }
            return nil
        }

        let codes = response.daily?.weather_code ?? []
        let maxima = response.daily?.temperature_2m_max ?? []
        let tomorrowDate = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        let currentHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now

        let todayTemp = response.current?.temperature_2m ?? (maxima.first ?? nil) ?? 0
        today = DayWeather(
            temperature: Int(todayTemp.rounded()),
            rainFrom: rainStart(on: now, from: currentHour.addingTimeInterval(-3600)),
            summary: Self.summary(for: codes.first ?? nil)
        )
        let tomorrowMax = maxima.count > 1 ? (maxima[1] ?? 0) : 0
        tomorrow = DayWeather(
            temperature: Int(tomorrowMax.rounded()),
            rainFrom: rainStart(on: tomorrowDate, from: calendar.startOfDay(for: tomorrowDate)),
            summary: Self.summary(for: codes.count > 1 ? codes[1] : nil)
        )
    }

    private static func summary(for code: Int?) -> String {
        switch code ?? -1 {
        case 0: return "sonnig"
        case 1, 2: return "heiter"
        case 3: return "bewölkt"
        case 45, 48: return "neblig"
        case 51...57: return "Niesel"
        case 61...67: return "Regen"
        case 71...77, 85, 86: return "Schnee"
        case 80...82: return "Schauer"
        case 95...99: return "Gewitter"
        default: return "wechselhaft"
        }
    }
}

extension WeatherService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        Task { @MainActor in self.deliver(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.deliver(nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}
}

// MARK: - Akku

enum DeviceBattery {
    /// Akkustand des iPhones in Prozent (für "Handy" im Los-Check), `nil` wenn unbekannt.
    @MainActor
    static var percent: Int? {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        return level < 0 ? nil : Int((level * 100).rounded())
    }
}
