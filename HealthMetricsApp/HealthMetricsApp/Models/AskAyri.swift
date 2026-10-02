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
        case .sleep: return AppPalette.accentBlue
        case .recovery: return AppPalette.fillSuccess
        case .strain: return AppPalette.accentCoral
        case .stress: return AppPalette.lilac
        case .ayriAge: return AppPalette.age
        case .exercise: return AppPalette.fillSuccess
        case .briefing: return AppPalette.accentBlue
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

struct AskMessage: Identifiable, Equatable {
    enum State: Equatable {
        case thinking
        case answer(AskAnswer)
        case failed(String)
    }

    let id = UUID()
    let question: String
    let topic: AskTopic?
    var state: State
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
    private weak var nutrition: NutritionGoalStore?
    private weak var checkIns: CheckInStore?
    private weak var apiKeys: APIKeySettingsStore?

    init() {
        recentQuestions = UserDefaults.standard.stringArray(forKey: Self.historyKey) ?? []
    }

    /// Die Stores leben in `DashboardView` – hier nur schwach referenziert.
    func configure(dataStore: HealthKitDataStore, training: TrainingAvatarStore, goals: FitnessGoalsStore,
                   nutrition: NutritionGoalStore, checkIns: CheckInStore, apiKeys: APIKeySettingsStore) {
        self.dataStore = dataStore
        self.training = training
        self.goals = goals
        self.nutrition = nutrition
        self.checkIns = checkIns
        self.apiKeys = apiKeys
    }

    var isThinking: Bool { messages.contains { $0.state == .thinking } }

    // MARK: Fragen

    func ask(_ question: String, topic: AskTopic?) {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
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
                let raw = try await FitnessBriefingService.generateJSON(prompt: prompt, apiKey: key, maxOutputTokens: 2000)
                if let answer = Self.parse(raw) {
                    state = .answer(answer)
                } else {
                    state = .failed("Die Antwort war unvollständig.")
                }
            } catch {
                state = .failed(error.localizedDescription)
            }
            guard let self, let index = self.messages.firstIndex(where: { $0.id == message.id }) else { return }
            if case .failed = state { Feedback.play(.error) }
            self.messages[index].state = state
        }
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
                list.append(AskSuggestion(icon: "heart", color: AppPalette.fillSuccess, text: "Warum war meine Erholung \(day) so niedrig?"))
            }
        }
        if let training {
            let progress = ExerciseProgress.build(history: training.history, templates: training.templates)
            if let stagnant = progress.first(where: { $0.status == .stagnant }) {
                list.append(AskSuggestion(icon: "dumbbell", color: AppPalette.age, text: "Warum stagniert „\(stagnant.name)“?"))
            } else if let recent = progress.max(by: { ($0.last?.date ?? .distantPast) < ($1.last?.date ?? .distantPast) }) {
                list.append(AskSuggestion(icon: "dumbbell", color: AppPalette.age, text: "Wie entwickelt sich „\(recent.name)“?"))
            }
        }
        if let dataStore, dataStore.weeklySleepDebt() > 2 * 3600 {
            list.append(AskSuggestion(icon: "moon", color: AppPalette.accentBlue, text: "Wie baue ich mein Schlafdefizit ab?"))
        } else {
            list.append(AskSuggestion(icon: "moon", color: AppPalette.accentBlue, text: "Was kann ich heute für besseren Schlaf tun?"))
        }
        if let goals {
            list.append(AskSuggestion(icon: "scalemass", color: AppPalette.accentCoral, text: "Bin ich auf Kurs zu \(PremiumFormat.fix(goals.targetWeightKg, goals.targetWeightKg.rounded() == goals.targetWeightKg ? 0 : 1)) kg?"))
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
                  let progress = ExerciseProgress.build(history: training.history, templates: training.templates)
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
        case "calories": return points(dataStore.strainHistory, date: \.date, value: \.reliableDietaryEnergyConsumed)
        case "stress": return points(dataStore.stressHistory, date: \.date, value: \.average)
        default: return []
        }
    }

    static func metricInfo(_ metric: String) -> (label: String, unit: String, decimals: Int, color: Color) {
        if metric.hasPrefix("e1rm:") {
            return (String(metric.dropFirst(5)).trimmingCharacters(in: .whitespaces), "kg", 1, AppPalette.fillSuccess)
        }
        switch metric {
        case "recovery": return ("Erholung", "%", 0, AppPalette.fillSuccess)
        case "hrv": return ("HRV", "ms", 0, AppPalette.fillSuccess)
        case "rhr": return ("Ruhepuls", "bpm", 0, AppPalette.accentRed)
        case "weight": return ("Gewicht", "kg", 1, AppPalette.accentCoral)
        case "sleep": return ("Schlafleistung", "%", 0, AppPalette.accentBlue)
        case "sleepHours": return ("Schlafdauer", "h", 1, AppPalette.accentBlue)
        case "strain": return ("Belastung", "", 1, AppPalette.accentCoral)
        case "steps": return ("Schritte", "", 0, AppPalette.accentBlue)
        case "calories": return ("Kalorien", "kcal", 0, AppPalette.accentCoral)
        case "stress": return ("Stress", "", 1, AppPalette.lilac)
        default: return (metric, "", 0, AppPalette.accentBlue)
        }
    }

    // MARK: Prompt

    private func makePrompt(question: String, topic: AskTopic?, before id: UUID) -> String {
        let earlier = messages.prefix { $0.id != id }.suffix(4).compactMap { message -> String? in
            guard case .answer(let answer) = message.state else { return nil }
            return "Frage: \(message.question)\nAntwort: \(answer.text) \(answer.closing ?? "")"
        }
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

        DATEN (JSON, Werte pro Tag; 90 Tage als Wochenmittel, die letzten 14 Tage im Detail):
        \(contextJSON())

        \(earlier.isEmpty ? "" : "BISHERIGE UNTERHALTUNG:\n" + earlier.joined(separator: "\n\n") + "\n")
        FRAGE: \(question)

        Antworte ausschließlich mit genau diesem JSON-Objekt:
        {"text": "1–3 Sätze", \
        "chart": {"type": "bars" | "line" | "none", "metric": "recovery|sleep|sleepHours|strain|hrv|rhr|steps|weight|calories|stress|e1rm:<Übungsname>", "range": "7d" | "14d" | "30d" | "90d", "highlight": ["YYYY-MM-DD"]}, \
        "causes": [{"icon": "moon|heart|flame|fork|bolt|drop|scale|dumbbell|walk|brain|clock|pulse", "text": "kurze Ursache mit Wert"}], \
        "closing": "ein Satz Fazit oder Hebel", \
        "sources": ["Datenquellen, z.B. Schlaf, HRV, Check-in 30.9."], \
        "followups": ["2–3 kurze Folgefragen"]}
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

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// Kompakte Zusammenfassung: Profil & Ziele, 14 Tage im Detail, 13 Wochenmittel, Check-ins, Trainings,
    /// Übungen. Termintitel werden nie mitgeschickt.
    private func contextJSON() -> String {
        guard let dataStore else { return "{}" }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func round(_ value: Double?, _ decimals: Int = 1) -> Any {
            guard let value else { return NSNull() }
            let factor = pow(10, Double(decimals))
            return (value * factor).rounded() / factor
        }
        func key(_ date: Date) -> String { Self.isoDay.string(from: date) }

        let sleepByDay = Dictionary(dataStore.sleepHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let recoveryByDay = Dictionary(dataStore.recoveryHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let strainByDay = Dictionary(dataStore.strainHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })
        let stressByDay = Dictionary(dataStore.stressHistory.map { (key($0.date), $0) }, uniquingKeysWith: { $1 })

        var days: [[String: Any]] = []
        for offset in stride(from: 13, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let day = key(date)
            let sleep = sleepByDay[day]
            let recovery = recoveryByDay[day]
            let strain = strainByDay[day]
            var entry: [String: Any] = ["date": day, "weekday": PremiumFormat.weekdayShort(date)]
            entry["recovery"] = round(recovery?.recoveryScore, 0)
            entry["hrv"] = round(recovery?.heartRateVariability, 0)
            entry["rhr"] = round(recovery?.restingHeartRate, 0)
            entry["resp"] = round(recovery?.respiratoryRate)
            entry["weight"] = round(recovery?.bodyWeightKg)
            if let sleep, sleep.timeAsleep > 0 {
                entry["sleepScore"] = round(sleep.sleepPerformanceScore, 0)
                entry["sleepHours"] = round(sleep.timeAsleep / 3600, 2)
                entry["sleepNeedHours"] = round(sleep.sleepNeed / 3600, 2)
                if let bed = sleep.bedTime { entry["bedtime"] = Self.clock.string(from: bed) }
                if let wake = sleep.wakeTime { entry["wake"] = Self.clock.string(from: wake) }
                entry["deepPct"] = round(sleep.deepPercentage * 100, 0)
                entry["remPct"] = round(sleep.remPercentage * 100, 0)
            }
            entry["strain"] = round(strain?.strainScore)
            entry["steps"] = round(strain?.steps, 0)
            entry["kcalIn"] = round(strain?.reliableDietaryEnergyConsumed, 0)
            entry["stress"] = round(stressByDay[day]?.average)
            if let workouts = strain?.workouts, !workouts.isEmpty {
                entry["workouts"] = workouts.map { $0.activityName }
            }
            days.append(entry)
        }

        var weeks: [[String: Any]] = []
        for week in stride(from: 12, through: 0, by: -1) {
            guard let end = calendar.date(byAdding: .day, value: -week * 7, to: today),
                  let start = calendar.date(byAdding: .day, value: -6, to: end) else { continue }
            let inRange: (Date) -> Bool = { $0 >= start && $0 <= end }
            let recovery = dataStore.recoveryHistory.filter { inRange($0.date) }
            let sleep = dataStore.sleepHistory.filter { inRange($0.date) && $0.timeAsleep > 0 }
            let strain = dataStore.strainHistory.filter { inRange($0.date) }
            guard !recovery.isEmpty || !sleep.isEmpty else { continue }
            func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : Statistics.mean(values) }
            weeks.append([
                "from": key(start),
                "recovery": round(mean(recovery.map(\.recoveryScore)), 0),
                "hrv": round(mean(recovery.compactMap(\.heartRateVariability)), 0),
                "rhr": round(mean(recovery.compactMap(\.restingHeartRate)), 0),
                "sleepHours": round(mean(sleep.map { $0.timeAsleep / 3600 }), 2),
                "sleepScore": round(mean(sleep.map(\.sleepPerformanceScore)), 0),
                "strain": round(mean(strain.map(\.strainScore))),
                "steps": round(mean(strain.compactMap(\.steps)), 0),
                "weight": round(recovery.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg),
            ])
        }

        var root: [String: Any] = ["last14Days": days, "weeklyAverages90Days": weeks]
        var profile: [String: Any] = [:]
        if let age = dataStore.userProfile.age { profile["age"] = age }
        profile["sex"] = dataStore.userProfile.biologicalSex.rawValue
        profile["baselineSleepNeedHours"] = round(dataStore.userProfile.baselineSleepNeed / 3600, 2)
        if let goals {
            var goalValues: [String: Any] = [
                "weightKg": goals.targetWeightKg,
                "stepsPerDay": goals.targetSteps,
                "workoutsPerWeek": goals.targetWeeklyWorkouts,
                "sleepHours": goals.targetSleepHours,
            ]
            if let calories = nutrition?.calorieGoal { goalValues["caloriesPerDay"] = calories }
            profile["goals"] = goalValues
        }
        root["profile"] = profile

        if let checkIns {
            let cutoff = calendar.date(byAdding: .day, value: -14, to: today) ?? today
            root["checkIns"] = checkIns.entries
                .filter { ($0.savedAt) >= cutoff }
                .map { ["day": $0.day, "summary": CheckInText.promptSummary(for: $0)] }
        }
        if let training {
            let cutoff = calendar.date(byAdding: .day, value: -30, to: today) ?? today
            root["trainings30Days"] = WorkoutDisplayEntry.combined(history: training.history, activities: dataStore.strainHistory.flatMap(\.workouts))
                .filter { $0.date >= cutoff }
                .prefix(30)
                .map { row -> [String: Any] in
                    var item: [String: Any] = ["date": key(row.date), "title": row.title, "minutes": row.durationMinutes]
                    if let rpe = row.rpe { item["rpe"] = rpe }
                    return item
                }
            root["exercises"] = ExerciseProgress.build(history: training.history, templates: training.templates)
                .sorted { ($0.last?.date ?? .distantPast) > ($1.last?.date ?? .distantPast) }
                .prefix(10)
                .map { progress -> [String: Any] in
                    var item: [String: Any] = [
                        "name": progress.name,
                        "status": progress.status.badge ?? "normal",
                        "sessions": progress.sessions.count,
                        "lastValue": round(progress.last?.primaryValue),
                        "unit": progress.isBodyweight ? "Wdh." : "kg e1RM",
                    ]
                    if let last = progress.last { item["lastDate"] = key(last.date) }
                    return item
                }
        }

        guard let data = try? JSONSerialization.data(withJSONObject: root),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    // MARK: Antwort lesen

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
