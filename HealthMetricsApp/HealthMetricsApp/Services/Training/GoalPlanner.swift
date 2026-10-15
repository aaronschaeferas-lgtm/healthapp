import Foundation

/// Teil 20 · Plan bis zum Ziel: AyriAI baut den Plan als JSON (über `FitnessBriefingService.generateJSON`),
/// die Leitplanken werden danach geprüft und korrigiert. Ohne Schlüssel, ohne Verbindung oder bei einer
/// unbrauchbaren Antwort entsteht ein regelbasierter Plan mit denselben Leitplanken (wie die
/// Wochenplanung aus Teil 10) – der Nutzer bekommt also immer einen Plan.
enum GoalPlanner {
    struct Input {
        var goal: TrainingGoal
        var weeks: Int
        /// Heute möglich (Lauf: Sekunden, Kraft: 1RM, Eigenes: aktueller Wert).
        var current: Double?
        var weeklyKm: Double
        /// Kraft-Tage (1 = Mo … 7 = So).
        var strengthDays: [Int]
    }

    private static let dayKeys = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    static func makePlan(_ input: Input) async -> GoalPlan {
        let key = APIKeySettingsStore.currentKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if APIKeySettingsStore.hasAnyKey,
           let text = try? await FitnessBriefingService.generateJSON(
               prompt: prompt(input), apiKey: key, maxOutputTokens: 8000, thinkingBudget: 1024,
               timeout: 30, retryOnTimeout: false
           ),
           var plan = parse(text, input: input) {
            applyGuardrails(&plan, input: input)
            return plan
        }
        var plan = fallback(input)
        applyGuardrails(&plan, input: input)
        return plan
    }

    /// Testlauf-Wochen nach der Regel (für die Lade-Animation, bevor die Antwort da ist). Ohne Grundlage
    /// für "heute möglich" steht zusätzlich in Woche 1 ein 5-km-Testlauf.
    static func expectedTestWeeks(weeks: Int, kind: GoalKind, needsBaseline: Bool = false) -> Set<Int> {
        guard kind == .run else { return [] }
        var result: Set<Int> = needsBaseline && weeks >= 2 ? [1] : []
        guard weeks >= 4 else { return result }
        result.insert(max(2, Int((Double(weeks) * 0.4).rounded())))
        if weeks >= 6 { result.insert(min(weeks - 1, Int((Double(weeks) * 0.75).rounded()))) }
        return result
    }

    // MARK: Anfrage

    static func prompt(_ input: Input) -> String {
        let goal = input.goal
        let phases = GoalPhase.phases(weeks: input.weeks).map(\.rawValue)
        var context: [String: Any] = [
            "kind": goal.kind.rawValue,
            "weeks": input.weeks,
            "eventDate": CheckInDay.key(goal.date),
            "eventWeekday": dayKeys[GoalMath.mondayIndex(goal.date) - 1],
            "phases": phases,
            "strengthDays": input.strengthDays.map { dayKeys[$0 - 1] },
        ]
        switch goal.kind {
        case .run:
            context["distanceKm"] = goal.distanceKm ?? 10
            context["targetTime"] = GoalFormat.time(goal.targetSeconds ?? 0)
            context["targetPacePerKm"] = GoalFormat.pace(seconds: goal.targetSeconds ?? 0, km: goal.distanceKm ?? 10)
            context["currentEstimate"] = input.current.map { GoalFormat.time($0) } ?? "unbekannt"
            context["runDays"] = goal.runDays.map { dayKeys[$0 - 1] }
            context["recentWeeklyKm"] = (input.weeklyKm * 10).rounded() / 10
        case .strength:
            context["exercise"] = goal.exercise ?? ""
            context["targetKg"] = goal.targetKg ?? 0
            context["targetReps"] = goal.targetReps ?? 1
            context["current1RM"] = input.current.map { (($0 * 10).rounded()) / 10 } ?? "unbekannt"
        case .custom:
            context["goal"] = goal.title
            context["currentValue"] = input.current ?? 0
            context["unit"] = goal.customUnit ?? ""
        }
        let contextJSON = (try? JSONSerialization.data(withJSONObject: context, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"

        let rules: String
        switch goal.kind {
        case .run:
            rules = """
            Lauf-Plan: genau eine Woche je Eintrag in "phases" (gleiche Reihenfolge, Phase übernehmen). Läufe nur an \
            runDays. Je Woche: ein langer ruhiger Lauf (kind "long"), höchstens 2 Schlüssel-Einheiten (key true, \
            kind "interval" oder "tempo"), Rest locker (kind "easy"). Umfang höchstens +10 % pro Woche, alle 3–4 \
            Wochen eine leichtere Woche (lighter true), letzte Woche −40 % (Tapering) mit dem Ziel-Lauf am eventWeekday \
            (kind "race"). 1–2 Testläufe (kind "test") als Meilensteine; ist currentEstimate unbekannt, zusätzlich in \
            Woche 1 ein Testlauf 5 km. Schlüssel-Läufe nicht direkt nach einem Kraft-Tag (strengthDays), Beine-Kraft \
            weit weg vom Schlüssel-Lauf. Pace-Angaben aus targetPacePerKm ableiten.
            """
        case .strength:
            rules = """
            Kraft-Plan: genau eine Woche je Eintrag in "phases". Je Woche eine Topsatz-Einheit an einem der strengthDays \
            (kind "strength", title z. B. "Topsatz 1 × 3 @ 92,5 kg", detail mit Back-off-Sätzen), "km" = geschätztes \
            1RM der Woche in kg. Steigerung höchstens +2,5 kg pro Woche, jede 5. Woche Entlastung (lighter true, \
            −10 % Gewicht). Letzte Woche Testtag (kind "test", 1RM-Versuch mit Aufwärmen 50/70/85/95 %).
            """
        case .custom:
            rules = """
            Plan für ein eigenes Ziel: genau eine Woche je Eintrag in "phases", je Woche 2–3 Einheiten (kind \
            "strength") mit konkreter Übung im detail, "km" = Zielwert der Woche (steigend bis zum Ziel), alle 4 \
            Wochen leichter, letzte Woche Test (kind "test").
            """
        }

        return """
        Du bist AyriAI, ein Trainingscoach. Erstelle einen Plan bis zum Ziel. Kontext (JSON): \(contextJSON)
        \(rules)
        Antworte NUR mit JSON in diesem Format, alle Texte auf Deutsch, kurz:
        {"weeks":[{"n":1,"phase":"build","km":15,"lighter":false,"sessions":[{"day":"tue","type":"easy","title":"Locker 5 km","detail":"Zone 2 · ca. 6:20 /km","key":false,"km":5}]}],\
        "milestones":[{"week":4,"type":"test","title":"Testlauf 5 km","target":"unter 26:30"}],\
        "note":"Ein Satz in Du-Form, wie Kraft und Ziel-Training zusammenpassen."}
        """
    }

    static func parse(_ text: String, input: Input) -> GoalPlan? {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        }
        guard let data = cleaned.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawWeeks = json["weeks"] as? [[String: Any]], !rawWeeks.isEmpty else { return nil }

        let phases = GoalPhase.phases(weeks: input.weeks)
        var weeks: [GoalPlanWeek] = []
        for (index, raw) in rawWeeks.prefix(input.weeks).enumerated() {
            let sessions = (raw["sessions"] as? [[String: Any]] ?? []).compactMap { session -> GoalPlanSession? in
                guard let day = weekday(session["day"]), let title = session["title"] as? String, !title.isEmpty else { return nil }
                return GoalPlanSession(
                    weekday: day,
                    kind: normalizedKind(session["type"] as? String, kind: input.goal.kind),
                    title: title,
                    detail: session["detail"] as? String ?? "",
                    key: session["key"] as? Bool ?? false,
                    km: number(session["km"])
                )
            }
            weeks.append(GoalPlanWeek(
                n: index + 1,
                phase: phases[index],
                volume: number(raw["km"]) ?? sessions.compactMap(\.km).reduce(0, +),
                lighter: raw["lighter"] as? Bool ?? false,
                sessions: sessions.sorted { $0.weekday < $1.weekday }
            ))
        }
        // Unvollständige Antwort → lieber der Regel-Plan.
        guard weeks.count == input.weeks, weeks.allSatisfy({ !$0.sessions.isEmpty }) else { return nil }
        let milestones = (json["milestones"] as? [[String: Any]] ?? []).compactMap { raw -> GoalMilestone? in
            guard let week = (raw["week"] as? Int) ?? number(raw["week"]).map({ Int($0) }),
                  (1...input.weeks).contains(week), let title = raw["title"] as? String else { return nil }
            return GoalMilestone(week: week, kind: (raw["type"] as? String) == "event" ? "event" : "test",
                                 title: title, target: raw["target"] as? String ?? "")
        }
        let note = (json["note"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return GoalPlan(weeks: weeks, milestones: milestones, note: note.isEmpty ? defaultNote(input) : note, fromRules: false)
    }

    private static func weekday(_ value: Any?) -> Int? {
        if let number = value as? Int, (1...7).contains(number) { return number }
        guard let text = (value as? String)?.lowercased().prefix(3) else { return nil }
        let german = ["mo", "di", "mi", "do", "fr", "sa", "so"]
        if let index = dayKeys.firstIndex(of: String(text)) { return index + 1 }
        if let index = german.firstIndex(of: String(text.prefix(2))) { return index + 1 }
        return nil
    }

    private static func number(_ value: Any?) -> Double? {
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let string = value as? String { return Double(string.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    private static func normalizedKind(_ raw: String?, kind: GoalKind) -> String {
        let value = (raw ?? "").lowercased()
        if kind != .run { return value == "test" ? "test" : "strength" }
        switch value {
        case "interval", "intervals", "intervalle": return "interval"
        case "tempo", "threshold": return "tempo"
        case "long", "longrun", "langer": return "long"
        case "test": return "test"
        case "race", "event", "wettkampf": return "race"
        default: return "easy"
        }
    }

    // MARK: Leitplanken

    /// Umfang ≤ +10 % pro Woche, alle 3–4 Wochen leichter, letzte Woche −40 %, max. 2 Schlüssel-Einheiten,
    /// Läufe nur an Lauftagen, Ziel als Meilenstein. Kraft: ≤ +2,5 kg pro Woche, jede 5. Woche −10 %.
    static func applyGuardrails(_ plan: inout GoalPlan, input: Input) {
        let goal = input.goal
        let phases = GoalPhase.phases(weeks: plan.weeks.count)
        for index in plan.weeks.indices { plan.weeks[index].phase = phases[index] }

        switch goal.kind {
        case .run:
            let runDays = goal.runDays.isEmpty ? [2, 4, 7] : goal.runDays.sorted()
            let raceDay = GoalMath.mondayIndex(goal.date)
            var previous: Double?
            var sinceLighter = 0
            for index in plan.weeks.indices {
                var week = plan.weeks[index]
                let isLast = index == plan.weeks.count - 1
                // Läufe nur an Lauftagen (sonst auf den nächsten freien Lauftag, Schlüssel-Einheiten zuerst);
                // mehr Läufe als Lauftage → die überzähligen lockeren fallen weg. Der Ziel-Lauf bleibt am Event-Tag.
                var used = Set<Int>()
                var placed: [GoalPlanSession] = []
                let running = week.sessions.filter(\.isRunning)
                if isLast {
                    var race = running.first { $0.kind == "race" }
                        ?? GoalPlanSession(weekday: raceDay, kind: "race", title: goal.eventName,
                                           detail: GoalFormat.distance(goal.distanceKm ?? 10), key: true, km: goal.distanceKm)
                    race.weekday = raceDay
                    race.key = true
                    used.insert(raceDay)
                    placed.append(race)
                }
                for var session in running.sorted(by: { $0.key && !$1.key }) where !(isLast && session.kind == "race") {
                    if session.kind == "race" { session.kind = "tempo" }
                    if !runDays.contains(session.weekday) || used.contains(session.weekday) {
                        let day = session.weekday
                        guard let free = runDays.filter({ !used.contains($0) }).min(by: { abs($0 - day) < abs($1 - day) }) else { continue }
                        session.weekday = free
                    }
                    used.insert(session.weekday)
                    placed.append(session)
                }
                week.sessions = placed + week.sessions.filter { !$0.isRunning }
                // Höchstens 2 Schlüssel-Einheiten.
                var keys = 0
                for sessionIndex in week.sessions.indices where week.sessions[sessionIndex].key {
                    keys += 1
                    if keys > 2 { week.sessions[sessionIndex].key = false }
                }
                if let previous {
                    if isLast {
                        week.volume = min(week.volume, (previous * 0.6).rounded())
                        week.lighter = true
                    } else if week.lighter {
                        week.volume = min(week.volume, previous)
                    } else if week.volume > previous * 1.1 {
                        week.volume = (previous * 1.1).rounded()
                    }
                }
                // Spätestens jede 4. Woche leichter (nicht in der Taper-Woche nötig).
                sinceLighter = week.lighter ? 0 : sinceLighter + 1
                if sinceLighter >= 4, !isLast {
                    week.lighter = true
                    week.volume = ((previous ?? week.volume) * 0.8).rounded()
                    sinceLighter = 0
                }
                week.sessions.sort { $0.weekday < $1.weekday }
                plan.weeks[index] = week
                if !week.lighter { previous = week.volume } else if previous == nil { previous = week.volume }
            }
        case .strength, .custom:
            var previous: Double?
            for index in plan.weeks.indices {
                var week = plan.weeks[index]
                if (index + 1) % 5 == 0, index != plan.weeks.count - 1 {
                    week.lighter = true
                    week.volume = ((previous ?? week.volume) * 0.9 * 2).rounded() / 2
                } else if let previous, goal.kind == .strength, week.volume > previous + 2.5 {
                    week.volume = previous + 2.5
                }
                plan.weeks[index] = week
                if !week.lighter { previous = week.volume }
            }
        }

        // Ziel als letzter Meilenstein.
        plan.milestones.removeAll { $0.kind == "event" }
        plan.milestones.sort { $0.week < $1.week }
        plan.milestones.append(GoalMilestone(week: plan.weeks.count, kind: "event", title: goal.eventName, target: eventTarget(goal)))
    }

    static func eventTarget(_ goal: TrainingGoal) -> String {
        switch goal.kind {
        case .run: return "unter \(GoalFormat.time(goal.targetSeconds ?? 0))"
        case .strength: return GoalFormat.kg(goal.targetKg ?? 0) + ((goal.targetReps ?? 1) > 1 ? " × \(goal.targetReps ?? 1)" : "")
        case .custom: return "\(GoalFormat.number(goal.customValue ?? 0)) \(goal.customUnit ?? "")"
        }
    }

    // MARK: Regel-Plan

    static func fallback(_ input: Input) -> GoalPlan {
        switch input.goal.kind {
        case .run: return runFallback(input)
        case .strength: return strengthFallback(input)
        case .custom: return customFallback(input)
        }
    }

    private static func runFallback(_ input: Input) -> GoalPlan {
        let goal = input.goal
        let distance = goal.distanceKm ?? 10
        let target = goal.targetSeconds ?? distance * 330
        let pace = target / distance
        let weeks = input.weeks
        let phases = GoalPhase.phases(weeks: weeks)
        let runDays = goal.runDays.isEmpty ? [2, 4, 7] : goal.runDays.sorted()
        let minimum: Double = distance <= 5 ? 10 : (distance <= 10 ? 14 : (distance <= 21.1 ? 20 : 30))
        let peakCap: Double = distance <= 5 ? 25 : (distance <= 10 ? 30 : (distance <= 21.1 ? 45 : 60))
        let start = max(minimum, input.weeklyKm)
        let needsBaseline = input.current == nil
        let tests = expectedTestWeeks(weeks: weeks, kind: .run, needsBaseline: needsBaseline)
        func testKm(_ week: Int) -> Double { week == tests.min() ? min(5, distance) : min(8, distance) }

        // Schlüssel-Tag: ein Lauftag ohne Kraft-Tag am Vortag, sonst der mittlere.
        let longDay = runDays.last ?? 7
        let candidates = runDays.filter { $0 != longDay }
        let keyDay = candidates.first { !input.strengthDays.contains($0 == 1 ? 7 : $0 - 1) } ?? candidates.first

        var result: [GoalPlanWeek] = []
        var volume = start
        for index in 0..<weeks {
            let n = index + 1
            let phase = phases[index]
            let isLast = n == weeks
            let lighter = !isLast && n % 4 == 0
            if index > 0 {
                volume = isLast ? volume * 0.6 : (lighter ? volume * 0.8 : min(peakCap, volume * 1.08))
            }
            let km = volume.rounded()
            var sessions: [GoalPlanSession] = []
            if isLast {
                let raceDay = GoalMath.mondayIndex(goal.date)
                let easyDay = runDays.first { $0 < raceDay - 1 } ?? max(1, raceDay - 2)
                sessions.append(GoalPlanSession(weekday: easyDay, kind: "easy", title: "Locker 4 km",
                                                detail: "Zone 2 · mit 3 kurzen Steigerungen", key: false, km: 4))
                sessions.append(GoalPlanSession(weekday: raceDay, kind: "race", title: goal.eventName,
                                                detail: "\(GoalFormat.distance(distance)) · Pace \(GoalFormat.time(pace)) /km", key: true, km: distance))
            } else {
                let longKm = (km * 0.38).rounded()
                for day in runDays {
                    if day == longDay {
                        sessions.append(GoalPlanSession(weekday: day, kind: "long", title: "Langer Lauf \(GoalFormat.number(longKm)) km",
                                                        detail: "ruhig, Zone 2 · ca. \(GoalFormat.time(pace * 1.2)) /km", key: false, km: longKm))
                    } else if day == keyDay {
                        if tests.contains(n) {
                            let testDistance = testKm(n)
                            let detail = needsBaseline && n == 1 ? "locker einlaufen, dann zügig – Grundlage deiner Prognose" : "Zielpace \(GoalFormat.time(pace)) /km"
                            sessions.append(GoalPlanSession(weekday: day, kind: "test", title: "Testlauf \(GoalFormat.number(testDistance)) km",
                                                            detail: detail, key: true, km: testDistance))
                        } else {
                            sessions.append(keySession(phase: phase, day: day, pace: pace, lighter: lighter))
                        }
                    } else {
                        let easyKm = max(4, ((km - longKm - 6) / Double(max(1, runDays.count - 2))).rounded())
                        sessions.append(GoalPlanSession(weekday: day, kind: "easy", title: "Locker \(GoalFormat.number(easyKm)) km",
                                                        detail: "Zone 2 · ca. \(GoalFormat.time(pace * 1.16)) /km", key: false, km: easyKm))
                    }
                }
            }
            result.append(GoalPlanWeek(n: n, phase: phase, volume: km, lighter: lighter || isLast, sessions: sessions))
        }
        let milestones = tests.sorted().map { week -> GoalMilestone in
            let km = testKm(week)
            if needsBaseline && week == 1 {
                return GoalMilestone(week: week, kind: "test", title: "Testlauf \(GoalFormat.number(km)) km", target: "Startwert")
            }
            let expected = GoalMath.riegel(seconds: target, fromKm: distance, toKm: km) * 1.03
            return GoalMilestone(week: week, kind: "test", title: "Testlauf \(GoalFormat.number(km)) km", target: "unter \(GoalFormat.time(expected))")
        }
        return GoalPlan(weeks: result, milestones: milestones, note: defaultNote(input, keyDay: keyDay), fromRules: true)
    }

    private static func keySession(phase: GoalPhase, day: Int, pace: Double, lighter: Bool) -> GoalPlanSession {
        switch phase {
        case .build:
            return GoalPlanSession(weekday: day, kind: "interval", title: lighter ? "4 × 1 min schnell" : "6 × 1 min schnell",
                                   detail: "Pace \(GoalFormat.time(pace * 0.94)) · 2 min Trabpause", key: true, km: 6)
        case .develop:
            return GoalPlanSession(weekday: day, kind: "interval", title: lighter ? "3 × 1.000 m" : "5 × 1.000 m",
                                   detail: "Pace \(GoalFormat.time(pace * 0.96)) · 400 m Trab", key: true, km: 8)
        case .specific:
            return GoalPlanSession(weekday: day, kind: "tempo", title: lighter ? "Tempolauf 2 × 2 km" : "Tempolauf 3 × 2 km",
                                   detail: "Zielpace \(GoalFormat.time(pace)) · 3 min Trab", key: true, km: 9)
        case .taper:
            return GoalPlanSession(weekday: day, kind: "interval", title: "3 × 3 min Zielpace",
                                   detail: "Pace \(GoalFormat.time(pace)) · locker dazwischen", key: true, km: 5)
        }
    }

    private static func strengthFallback(_ input: Input) -> GoalPlan {
        let goal = input.goal
        let target1RM = goal.targetValue ?? (goal.targetKg ?? 100)
        let start = input.current ?? target1RM * 0.9
        let weeks = input.weeks
        let phases = GoalPhase.phases(weeks: weeks)
        let day = input.strengthDays.first ?? 1
        let step = weeks > 1 ? (target1RM - start) / Double(weeks - 1) : 0
        var result: [GoalPlanWeek] = []
        for index in 0..<weeks {
            let n = index + 1
            let isLast = n == weeks
            let lighter = !isLast && n % 5 == 0
            let estimate = start + step * Double(index) * (lighter ? 0.9 : 1)
            let top = roundPlate(estimate * 0.92)
            let backoff = roundPlate(estimate * 0.8)
            let session: GoalPlanSession
            if isLast {
                session = GoalPlanSession(weekday: day, kind: "test", title: "Testtag: 1RM-Versuch \(GoalFormat.kg(goal.targetKg ?? target1RM))",
                                          detail: "Aufwärmen 50/70/85/95 % + Versuch", key: true, km: nil)
            } else {
                session = GoalPlanSession(weekday: day, kind: "strength", title: "Topsatz 1 × 3 @ \(GoalFormat.kg(top))",
                                          detail: "Back-off 3 × 5 @ \(GoalFormat.kg(backoff))", key: true, km: nil)
            }
            result.append(GoalPlanWeek(n: n, phase: phases[index], volume: roundPlate(estimate), lighter: lighter, sessions: [session]))
        }
        return GoalPlan(weeks: result, milestones: [], note: defaultNote(input), fromRules: true)
    }

    private static func customFallback(_ input: Input) -> GoalPlan {
        let goal = input.goal
        let target = goal.customValue ?? 10
        let start = input.current ?? (target * 0.6).rounded()
        let weeks = input.weeks
        let phases = GoalPhase.phases(weeks: weeks)
        let days = input.strengthDays.isEmpty ? [1, 3, 5] : Array(input.strengthDays.prefix(3))
        var result: [GoalPlanWeek] = []
        for index in 0..<weeks {
            let n = index + 1
            let isLast = n == weeks
            let lighter = !isLast && n % 4 == 0
            let value = (start + (target - start) * Double(index) / Double(max(1, weeks - 1))).rounded()
            let sessions = isLast
                ? [GoalPlanSession(weekday: days.last ?? 5, kind: "test", title: "Test: \(goal.title)", detail: "gut aufwärmen, voller Versuch", key: true, km: nil)]
                : days.map { GoalPlanSession(weekday: $0, kind: "strength", title: "\(GoalFormat.number(lighter ? value * 0.8 : value)) \(goal.customUnit ?? "")".trimmingCharacters(in: .whitespaces),
                                             detail: "in Sätzen, saubere Ausführung", key: false, km: nil) }
            result.append(GoalPlanWeek(n: n, phase: phases[index], volume: value, lighter: lighter, sessions: sessions))
        }
        return GoalPlan(weeks: result, milestones: [], note: defaultNote(input), fromRules: true)
    }

    private static func roundPlate(_ kg: Double) -> Double { (kg / 2.5).rounded() * 2.5 }

    private static func defaultNote(_ input: Input, keyDay: Int? = nil) -> String {
        let names = input.strengthDays.map { GoalPlanSession.weekdayNames[$0 - 1] }
        switch input.goal.kind {
        case .run:
            let strength = names.isEmpty ? "Kraft planst du sonntags flexibel dazu" : "Kraft bleibt \(names.joined(separator: "/"))"
            let key = keyDay.map { " – der Schlüssel-Lauf liegt am \(GoalPlanSession.weekdayNames[$0 - 1]), nicht direkt nach einem Kraft-Tag" } ?? ""
            return "\(strength)\(key). Liegt deine Erholung unter 50 %, tausche ich die Schlüssel-Einheit gegen einen lockeren Lauf."
        case .strength:
            return "Jede Woche ein schwerer Topsatz, jede 5. Woche Entlastung mit −10 % – so kommst du ausgeruht zum Testtag."
        case .custom:
            return "Langsam steigern, alle 4 Wochen etwas leichter – die letzte Woche ist dein Test."
        }
    }
}
