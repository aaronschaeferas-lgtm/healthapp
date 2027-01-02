import Foundation

/// Pause einer laufenden Einheit (manuell oder Auto-Pause bei Stillstand).
struct WorkoutPause: Codable, Equatable {
    var start: Date
    var end: Date?
    var auto = false
}

/// Ein Pulswert der Aufzeichnung (1 Hz). Lücken bleiben Lücken – es wird nichts interpoliert.
struct HRPoint: Codable, Equatable {
    var t: Date
    var bpm: Int
}

/// Ein Routenpunkt (alle 2 s bzw. 5 m), mit dem Puls zu dem Zeitpunkt für die Zonenfarbe.
struct RoutePoint: Codable, Equatable {
    var t: Date
    var lat: Double
    var lon: Double
    var alt: Double?
    var bpm: Int?
}

/// Ein Split (1 km, beim Rad 5 km): aktive Zeit, Ø Puls, Höhenänderung.
struct WorkoutSplit: Codable, Equatable, Identifiable {
    var index: Int
    var meters: Double
    var seconds: TimeInterval
    var avgBPM: Int?
    var elevation: Double?
    var endedAt: Date

    var id: Int { index }
    /// Sekunden pro km.
    var pace: Double { meters > 0 ? seconds / meters * 1000 : 0 }
}

/// Das gerade laufende (oder beendete, noch nicht gesicherte) Training – Kraft wie Cardio. Wird alle 5 s
/// lokal gesichert (`hm.activeWorkout`, siehe `ActiveWorkoutController`) und nach einem Neustart der App
/// fortgesetzt.
struct ActiveWorkout: Codable, Equatable {
    var id = UUID()
    var type: WorkoutType
    var name: String
    var templateID: UUID?
    var startedAt: Date
    /// Gesetzt, sobald beendet (dann Abschluss-Ansicht bis "Training sichern").
    var endedAt: Date?
    var pauses: [WorkoutPause] = []
    var prefs: CardioPrefs?

    // MARK: Cardio
    var distanceMeters: Double = 0
    var route: [RoutePoint] = []
    var splits: [WorkoutSplit] = []
    /// Zeitpunkte der "Runde"-Knöpfe.
    var laps: [Date] = []
    var poolLaps: Int = 0
    var steps: Int = 0
    var cadence: Int?
    var elevationGain: Double = 0
    /// Im Abschluss korrigierte Distanz (Laufband, Rad Indoor).
    var correctedDistanceKm: Double?
    var watts: Int?

    // MARK: Puls
    var heartRate: [HRPoint] = []
    /// Abfall in der ersten Minute nach dem Ende.
    var recoveryDrop: Int?

    // MARK: Kraft
    var exercises: [WorkoutExerciseInput] = []
    var currentExercise: Int = 0
    var restEnd: Date?
    var restTotal: Int = 0
    var restExercise: String?
    /// Satzspitze des letzten Satzes (für "Puls 156 → 121 · erholt").
    var lastSetPeak: Int?
    /// Ende der letzten Pause bzw. Übungsbeginn → `t0` des nächsten Satzes.
    var setClock: Date?

    // MARK: Abschluss
    var rpe: Int = 6
    var note: String = ""
    var countsTowardGoal = true
    /// Teil 18: aus einer erkannten Einheit übernommen (Abschluss ohne Live-Aufzeichnung).
    var detected: Bool?

    // MARK: Ziel-Einheit (Teil 20)
    /// Einheit aus einem Ziel-Plan – nach dem Beenden kommt "Für dein Ziel" vor der Zusammenfassung.
    var goal: WeekPlan.GoalLink?
    /// Pace (s/km) und Ø Puls je Intervall-Wiederholung.
    var intervalPaces: [Double]?
    var intervalBPM: [Int]?
    /// Aktive Sekunden, ab denen die erste Steigerung läuft (gesetzt, sobald die lockere Strecke geschafft ist).
    var stridesFrom: Double?

    var isStrength: Bool { type.isStrength }
    var isPaused: Bool { pauses.last.map { $0.end == nil } ?? false }
    var isAutoPaused: Bool { pauses.last.map { $0.end == nil && $0.auto } ?? false }
    var mode: CardioMode? { prefs?.mode }

    func pausedDuration(until now: Date) -> TimeInterval {
        pauses.reduce(0) { total, pause in
            total + max(0, min(pause.end ?? now, now).timeIntervalSince(pause.start))
        }
    }

    /// Aktive Zeit (ohne Pausen) bis `now` bzw. bis zum Ende.
    func activeTime(at now: Date) -> TimeInterval {
        let end = endedAt.map { min($0, now) } ?? now
        return max(0, end.timeIntervalSince(startedAt) - pausedDuration(until: end))
    }

    func isActive(at date: Date) -> Bool {
        !pauses.contains { date >= $0.start && date < ($0.end ?? .distantFuture) }
    }

    /// Distanz in km (im Abschluss ggf. korrigiert; Schwimmen aus Bahnen × Länge).
    var distanceKm: Double {
        if let correctedDistanceKm { return correctedDistanceKm }
        if type == .schwimmen { return Double(poolLaps * (prefs?.poolLength ?? 25)) / 1000 }
        return distanceMeters / 1000
    }

    /// Anzeigename der Aufzeichnungsart ("draußen", "Laufband" …).
    var modeLabel: String? {
        guard let prefs else { return nil }
        switch prefs.mode {
        case .outdoor: return "draußen"
        case .pool: return "Becken \(prefs.poolLength) m"
        case .free, .timer, .intervals: return nil
        default: return prefs.mode.label
        }
    }

    var title: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? type.label : trimmed
    }

    // MARK: Kraft-Hilfen

    var doneSetCount: Int { exercises.flatMap(\.sets).filter(\.isDone).count }
    var totalSetCount: Int { exercises.flatMap(\.sets).count }
    var volume: Double {
        exercises.flatMap(\.sets).filter(\.isDone).reduce(0) { $0 + ($1.kg ?? 0) * Double($1.reps ?? 0) }
    }
    var totalReps: Int { exercises.flatMap(\.sets).filter(\.isDone).reduce(0) { $0 + ($1.reps ?? 0) } }

    /// Index des ersten offenen Satzes der aktuellen Übung.
    var currentSetIndex: Int? {
        guard exercises.indices.contains(currentExercise) else { return nil }
        return exercises[currentExercise].sets.firstIndex { !$0.isDone }
    }
}
