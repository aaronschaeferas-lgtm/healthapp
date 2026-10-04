import CoreMotion
import Foundation

/// Teil 18 · Rückwirkende Trainingserkennung: prüft beim Öffnen der App die letzten 48 Stunden
/// (Bewegungshistorie, Schrittzähler, Puls, Orte, Wochenplan) und bewertet jeden Zeitraum mit 0–100:
/// Bewegung +50 (Gehen +25), Puls +30, Ort +35, Wochenplan +15, Ausnahme −50, übernommenes Muster +10/+20.
/// Ab 50 erscheint eine Karte auf der Startseite. Gespeicherte Trainings und abgelehnte Zeiträume werden
/// ausgelassen.
@MainActor
enum TrainingDetector {
    struct Context {
        var sessions: [WorkoutSessionEntry]
        var templates: [WorkoutTemplate]
        var restingHeartRate: Double?
        var heartRateLookup: ((Date, Date) async -> (samples: [HeartRateSample], fromGoogle: Bool))?
    }

    private static var lastScan = Date.distantPast
    private static var scanning = false
    private static let activityManager = CMMotionActivityManager()
    private static let pedometer = CMPedometer()

    /// Höchstens alle 10 Minuten (außer `force`).
    static func scanIfNeeded(_ context: Context, force: Bool = false, now: Date = Date()) async {
        let store = TrainingDetectionStore.shared
        guard store.settings.enabled, !scanning, PauseCenter.detectionMode(at: now) != .off else { return }
        guard force || now.timeIntervalSince(lastScan) > 600 else { return }
        scanning = true
        defer { scanning = false }
        lastScan = now
        let saved = context.sessions.map { session in
            (start: session.date, end: session.endedAt ?? session.date.addingTimeInterval(Double(session.durationMinutes) * 60))
        }
        store.removeOverlapping(saved)
        let found = await scan(context, saved: saved, now: now)
        store.merge(found)
    }

    /// Teil 18 · Live: laufende Einheit der letzten 45 Minuten (letzte Bewegung vor höchstens 3 Minuten),
    /// bewertet wie rückwirkend. `nil`, wenn nichts läuft oder die Einheit schon abgelehnt wurde.
    static func ongoing(_ context: Context, now: Date = Date()) async -> DetectedWorkout? {
        let store = TrainingDetectionStore.shared
        let settings = store.settings
        guard settings.enabled, settings.useMotion, CMMotionActivityManager.isActivityAvailable(),
              CMMotionActivityManager.authorizationStatus() == .authorized else { return nil }
        let segments = motionSegments(await activities(from: now.addingTimeInterval(-45 * 60), to: now), settings: settings)
        guard let segment = segments.last, now.timeIntervalSince(segment.end) <= 180 else { return nil }
        var heartRate: [HeartRateSample] = []
        if settings.useHeartRate, let lookup = context.heartRateLookup {
            // Live jede Minute: Puls höchstens alle 5 Minuten neu holen.
            heartRate = await cachedHeartRate(lookup, from: now.addingTimeInterval(-48 * 3600), to: now, minInterval: 300)
                .filter { $0.date >= segment.start }
        }
        guard let candidate = await evaluate(
            segment, heartRate: heartRate, resting: context.restingHeartRate ?? 60, context: context, settings: settings
        ), !store.isDismissed(candidate.id) else { return nil }
        return candidate
    }

    // MARK: Ablauf

    private struct Segment {
        var type: WorkoutType
        var start: Date
        var end: Date
        /// Bewegung (Konfidenz mind. mittel) vs. nur Puls.
        var fromMotion: Bool
        var highConfidence: Bool
    }

    private static func scan(_ context: Context, saved: [(start: Date, end: Date)], now: Date) async -> [DetectedWorkout] {
        let store = TrainingDetectionStore.shared
        let settings = store.settings
        let windowStart = now.addingTimeInterval(-48 * 3600)

        var segments: [Segment] = []
        if settings.useMotion, CMMotionActivityManager.isActivityAvailable(),
           CMMotionActivityManager.authorizationStatus() == .authorized {
            segments = motionSegments(await activities(from: windowStart, to: now), settings: settings)
        }

        // Puls des ganzen Zeitraums (Uhr/Fitbit mit Hintergrund-Puls).
        // Puls des ganzen Zeitraums – nur, wenn er gebraucht wird (Bewegung gefunden oder Kraft per Puls).
        var heartRate: [HeartRateSample] = []
        if settings.useHeartRate, !segments.isEmpty || settings.detectStrength, let lookup = context.heartRateLookup {
            heartRate = await cachedHeartRate(lookup, from: windowStart, to: now, minInterval: 0)
        }
        let resting = context.restingHeartRate ?? 60
        if settings.detectStrength || settings.useHeartRate {
            segments += heartRateSegments(heartRate, resting: resting, excluding: segments)
        }

        var results: [DetectedWorkout] = []
        for segment in segments {
            // Läuft noch (Ende vor weniger als 5 Min.) → beim nächsten Öffnen.
            guard now.timeIntervalSince(segment.end) > 300 else { continue }
            guard !saved.contains(where: { $0.start < segment.end && $0.end > segment.start }) else { continue }
            if let candidate = await evaluate(segment, heartRate: heartRate, resting: resting, context: context, settings: settings) {
                guard !store.isDismissed(candidate.id) else { continue }
                if candidate.type == .rad { store.noteRide(id: candidate.id, start: candidate.start, end: candidate.end) }
                if candidate.score >= 50 { results.append(candidate) }
            }
        }
        return results
    }

    /// Bewertung eines Zeitraums → Karte (Sicherheit, Art, Zusammenfassung).
    private static func evaluate(
        _ segment: Segment, heartRate: [HeartRateSample], resting: Double, context: Context, settings: DetectionSettings
    ) async -> DetectedWorkout? {
        let store = TrainingDetectionStore.shared
        var type = segment.type
        var score = 0
        var confidence = 0.6
        var signals: [String] = []

        // Bewegung
        if segment.fromMotion {
            switch type {
            case .laufen, .rad:
                score += 50
                confidence = segment.highConfidence ? 0.9 : 0.76
                signals.append(type == .laufen ? "Laufbewegung" : "Radfahrt")
            case .gehen:
                score += 25
                confidence = 0.7
                signals.append("Zügiges Gehen")
            default:
                break
            }
        }

        // Puls
        let samples = heartRate.filter { $0.date >= segment.start && $0.date <= segment.end }
        let elevated = elevatedSeconds(samples, threshold: resting * 1.4)
        let pattern = hasSetPattern(samples)
        if settings.useHeartRate, elevated >= 300 || (pattern && !segment.fromMotion) {
            score += 30
            signals.append("Puls erhöht")
        }
        if type == .gehen, settings.useHeartRate, elevated < 300 {
            // Zügiges Gehen nur mit Puls über Zone 1.
            return nil
        }

        // Ort
        var placeID: UUID?
        var placeName: String?
        if settings.usePlaces, let visit = store.visit(overlapping: segment.start, segment.end), let place = store.place(visit.placeID) {
            score += 35
            placeID = place.id
            placeName = place.name
            signals.append(place.name)
            if place.kind == .studio, !segment.fromMotion {
                type = .kraft
                confidence = pattern ? 0.86 : 0.78
            }
        }
        if !segment.fromMotion, placeID == nil {
            // Puls hoch und Intervall-Muster ohne Ort → HIIT.
            type = .hiit
            confidence = pattern ? 0.62 : 0.5
        }

        // Art abgeschaltet?
        switch type {
        case .laufen: if !settings.detectRun { return nil }
        case .rad: if !settings.detectBike { return nil }
        case .gehen: if !settings.detectWalk { return nil }
        case .kraft, .hiit: if !settings.detectStrength { return nil }
        default: break
        }

        // Wochenplan
        var templateName: String?
        if settings.usePlan, let plan = WeekPlanStorage.load(containing: segment.start), plan.adoptedAt != nil {
            let matching = plan.activeSessions.first { abs($0.start.timeIntervalSince(segment.start)) <= 90 * 60 }
            if let matching {
                score += 15
                signals.append("Wochenplan")
                if matching.type == type || (matching.type.isStrength && type == .kraft) { confidence = min(0.95, confidence + 0.06) }
                if matching.type.isStrength, !segment.fromMotion {
                    type = .kraft
                    templateName = matching.template
                }
            }
        }
        if type == .kraft, templateName == nil {
            templateName = context.templates
                .filter { $0.type.isStrength }
                .min { ($0.lastUsedAt ?? .distantPast) < ($1.lastUsedAt ?? .distantPast) }?
                .name
        }

        // Gelernte Muster
        let adjustment = store.patternAdjustment(type: type, start: segment.start, placeID: placeID)
        score += adjustment.points

        // Schritte/Distanz (Schrittzähler, bis 7 Tage)
        var steps: Int?
        var distance: Double?
        if type == .laufen || type == .gehen, CMPedometer.isStepCountingAvailable() {
            if let data = await pedometerData(from: segment.start, to: segment.end) {
                steps = data.numberOfSteps.intValue
                distance = data.distance?.doubleValue
            }
        }

        let thinned = thin(samples)
        let bucket = Int(segment.start.timeIntervalSince1970 / 600)
        return DetectedWorkout(
            id: "\(type.rawValue)-\(bucket)", type: type, start: segment.start, end: segment.end,
            score: max(0, min(100, score)), typeConfidence: confidence, signals: signals,
            placeID: placeID, placeName: placeName, steps: steps, distanceMeters: distance,
            heartRate: thinned, setPattern: pattern, templateName: templateName
        )
    }

    // MARK: Puls-Zwischenspeicher

    private static var heartRateCache: [HeartRateSample] = []
    private static var heartRateFetchedUntil: Date?
    private static var heartRateFetchedAt = Date.distantPast

    /// Puls der letzten 48 h ohne jedes Mal alles neu zu laden: Bereits geholtes bleibt, neu geholt werden nur
    /// die letzten 2 Stunden davor (Google synchronisiert verzögert) bis jetzt.
    private static func cachedHeartRate(
        _ lookup: (Date, Date) async -> (samples: [HeartRateSample], fromGoogle: Bool),
        from start: Date, to end: Date, minInterval: TimeInterval
    ) async -> [HeartRateSample] {
        if minInterval > 0, end.timeIntervalSince(heartRateFetchedAt) < minInterval, heartRateFetchedUntil != nil {
            return heartRateCache.filter { $0.date >= start }
        }
        let fetchStart = heartRateFetchedUntil.map { max(start, $0.addingTimeInterval(-2 * 3600)) } ?? start
        let fresh = await lookup(fetchStart, end).samples
        let kept = heartRateCache.filter { $0.date >= start && $0.date < fetchStart }
        heartRateCache = (kept + fresh).sorted { $0.date < $1.date }
        heartRateFetchedUntil = end
        heartRateFetchedAt = end
        return heartRateCache
    }

    // MARK: Bewegung

    private static func activities(from start: Date, to end: Date) async -> [CMMotionActivity] {
        await withCheckedContinuation { continuation in
            activityManager.queryActivityStarting(from: start, to: end, to: .main) { activities, _ in
                continuation.resume(returning: activities ?? [])
            }
        }
    }

    /// Gleichartige Abschnitte (Laufen/Rad/Gehen, Konfidenz mind. mittel) zusammenfassen; Lücken unter
    /// 3 Minuten werden überbrückt. Mindestdauer: Laufen 5, Rad 10, Gehen 20 Minuten.
    private static func motionSegments(_ activities: [CMMotionActivity], settings: DetectionSettings) -> [Segment] {
        let sorted = activities.sorted { $0.startDate < $1.startDate }
        var segments: [Segment] = []
        var current: Segment?
        var highCount = 0
        var totalCount = 0

        func classify(_ activity: CMMotionActivity) -> WorkoutType? {
            guard activity.confidence != .low else { return nil }
            if activity.running { return .laufen }
            if activity.cycling { return .rad }
            if activity.walking { return .gehen }
            return nil
        }

        func close() {
            guard var segment = current else { return }
            let minutes = segment.end.timeIntervalSince(segment.start) / 60
            let minimum: Double = segment.type == .laufen ? 5 : (segment.type == .rad ? 10 : 20)
            segment.highConfidence = totalCount > 0 && Double(highCount) / Double(totalCount) >= 0.5
            if minutes >= minimum { segments.append(segment) }
            current = nil
            highCount = 0
            totalCount = 0
        }

        for (index, activity) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1].startDate : Date()
            guard let type = classify(activity) else {
                // Kurze Unterbrechung (Ampel, Pause) überbrücken.
                if let segment = current, next.timeIntervalSince(segment.end) > 180 { close() }
                continue
            }
            if var segment = current, segment.type == type, activity.startDate.timeIntervalSince(segment.end) <= 180 {
                segment.end = next
                current = segment
            } else {
                close()
                current = Segment(type: type, start: activity.startDate, end: next, fromMotion: true, highConfidence: false)
            }
            totalCount += 1
            if activity.confidence == .high { highCount += 1 }
        }
        close()
        return segments
    }

    private static func pedometerData(from start: Date, to end: Date) async -> CMPedometerData? {
        await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    // MARK: Puls

    /// Zeit (s) über der Schwelle; Lücken über 2 Minuten zählen nicht.
    private static func elevatedSeconds(_ samples: [HeartRateSample], threshold: Double) -> TimeInterval {
        var total: TimeInterval = 0
        for (a, b) in zip(samples, samples.dropFirst()) {
            let gap = b.date.timeIntervalSince(a.date)
            if gap <= 120, a.bpm > threshold { total += gap }
        }
        return total
    }

    /// Satz-Muster: mindestens vier Spitzen, die je ≥ 15 bpm über dem folgenden Tief liegen, im Abstand von
    /// 1,5–5 Minuten.
    private static func hasSetPattern(_ samples: [HeartRateSample]) -> Bool {
        guard samples.count >= 12 else { return false }
        var peaks: [Date] = []
        var lastPeak: HeartRateSample?
        var trough = Double.greatestFiniteMagnitude
        for sample in samples {
            if let peak = lastPeak {
                trough = min(trough, sample.bpm)
                if peak.bpm - trough >= 15, sample.bpm >= trough + 10 {
                    peaks.append(peak.date)
                    lastPeak = sample
                    trough = .greatestFiniteMagnitude
                } else if sample.bpm > peak.bpm {
                    lastPeak = sample
                    trough = .greatestFiniteMagnitude
                }
            } else {
                lastPeak = sample
            }
        }
        let spacings = zip(peaks, peaks.dropFirst()).map { $1.timeIntervalSince($0) }
        let fitting = spacings.filter { $0 >= 90 && $0 <= 300 }.count
        return fitting >= 3
    }

    /// Zeiträume nur aus dem Puls (z. B. Kraft im Studio ohne Fortbewegung): geglätteter Puls über
    /// Ruhepuls × 1,3 für mindestens 20 Minuten (Dellen bis 4 Minuten überbrückt), nicht in einer
    /// Bewegungs-Einheit.
    private static func heartRateSegments(_ samples: [HeartRateSample], resting: Double, excluding motion: [Segment]) -> [Segment] {
        guard samples.count >= 10 else { return [] }
        let threshold = resting * 1.3
        var segments: [Segment] = []
        var start: Date?
        var lastHigh: Date?
        // Gleitender Mittelwert über ~3 Minuten.
        var window: [HeartRateSample] = []
        for sample in samples {
            window.append(sample)
            window.removeAll { sample.date.timeIntervalSince($0.date) > 180 }
            let mean = window.reduce(0) { $0 + $1.bpm } / Double(window.count)
            if mean > threshold {
                if start == nil { start = sample.date }
                lastHigh = sample.date
            } else if let begin = start, let high = lastHigh, sample.date.timeIntervalSince(high) > 240 {
                if high.timeIntervalSince(begin) >= 20 * 60 {
                    segments.append(Segment(type: .kraft, start: begin, end: high, fromMotion: false, highConfidence: false))
                }
                start = nil
                lastHigh = nil
            }
        }
        if let begin = start, let high = lastHigh, high.timeIntervalSince(begin) >= 20 * 60 {
            segments.append(Segment(type: .kraft, start: begin, end: high, fromMotion: false, highConfidence: false))
        }
        return segments.filter { segment in
            !motion.contains { $0.start < segment.end && $0.end > segment.start }
        }
    }

    /// Höchstens ein Wert je 30 s (für Karte und Abschluss reicht das).
    private static func thin(_ samples: [HeartRateSample]) -> [HRPoint] {
        var result: [HRPoint] = []
        var last = Date.distantPast
        for sample in samples where sample.date.timeIntervalSince(last) >= 30 {
            result.append(HRPoint(t: sample.date, bpm: Int(sample.bpm.rounded())))
            last = sample.date
        }
        return result
    }

    // MARK: Berechtigungen

    static var motionStatus: CMMotionStatus {
        switch CMMotionActivityManager.authorizationStatus() {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    /// Bewegung & Fitness anfragen (beim Einschalten der Erkennung): eine kurze Abfrage löst den Dialog aus.
    static func requestMotionPermission() async -> Bool {
        guard CMMotionActivityManager.isActivityAvailable(),
              Bundle.main.object(forInfoDictionaryKey: "NSMotionUsageDescription") != nil else { return false }
        if CMMotionActivityManager.authorizationStatus() == .authorized { return true }
        _ = await activities(from: Date().addingTimeInterval(-600), to: Date())
        return CMMotionActivityManager.authorizationStatus() == .authorized
    }
}
