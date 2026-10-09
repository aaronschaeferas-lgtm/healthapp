import Foundation

/// Alles, was die Wochenplanung (Teil 10) über den Nutzer weiß – kompakt für den Prompt und als Grundlage
/// für den regelbasierten Fallback-Planer.
struct WeekPlanInput {
    struct Template: Equatable {
        let name: String
        let type: WorkoutType
        let exerciseNames: [String]
    }

    struct HistoryItem {
        let date: Date
        let type: WorkoutType
        let title: String
        let minutes: Int
        let rpe: Int?
    }

    var weekStart: Date
    var sessionsPerWeek: Int
    var targetWeightKg: Double?
    var currentWeightKg: Double?
    var stepsPerDay: Int
    var averageSteps: Double?
    var templates: [Template]
    var history: [HistoryItem]
    var recoveryAverage7: Double?
    var recoveryTrend: String
    var hrvTrend: String
    var stagnating: [String]
    /// `nil` = kein Kalenderzugriff.
    var busy: [BusyDay]?
    /// Bevorzugte Zeitfenster (Minuten seit Mitternacht).
    var preferredTimes: [ClosedRange<Int>]
    /// Summe der Tagesbelastung der letzten 7 Tage (für "Σ … · letzte Woche …").
    var lastWeekLoad: Double?
    var maxSessionMin = 75
    var bufferMin = 30
    /// Termintitel an AyriAI senden (Datenschutz-Schalter, Standard aus).
    var sendTitles = false
    /// Teil 20: feste Einheiten aus dem Ziel-Plan – zählen zum Wochenziel, Kraft und Rest kommen drumherum.
    var fixed: [WeekPlan.Session] = []
    /// Teil 20: Erholungswoche nach einem Ziel-Event (höchstens 3 lockere Einheiten).
    var recoveryWeek = false

    /// Einheiten, die noch zu planen sind (Wochenziel minus feste Ziel-Einheiten).
    var openSessionCount: Int { max(0, min(7, sessionsPerWeek) - fixed.count) }

    /// Obergrenze für die Antwort von AyriAI (nur mit festen Einheiten bzw. in der Erholungswoche).
    var maxPlannedSessions: Int? {
        if recoveryWeek { return min(3, openSessionCount) }
        return fixed.isEmpty ? nil : openSessionCount
    }

    var strengthTemplates: [Template] { templates.filter { $0.type == .kraft } }
    var cardioTemplates: [Template] { templates.filter { $0.type.group == .cardio } }
    var mobilityTemplate: Template? { templates.first { $0.type == .yoga } }

    func busyDay(_ date: Date) -> BusyDay? {
        busy?.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    var days: [Date] { (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) } }
}

/// Wunsch aus dem Anpassen-Schritt ("Mehr Ausdauer" …) – geht als zusätzliche Anweisung an die API und
/// steuert auch den Fallback.
enum WeekPlanWish: String, CaseIterable, Identifiable {
    case replan, moreCardio, shorter, mornings
    var id: String { rawValue }

    var label: String {
        switch self {
        case .replan: return "Neu planen"
        case .moreCardio: return "Mehr Ausdauer"
        case .shorter: return "Kürzere Einheiten"
        case .mornings: return "Morgens trainieren"
        }
    }

    var instruction: String? {
        switch self {
        case .replan: return "Erstelle eine neue Variante des Plans."
        case .moreCardio: return "Der Nutzer wünscht mehr Ausdauer: ersetze eine Krafteinheit durch Ausdauer oder ergänze lockere Ausdauer."
        case .shorter: return "Der Nutzer wünscht kürzere Einheiten: maximal 45 Minuten pro Einheit."
        case .mornings: return "Der Nutzer möchte morgens trainieren: Einheiten möglichst zwischen 06:00 und 09:00."
        }
    }
}

enum WeekPlanner {
    // MARK: - Analyse-Zeilen

    struct Fact {
        let title: String
        let detail: String
    }

    static func facts(_ input: WeekPlanInput) -> [Fact] {
        let calendar = Calendar.current
        let fourWeeksAgo = calendar.date(byAdding: .day, value: -28, to: input.weekStart) ?? input.weekStart
        let recent = input.history.filter { $0.date >= fourWeeksAgo && $0.date < input.weekStart }
        let perWeek = Double(recent.count) / 4

        let trendWord: String
        switch input.recoveryTrend {
        case "up": trendWord = "steigend"
        case "down": trendWord = "fallend"
        default: trendWord = "stabil"
        }
        let recoveryText = input.recoveryAverage7.map { "\(trendWord) · Ø \(Int($0.rounded())) % letzte Woche" } ?? "noch keine Erholungswerte"

        let calendarText: String
        if let busy = input.busy {
            let count = busy.reduce(0) { $0 + $1.slots.count + $1.allDayTitles.count }
            let evenings = busy.filter(\.eveningBusy).count
            calendarText = "\(count) Termine · \(evenings) \(evenings == 1 ? "Abend" : "Abende") belegt"
        } else {
            calendarText = "Kein Kalenderzugriff – ich plane frei"
        }

        var goals = ["\(input.sessionsPerWeek)× Training"]
        if let target = input.targetWeightKg { goals.append("\(PremiumFormat.fix(target, target.rounded() == target ? 0 : 1)) kg") }
        goals.append("\(PremiumFormat.num(Double(input.stepsPerDay))) Schritte")

        let names = input.templates.map(\.name)
        return [
            Fact(title: "Letzte 4 Wochen ausgewertet", detail: "\(recent.count) Einheiten · Ø \(PremiumFormat.fix(perWeek)) pro Woche"),
            Fact(title: "Erholung im Trend", detail: recoveryText),
            Fact(title: "Kalender KW \(Calendar(identifier: .iso8601).component(.weekOfYear, from: input.weekStart)) gelesen", detail: calendarText),
            Fact(title: "Deine Ziele", detail: goals.joined(separator: " · ")),
            Fact(title: "Routinen & Vorlagen", detail: names.isEmpty ? "Noch keine Vorlagen – ich nutze Standards" : names.prefix(5).joined(separator: " · ")),
        ]
    }

    // MARK: - Prompt

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func dayString(_ date: Date) -> String { dayFormatter.string(from: date) }

    static func contextJSON(_ input: WeekPlanInput) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: input.weekStart) ?? input.weekStart
        var goals: [String: Any] = ["sessionsPerWeek": input.sessionsPerWeek, "stepsPerDay": input.stepsPerDay]
        if let target = input.targetWeightKg { goals["targetWeightKg"] = target }
        if let current = input.currentWeightKg { goals["currentWeightKg"] = (current * 10).rounded() / 10 }
        if let steps = input.averageSteps { goals["averageStepsLast7"] = Int(steps.rounded()) }

        let preferred = input.preferredTimes.map { "\(WeekPlan.timeText($0.lowerBound))-\(WeekPlan.timeText($0.upperBound))" }
        let routines: [String: Any] = [
            "templates": input.strengthTemplates.map(\.name),
            "cardio": input.cardioTemplates.map(\.name),
            "mobility": input.mobilityTemplate != nil,
            "preferredTimes": preferred,
            "maxSessionMin": input.maxSessionMin,
            "bufferMin": input.bufferMin,
        ]

        let calendar = Calendar.current
        let fourWeeksAgo = calendar.date(byAdding: .day, value: -28, to: input.weekStart) ?? input.weekStart
        let history: [[String: Any]] = input.history
            .filter { $0.date >= fourWeeksAgo }
            .suffix(24)
            .map { item in
                var entry: [String: Any] = ["date": dayString(item.date), "type": typeKey(item.type), "template": item.title, "min": item.minutes]
                if let rpe = item.rpe { entry["rpe"] = rpe }
                return entry
            }

        var lastPerTemplate: [String: String] = [:]
        for item in input.history.sorted(by: { $0.date < $1.date }) where input.templates.contains(where: { $0.name == item.title }) {
            lastPerTemplate[item.title] = dayString(item.date)
        }

        var recovery: [String: Any] = ["trend": input.recoveryTrend, "hrvTrend": input.hrvTrend]
        if let average = input.recoveryAverage7 { recovery["avgLast7"] = Int(average.rounded()) }

        var calendarEntries: [[String: Any]] = []
        for day in input.busy ?? [] {
            var entry: [String: Any] = [
                "date": dayString(day.date),
                "busy": day.slots.map { [WeekPlan.timeText($0.start), WeekPlan.timeText(min($0.end, 24 * 60 - 1))] },
            ]
            if input.sendTitles {
                entry["titles"] = day.slots.map(\.title) + day.allDayTitles
            } else if !day.allDayTitles.isEmpty {
                // Ohne Titel nur der Hinweis, dass ein ganztägiger Termin ansteht.
                entry["allDay"] = day.allDayTitles.count
            }
            calendarEntries.append(entry)
        }

        var context: [String: Any] = [
            "week": ["kw": Calendar(identifier: .iso8601).component(.weekOfYear, from: input.weekStart), "start": dayString(input.weekStart), "end": dayString(end)],
            "goals": goals,
            "routines": routines,
            "history": ["last4Weeks": history],
            "recovery": recovery,
            "strength": ["stagnating": input.stagnating, "lastSessionPerTemplate": lastPerTemplate],
            "calendar": input.busy == nil ? "kein Zugriff – Zeiten frei wählbar" as Any : calendarEntries as Any,
        ]
        if !input.fixed.isEmpty {
            context["fixedSessions"] = input.fixed.map { session -> [String: Any] in
                ["date": dayString(session.date), "start": session.startText, "durationMin": session.durationMin,
                 "type": typeKey(session.type), "title": session.template, "key": session.goal?.key ?? false]
            }
            context["sessionsToPlan"] = input.openSessionCount
        }
        guard let data = try? JSONSerialization.data(withJSONObject: context, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    static func prompt(_ input: WeekPlanInput, wish: WeekPlanWish?) -> String {
        var text = """
        Du bist AyriAI, ein persönlicher Trainings-Coach. Plane die Trainingswoche des Nutzers. \
        Halte das Wochenziel (sessionsPerWeek) ein, plane nur in freien Zeiten mit mindestens bufferMin \
        Minuten Puffer vor und nach Terminen, bevorzuge preferredTimes, höchstens eine Einheit pro Tag, \
        keine zwei harten Krafteinheiten an aufeinanderfolgenden Tagen, gleiche Vorlage bzw. Muskelgruppe \
        frühestens nach 48 Stunden, berücksichtige den Erholungstrend, das Zielgewicht (Ausdauer und \
        Alltagsbewegung) und das Schritte-Ziel (kurze Spaziergänge als "extras" in Mittagslücken). \
        Nutze die Vorlagennamen aus "templates" bzw. "cardio" als "template". Begründungen ("reason") \
        kurz auf Deutsch (max. 6 Wörter, z.B. "nach den Meetings · Brust & Schulter"). "headline" ist ein \
        kurzer deutscher Satz (max. 7 Wörter). "rules" sind 3–5 kurze deutsche Sätze, warum der Plan so ist. \
        "plannedLoad" sind 7 Werte (Mo–So) auf der Belastungsskala 0–21 inklusive Alltag.
        Erlaubte "type"-Werte: kraft, laufen, rad, schwimmen, hiit, mobility, gehen. \
        Erlaubte "intensity"-Werte: hoch, mittel, locker.

        Kontext:
        \(contextJSON(input))

        Antworte ausschließlich mit JSON nach diesem Schema:
        {"headline": "...", "sessions": [{"date": "YYYY-MM-DD", "start": "HH:MM", "durationMin": 60, "type": "kraft", "template": "Push", "intensity": "hoch", "reason": "..."}], \
        "restDays": [{"date": "YYYY-MM-DD", "reason": "..."}], "extras": [{"date": "YYYY-MM-DD", "kind": "walk", "start": "HH:MM", "durationMin": 20}], \
        "rules": ["..."], "plannedLoad": [0, 0, 0, 0, 0, 0, 0]}
        """
        if !input.fixed.isEmpty {
            text += """

            Feste Einheiten: "fixedSessions" kommen aus dem Ziel-Plan des Nutzers und stehen schon fest – nicht \
            in "sessions" wiederholen. Sie zählen zum Wochenziel; plane genau "sessionsToPlan" weitere Einheiten \
            an anderen Tagen. Keine harte Kraft (vor allem Beine) am Tag vor oder nach einer festen Einheit mit \
            "key": true.
            """
        }
        if input.recoveryWeek {
            text += "\n\nErholungswoche nach dem Ziel-Event des Nutzers: höchstens 3 Einheiten, alle mit intensity \"locker\", kürzer als sonst."
        }
        if let instruction = wish?.instruction {
            text += "\n\nZusätzlicher Wunsch des Nutzers: \(instruction)"
        }
        return text
    }

    // MARK: - KI-Anfrage

    /// Plan über AyriAI (Gemini, dieselbe Anbindung wie das Fitness-Briefing). Wirft bei Fehlern – der
    /// Aufrufer fällt dann auf `fallback` zurück.
    static func requestPlan(_ input: WeekPlanInput, wish: WeekPlanWish?, apiKey: String) async throws -> WeekPlan {
        let text = try await FitnessBriefingService.generateJSON(prompt: prompt(input, wish: wish), apiKey: apiKey)
        guard let plan = parse(text, input: input) else { throw FitnessBriefingError.empty }
        return plan
    }

    // MARK: - Antwort prüfen

    static func typeKey(_ type: WorkoutType) -> String {
        type == .yoga ? "mobility" : type.rawValue
    }

    static func workoutType(_ key: String) -> WorkoutType {
        switch key.lowercased() {
        case "kraft", "strength": return .kraft
        case "laufen", "run", "running", "cardio": return .laufen
        case "rad", "bike", "radfahren": return .rad
        case "schwimmen", "swim": return .schwimmen
        case "hiit": return .hiit
        case "mobility", "yoga", "dehnen": return .yoga
        case "gehen", "walk", "spaziergang": return .gehen
        default: return .sonst
        }
    }

    /// JSON der KI → `WeekPlan`. Unbrauchbare Einträge fallen weg; Überschneidungen mit Terminen werden in
    /// eine freie Lücke desselben Tages verschoben, höchstens eine Einheit pro Tag.
    static func parse(_ text: String, input: WeekPlanInput) -> WeekPlan? {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        }
        guard let data = cleaned.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawSessions = json["sessions"] as? [[String: Any]] else { return nil }

        let days = input.days
        func day(_ value: Any?) -> Date? {
            guard let string = value as? String, let date = dayFormatter.date(from: string) else { return nil }
            return days.first { Calendar.current.isDate($0, inSameDayAs: date) }
        }
        func number(_ value: Any?) -> Int? {
            if let int = value as? Int { return int }
            if let double = value as? Double { return Int(double.rounded()) }
            if let string = value as? String { return Int(string) }
            return nil
        }

        var sessions: [WeekPlan.Session] = []
        // Teil 20: Tage mit festen Ziel-Einheiten bleiben frei; mehr als nötig wird nicht übernommen.
        let fixedDays = input.fixed.map(\.date)
        for raw in rawSessions where input.maxPlannedSessions.map({ sessions.count < $0 }) ?? true {
            guard let date = day(raw["date"]),
                  let start = (raw["start"] as? String).flatMap(WeekPlan.minutes),
                  !fixedDays.contains(where: { Calendar.current.isDate($0, inSameDayAs: date) }),
                  !sessions.contains(where: { Calendar.current.isDate($0.date, inSameDayAs: date) }) else { continue }
            let type = workoutType(raw["type"] as? String ?? "kraft")
            let duration = min(max(number(raw["durationMin"]) ?? 45, 10), 150)
            let template = (raw["template"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let intensity = WeekPlan.Session.Intensity(rawValue: (raw["intensity"] as? String ?? "").lowercased()) ?? (type == .kraft ? .hoch : .locker)
            var session = WeekPlan.Session(
                date: date, startMinutes: start, durationMin: duration, type: type,
                template: (template?.isEmpty ?? true) ? type.label : template!,
                intensity: intensity,
                reason: (raw["reason"] as? String) ?? ""
            )
            if let busy = input.busyDay(date), overlaps(session, busy: busy, buffer: input.bufferMin) {
                guard let free = freeSlot(on: busy, duration: duration, buffer: input.bufferMin, preferred: input.preferredTimes) else { continue }
                session.startMinutes = free
            }
            sessions.append(session)
        }
        sessions += input.fixed
        guard !sessions.isEmpty else { return nil }

        let restDays: [WeekPlan.RestDay] = ((json["restDays"] as? [[String: Any]]) ?? []).compactMap { raw in
            guard let date = day(raw["date"]) else { return nil }
            return WeekPlan.RestDay(date: date, reason: raw["reason"] as? String ?? "Erholung")
        }
        let extras: [WeekPlan.Extra] = ((json["extras"] as? [[String: Any]]) ?? []).compactMap { raw in
            guard let date = day(raw["date"]), let start = (raw["start"] as? String).flatMap(WeekPlan.minutes) else { return nil }
            return WeekPlan.Extra(date: date, kind: raw["kind"] as? String ?? "walk", startMinutes: start,
                                  durationMin: min(max(number(raw["durationMin"]) ?? 20, 5), 60))
        }
        let rules = ((json["rules"] as? [String]) ?? []).filter { !$0.isEmpty }.prefix(5)
        let loads = (json["plannedLoad"] as? [Any])?.compactMap { value -> Double? in
            if let double = value as? Double { return double }
            if let int = value as? Int { return Double(int) }
            return nil
        }

        var plan = WeekPlan(
            weekStart: input.weekStart,
            headline: (json["headline"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? defaultHeadline(sessions.count),
            sessions: sessions.sorted { $0.start < $1.start },
            restDays: restDays,
            extras: extras,
            rules: Array(rules),
            plannedLoad: (loads?.count == 7) ? loads!.map { min(max($0, 0), 21) } : []
        )
        complete(&plan, input: input)
        return plan
    }

    /// Fehlende Teile ergänzen: Ruhetage mit Grund, Belastung, Regeln.
    static func complete(_ plan: inout WeekPlan, input: WeekPlanInput) {
        for day in input.days where plan.sessions(on: day).isEmpty && plan.restDay(on: day) == nil {
            plan.restDays.append(WeekPlan.RestDay(date: day, reason: restReason(input.busyDay(day))))
        }
        let sessionDays = plan.activeSessions.map(\.date)
        plan.restDays.removeAll { rest in sessionDays.contains { Calendar.current.isDate($0, inSameDayAs: rest.date) } }
        plan.restDays.sort { $0.date < $1.date }
        if plan.plannedLoad.count != 7 {
            plan.plannedLoad = estimatedLoad(plan, input: input)
        }
        if plan.rules.isEmpty {
            plan.rules = defaultRules(plan, input: input)
        }
    }

    // MARK: - Belastung & Balance

    /// Geschätzte Tagesbelastung (0–21): Alltag 1,5 (ganztägiger Termin 6) plus Einheit nach Art,
    /// Intensität und Dauer.
    static func estimatedLoad(_ plan: WeekPlan, input: WeekPlanInput) -> [Double] {
        plan.days.map { day in
            var load = (input.busyDay(day)?.allDayTitles.isEmpty == false) ? 6.0 : 1.5
            for session in plan.sessions(on: day) {
                load += sessionLoad(session)
            }
            for extra in plan.extras(on: day) {
                load += Double(extra.durationMin) / 60 * 2
            }
            return min(21, (load * 10).rounded() / 10)
        }
    }

    static func sessionLoad(_ session: WeekPlan.Session) -> Double {
        let perHour: Double
        switch (session.type.group, session.intensity) {
        case (.kraft, .hoch): perHour = 8
        case (.kraft, .mittel): perHour = 7
        case (.kraft, .locker): perHour = 5
        case (.mobility, _): perHour = 2
        case (.cardio, .hoch): perHour = 12
        case (.cardio, .mittel): perHour = 9
        case (.cardio, .locker): perHour = 6
        }
        return perHour * Double(session.durationMin) / 60
    }

    enum Area: String, CaseIterable, Identifiable {
        case chestShoulder = "Brust & Schulter"
        case backBiceps = "Rücken & Bizeps"
        case legsCore = "Beine & Rumpf"
        case endurance = "Ausdauer"
        case mobility = "Beweglichkeit"
        var id: String { rawValue }
    }

    /// Welche Bereiche eine Krafteinheit trifft (aus Vorlagenname und Übungen).
    static func areas(template: String, exercises: [String]) -> [Area] {
        let text = ([template] + exercises).joined(separator: " ").lowercased()
        var result: [Area] = []
        if ["push", "brust", "bank", "schulter", "drück", "dips", "trizeps", "oberkörper"].contains(where: { text.contains($0) }) { result.append(.chestShoulder) }
        if ["pull", "rücken", "rudern", "klimmz", "latzug", "bizeps", "oberkörper"].contains(where: { text.contains($0) }) { result.append(.backBiceps) }
        if ["bein", "leg", "squat", "kniebeuge", "kreuzheben", "bauch", "rumpf", "core", "unterkörper"].contains(where: { text.contains($0) }) { result.append(.legsCore) }
        if result.isEmpty || text.contains("ganzkörper") || text.contains("full") { return [.chestShoulder, .backBiceps, .legsCore] }
        return result
    }

    struct BalanceRow: Identifiable {
        let area: Area
        let fraction: Double
        let detail: String
        var id: Area { area }
    }

    static func balance(_ plan: WeekPlan, input: WeekPlanInput) -> [BalanceRow] {
        var strength: [Area: [String]] = [:]
        var cardio: [String] = []
        var mobilityMinutes = 0
        var mobilityDays: [String] = []
        for session in plan.activeSessions {
            let day = WeekPlan.weekdayShort(session.date)
            switch session.type.group {
            case .kraft:
                let exercises = input.templates.first { $0.name == session.template }?.exerciseNames ?? []
                for area in areas(template: session.template, exercises: exercises) {
                    strength[area, default: []].append("\(session.template) · \(day)")
                }
            case .cardio:
                cardio.append("\(session.template) \(day)")
            case .mobility:
                mobilityMinutes += session.durationMin
                mobilityDays.append(day)
            }
        }
        let walks = plan.extras.filter { $0.kind == "walk" }.count
        var rows: [BalanceRow] = [Area.chestShoulder, Area.backBiceps, Area.legsCore].map { area in
            let hits = strength[area] ?? []
            return BalanceRow(area: area, fraction: min(1, Double(hits.count)), detail: hits.isEmpty ? "–" : hits.joined(separator: ", "))
        }
        var enduranceDetail = cardio.joined(separator: ", ")
        if walks > 0 { enduranceDetail += (enduranceDetail.isEmpty ? "" : " + ") + "\(walks) \(walks == 1 ? "Spaziergang" : "Spaziergänge")" }
        rows.append(BalanceRow(area: .endurance, fraction: min(1, (Double(cardio.count) + 0.5 * Double(walks)) / 3), detail: enduranceDetail.isEmpty ? "–" : enduranceDetail))
        rows.append(BalanceRow(area: .mobility, fraction: min(1, Double(mobilityMinutes) / 40), detail: mobilityDays.isEmpty ? "–" : "Mobility " + mobilityDays.joined(separator: ", ")))
        return rows
    }

    // MARK: - Regelprüfung

    /// Hinweise je Einheit (blockieren nicht): Termine, Erholung zwischen harten Tagen, gleiche Vorlage,
    /// Alltagsbelastung, mehrere Einheiten an einem Tag.
    static func issues(_ plan: WeekPlan, input: WeekPlanInput) -> [UUID: String] {
        var result: [UUID: String] = [:]
        let sessions = plan.activeSessions
        let calendar = Calendar.current
        for (index, session) in sessions.enumerated() {
            if let busy = input.busyDay(session.date), overlaps(session, busy: busy, buffer: input.bufferMin) {
                result[session.id] = "Überschneidet sich mit einem Termin"
                continue
            }
            if sessions.filter({ calendar.isDate($0.date, inSameDayAs: session.date) }).count > 1 {
                result[session.id] = "Zwei Einheiten an einem Tag"
                continue
            }
            if let busy = input.busyDay(session.date), !busy.allDayTitles.isEmpty, session.isHard {
                result[session.id] = "Alltag schon belastend – lieber locker"
                continue
            }
            guard index > 0 else { continue }
            for previous in sessions[..<index].reversed() {
                let gap = session.start.timeIntervalSince(previous.end) / 3600
                let dayGap = calendar.dateComponents([.day], from: previous.date, to: session.date).day ?? 0
                if dayGap == 1, previous.isHard, session.isHard {
                    result[session.id] = "\(session.template) direkt nach \(previous.template) – Erholung zu kurz"
                    break
                }
                if previous.template == session.template, gap < 48 - Double(session.durationMin) / 60 {
                    result[session.id] = "\(session.template) erst nach 48 h wiederholen"
                    break
                }
            }
        }
        return result
    }

    static func overlaps(_ session: WeekPlan.Session, busy: BusyDay, buffer: Int) -> Bool {
        busy.slots.contains { slot in
            session.startMinutes < slot.end + buffer && session.endMinutes > slot.start - buffer
        }
    }

    /// Erste freie Startzeit an einem Tag: zuerst in den bevorzugten Fenstern, sonst zwischen 06:00 und
    /// 21:00 – jeweils mit Puffer zu Terminen.
    static func freeSlot(on busy: BusyDay?, duration: Int, buffer: Int, preferred: [ClosedRange<Int>]) -> Int? {
        let slots = busy?.slots ?? []
        func fits(_ start: Int) -> Bool {
            guard start >= 6 * 60, start + duration <= 22 * 60 else { return false }
            return !slots.contains { start < $0.end + buffer && start + duration > $0.start - buffer }
        }
        for window in preferred {
            var start = window.lowerBound
            while start <= window.upperBound {
                if fits(start) { return start }
                start += 15
            }
        }
        var start = 6 * 60
        while start + duration <= 21 * 60 {
            if fits(start) { return start }
            start += 15
        }
        return nil
    }

    // MARK: - Fallback-Planer

    /// Regelbasierter Plan in derselben Struktur, wenn die KI nicht erreichbar ist.
    static func fallback(_ input: WeekPlanInput, wish: WeekPlanWish?) -> WeekPlan {
        // Teil 20: feste Ziel-Einheiten zählen mit – ohne sie mindestens eine Einheit.
        let planned = input.fixed.isEmpty ? max(1, min(7, input.sessionsPerWeek)) : input.openSessionCount
        let count = input.recoveryWeek ? min(planned, 3) : planned
        let fixedIndices = Set(input.fixed.compactMap { session in
            input.days.firstIndex { Calendar.current.isDate($0, inSameDayAs: session.date) }
        })
        let keyIndices = Set(input.fixed.filter(\.isHard).compactMap { session in
            input.days.firstIndex { Calendar.current.isDate($0, inSameDayAs: session.date) }
        })
        let shorter = wish == .shorter
        let preferred: [ClosedRange<Int>] = wish == .mornings ? [6 * 60...8 * 60 + 30] : input.preferredTimes

        // Kraft-Vorlagen rotieren (Push → Pull → Beine), Ausdauer ergänzt.
        let strength = input.strengthTemplates.isEmpty
            ? [WeekPlanInput.Template(name: "Ganzkörper", type: .kraft, exerciseNames: [])]
            : sortedRotation(input.strengthTemplates)
        let cardioTemplate = input.cardioTemplates.first ?? WeekPlanInput.Template(name: "Laufen locker", type: .laufen, exerciseNames: [])
        // Mit Ziel-Läufen ist die Ausdauer schon abgedeckt.
        let fixedCardio = input.fixed.contains { $0.type.group == .cardio }
        var cardioBudget = count >= 3 && !fixedCardio ? 1 : 0
        if wish == .moreCardio { cardioBudget = min(count, cardioBudget + 1) }
        var strengthBudget = count - cardioBudget

        // Tage verteilen: möglichst gleichmäßig, Tage mit ganztägigen Terminen und Tage direkt neben einer
        // Schlüssel-Einheit aus dem Ziel-Plan zuletzt; Tage mit festen Ziel-Einheiten bleiben frei.
        let order = [0, 3, 6, 1, 4, 2, 5].filter { !fixedIndices.contains($0) }
        func penalty(_ index: Int) -> Int {
            var value = input.busyDay(input.days[index])?.allDayTitles.isEmpty == false ? 2 : 0
            if keyIndices.contains(index - 1) || keyIndices.contains(index + 1) { value += 1 }
            return value
        }
        let ranked = order.enumerated().sorted { lhs, rhs in
            penalty(lhs.element) != penalty(rhs.element) ? penalty(lhs.element) < penalty(rhs.element) : lhs.offset < rhs.offset
        }.map { $0.element }
        var chosen: [Int] = []
        for index in ranked where chosen.count < count {
            let duration = shorter ? 45 : 60
            if freeSlot(on: input.busyDay(input.days[index]), duration: duration, buffer: input.bufferMin, preferred: preferred) != nil {
                chosen.append(index)
            }
        }
        chosen.sort()

        var sessions: [WeekPlan.Session] = []
        var rotation = 0
        var previousHardIndex: Int?
        for index in chosen {
            let day = input.days[index]
            let busy = input.busyDay(day)
            let adjacentHard = (previousHardIndex.map { index - $0 == 1 } ?? false)
                || keyIndices.contains(index - 1) || keyIndices.contains(index + 1)
            let useStrength = strengthBudget > 0 && (!adjacentHard || cardioBudget == 0)
            let template = useStrength ? strength[rotation % strength.count] : cardioTemplate
            let duration = useStrength ? (shorter ? 45 : min(60, input.maxSessionMin)) : (shorter ? 30 : 40)
            guard let start = freeSlot(on: busy, duration: duration, buffer: input.bufferMin, preferred: preferred) else { continue }
            let reason: String
            if useStrength {
                let areaText = areas(template: template.name, exercises: template.exerciseNames).map(\.rawValue).first ?? ""
                reason = (start >= 17 * 60 ? "nach Feierabend" : (start < 9 * 60 ? "vor dem Tag" : "freie Lücke")) + (areaText.isEmpty ? "" : " · \(areaText)")
            } else {
                reason = adjacentHard ? "Zone 2 – Erholung nach Kraft" : "lockere Ausdauer · Zone 2"
            }
            sessions.append(WeekPlan.Session(
                date: day, startMinutes: start, durationMin: input.recoveryWeek ? min(duration, 40) : duration, type: template.type,
                template: template.name, intensity: useStrength && !input.recoveryWeek ? .hoch : .locker,
                reason: input.recoveryWeek ? "Erholungswoche · locker" : reason
            ))
            if useStrength {
                strengthBudget -= 1
                rotation += 1
                previousHardIndex = index
            } else {
                cardioBudget -= 1
            }
        }

        // Schritte-Ziel: kurze Spaziergänge in Mittagslücken an freien Tagen.
        var extras: [WeekPlan.Extra] = []
        if (input.averageSteps ?? 0) < Double(input.stepsPerDay) {
            for day in input.days where sessions.allSatisfy({ !Calendar.current.isDate($0.date, inSameDayAs: day) }) && extras.count < 2 {
                if let start = freeSlot(on: input.busyDay(day), duration: 20, buffer: 10, preferred: [12 * 60...13 * 60 + 30]),
                   (12 * 60...14 * 60).contains(start) {
                    extras.append(WeekPlan.Extra(date: day, kind: "walk", startMinutes: start, durationMin: 20))
                }
            }
        }

        sessions = (sessions + input.fixed).sorted { $0.start < $1.start }
        var plan = WeekPlan(
            weekStart: input.weekStart,
            headline: defaultHeadline(sessions.count),
            sessions: sessions,
            restDays: [],
            extras: extras,
            rules: [],
            plannedLoad: [],
            offline: true
        )
        complete(&plan, input: input)
        return plan
    }

    /// Push → Pull → Beine zuerst, übrige Vorlagen danach.
    private static func sortedRotation(_ templates: [WeekPlanInput.Template]) -> [WeekPlanInput.Template] {
        func rank(_ template: WeekPlanInput.Template) -> Int {
            let name = template.name.lowercased()
            if name.contains("push") || name.contains("brust") { return 0 }
            if name.contains("pull") || name.contains("rücken") { return 1 }
            if name.contains("bein") || name.contains("leg") { return 2 }
            return 3
        }
        return templates.sorted { rank($0) < rank($1) }
    }

    static func defaultHeadline(_ count: Int) -> String {
        count == 1 ? "1 Einheit, passend um deinen Kalender." : "\(count) Einheiten, passend um deinen Kalender."
    }

    static func restReason(_ busy: BusyDay?) -> String {
        guard let busy else { return "Erholung" }
        if let title = busy.allDayTitles.first { return "\(title) zählt schon als Belastung" }
        if busy.eveningBusy { return "Abendtermin – Erholung" }
        if busy.busyMinutes > 8 * 60 { return "Langer Tag – Erholung" }
        return "Erholung"
    }

    static func defaultRules(_ plan: WeekPlan, input: WeekPlanInput) -> [String] {
        var rules = ["Harte Tage nie hintereinander – zwischen zwei Krafteinheiten liegt mindestens ein Tag."]
        if !input.fixed.isEmpty {
            rules.append("Deine Ziel-Einheiten stehen fest und zählen zum Wochenziel – Kraft liegt nicht direkt neben einem Schlüssel-Lauf.")
        }
        if input.busy != nil {
            rules.append("Einheiten nur in freien Zeiten, mit \(input.bufferMin) Min. Puffer zu deinen Terminen.")
        }
        if !plan.extras.isEmpty {
            rules.append("Für \(PremiumFormat.num(Double(input.stepsPerDay))) Schritte: \(plan.extras.count) kurze Spaziergänge in der Mittagspause.")
        }
        if let target = input.targetWeightKg {
            rules.append("Zielgewicht \(PremiumFormat.fix(target, 0)) kg: Kraft erhält Muskeln, lockere Ausdauer unterstützt den Verbrauch.")
        }
        return rules
    }
}
