import Foundation

/// Nachgetragenes Training (Teil 14b): "Gestern 18:00–19:10 Push, Bankdrücken 3×8 mit 80 kg" → AyriAI
/// erkennt Art, Zeitraum und Details, der Puls kommt danach aus Google Health (sonst Apple Health).
struct TrainingLogDraft: Equatable {
    struct Exercise: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var sets: Int
        var reps: Int
        var kg: Double?
    }

    var type: WorkoutType = .kraft
    var name: String = ""
    var start: Date
    var end: Date
    var distanceKm: Double?
    var exercises: [Exercise] = []
    var rpe: Int?
    var note: String = ""

    /// Standard: die letzte Stunde.
    static func empty(now: Date = Date()) -> TrainingLogDraft {
        let end = Calendar.current.date(bySetting: .second, value: 0, of: now) ?? now
        return TrainingLogDraft(start: end.addingTimeInterval(-3600), end: end)
    }

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
    var isValid: Bool { duration >= 60 && end <= Date().addingTimeInterval(300) }
}

enum TrainingLogParser {
    // MARK: Absicht erkennen (Frag AyriAI)

    /// Klingt der Text nach "Training eintragen" statt nach einer Frage? (z. B. "Ich war gestern von 18 bis
    /// 19 Uhr laufen", "Trag mir Push von 17:30 bis 18:40 ein").
    static func looksLikeLog(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.contains("eintragen") || lower.contains("nachtragen") || lower.contains("trag mir") || lower.contains("trag ein") {
            return true
        }
        let activity = ["trainiert", "training", "laufen", "schwimmen", "radfahren", "gelaufen", "joggen", "gejoggt", "geschwommen", "rad gefahren", "radgefahren",
                        "geradelt", "spazieren", "gym", "fitness", "krafttraining", "push", "pull", "beine", "hiit", "yoga", "mobility",
                        "war laufen", "war schwimmen", "war radfahren", "war im"]
        guard activity.contains(where: { lower.contains($0) }) else { return false }
        // Mit Zeitraum und nicht als Frage gemeint.
        let hasRange = lower.range(of: #"\d{1,2}([:.]\d{2})?\s*(uhr)?\s*(bis|-|–)\s*\d{1,2}"#, options: .regularExpression) != nil
        return hasRange && !lower.trimmingCharacters(in: .whitespaces).hasSuffix("?")
    }

    /// Enthält der Text eine Zeitangabe ("18 bis 19", "10:10", "45 Minuten", "eine Stunde")?
    static func hasTimeHint(_ text: String) -> Bool {
        let lower = text.lowercased()
        let patterns = [#"\d{1,2}\s*(uhr)?\s*(bis|-|–)\s*\d{1,2}"#, #"\d{1,2}[:.]\d{2}"#, #"\d{1,2}\s*uhr"#,
                        #"\d+\s*(min|minuten|std|stunden?)"#, #"(eine|anderthalb|halbe)\s+stunde"#]
        return patterns.contains { lower.range(of: $0, options: .regularExpression) != nil }
    }

    // MARK: AyriAI

    private static let isoLocal: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM yyyy, HH:mm"
        return formatter
    }()

    static func prompt(text: String, now: Date, templates: [WorkoutTemplate]) -> String {
        let names = templates.map { "\($0.name) (\($0.type.rawValue): \($0.exerciseNames.joined(separator: ", ")))" }.joined(separator: "; ")
        return """
        Du bist AyriAI. Der Nutzer beschreibt ein bereits absolviertes Training. Lies daraus die Daten aus.
        Jetzt ist \(weekdayFormatter.string(from: now)) (lokale Zeit). "gestern", "heute früh", Wochentage usw. beziehen sich darauf.
        Arten (type): kraft, laufen, rad, schwimmen, hiit, yoga (= Mobility/Yoga/Dehnen), gehen, sonst.
        Vorlagen des Nutzers: \(names.isEmpty ? "keine" : names)
        Regeln:
        - start und end im Format yyyy-MM-ddTHH:mm (lokale Zeit). Fehlt das Ende, aber eine Dauer ist genannt, rechne es aus. Fehlt beides, schätze 60 Min.
        - name: passende Vorlage, wenn erkennbar (z. B. "Push"), sonst kurzer Name oder leer.
        - Bei Kraft nur Übungen, die genannt werden, mit sets/reps/kg (kg null bei Körpergewicht oder unbekannt).
        - distanceKm nur, wenn genannt. rpe (1–10) nur, wenn eine Anstrengung genannt wird.
        - note: kurze Zusatzinfo aus dem Text, sonst leer.
        Text: "\(text)"
        Antworte nur als JSON:
        {"type":"kraft","name":"Push","start":"2026-01-01T18:00","end":"2026-01-01T19:10","distanceKm":null,"rpe":null,"note":"","exercises":[{"name":"Bankdrücken","sets":3,"reps":8,"kg":80}]}
        """
    }

    /// Korrektur im Chat ("Ende war 12:30", "es waren 4 Sätze"): bisheriger Stand + Änderung.
    static func correctionPrompt(draft: TrainingLogDraft, text: String, now: Date, templates: [WorkoutTemplate]) -> String {
        prompt(text: text, now: now, templates: templates) + """

        Bisher erkannt (JSON): \(json(draft))
        Der Text oben ist eine Korrektur oder Ergänzung dazu. Übernimm alles Unveränderte und gib den vollständigen, aktualisierten Datensatz zurück.
        """
    }

    /// Entwurf als JSON (gleiches Format wie die Antwort).
    static func json(_ draft: TrainingLogDraft) -> String {
        var object: [String: Any] = [
            "type": draft.type.rawValue, "name": draft.name,
            "start": isoLocal.string(from: draft.start), "end": isoLocal.string(from: draft.end), "note": draft.note,
            "exercises": draft.exercises.map { exercise -> [String: Any] in
                var item: [String: Any] = ["name": exercise.name, "sets": exercise.sets, "reps": exercise.reps]
                if let kg = exercise.kg { item["kg"] = kg }
                return item
            },
        ]
        if let distance = draft.distanceKm { object["distanceKm"] = distance }
        if let rpe = draft.rpe { object["rpe"] = rpe }
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    /// Korrektur ohne AyriAI: Zeitraum, km und Art aus dem Text übernehmen, sonst den Stand behalten.
    static func applyLocally(_ text: String, to draft: TrainingLogDraft, now: Date = Date(), templates: [WorkoutTemplate]) -> TrainingLogDraft {
        let lower = text.lowercased()
        let parsed = parseLocally(text, now: now, templates: templates)
        var result = draft
        if lower.range(of: #"\d{1,2}([:.]\d{2})?\s*(uhr)?\s*(bis|-|–)\s*\d{1,2}"#, options: .regularExpression) != nil {
            let calendar = Calendar.current
            let day = calendar.startOfDay(for: draft.start)
            let offset = parsed.start.timeIntervalSince(calendar.startOfDay(for: parsed.start))
            let length = parsed.duration
            result.start = day.addingTimeInterval(offset)
            result.end = result.start.addingTimeInterval(length)
        }
        if parsed.distanceKm != nil { result.distanceKm = parsed.distanceKm }
        if parsed.type != TrainingLogDraft.empty(now: now).type || !parsed.name.isEmpty {
            result.type = parsed.type
            if !parsed.name.isEmpty { result.name = parsed.name }
        }
        return result
    }

    static func parse(json: String, now: Date = Date()) -> TrainingLogDraft? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let startText = object["start"] as? String, let start = isoLocal.date(from: startText) else { return nil }
        var draft = TrainingLogDraft.empty(now: now)
        draft.start = start
        if let endText = object["end"] as? String, let end = isoLocal.date(from: endText), end > start {
            draft.end = end
        } else {
            draft.end = start.addingTimeInterval(3600)
        }
        if let raw = object["type"] as? String, let type = WorkoutType(rawValue: raw) { draft.type = type }
        draft.name = (object["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        draft.distanceKm = number(object["distanceKm"])
        draft.rpe = number(object["rpe"]).map { min(max(Int($0.rounded()), 1), 10) }
        draft.note = (object["note"] as? String) ?? ""
        if let list = object["exercises"] as? [[String: Any]] {
            draft.exercises = list.compactMap { item in
                guard let name = (item["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
                return TrainingLogDraft.Exercise(
                    name: name,
                    sets: max(1, Int(number(item["sets"]) ?? 3)),
                    reps: max(0, Int(number(item["reps"]) ?? 10)),
                    kg: number(item["kg"])
                )
            }
        }
        return draft
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? String { return Double(value.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    // MARK: Ohne AyriAI

    /// Einfache Erkennung ohne Netz: Art aus Stichworten, "gestern"/"heute", Zeitraum "18 bis 19:10".
    static func parseLocally(_ text: String, now: Date = Date(), templates: [WorkoutTemplate]) -> TrainingLogDraft {
        let lower = text.lowercased()
        var draft = TrainingLogDraft.empty(now: now)
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: now)
        if lower.contains("vorgestern") {
            day = calendar.date(byAdding: .day, value: -2, to: day) ?? day
        } else if lower.contains("gestern") {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        let pattern = #"(\d{1,2})(?:[:.](\d{2}))?\s*(?:uhr)?\s*(?:bis|-|–)\s*(\d{1,2})(?:[:.](\d{2}))?"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)) {
            func value(_ index: Int) -> Int? {
                guard let range = Range(match.range(at: index), in: lower) else { return nil }
                return Int(lower[range])
            }
            if let startHour = value(1), let endHour = value(3), startHour < 24, endHour < 24 {
                let start = calendar.date(bySettingHour: startHour, minute: value(2) ?? 0, second: 0, of: day) ?? day
                var end = calendar.date(bySettingHour: endHour, minute: value(4) ?? 0, second: 0, of: day) ?? day
                if end <= start { end = end.addingTimeInterval(86_400) }
                draft.start = start
                draft.end = end
            }
        }
        if let template = templates.first(where: { lower.contains($0.name.lowercased()) }) {
            draft.type = template.type
            draft.name = template.name
        } else {
            let keywords: [(WorkoutType, [String])] = [
                (.laufen, ["lauf", "gelaufen", "jogg"]), (.rad, ["rad", "fahrrad", "bike", "geradelt"]),
                (.schwimmen, ["schwimm", "geschwommen"]), (.hiit, ["hiit", "intervall"]),
                (.yoga, ["yoga", "mobility", "dehn", "stretch"]), (.gehen, ["spazier", "gehen", "wander"]),
                (.kraft, ["kraft", "gym", "fitness", "push", "pull", "beine", "hantel"]),
            ]
            if let match = keywords.first(where: { entry in entry.1.contains { lower.contains($0) } }) { draft.type = match.0 }
        }
        if let regex = try? NSRegularExpression(pattern: #"(\d+(?:[.,]\d+)?)\s*km"#),
           let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
           let range = Range(match.range(at: 1), in: lower) {
            draft.distanceKm = Double(lower[range].replacingOccurrences(of: ",", with: "."))
        }
        return draft
    }
}
