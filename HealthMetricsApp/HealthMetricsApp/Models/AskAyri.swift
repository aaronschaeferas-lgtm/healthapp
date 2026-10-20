import SwiftUI

// Teil 12 · Frag AyriAI: freie Fragen an die eigenen Daten. Gleiche Gemini-Anbindung wie Briefing und
// Wochenplanung (`FitnessBriefingService.generateJSON`), eigener Systemprompt, Antwort als JSON mit Text,
// optionaler Mini-Grafik, Ursachen, Quellen und Folgefragen.

/// Von wo aus gefragt wird – der Seiten-Kontext fließt in den Prompt und in die Vorschläge.
enum AskTopic: Equatable {
    case sleep, recovery, strain, stress, ayriAge
    case exercise(String)
    /// Vom Briefing aus, mit dessen Text.
    case briefing(String)

    var title: String {
        switch self {
        case .sleep: return "Schlaf"
        case .recovery: return "Erholung"
        case .strain: return "Belastung"
        case .stress: return "Stress"
        case .ayriAge: return "AyriAge"
        case .exercise(let name): return name
        case .briefing: return "Briefing"
        }
    }

    var color: Color {
        switch self {
        case .sleep: return VelaColor.accentRecovery
        case .recovery: return VelaColor.actionPrimary
        case .strain: return VelaColor.accentStrain
        case .stress: return VelaColor.accentStrain
        case .ayriAge: return VelaColor.mood
        case .exercise: return VelaColor.actionPrimary
        case .briefing: return VelaColor.accentRecovery
        }
    }
}

/// Strukturierte Antwort (siehe Antwortformat im Prompt).
struct AskAnswer: Equatable {
    struct Chart: Equatable {
        enum Kind: Equatable { case bars, line }
        let kind: Kind
        let metric: String
        let days: Int
        let highlight: [String]
    }

    struct Cause: Equatable, Identifiable {
        let id = UUID()
        let icon: String
        let text: String
    }

    var text: String
    var chart: Chart?
    var causes: [Cause]
    var closing: String?
    var sources: [String]
    var followups: [String]
}

/// Training nachtragen im Chat (Teil 14b): erkannter Entwurf samt Puls-Vorschau.
struct AskTrainingLog: Equatable {
    enum Status: Equatable {
        /// AyriAI liest den Text.
        case parsing
        /// Puls wird geladen.
        case loadingPulse
        /// Bereit zum Eintragen (Korrekturen per Nachricht möglich).
        case ready
        case saved
        case discarded
        /// Durch eine Korrektur weiter unten ersetzt.
        case superseded
    }

    var draft: TrainingLogDraft
    var status: Status
    var heartRates: [HeartRateSample] = []
    var fromGoogle = false
    var hint: String?

    var coverage: Double {
        TrainingMath.coverage(heartRates.map(\.date), start: draft.start, end: draft.end)
    }
}

struct AskMessage: Identifiable, Equatable {
    enum State: Equatable {
        case thinking
        /// Antworttext, während er eintrifft (Streaming).
        case streaming(String)
        case answer(AskAnswer)
        case failed(String)
        /// Teil 14b: Training nachtragen.
        case trainingLog(AskTrainingLog)
        /// Teil 20: Ziel mit Datum erkannt → "Ziel anlegen".
        case goal(AskGoalSuggestion)
    }

    let id = UUID()
    let question: String
    let topic: AskTopic?
    var state: State

    /// Wartet noch auf (den Rest der) Antwort.
    var isPending: Bool {
        switch state {
        case .thinking, .streaming: return true
        case .answer, .failed: return false
        case .trainingLog(let log): return log.status == .parsing || log.status == .loadingPulse
        case .goal: return false
        }
    }
}

/// Vorschlag im Leerzustand (passend zur aktuellen Lage).
struct AskSuggestion: Identifiable, Equatable {
    var id: String { text }
    let icon: String
    let color: Color
    let text: String
}

/// Ein Messpunkt für die Mini-Grafik.
struct AskSeriesPoint: Equatable {
    let date: Date
    let value: Double
}

@MainActor
final class AskAyriModel: ObservableObject {
    @Published private(set) var messages: [AskMessage] = []
    /// Die letzten 20 Fragen (lokal gespeichert, Liste über das Uhr-Symbol).
    @Published private(set) var recentQuestions: [String]

    private static let historyKey = "hm.ask.history"
    private static let historyLimit = 20

    private weak var dataStore: HealthKitDataStore?
    private weak var training: TrainingAvatarStore?
    private weak var goals: FitnessGoalsStore?
    private weak var checkIns: CheckInStore?
    private weak var apiKeys: APIKeySettingsStore?

    init() {
        recentQuestions = UserDefaults.standard.stringArray(forKey: Self.historyKey) ?? []
    }

    /// Die Stores leben in `DashboardView` – hier nur schwach referenziert.
    func configure(dataStore: HealthKitDataStore, training: TrainingAvatarStore, goals: FitnessGoalsStore,
                   checkIns: CheckInStore, apiKeys: APIKeySettingsStore) {
        self.dataStore = dataStore
        self.training = training
        self.goals = goals
        self.checkIns = checkIns
        self.apiKeys = apiKeys
    }

    var isThinking: Bool { messages.contains { $0.isPending } }

    // MARK: Fragen

    func ask(_ question: String, topic: AskTopic?) {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        if handleTrainingLog(trimmed) { return }
        if handleGoalIntent(trimmed) { return }
        remember(trimmed)
        let message = AskMessage(question: trimmed, topic: topic, state: .thinking)
        messages.append(message)
        run(message)
    }

    func retry(_ id: UUID) {
        guard !isThinking, let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].state = .thinking
        run(messages[index])
    }

    private func run(_ message: AskMessage) {
        let prompt = makePrompt(question: message.question, topic: message.topic, before: message.id)
        let key = apiKeys?.geminiApiKey ?? ""
        Task { [weak self] in
            let state: AskMessage.State
            do {
                // Schnelles Modell ohne Denkphase, als Stream: der Text erscheint, während er geschrieben wird.
                let raw = try await FitnessBriefingService.streamJSON(prompt: prompt, apiKey: key) { [weak self] partial in
                    guard let self, let text = Self.partialText(in: partial), !text.isEmpty,
                          let index = self.messages.firstIndex(where: { $0.id == message.id }) else { return }
                    self.messages[index].state = .streaming(text)
                }
                if let answer = Self.parse(raw) {
                    state = .answer(answer)
                } else {
                    state = .failed("Die Antwort war unvollständig.")
                }
            } catch FitnessBriefingError.network(let error as URLError) where error.code == .timedOut {
                state = .failed("Die Antwort hat zu lange gedauert. Versuch es gleich noch einmal.")
            } catch {
                state = .failed(error.localizedDescription)
            }
            guard let self, let index = self.messages.firstIndex(where: { $0.id == message.id }) else { return }
            if case .failed = state { Feedback.play(.error) }
            self.messages[index].state = state
        }
    }

    // MARK: Ziel anlegen (Teil 20)

    /// "Ich will im Dezember 10 km laufen" → Vorschlag mit "Ziel anlegen" (direkt, ohne Wartezeit).
    private func handleGoalIntent(_ text: String) -> Bool {
        guard !text.hasSuffix("?"), let preset = GoalIntentParser.parse(text) else { return false }
        remember(text)
        messages.append(AskMessage(question: text, topic: nil, state: .goal(AskGoalSuggestion(preset: preset))))
        return true
    }

    /// "Ziel anlegen": Frag AyriAI schließt, der Tab Training öffnet "Ziel anlegen" vorausgefüllt.
    func createGoal(_ id: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == id }),
              case .goal(var suggestion) = messages[index].state else { return }
        suggestion.status = .created
        messages[index].state = .goal(suggestion)
        let preset = suggestion.preset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            GoalStore.shared.request = .create(preset)
        }
    }

    // MARK: Training nachtragen (Teil 14b)

    /// Wartet auf die Details, nachdem "Ich möchte ein Training nachtragen" ohne Zeitangabe kam.
    private var awaitingLogDetails = false

    /// Index des offenen Entwurfs (noch nicht eingetragen/verworfen).
    private var openLogIndex: Int? {
        messages.lastIndex { message in
            if case .trainingLog(let log) = message.state { return log.status == .ready }
            return false
        }
    }

    /// Nachtragen statt Frage? Erkennt neue Einträge, Antworten auf die Rückfrage und Korrekturen am
    /// offenen Entwurf. Liefert `true`, wenn die Nachricht damit erledigt ist.
    private func handleTrainingLog(_ text: String) -> Bool {
        let isQuestion = text.hasSuffix("?")
        // Korrektur am offenen Entwurf ("Ende war 12:30", "es waren 4 Sätze").
        if let index = openLogIndex, !isQuestion, case .trainingLog(let open) = messages[index].state {
            messages[index].state = .trainingLog(withStatus(open, .superseded))
            startLog(text: text, base: open.draft)
            return true
        }
        if awaitingLogDetails {
            awaitingLogDetails = false
            startLog(text: text, base: nil)
            return true
        }
        guard TrainingLogParser.looksLikeLog(text) else { return false }
        if TrainingLogParser.hasTimeHint(text) {
            startLog(text: text, base: nil)
        } else {
            // Ohne Zeitangabe erst nachfragen – alles bleibt im Chat.
            awaitingLogDetails = true
            let answer = AskAnswer(
                text: "Gern! Was hast du wann gemacht? Zum Beispiel: „Heute 10:10 bis 12:10 Push, Bankdrücken 3×8 mit 80 kg“ oder „Gestern 45 Minuten laufen, 7 km“.",
                chart: nil, causes: [], closing: nil, sources: [], followups: []
            )
            messages.append(AskMessage(question: text, topic: nil, state: .answer(answer)))
        }
        return true
    }

    private func withStatus(_ log: AskTrainingLog, _ status: AskTrainingLog.Status) -> AskTrainingLog {
        var copy = log
        copy.status = status
        return copy
    }

    /// Text auswerten (AyriAI, sonst einfache Erkennung) und den Puls für den Zeitraum laden.
    private func startLog(text: String, base: TrainingLogDraft?) {
        let placeholder = AskTrainingLog(draft: base ?? TrainingLogDraft.empty(), status: .parsing)
        let message = AskMessage(question: text, topic: nil, state: .trainingLog(placeholder))
        messages.append(message)
        let templates = training?.templates ?? []
        let key = apiKeys?.geminiApiKey ?? ""
        Task { [weak self] in
            var hint: String?
            var draft: TrainingLogDraft?
            let now = Date()
            if APIKeySettingsStore.hasAnyKey {
                let prompt = base.map { TrainingLogParser.correctionPrompt(draft: $0, text: text, now: now, templates: templates) }
                    ?? TrainingLogParser.prompt(text: text, now: now, templates: templates)
                if let raw = try? await FitnessBriefingService.generateJSON(
                    prompt: prompt, apiKey: key, maxOutputTokens: 800, thinkingBudget: 0, timeout: 20, retryOnTimeout: false
                ) {
                    draft = TrainingLogParser.parse(json: raw, now: now)
                }
                if draft == nil { hint = "AyriAI war nicht erreichbar – grob erkannt, bitte kurz prüfen." }
            } else {
                hint = "Ohne AyriAI-Schlüssel grob erkannt – bitte kurz prüfen."
            }
            let result = draft ?? base.map { TrainingLogParser.applyLocally(text, to: $0, now: now, templates: templates) }
                ?? TrainingLogParser.parseLocally(text, now: now, templates: templates)
            guard let self else { return }
            self.updateLog(message.id) { log in
                log.draft = result
                log.hint = hint
                log.status = .loadingPulse
            }
            let pulse = await ActiveWorkoutController.shared.heartRateLookup?(result.start, result.end)
            self.updateLog(message.id) { log in
                log.heartRates = pulse?.samples ?? []
                log.fromGoogle = pulse?.fromGoogle ?? false
                log.status = .ready
            }
            Feedback.play(.soft)
        }
    }

    private func updateLog(_ id: UUID, _ change: (inout AskTrainingLog) -> Void) {
        guard let index = messages.firstIndex(where: { $0.id == id }),
              case .trainingLog(var log) = messages[index].state else { return }
        change(&log)
        messages[index].state = .trainingLog(log)
    }

    /// "Eintragen" im Chat.
    func saveTrainingLog(_ id: UUID) {
        guard let training, let index = messages.firstIndex(where: { $0.id == id }),
              case .trainingLog(let log) = messages[index].state, log.status == .ready, log.draft.isValid else { return }
        ActiveWorkoutController.shared.saveLog(log.draft, heartRates: log.heartRates, fromGoogle: log.fromGoogle, store: training, closing: false)
        messages[index].state = .trainingLog(withStatus(log, .saved))
    }

    func discardTrainingLog(_ id: UUID) {
        updateLog(id) { $0.status = .discarded }
    }

    /// Im Formular weiter bearbeiten (das Formular bleibt als eigener Weg bestehen).
    func editTrainingLogInForm(_ id: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == id }),
              case .trainingLog(let log) = messages[index].state else { return }
        messages[index].state = .trainingLog(withStatus(log, .discarded))
        ActiveWorkoutController.shared.openLog(draft: log.draft)
    }

    private func remember(_ question: String) {
        var list = recentQuestions.filter { $0 != question }
        list.insert(question, at: 0)
        recentQuestions = Array(list.prefix(Self.historyLimit))
        UserDefaults.standard.set(recentQuestions, forKey: Self.historyKey)
    }

    // MARK: Vorschläge

    /// Vier Vorschläge passend zur Lage: niedrigste Erholung der Woche, stagnierende Übung, Schlaf, Gewichtsziel.
    /// Mit Seiten-Kontext steht ein passender Vorschlag zuerst.
    func suggestions(for topic: AskTopic?) -> [AskSuggestion] {
        var list: [AskSuggestion] = []
        if let topic { list.append(topicSuggestion(topic)) }

        if let dataStore {
            let week = dataStore.recoveryHistory.suffix(7)
            if let low = week.min(by: { $0.recoveryScore < $1.recoveryScore }), week.count >= 3 {
                let day = Calendar.current.isDateInToday(low.date) ? "heute" : "am " + PremiumFormat.weekdayLong(low.date)
                list.append(AskSuggestion(icon: "heart", color: VelaColor.actionPrimary, text: "Warum war meine Erholung \(day) so niedrig?"))
            }
        }
        if let training {
            let progress = ExerciseProgress.cached(store: training)
            if let stagnant = progress.first(where: { $0.status == .stagnant }) {
                list.append(AskSuggestion(icon: "dumbbell", color: VelaColor.mood, text: "Warum stagniert „\(stagnant.name)“?"))
            } else if let recent = progress.max(by: { ($0.last?.date ?? .distantPast) < ($1.last?.date ?? .distantPast) }) {
                list.append(AskSuggestion(icon: "dumbbell", color: VelaColor.mood, text: "Wie entwickelt sich „\(recent.name)“?"))
            }
        }
        if let dataStore, dataStore.weeklySleepDebt() > 2 * 3600 {
            list.append(AskSuggestion(icon: "moon", color: VelaColor.accentRecovery, text: "Wie baue ich mein Schlafdefizit ab?"))
        } else {
            list.append(AskSuggestion(icon: "moon", color: VelaColor.accentRecovery, text: "Was kann ich heute für besseren Schlaf tun?"))
        }
        if let goals {
            list.append(AskSuggestion(icon: "scalemass", color: VelaColor.accentStrain, text: "Bin ich auf Kurs zu \(PremiumFormat.fix(goals.targetWeightKg, goals.targetWeightKg.rounded() == goals.targetWeightKg ? 0 : 1)) kg?"))
        }

        var seen = Set<String>()
        return list.filter { seen.insert($0.text).inserted }.prefix(4).map { $0 }
    }

    private func topicSuggestion(_ topic: AskTopic) -> AskSuggestion {
        let text: String
        switch topic {
        case .recovery:
            let value = dataStore?.todayRecovery.map { PremiumFormat.fix($0.recoveryScore, 0) + " %" }
            text = value.map { "Warum liegt meine Erholung heute bei \($0)?" } ?? "Was beeinflusst meine Erholung am meisten?"
        case .sleep: text = "Wie war mein Schlaf diese Woche?"
        case .strain: text = "Wie viel Belastung ist heute sinnvoll?"
        case .stress: text = "Wann war ich diese Woche am gestresstesten?"
        case .ayriAge: text = "Was senkt mein AyriAge am stärksten?"
        case .exercise(let name): text = "Wie steigere ich „\(name)“ weiter?"
        case .briefing: text = "Was heißt das Briefing konkret für heute?"
        }
        return AskSuggestion(icon: "sparkle", color: topic.color, text: text)
    }

    // MARK: Grafik-Daten

    /// Werte einer Kennzahl der letzten `days` Tage (älteste zuerst), `nil`-Tage fehlen.
    func series(metric: String, days: Int) -> [AskSeriesPoint] {
        guard let dataStore else { return [] }
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: Date())) ?? .distantPast

        func points<T>(_ items: [T], date: (T) -> Date, value: (T) -> Double?) -> [AskSeriesPoint] {
            items.compactMap { item in
                let day = date(item)
                guard day >= start, let value = value(item) else { return nil }
                return AskSeriesPoint(date: day, value: value)
            }
        }

        if metric.hasPrefix("e1rm:") {
            let name = String(metric.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            guard let training,
                  let progress = ExerciseProgress.cached(store: training)
                    .first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else { return [] }
            return points(progress.sessions, date: \.date, value: { $0.primaryValue })
        }
        switch metric {
        case "recovery": return points(dataStore.recoveryHistory, date: \.date, value: { $0.recoveryScore })
        case "hrv": return points(dataStore.recoveryHistory, date: \.date, value: \.heartRateVariability)
        case "rhr": return points(dataStore.recoveryHistory, date: \.date, value: \.restingHeartRate)
        case "weight": return points(dataStore.recoveryHistory, date: \.date, value: \.bodyWeightKg)
        case "sleep": return points(dataStore.sleepHistory, date: \.date, value: { $0.timeAsleep > 0 ? $0.sleepPerformanceScore : nil })
        case "sleepHours": return points(dataStore.sleepHistory, date: \.date, value: { $0.timeAsleep > 0 ? $0.timeAsleep / 3600 : nil })
        case "strain": return points(dataStore.strainHistory, date: \.date, value: { $0.strainScore })
        case "steps": return points(dataStore.strainHistory, date: \.date, value: \.steps)
        case "calories":
            // Teil 16: aus dem Ernährungstagebuch.
            return points(dataStore.strainHistory, date: \.date, value: { day in
                let kcal = NutritionStore.shared.totals(on: CheckInDay.key(day.date)).kcal
                return kcal > 0 ? kcal : nil
            })
        case "stress": return points(dataStore.stressHistory, date: \.date, value: \.average)
        default: return []
        }
    }

    static func metricInfo(_ metric: String) -> (label: String, unit: String, decimals: Int, color: Color) {
        if metric.hasPrefix("e1rm:") {
            return (String(metric.dropFirst(5)).trimmingCharacters(in: .whitespaces), "kg", 1, VelaColor.actionPrimary)
        }
        switch metric {
        case "recovery": return ("Erholung", "%", 0, VelaColor.actionPrimary)
        case "hrv": return ("HRV", "ms", 0, VelaColor.actionPrimary)
        case "rhr": return ("Ruhepuls", "bpm", 0, VelaColor.statusCritical)
        case "weight": return ("Gewicht", "kg", 1, VelaColor.accentStrain)
        case "sleep": return ("Schlafleistung", "%", 0, VelaColor.accentRecovery)
        case "sleepHours": return ("Schlafdauer", "h", 1, VelaColor.accentRecovery)
        case "strain": return ("Belastung", "", 1, VelaColor.accentStrain)
        case "steps": return ("Schritte", "", 0, VelaColor.accentRecovery)
        case "calories": return ("Kalorien", "kcal", 0, VelaColor.accentStrain)
        case "stress": return ("Stress", "", 1, VelaColor.accentStrain)
        default: return (metric, "", 0, VelaColor.accentRecovery)
        }
    }

    // MARK: Prompt

    private func makePrompt(question: String, topic: AskTopic?, before id: UUID) -> String {
        let previous = messages.prefix { $0.id != id }
        let earlier = previous.suffix(3).compactMap { message -> String? in
            guard case .answer(let answer) = message.state else { return nil }
            return "Frage: \(message.question)\nAntwort: \(answer.text) \(answer.closing ?? "")"
        }
        // Nur passende Daten: Themen der Frage plus die der bisherigen Unterhaltung (Folgefragen).
        var dataTopics = topics(for: question, topic: topic)
        if dataTopics != nil {
            for message in previous {
                guard let earlierTopics = topics(for: message.question, topic: message.topic) else {
                    dataTopics = nil
                    break
                }
                dataTopics?.formUnion(earlierTopics)
            }
        }
        let included = dataTopics.map { set in DataTopic.allCases.filter { set.contains($0) }.map(\.label).joined(separator: ", ") }
        var pageContext = ""
        if let topic {
            switch topic {
            case .briefing(let text):
                pageContext = "Der Nutzer fragt direkt zum heutigen Briefing nach. Briefing-Text: \"\(text)\""
            default:
                pageContext = "Der Nutzer fragt von der Seite „\(topic.title)“ aus – beziehe dich vorrangig darauf."
            }
        }
        let today = Self.isoDay.string(from: Date())

        return """
        Du bist AyriAI, der persönliche Gesundheits- und Trainingscoach der App Vela Health. Heute ist \(today).
        Regeln:
        - Antworte auf Deutsch, per "du", kurz: höchstens etwa 120 Wörter für text + closing + causes zusammen.
        - Beziehe dich immer auf konkrete Werte aus den Daten unten (mit Datum/Wochentag). Erfinde keine Werte; \
        fehlen Daten, sag das ehrlich.
        - Keine medizinischen Diagnosen. Wirken Werte gesundheitlich auffällig, ergänze in closing den Satz \
        "Bei Beschwerden ärztlich abklären."
        - Markiere die wichtigste Zahl in text mit **…**.
        \(pageContext.isEmpty ? "" : "- " + pageContext)

        DATEN (JSON; Spalten = Listen in der Reihenfolge von "date" bzw. "from", null = kein Wert; \
        die letzten 14 Tage im Detail, 90 Tage als Wochenmittel. \
        \(included.map { "Passend zur Frage enthalten: Erholung, Schlafscore, Belastung, " + $0 + ". Fehlt etwas für die Antwort, sag es kurz." } ?? "Alle Bereiche enthalten.")):
        \(contextJSON(topics: dataTopics))

        \(earlier.isEmpty ? "" : "BISHERIGE UNTERHALTUNG:\n" + earlier.joined(separator: "\n\n") + "\n")
        FRAGE: \(question)

        Antworte ausschließlich mit genau diesem JSON-Objekt:
        {"text": "1–3 Sätze", \
        "chart": {"type": "bars" | "line" | "none", "metric": "recovery|sleep|sleepHours|strain|hrv|rhr|steps|weight|calories|stress|e1rm:<Übungsname>", "range": "7d" | "14d" | "30d" | "90d", "highlight": ["YYYY-MM-DD"]}, \
        "causes": [{"icon": "moon|heart|flame|fork|bolt|drop|scale|dumbbell|walk|brain|clock|pulse", "text": "kurze Ursache mit Wert"}], \
        "closing": "ein Satz Fazit oder Hebel", \
        "sources": ["Datenquellen, z.B. Schlaf, HRV, Check-in 30.9."], \
        "followups": ["2–3 kurze Folgefragen, je höchstens 6 Wörter"]}
        chart nur, wenn eine Grafik die Antwort stützt (bars für bis 14 Tage, line für längere Verläufe), sonst "type": "none". \
        causes darf leer sein (höchstens 4).
        """
    }

    private static let isoDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// "30.9." – kurz für Wochenanfänge und Trainingslisten.
    private static let shortDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d.M."
        return formatter
    }()

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    // MARK: Nur passende Daten

    /// Datenblöcke, die je nach Frage mitgeschickt werden.
    enum DataTopic: String, CaseIterable {
        case sleep, recovery, vitals, strain, stress, weight, nutrition, steps, training, checkIns

        /// Benennung im Prompt, damit AyriAI weiß, was enthalten ist.
        var label: String {
            switch self {
            case .sleep: return "Schlaf"
            case .recovery: return "Erholung"
            case .vitals: return "HRV/Ruhepuls/Atemfrequenz"
            case .strain: return "Belastung"
            case .stress: return "Stress"
            case .weight: return "Gewicht"
            case .nutrition: return "Kalorien"
            case .steps: return "Schritte"
            case .training: return "Trainings und Übungen"
            case .checkIns: return "Check-ins"
            }
        }

        fileprivate var keywords: [String] {
            switch self {
            case .sleep: return ["schlaf", "geschlafen", "nacht", "bett", "aufwach", "wecker", "müde", "muede", "einschlaf", "tiefschlaf", "rem"]
            case .recovery: return ["erholung", "erholt", "recovery", "regener", "tagesform", "bereit"]
            case .vitals: return ["hrv", "variabil", "ruhepuls", "puls", "herz", "atem", "sauerstoff", "spo2", "temperatur", "vital"]
            case .strain: return ["belastung", "strain", "anstreng", "intensiv", "überlast", "ueberlast"]
            case .stress: return ["stress", "gestresst", "anspannung", "nervös", "nervoes", "entspann"]
            case .weight: return ["gewicht", "kilo", " kg", "abnehm", "zunehm", "waage", "bmi", "körperfett"]
            case .nutrition: return ["kalorie", "kcal", "essen", "ernähr", "ernaehr", "gegessen", "protein", "makro", "mahlzeit", "diät", "diaet"]
            case .steps: return ["schritt", "gehen", "spazier", "laufen am tag", "aktiv"]
            case .training: return ["train", "übung", "uebung", "kraft", "workout", "einheit", "bestwert", "satz", "sätze",
                                    "wiederholung", "e1rm", "lauf", "rad", "push", "pull", "bein", "bank", "kniebeuge",
                                    "kreuzheb", "stagn", "muskel", "gewichte", "sport", "fitness", "zone", "cardio", "rudern"]
            case .checkIns: return ["check-in", "checkin", "gefühl", "gefuehl", "stimmung", "muskelkater", "laune", "befinden"]
            }
        }

        /// Was zu einer Frage zu diesem Thema zusätzlich dazugehört.
        fileprivate var related: Set<DataTopic> {
            switch self {
            case .sleep: return [.sleep, .strain, .stress, .checkIns]
            case .recovery: return [.recovery, .sleep, .strain, .vitals, .checkIns]
            case .vitals: return [.vitals, .recovery, .sleep]
            case .strain: return [.strain, .recovery, .training, .sleep]
            case .stress: return [.stress, .sleep, .recovery, .checkIns]
            case .weight: return [.weight, .nutrition, .steps]
            case .nutrition: return [.nutrition, .weight, .steps]
            case .steps: return [.steps, .strain]
            case .training: return [.training, .strain, .recovery]
            case .checkIns: return [.checkIns, .sleep, .recovery]
            }
        }
    }

    /// Themen einer Frage (samt dazugehöriger Blöcke). `nil` = nichts erkannt → alles mitschicken.
    private func topics(for question: String, topic: AskTopic?) -> Set<DataTopic>? {
        var found = Set<DataTopic>()
        switch topic {
        case .sleep: found.insert(.sleep)
        case .recovery: found.insert(.recovery)
        case .strain: found.insert(.strain)
        case .stress: found.insert(.stress)
        case .exercise: found.insert(.training)
        case .briefing: found.formUnion([.recovery, .sleep, .strain, .checkIns])
        case .ayriAge: return nil            // AyriAge setzt sich aus allem zusammen
        case nil: break
        }
        let text = " " + question.lowercased()
        if text.contains("ayriage") || text.contains("körperalter") || text.contains("biologisch") { return nil }
        for candidate in DataTopic.allCases where candidate.keywords.contains(where: { text.contains($0) }) {
            found.insert(candidate)
        }
        if !found.contains(.training), let training {
            let names = Set(training.templates.map { $0.name.lowercased() }
                + training.history.prefix(30).flatMap { $0.exercises.map { $0.name.lowercased() } })
            if names.contains(where: { !$0.isEmpty && text.contains($0) }) { found.insert(.training) }
        }
        guard !found.isEmpty else { return nil }
        return found.reduce(into: Set<DataTopic>()) { $0.formUnion($1.related) }
    }

    /// Kompakte Zusammenfassung als Spalten (je Kennzahl eine Liste, Reihenfolge wie `date`). Immer dabei:
    /// Datum, Erholung, Schlafscore und Belastung der letzten 14 Tage, Wochenmittel dazu sowie Profil & Ziele.
    /// Alles Weitere nur, wenn es zu den Themen der Frage gehört (`nil` = alles). Termintitel nie.
    private func contextJSON(topics: Set<DataTopic>?) -> String {
        guard let dataStore else { return "{}" }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func has(_ topic: DataTopic) -> Bool { topics?.contains(topic) ?? true }
        func round(_ value: Double?, _ decimals: Int = 1) -> Any {
            guard let value else { return NSNull() }
            if decimals == 0 { return Int(value.rounded()) }
            let factor = pow(10, Double(decimals))
            return (value * factor).rounded() / factor
        }
        func key(_ date: Date) -> String { Self.isoDay.string(from: date) }
        func short(_ date: Date) -> String { Self.shortDay.string(from: date) }

        let sleepByDay = Dictionary(dataStore.sleepHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let recoveryByDay = Dictionary(dataStore.recoveryHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let strainByDay = Dictionary(dataStore.strainHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let stressByDay = Dictionary(dataStore.stressHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })

        let dates = stride(from: 13, through: 0, by: -1).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let sleeps: [SleepMetrics?] = dates.map { date in
            guard let sleep = sleepByDay[key(date)], sleep.timeAsleep > 0 else { return nil }
            return sleep
        }
        let recoveries: [RecoveryMetrics?] = dates.map { recoveryByDay[key($0)] }
        let strains: [StrainMetrics?] = dates.map { strainByDay[key($0)] }

        // Grundstock
        var days: [String: Any] = [:]
        days["date"] = dates.map { key($0) + " " + PremiumFormat.weekdayShort($0) }
        days["recovery"] = recoveries.map { round($0?.recoveryScore, 0) }
        days["sleepScore"] = sleeps.map { round($0?.sleepPerformanceScore, 0) }
        days["strain"] = strains.map { round($0?.strainScore) }

        if has(.vitals) {
            days["hrv"] = recoveries.map { round($0?.heartRateVariability, 0) }
            days["rhr"] = recoveries.map { round($0?.restingHeartRate, 0) }
            days["resp"] = recoveries.map { round($0?.respiratoryRate) }
        }
        if has(.weight) { days["weight"] = recoveries.map { round($0?.bodyWeightKg) } }
        if has(.sleep) {
            days["sleepH"] = sleeps.map { round($0.map { $0.timeAsleep / 3600 }) }
            days["needH"] = sleeps.map { round($0.map { $0.sleepNeed / 3600 }) }
            days["bed"] = sleeps.map { sleep -> Any in
                guard let bed = sleep?.bedTime else { return NSNull() }
                return Self.clock.string(from: bed)
            }
            days["wake"] = sleeps.map { sleep -> Any in
                guard let wake = sleep?.wakeTime else { return NSNull() }
                return Self.clock.string(from: wake)
            }
            days["deepPct"] = sleeps.map { round($0.map { $0.deepPercentage * 100 }, 0) }
            days["remPct"] = sleeps.map { round($0.map { $0.remPercentage * 100 }, 0) }
        }
        if has(.steps) { days["steps"] = strains.map { round($0?.steps, 0) } }
        if has(.nutrition) {
            // Teil 16: Ernährungstagebuch (logischer Tag) statt Apple-Health-Summe.
            let totals = dates.map { NutritionStore.shared.totals(on: key($0)) }
            days["kcalIn"] = totals.map { round($0.kcal > 0 ? $0.kcal : nil, 0) }
            days["proteinG"] = totals.map { round($0.kcal > 0 ? $0.protein : nil, 0) }
            days["kcalGoal"] = dates.map { round(NutritionGoals.shared.targets(on: key($0)).kcal, 0) }
        }
        if has(.stress) { days["stress"] = dates.map { round(stressByDay[key($0)]?.average) } }
        if has(.training) || has(.strain) {
            days["workouts"] = strains.map { strain -> Any in
                let names = strain?.workouts.map(\.activityName) ?? []
                if names.isEmpty { return NSNull() }
                return names.joined(separator: ", ")
            }
        }

        // 13 Wochen (90 Tage) als Mittelwerte, älteste zuerst.
        var weekStarts: [String] = []
        var weekly: [String: [Any]] = [:]
        for week in stride(from: 12, through: 0, by: -1) {
            guard let end = calendar.date(byAdding: .day, value: -week * 7, to: today),
                  let start = calendar.date(byAdding: .day, value: -6, to: end) else { continue }
            let recovery = dataStore.recoveryHistory.filter { $0.date >= start && $0.date <= end }
            let sleep = dataStore.sleepHistory.filter { $0.date >= start && $0.date <= end && $0.timeAsleep > 0 }
            let strain = dataStore.strainHistory.filter { $0.date >= start && $0.date <= end }
            guard !recovery.isEmpty || !sleep.isEmpty else { continue }
            func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : Statistics.mean(values) }
            weekStarts.append(short(start))
            weekly["recovery", default: []].append(round(mean(recovery.map(\.recoveryScore)), 0))
            weekly["sleepScore", default: []].append(round(mean(sleep.map(\.sleepPerformanceScore)), 0))
            weekly["strain", default: []].append(round(mean(strain.map(\.strainScore))))
            if has(.vitals) {
                weekly["hrv", default: []].append(round(mean(recovery.compactMap(\.heartRateVariability)), 0))
                weekly["rhr", default: []].append(round(mean(recovery.compactMap(\.restingHeartRate)), 0))
            }
            if has(.sleep) { weekly["sleepH", default: []].append(round(mean(sleep.map { $0.timeAsleep / 3600 }))) }
            if has(.steps) { weekly["steps", default: []].append(round(mean(strain.compactMap(\.steps)), 0)) }
            if has(.weight) { weekly["weight", default: []].append(round(recovery.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg)) }
        }
        var weeks: [String: Any] = ["from": weekStarts]
        for (field, values) in weekly { weeks[field] = values }

        var root: [String: Any] = ["last14Days": days, "weeks90Days": weeks]

        var profile: [String: Any] = ["sex": dataStore.userProfile.biologicalSex.rawValue]
        if let age = dataStore.userProfile.age { profile["age"] = age }
        if has(.sleep) { profile["sleepNeedBaseH"] = round(dataStore.userProfile.baselineSleepNeed / 3600) }
        if let goals {
            if has(.weight) { profile["goalWeightKg"] = goals.targetWeightKg }
            if has(.steps) { profile["goalSteps"] = goals.targetSteps }
            if has(.training) { profile["goalWorkoutsPerWeek"] = goals.targetWeeklyWorkouts }
            if has(.sleep) { profile["goalSleepH"] = goals.targetSleepHours }
        }
        if has(.nutrition) {
            let goals = NutritionGoals.shared
            let todayTargets = goals.targets(on: NutritionStore.dayKey(for: Date()))
            let eaten = NutritionStore.shared.totals(on: NutritionStore.dayKey(for: Date()))
            profile["goalKcal"] = Int(todayTargets.kcal)
            profile["goalProteinG"] = Int(todayTargets.protein)
            profile["nutritionGoal"] = goals.settings.goal.title
            if goals.settings.goal != .maintain { profile["paceKgPerWeek"] = goals.settings.paceKg }
            profile["todayEaten"] = [
                "kcal": Int(eaten.kcal), "proteinG": Int(eaten.protein), "carbsG": Int(eaten.carbs), "fatG": Int(eaten.fat),
            ]
            if let plan = goals.plan {
                profile["expenditureKcal"] = Int(plan.expenditure)
                if let trend = plan.trendWeightKg { profile["trendWeightKg"] = round(trend) }
            }
            if let note = goals.settings.adjustmentNote { profile["weeklyAdjustment"] = note.replacingOccurrences(of: "**", with: "") }
        }
        root["profile"] = profile

        if has(.checkIns), let checkIns {
            let cutoff = calendar.date(byAdding: .day, value: -7, to: today) ?? today
            let recent = checkIns.entries.filter { $0.savedAt >= cutoff }
            if !recent.isEmpty {
                root["checkIns"] = Dictionary(recent.map { ($0.day, CheckInText.promptSummary(for: $0)) }, uniquingKeysWith: { $1 })
            }
        }

        if has(.training), let training {
            let cutoff = calendar.date(byAdding: .day, value: -30, to: today) ?? today
            let rows = WorkoutDisplayEntry.rows(history: training.history)
                .filter { $0.date >= cutoff }
                .prefix(20)
            root["trainings30Days"] = rows.map { row -> String in
                var text = "\(short(row.date)) \(row.title) \(row.durationMinutes) min"
                if let rpe = row.rpe { text += " RPE \(rpe)" }
                return text
            }
            let exercises = ExerciseProgress.cached(store: training)
                .sorted { ($0.last?.date ?? .distantPast) > ($1.last?.date ?? .distantPast) }
                .prefix(8)
            root["exercises"] = exercises.map { progress -> String in
                let value = progress.last.map { PremiumFormat.fix($0.primaryValue, 1) } ?? "–"
                let unit = progress.isBodyweight ? "Wdh." : "kg e1RM"
                let last = progress.last.map { short($0.date) } ?? "–"
                return "\(progress.name): \(value) \(unit), \(progress.sessions.count) Einheiten, zuletzt \(last), \(progress.status.badge ?? "normal")"
            }
        }

        guard let data = try? JSONSerialization.data(withJSONObject: root),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    // MARK: Antwort lesen

    /// Bisher empfangener Wert von "text" aus einer noch unvollständigen JSON-Antwort (fürs Streaming).
    static func partialText(in raw: String) -> String? {
        guard let key = raw.range(of: "\"text\""),
              let colon = raw[key.upperBound...].firstIndex(of: ":"),
              let quote = raw[raw.index(after: colon)...].firstIndex(of: "\""),
              raw[raw.index(after: colon)..<quote].allSatisfy(\.isWhitespace) else { return nil }
        var result = ""
        var index = raw.index(after: quote)
        var escaping = false
        while index < raw.endIndex {
            let character = raw[index]
            if escaping {
                escaping = false
                switch character {
                case "n": result.append("\n")
                case "t": result.append("\t")
                case "u":
                    // \uXXXX – nur übernehmen, wenn alle vier Stellen schon da sind.
                    let hexStart = raw.index(after: index)
                    guard let hexEnd = raw.index(hexStart, offsetBy: 4, limitedBy: raw.endIndex),
                          let value = UInt32(raw[hexStart..<hexEnd], radix: 16),
                          let scalar = Unicode.Scalar(value) else { return result }
                    result.unicodeScalars.append(scalar)
                    index = raw.index(before: hexEnd)
                default: result.append(character)
                }
            } else if character == "\\" {
                escaping = true
            } else if character == "\"" {
                break
            } else {
                result.append(character)
            }
            index = raw.index(after: index)
        }
        return result
    }

    static func parse(_ raw: String) -> AskAnswer? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") {
            text = String(text[start...end])
        }
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let body = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty
        else { return nil }

        var chart: AskAnswer.Chart?
        if let raw = json["chart"] as? [String: Any],
           let type = raw["type"] as? String, type == "bars" || type == "line",
           let metric = raw["metric"] as? String, !metric.isEmpty {
            let range = (raw["range"] as? String) ?? "7d"
            let days = Int(range.filter(\.isNumber)) ?? 7
            chart = AskAnswer.Chart(
                kind: type == "bars" ? .bars : .line,
                metric: metric,
                days: min(90, max(3, days)),
                highlight: (raw["highlight"] as? [String]) ?? []
            )
        }
        let causes = ((json["causes"] as? [[String: Any]]) ?? []).prefix(4).compactMap { item -> AskAnswer.Cause? in
            guard let text = (item["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return AskAnswer.Cause(icon: symbol(for: item["icon"] as? String), text: text)
        }
        let closing = (json["closing"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AskAnswer(
            text: body,
            chart: chart,
            causes: Array(causes),
            closing: closing?.isEmpty == false ? closing : nil,
            sources: ((json["sources"] as? [String]) ?? []).filter { !$0.isEmpty },
            followups: Array(((json["followups"] as? [String]) ?? []).filter { !$0.isEmpty }.prefix(3))
        )
    }

    /// Symbolname zu den Icon-Stichworten aus dem Prompt.
    private static func symbol(for keyword: String?) -> String {
        switch keyword {
        case "moon": return "moon"
        case "heart": return "heart"
        case "flame": return "flame"
        case "fork": return "fork.knife"
        case "bolt": return "bolt"
        case "drop": return "drop"
        case "scale": return "scalemass"
        case "dumbbell": return "dumbbell"
        case "walk": return "figure.walk"
        case "brain": return "brain.head.profile"
        case "clock": return "clock"
        case "pulse": return "waveform.path.ecg"
        default: return "sparkle"
        }
    }
}

// MARK: - Einstieg von überall

/// Öffnet Frag AyriAI (optional mit Seiten-Kontext). Von `askAyriPresenter()` in die Umgebung gelegt.
struct AskAyriAction {
    let open: (AskTopic?) -> Void

    func callAsFunction(_ topic: AskTopic? = nil) { open(topic) }
}

private struct AskAyriActionKey: EnvironmentKey {
    static let defaultValue: AskAyriAction? = nil
}

private struct AskAyriModelKey: EnvironmentKey {
    static let defaultValue: AskAyriModel? = nil
}

extension EnvironmentValues {
    var askAyri: AskAyriAction? {
        get { self[AskAyriActionKey.self] }
        set { self[AskAyriActionKey.self] = newValue }
    }

    var askAyriModel: AskAyriModel? {
        get { self[AskAyriModelKey.self] }
        set { self[AskAyriModelKey.self] = newValue }
    }
}
