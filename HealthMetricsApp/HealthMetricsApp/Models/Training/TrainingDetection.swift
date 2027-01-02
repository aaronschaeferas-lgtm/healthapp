import CoreLocation
import Foundation

// Teil 18 · Automatische Trainingserkennung: Einstellungen, "Meine Orte", gelernte Muster und erkannte
// (noch nicht übernommene) Einheiten. Alles bleibt auf dem Gerät (UserDefaults) und geht nicht an AyriAI.

struct DetectionSettings: Codable, Equatable {
    var enabled = true
    /// "Automatisch starten" statt "Nur fragen" (wirkt bei der Live-Erkennung).
    var autoStart = false
    var detectRun = true
    var detectBike = true
    var detectWalk = false
    var detectStrength = true
    var useMotion = true
    var useHeartRate = true
    var usePlaces = true
    var usePlan = true
}

/// Ein Trainingsort ("Mein Studio", "Laufstrecke Park").
struct TrainingPlace: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case studio, route, other

        var title: String {
            switch self {
            case .studio: return "Studio"
            case .route: return "Strecke"
            case .other: return "Sonstiges"
            }
        }
    }

    var id = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    /// 50–300 m.
    var radius: Double = 120
    var kind: Kind = .studio
    /// So oft hat der Ort zu einer erkannten Einheit beigetragen.
    var hits = 0

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    func contains(_ location: CLLocation) -> Bool {
        location.distance(from: CLLocation(latitude: latitude, longitude: longitude)) <= radius + location.horizontalAccuracy * 0.5
    }
}

/// Aufenthalt an einem Ort (Region-Ereignis oder Standort bei geöffneter App).
struct PlaceVisit: Codable, Equatable {
    var placeID: UUID
    var arrival: Date
    var departure: Date?
}

/// Gelerntes Muster: Art, Wochentag, Uhrzeit (± 30 Min.) und optional Ort.
struct DetectionPattern: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        /// "Kein Training" gewählt → künftig −50.
        case rejected
        /// Automatisch erkannter Arbeitsweg (3× gleiche Fahrt, nie übernommen) → −50.
        case commute
        /// "Übernehmen" → +10 je Mal (max. +20).
        case accepted
    }

    var id = UUID()
    var kind: Kind
    var type: WorkoutType
    /// 1 = Sonntag … 7 = Samstag; bei Arbeitswegen `nil` (Mo–Fr).
    var weekday: Int?
    /// Minuten seit Mitternacht (Beginn).
    var minute: Int
    /// Ende (nur Arbeitsweg, zur Anzeige).
    var endMinute: Int?
    var placeID: UUID?
    var count = 1
    var createdAt = Date()

    func matches(type: WorkoutType, start: Date, placeID: UUID?, calendar: Calendar = .current) -> Bool {
        guard type == self.type else { return false }
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: start)
        let minuteOfDay = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        if let weekday {
            guard components.weekday == weekday else { return false }
        } else if kind == .commute {
            guard let day = components.weekday, (2...6).contains(day) else { return false }
        }
        guard abs(minuteOfDay - minute) <= 30 else { return false }
        if let own = self.placeID, let placeID, own != placeID { return false }
        return true
    }

    var timeText: String {
        let start = WeekPlan.timeText(minute)
        if let endMinute { return "\(start)–\(WeekPlan.timeText(endMinute))" }
        return start
    }

    var weekdayText: String {
        guard let weekday else { return "Mo–Fr" }
        let symbols = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        return symbols[max(0, min(6, weekday - 1))]
    }
}

/// Eine erkannte, noch nicht übernommene Einheit (Karte auf der Startseite).
struct DetectedWorkout: Codable, Identifiable, Equatable {
    /// Art + Beginn auf 10 Min. gerundet – gleiche Einheit bei erneutem Prüfen.
    var id: String
    var type: WorkoutType
    var start: Date
    var end: Date
    /// Sicherheit der Erkennung (0–100).
    var score: Int
    /// Sicherheit der Art-Schätzung (0–1).
    var typeConfidence: Double
    /// Erkannte Signale ("Laufbewegung", "Puls erhöht", "Mein Studio", "Wochenplan").
    var signals: [String] = []
    var placeID: UUID?
    var placeName: String?
    var steps: Int?
    /// Distanz aus dem Schrittzähler (geschätzt).
    var distanceMeters: Double?
    /// Puls (höchstens ein Wert je 30 s).
    var heartRate: [HRPoint] = []
    var setPattern = false
    /// Vorlage aus dem Wochenplan bzw. die am längsten nicht genutzte (Kraft).
    var templateName: String?
    var detectedAt = Date()

    var durationMinutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }
    var avgHeartRate: Int? {
        heartRate.isEmpty ? nil : heartRate.reduce(0) { $0 + $1.bpm } / heartRate.count
    }
    var maxHeartRate: Int? { heartRate.map(\.bpm).max() }

    /// "Puls Ø 124, Spitzen bis 158 · Muster wie Krafttraining".
    var summary: String {
        var parts: [String] = []
        if let placeName { parts.append(placeName) }
        if let avg = avgHeartRate, let max = maxHeartRate { parts.append("Puls Ø \(avg), Spitzen bis \(max)") }
        if let distanceMeters, distanceMeters > 200, type != .kraft {
            parts.append("ca. \(PremiumFormat.fix(distanceMeters / 1000)) km")
        } else if let steps, steps > 500, type != .kraft {
            parts.append("\(PremiumFormat.num(Double(steps))) Schritte")
        }
        if setPattern { parts.append(type == .kraft ? "Muster wie Krafttraining" : "Intervall-Muster") }
        if parts.isEmpty { parts = signals }
        return parts.joined(separator: " · ")
    }
}

@MainActor
final class TrainingDetectionStore: ObservableObject {
    static let shared = TrainingDetectionStore()

    private struct Snapshot: Codable {
        var settings = DetectionSettings()
        var places: [TrainingPlace] = []
        var visits: [PlaceVisit] = []
        var patterns: [DetectionPattern] = []
        var candidates: [DetectedWorkout] = []
        var dismissed: [String] = []
        /// Erkannte Radfahrten (für das Lernen des Arbeitswegs): ID → Beginn.
        var rides: [String: Date] = [:]
    }

    @Published var settings: DetectionSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            Task { await LiveTrainingDetection.shared.syncRegions() }
        }
    }
    @Published private(set) var places: [TrainingPlace] = []
    @Published private(set) var patterns: [DetectionPattern] = []
    @Published private(set) var candidates: [DetectedWorkout] = []
    private(set) var visits: [PlaceVisit] = []
    private var dismissed: Set<String> = []
    private var rides: [String: Date] = [:]

    private static let key = "hm.trainingDetection"
    static let maxPlaces = 20

    private init() {
        let snapshot = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
        _settings = Published(initialValue: snapshot.settings)
        places = snapshot.places
        visits = snapshot.visits
        patterns = snapshot.patterns
        candidates = snapshot.candidates
        dismissed = Set(snapshot.dismissed)
        rides = snapshot.rides
    }

    // MARK: Karten

    /// Offene Karten (jünger als 48 h), neueste zuerst.
    var openCandidates: [DetectedWorkout] {
        let cutoff = Date().addingTimeInterval(-48 * 3600)
        return candidates.filter { $0.end >= cutoff }.sorted { $0.start > $1.start }
    }

    func isDismissed(_ id: String) -> Bool { dismissed.contains(id) }

    /// Ergebnis einer Prüfung: neue Einheiten ergänzen, bestehende (gleiche ID) aktualisieren.
    func merge(_ found: [DetectedWorkout]) {
        let cutoff = Date().addingTimeInterval(-48 * 3600)
        var byID = Dictionary(candidates.filter { $0.end >= cutoff }.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        for item in found where !dismissed.contains(item.id) {
            byID[item.id] = item
        }
        let updated = byID.values.sorted { $0.start > $1.start }
        if updated != candidates {
            candidates = updated
            save()
        }
    }

    /// Kandidaten entfernen, die inzwischen mit einem gespeicherten Training überlappen.
    func removeOverlapping(_ sessions: [(start: Date, end: Date)]) {
        let before = candidates.count
        candidates.removeAll { candidate in
            sessions.contains { $0.start < candidate.end && $0.end > candidate.start }
        }
        if candidates.count != before { save() }
    }

    /// "Übernehmen": Karte weg, Muster +10 (max. +20), Ort zählt mit.
    func accept(_ candidate: DetectedWorkout, as type: WorkoutType) {
        remove(candidate.id)
        if let placeID = candidate.placeID, let index = places.firstIndex(where: { $0.id == placeID }) {
            places[index].hits += 1
        }
        if let index = patterns.firstIndex(where: { $0.kind == .accepted && $0.matches(type: type, start: candidate.start, placeID: candidate.placeID) }) {
            patterns[index].count = min(2, patterns[index].count + 1)
        } else {
            patterns.append(Self.pattern(.accepted, type: type, start: candidate.start, placeID: candidate.placeID))
        }
        rides[candidate.id] = nil
        save()
    }

    /// "Kein Training": Karte weg, Muster lernen (künftig −50).
    func reject(_ candidate: DetectedWorkout) {
        remove(candidate.id)
        if !patterns.contains(where: { $0.kind == .rejected && $0.matches(type: candidate.type, start: candidate.start, placeID: candidate.placeID) }) {
            patterns.append(Self.pattern(.rejected, type: candidate.type, start: candidate.start, placeID: candidate.placeID))
        }
        save()
    }

    private func remove(_ id: String) {
        candidates.removeAll { $0.id == id }
        dismissed.insert(id)
        if dismissed.count > 300 { dismissed = Set(dismissed.suffix(200)) }
    }

    private static func pattern(_ kind: DetectionPattern.Kind, type: WorkoutType, start: Date, placeID: UUID?) -> DetectionPattern {
        let components = Calendar.current.dateComponents([.weekday, .hour, .minute], from: start)
        return DetectionPattern(
            kind: kind, type: type, weekday: components.weekday,
            minute: (components.hour ?? 0) * 60 + (components.minute ?? 0), placeID: placeID
        )
    }

    // MARK: Muster

    /// Punkte aus gelernten Mustern: −50 bei Ausnahme, +10/+20 bei übernommenen.
    func patternAdjustment(type: WorkoutType, start: Date, placeID: UUID?) -> (points: Int, exception: DetectionPattern?) {
        if let exception = patterns.first(where: { $0.kind != .accepted && $0.matches(type: type, start: start, placeID: placeID) }) {
            return (-50, exception)
        }
        if let accepted = patterns.first(where: { $0.kind == .accepted && $0.matches(type: type, start: start, placeID: placeID) }) {
            return (min(20, 10 * accepted.count), nil)
        }
        return (0, nil)
    }

    /// Radfahrt gesehen: Nach drei ähnlichen (Mo–Fr, Beginn ± 30 Min.), nie übernommenen Fahrten wird daraus
    /// ein Arbeitsweg.
    func noteRide(id: String, start: Date, end: Date) {
        guard rides[id] == nil else { return }
        rides[id] = start
        let calendar = Calendar.current
        func minute(_ date: Date) -> Int {
            let c = calendar.dateComponents([.hour, .minute], from: date)
            return (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
        let weekday = calendar.component(.weekday, from: start)
        guard (2...6).contains(weekday) else { save(); return }
        let similar = rides.values.filter {
            let day = calendar.component(.weekday, from: $0)
            return (2...6).contains(day) && abs(minute($0) - minute(start)) <= 30
        }
        let exists = patterns.contains { $0.kind == .commute && abs($0.minute - minute(start)) <= 30 }
        if similar.count >= 3, !exists {
            patterns.append(DetectionPattern(
                kind: .commute, type: .rad, weekday: nil, minute: minute(start), endMinute: minute(end)
            ))
        }
        // Alte Fahrten (> 30 Tage) vergessen.
        let cutoff = Date().addingTimeInterval(-30 * 86_400)
        rides = rides.filter { $0.value >= cutoff }
        save()
    }

    func deletePattern(_ id: UUID) {
        patterns.removeAll { $0.id == id }
        save()
    }

    var commutes: [DetectionPattern] { patterns.filter { $0.kind == .commute } }
    var rejectedPatterns: [DetectionPattern] { patterns.filter { $0.kind == .rejected } }

    // MARK: Orte

    func savePlace(_ place: TrainingPlace) {
        if let index = places.firstIndex(where: { $0.id == place.id }) {
            places[index] = place
        } else {
            guard places.count < Self.maxPlaces else { return }
            places.append(place)
        }
        save()
        // Etappe 2: Ortsüberwachung braucht Standort "Immer" (wird jetzt mit Erklärung angefragt).
        LiveTrainingDetection.shared.resumeRegionMonitoring()
        LiveTrainingDetection.shared.requestAlwaysIfNeeded()
        Task { await LiveTrainingDetection.shared.syncRegions() }
    }

    func deletePlace(_ id: UUID) {
        places.removeAll { $0.id == id }
        visits.removeAll { $0.placeID == id }
        save()
        Task { await LiveTrainingDetection.shared.syncRegions() }
    }

    func place(_ id: UUID?) -> TrainingPlace? {
        guard let id else { return nil }
        return places.first { $0.id == id }
    }

    /// Ankunft/Abfahrt protokollieren (Region-Ereignis oder Standort bei geöffneter App).
    func recordArrival(at placeID: UUID, date: Date = Date()) {
        if let last = visits.last(where: { $0.placeID == placeID }), last.departure == nil,
           date.timeIntervalSince(last.arrival) < 6 * 3600 {
            return
        }
        visits.append(PlaceVisit(placeID: placeID, arrival: date))
        trimVisits()
        save()
    }

    func recordDeparture(from placeID: UUID, date: Date = Date()) {
        guard let index = visits.lastIndex(where: { $0.placeID == placeID && $0.departure == nil }) else { return }
        visits[index].departure = date
        save()
    }

    /// Aufenthalt, der den Zeitraum überlappt.
    func visit(overlapping start: Date, _ end: Date) -> PlaceVisit? {
        visits.last { visit in
            visit.arrival < end && (visit.departure ?? Date()) > start
        }
    }

    private func trimVisits() {
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        visits.removeAll { ($0.departure ?? Date()) < cutoff }
    }

    // MARK: Speichern

    private func save() {
        let snapshot = Snapshot(
            settings: settings, places: places, visits: visits, patterns: patterns,
            candidates: candidates, dismissed: Array(dismissed), rides: rides
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
