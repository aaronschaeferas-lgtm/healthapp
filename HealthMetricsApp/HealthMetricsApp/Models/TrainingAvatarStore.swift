import Foundation

/// Rang-Name je nach Anzahl der in der laufenden Woche auf das Wochenziel angerechneten Einheiten –
/// geteilte Quelle der Wahrheit für den kleinen Rang-Tag in der Übersichtskarte (`TrainingAvatarCard`).
enum TrainingRank {
    static func name(doneCount: Int) -> String {
        switch doneCount {
        case 0, 1: return "Beta"
        case 2: return "Twink"
        case 3: return "Sigma"
        default: return "True Alpha Sigma"
        }
    }
}

/// Hält die dauerhafte, wochenübergreifende Historie eingetragener Trainingseinheiten sowie die
/// wiederverwendbaren Vorlagen ("Meine Vorlagen") – beides in UserDefaults persistiert (JSON). Anders als
/// zuvor (`completed: Set<...>` für vier feste Wochen-Slots im früheren Kategorie-System) wird der Wochenfortschritt jetzt
/// direkt aus `history` abgeleitet (`doneCount(inWeekOf:)`) – kein separater Erledigt-Status mehr, der aus
/// dem Takt geraten könnte.
@MainActor
final class TrainingAvatarStore: ObservableObject {
    @Published private(set) var history: [WorkoutSessionEntry] {
        didSet { historyRevision &+= 1 }
    }
    /// Zählt jede Änderung an `history` – Schlüssel für zwischengespeicherte Auswertungen
    /// (siehe `WorkoutDisplayEntry.combined(store:strainHistory:)`).
    private(set) var historyRevision = 0
    @Published private(set) var templates: [WorkoutTemplate] {
        didSet { templatesRevision &+= 1 }
    }
    private(set) var templatesRevision = 0
    /// Das gerade laufende Live-Training, falls eines gestartet und noch nicht beendet wurde (siehe
    /// `LiveWorkoutDraft`) – überlebt App-Neustarts.
    @Published private(set) var liveDraft: LiveWorkoutDraft?
    /// Ziele für die nächste Einheit je Übung (aus der Trainingsentwicklung "In Vorlage übernehmen").
    @Published private(set) var exerciseTargets: [String: ExerciseTarget]
    /// Freitext-Notiz je Übung ("Bank auf Stufe 3 …").
    @Published private(set) var exerciseNotes: [String: String]

    private let defaults: UserDefaults
    private static let historyKey = "trainingAvatar.history"
    private static let templatesKey = "trainingAvatar.templates"
    private static let liveDraftKey = "trainingAvatar.liveDraft"
    private static let targetsKey = "trainingAvatar.exerciseTargets"
    private static let notesKey = "trainingAvatar.exerciseNotes"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.exerciseTargets = defaults.data(forKey: Self.targetsKey)
            .flatMap { try? JSONDecoder().decode([String: ExerciseTarget].self, from: $0) } ?? [:]
        self.exerciseNotes = (defaults.dictionary(forKey: Self.notesKey) as? [String: String]) ?? [:]

        if let draftData = defaults.data(forKey: Self.liveDraftKey) {
            self.liveDraft = try? JSONDecoder().decode(LiveWorkoutDraft.self, from: draftData)
        } else {
            self.liveDraft = nil
        }

        if let historyData = defaults.data(forKey: Self.historyKey),
           let decodedHistory = try? JSONDecoder().decode([WorkoutSessionEntry].self, from: historyData) {
            self.history = decodedHistory
        } else {
            self.history = []
        }

        if let templatesData = defaults.data(forKey: Self.templatesKey),
           let decodedTemplates = try? JSONDecoder().decode([WorkoutTemplate].self, from: templatesData) {
            self.templates = decodedTemplates
        } else {
            // Dieselben drei Standard-Vorlagen wie im früheren festen 3-Slot-System (Push/Pull/Beine +
            // Bauch) – jetzt als frei bearbeitbare/löschbare Vorlagen statt fester Kategorien.
            self.templates = [
                WorkoutTemplate(name: "Push", type: .kraft, exerciseNames: ["Butterfly", "Schrägbank", "Seitheben", "Trizepsdrücken (nach unten)", "Trizepsdrücken (nach oben)", "Dips"]),
                WorkoutTemplate(name: "Pull", type: .kraft, exerciseNames: ["Latzug", "Klimmzüge", "Rudern", "Reverse Flys", "Bizepscurls"]),
                WorkoutTemplate(name: "Beine + Bauch", type: .kraft, exerciseNames: ["Beinpresse", "Beinstrecker", "Beinbeuger", "Schenkelpresse", "Crunches"]),
            ]
        }
    }

    // MARK: - Wochenfortschritt

    private func isInWeek(_ date: Date, as reference: Date, calendar: Calendar = DateHelpers.mondayFirstCalendar) -> Bool {
        calendar.isDate(date, equalTo: reference, toGranularity: .weekOfYear)
            && calendar.isDate(date, equalTo: reference, toGranularity: .yearForWeekOfYear)
    }

    func sessions(inWeekOf reference: Date = Date()) -> [WorkoutSessionEntry] {
        history.filter { isInWeek($0.date, as: reference) }
    }

    /// Anzahl auf das Wochenziel angerechneter Einheiten in der Woche von `reference`.
    func doneCount(inWeekOf reference: Date = Date()) -> Int {
        sessions(inWeekOf: reference).filter(\.countsTowardGoal).count
    }

    /// Anzahl aufeinanderfolgender Wochen (rückwärts ab der laufenden Woche), in denen das Wochenziel
    /// erreicht wurde. Die laufende, evtl. noch unvollständige Woche unterbricht eine bestehende Serie
    /// nicht, zählt aber auch erst mit, sobald sie das Ziel selbst erreicht hat.
    func activeWeekStreak(goal: Int) -> Int {
        guard goal > 0 else { return 0 }
        let calendar = DateHelpers.mondayFirstCalendar
        var streak = 0
        var reference = Date()
        var isFirstWeek = true
        while true {
            if doneCount(inWeekOf: reference) >= goal {
                streak += 1
            } else if !isFirstWeek {
                break
            }
            isFirstWeek = false
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: reference) else { break }
            reference = previous
            if streak > 260 { break } // Sicherheitsnetz (5 Jahre) gegen Endlosschleifen
        }
        return streak
    }

    // MARK: - Einheiten

    @discardableResult
    func logSession(_ entry: WorkoutSessionEntry, fromTemplate templateID: UUID? = nil) -> WorkoutSessionEntry {
        history.insert(entry, at: 0)
        persistHistory()
        // Teil 12: neuer Bestwert in dieser Einheit → eigener Klang, sonst der normale Erfolg.
        Feedback.play(Self.setsRecord(entry, in: history, templates: templates) ? .pr : .success)
        // Gemerkte Ziele gelten nur bis zur nächsten Einheit der Übung.
        let trained = Set(entry.exercises.filter { $0.sets.contains(where: \.isDone) }.map(\.name))
        if !trained.isEmpty, exerciseTargets.keys.contains(where: trained.contains) {
            exerciseTargets = exerciseTargets.filter { !trained.contains($0.key) }
            persistTargets()
        }
        if let templateID, let index = templates.firstIndex(where: { $0.id == templateID }) {
            templates[index].lastUsedAt = entry.date
            persistTemplates()
        }
        return entry
    }

    /// Ob `entry` für mindestens eine Übung einen neuen Bestwert gegenüber allen früheren Einheiten hält.
    private static func setsRecord(_ entry: WorkoutSessionEntry, in history: [WorkoutSessionEntry], templates: [WorkoutTemplate]) -> Bool {
        guard entry.type.isStrength else { return false }
        let names = Set(entry.exercises.map(\.name))
        return ExerciseProgress.build(history: history, templates: templates).contains { progress in
            names.contains(progress.name) && progress.sessions.contains { $0.id == entry.id && $0.isPR }
        }
    }

    func deleteSession(_ entry: WorkoutSessionEntry) {
        history.removeAll { $0.id == entry.id }
        persistHistory()
    }

    // MARK: - Live-Training

    func saveLiveDraft(_ draft: LiveWorkoutDraft) {
        liveDraft = draft
        if let encoded = try? JSONEncoder().encode(draft) {
            defaults.set(encoded, forKey: Self.liveDraftKey)
        }
    }

    func clearLiveDraft() {
        liveDraft = nil
        defaults.removeObject(forKey: Self.liveDraftKey)
    }

    /// Live aufgezeichnete Einheiten, die noch auf die Übertragung nach Apple Health warten.
    var pendingHealthExports: [WorkoutSessionEntry] {
        history.filter { $0.healthExport == .pending && $0.endedAt != nil }
    }

    func setHealthExport(_ state: HealthExportState, for sessionID: UUID) {
        guard let index = history.firstIndex(where: { $0.id == sessionID }) else { return }
        history[index].healthExport = state
        persistHistory()
    }

    /// Bestätigt einen beim Abhaken automatisch übernommenen Satz (siehe `SetEntry.isEstimated`).
    func confirmSet(_ setID: UUID, in sessionID: UUID) {
        guard let sessionIndex = history.firstIndex(where: { $0.id == sessionID }) else { return }
        for exerciseIndex in history[sessionIndex].exercises.indices {
            if let setIndex = history[sessionIndex].exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setID }) {
                history[sessionIndex].exercises[exerciseIndex].sets[setIndex].isEstimated = false
                persistHistory()
                return
            }
        }
    }

    /// Ändert nachträglich, ob eine bereits erfasste Einheit auf das Wochenziel angerechnet wird (Schalter
    /// "Zählt zum Wochenziel" aus `WorkoutDetailView`, nachträglich statt nur bei der Ersterfassung in
    /// `WorkoutEntryView`).
    func setCountsTowardGoal(_ counts: Bool, for sessionID: UUID) {
        guard let index = history.firstIndex(where: { $0.id == sessionID }) else { return }
        history[index].countsTowardGoal = counts
        persistHistory()
    }

    /// Verwandelt einen rein automatisch aus Apple Health erkannten Workout (siehe `WorkoutDisplayEntry`,
    /// `session == nil`) in eine vollwertige, auf das Wochenziel angerechnete Einheit, ohne dass Übungen
    /// o.ä. nachträglich eingetragen werden müssen – Dauer/Distanz/Ø-Herzfrequenz werden 1:1 aus dem
    /// Health-Workout übernommen. Der neue Eintrag matcht beim nächsten Rendern automatisch wieder mit
    /// demselben Health-Workout (siehe `WorkoutMatcher`, 3-Stunden-Fenster), taucht in Listen also
    /// weiterhin als EIN einzelner, mit "Health" markierter Eintrag auf statt doppelt.
    @discardableResult
    func promoteHealthActivity(_ activity: WorkoutSummary, type: WorkoutType) -> WorkoutSessionEntry {
        let minutes = max(0, Int(activity.endDate.timeIntervalSince(activity.startDate) / 60))
        let entry = WorkoutSessionEntry(
            type: type,
            date: activity.startDate,
            name: activity.activityName,
            durationMinutes: minutes,
            distanceKm: activity.totalDistance.map { $0 / 1000 },
            avgHeartRate: activity.averageHeartRate,
            countsTowardGoal: true
        )
        return logSession(entry)
    }

    /// Bisherige Krafttraining-Sitzungen, neueste zuerst, für Übungs-Referenzwerte – anders als zuvor
    /// nicht mehr nach Kategorie gefiltert (die gibt es nicht mehr), sondern über alle Krafttraining-
    /// Einheiten hinweg: dieselbe Übung soll unabhängig vom Namen der Einheit verglichen werden.
    func pastStrengthSessions(excluding: UUID? = nil, limit: Int = 100) -> [WorkoutSessionEntry] {
        history
            .filter { $0.type == .kraft && $0.id != excluding }
            .sorted { $0.date > $1.date }
            .prefix(limit)
            .map { $0 }
    }

    /// Letzter bekannter Snapshot einer Übung aus vergangenen Krafttraining-Sitzungen (neueste zuerst
    /// durchsucht, bis eine Sitzung mit mindestens einem abgeschlossenen Satz dieser Übung gefunden wird).
    func lastSnapshot(forExercise name: String, excluding: UUID? = nil) -> ExerciseSnapshot? {
        for session in pastStrengthSessions(excluding: excluding) {
            if let exercise = session.exercises.first(where: { $0.name == name }),
               let snapshot = ExerciseSnapshot.from(exercise) {
                return snapshot
            }
        }
        return nil
    }

    // MARK: - Ziele & Notizen je Übung

    /// Merkt das Ziel für die nächste Einheit und nimmt die Übung in die Vorlage auf, falls sie dort fehlt.
    func setTarget(_ target: ExerciseTarget, forExercise name: String, template templateName: String?) {
        exerciseTargets[name] = target
        persistTargets()
        if let templateName, let index = templates.firstIndex(where: { $0.name == templateName }),
           !templates[index].exerciseNames.contains(name) {
            templates[index].exerciseNames.append(name)
            persistTemplates()
        }
    }

    func setNote(_ note: String, forExercise name: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { exerciseNotes.removeValue(forKey: name) } else { exerciseNotes[name] = note }
        defaults.set(exerciseNotes, forKey: Self.notesKey)
    }

    /// Referenz zum Vorbefüllen beim Eintragen: das gemerkte Ziel (falls vorhanden), sonst die letzte Einheit.
    func referenceSnapshot(forExercise name: String, excluding: UUID? = nil) -> ExerciseSnapshot? {
        let last = lastSnapshot(forExercise: name, excluding: excluding)
        guard let target = exerciseTargets[name] else { return last }
        return ExerciseSnapshot(sets: last?.sets ?? 3, reps: target.repsLow, kg: target.kg ?? last?.kg ?? 0)
    }

    private func persistTargets() {
        if let encoded = try? JSONEncoder().encode(exerciseTargets) {
            defaults.set(encoded, forKey: Self.targetsKey)
        }
    }

    // MARK: - Vorlagen

    @discardableResult
    func addTemplate(name: String, type: WorkoutType, exerciseNames: [String]) -> WorkoutTemplate {
        let template = WorkoutTemplate(name: name, type: type, exerciseNames: exerciseNames)
        templates.append(template)
        persistTemplates()
        return template
    }

    func deleteTemplate(_ template: WorkoutTemplate) {
        templates.removeAll { $0.id == template.id }
        persistTemplates()
    }

    private func persistHistory() {
        if let encoded = try? JSONEncoder().encode(history) {
            defaults.set(encoded, forKey: Self.historyKey)
        }
    }

    private func persistTemplates() {
        if let encoded = try? JSONEncoder().encode(templates) {
            defaults.set(encoded, forKey: Self.templatesKey)
        }
    }
}
