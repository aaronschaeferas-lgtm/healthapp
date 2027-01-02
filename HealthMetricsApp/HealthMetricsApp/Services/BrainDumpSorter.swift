import Foundation

/// Teil 22 · "Kopf leeren" (Tag abschließen): AyriAI sortiert das Diktierte in Aufgaben mit Tag, Termine,
/// Trainings (→ Wochenplan) und Notizen. Zuerst lokal nach Stichwörtern; mit Gemini-Schlüssel genauer
/// (höchstens ~12 s, sonst bleibt es bei der lokalen Sortierung).
enum BrainDumpSorter {
    /// Sortiert `text`; `day` ist der Tag, der abgeschlossen wird ("morgen" = Folgetag).
    static func sort(_ text: String, day: Date) async -> [BrainDumpItem] {
        let quick = local(text, day: day)
        guard !quick.isEmpty else { return [] }
        let key = APIKeySettingsStore.currentKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard APIKeySettingsStore.hasAnyKey else { return quick }
        do {
            let answer = try await FitnessBriefingService.generateJSON(
                prompt: prompt(text, day: day), apiKey: key, maxOutputTokens: 1500,
                thinkingBudget: 0, timeout: 12, retryOnTimeout: false
            )
            let items = parse(answer, day: day)
            return items.isEmpty ? quick : items
        } catch {
            return quick
        }
    }

    // MARK: Lokal

    static func local(_ text: String, day: Date) -> [BrainDumpItem] {
        pieces(text).compactMap { item(from: $0, day: day) }
    }

    /// Satzteile: Zeilen, Sätze, Kommas und "und"/"außerdem" zwischen zwei längeren Teilen. Reine Zeit- oder
    /// Tagesangaben ("9 Uhr") gehören zum Teil davor.
    static func pieces(_ text: String) -> [String] {
        var parts = [text]
        for separator in ["\n", ";", ". ", "! ", "? ", ", "] {
            parts = parts.flatMap { $0.components(separatedBy: separator) }
        }
        let trimSet = CharacterSet(charactersIn: ".,!?;:-–").union(.whitespacesAndNewlines)
        var result: [String] = []
        for part in parts.flatMap(splitConnectors) {
            let piece = part.trimmingCharacters(in: trimSet)
            guard !piece.isEmpty else { continue }
            if let last = result.last, clean(piece).isEmpty {
                result[result.count - 1] = last + " " + piece
            } else {
                result.append(piece)
            }
        }
        return result.filter { $0.count > 1 }
    }

    private static func splitConnectors(_ text: String) -> [String] {
        for connector in [" und dann ", " außerdem ", " und ", " sowie "] {
            guard let range = text.range(of: connector, options: .caseInsensitive) else { continue }
            let left = String(text[..<range.lowerBound])
            let right = String(text[range.upperBound...])
            if wordCount(left) >= 2, wordCount(right) >= 2 {
                return splitConnectors(left) + splitConnectors(right)
            }
        }
        return [text]
    }

    private static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0 == " " }).count
    }

    private static let noteStarts = ["idee", "notiz", "gedanke", "merken", "zur info", "info:"]
    private static let trainingWords: Set<String> = [
        "training", "trainieren", "gym", "fitness", "fitnessstudio", "workout", "laufen", "lauf", "joggen", "run",
        "yoga", "schwimmen", "radfahren", "radtour", "spinning", "crossfit", "krafttraining", "hiit", "mobility",
        "pilates", "bouldern", "klettern", "push", "pull", "beine", "legday", "intervalle", "dauerlauf",
    ]
    private static let eventWords: Set<String> = [
        "termin", "arzt", "zahnarzt", "ärztin", "meeting", "treffen", "besprechung", "call", "friseur", "kino",
        "konzert", "geburtstag", "party", "abendessen", "mittagessen", "frühstück", "date", "abholen", "werkstatt",
    ]
    private static let taskVerbs: Set<String> = [
        "anrufen", "schreiben", "mailen", "erledigen", "kaufen", "bestellen", "bezahlen", "überweisen", "buchen",
        "kündigen", "ausmachen", "vereinbaren", "absagen", "verschieben", "reparieren", "anmelden", "abmelden",
        "beantragen", "zurückschicken", "einkaufen", "besorgen", "drucken", "putzen", "aufräumen", "machen",
    ]

    private static func item(from raw: String, day: Date) -> BrainDumpItem? {
        let lower = raw.lowercased()
        let words = Set(EventClassifier.words(raw))
        let time = timeMinutes(lower)
        let hasTaskVerb = !words.isDisjoint(with: taskVerbs)

        let kind: BrainDumpItem.Kind
        if noteStarts.contains(where: { lower.hasPrefix($0) }) {
            kind = .note
        } else if !words.isDisjoint(with: trainingWords), !hasTaskVerb {
            kind = .training
        } else if !hasTaskVerb, !words.isDisjoint(with: eventWords) || time != nil {
            kind = .event
        } else {
            kind = .task
        }

        var title = clean(raw)
        if title.count < 2 { title = raw.trimmed }
        guard !title.isEmpty else { return nil }
        var item = BrainDumpItem(text: title, kind: kind)
        if kind != .note {
            let resolved = date(in: lower, day: day)
            item.date = resolved.date ?? tomorrow(after: day)
            if resolved.flexible { item.flexible = true }
            item.minutes = time
        }
        return item
    }

    private static func tomorrow(after day: Date) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) ?? day
    }

    private static let weekdayNames = ["montag", "dienstag", "mittwoch", "donnerstag", "freitag", "samstag", "sonntag"]

    /// Tag aus "morgen", "übermorgen", Wochentag, "diese/nächste Woche" oder "14.10." (`nil` = keine Angabe).
    static func date(in lower: String, day: Date) -> (date: Date?, flexible: Bool) {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        if lower.contains("übermorgen") {
            return (date: calendar.date(byAdding: .day, value: 2, to: start), flexible: false)
        }
        if lower.contains("diese woche") || lower.contains("dieser woche") || lower.contains("die woche") {
            return (date: calendar.date(byAdding: .day, value: 1, to: start), flexible: true)
        }
        if lower.contains("nächste woche") || lower.contains("nächsten woche") || lower.contains("kommende woche") {
            return (date: calendar.date(byAdding: .day, value: 7, to: WeekPlan.weekStart(of: day)), flexible: true)
        }
        for (index, name) in weekdayNames.enumerated() where lower.contains(name) {
            // Montag = 2 … Samstag = 7, Sonntag = 1.
            let target = index == 6 ? 1 : index + 2
            let current = calendar.component(.weekday, from: start)
            var delta = (target - current + 7) % 7
            if delta == 0 { delta = 7 }
            return (date: calendar.date(byAdding: .day, value: delta, to: start), flexible: false)
        }
        if let explicit = numericDate(lower, day: start) {
            return (date: explicit, flexible: false)
        }
        if lower.contains("morgen") {
            return (date: calendar.date(byAdding: .day, value: 1, to: start), flexible: false)
        }
        return (date: nil, flexible: false)
    }

    private static func numericDate(_ lower: String, day: Date) -> Date? {
        guard let groups = firstMatch(#"\b(\d{1,2})\.(\d{1,2})\.(\d{2,4})?"#, in: lower),
              let dayValue = groups[0].flatMap({ Int($0) }), let month = groups[1].flatMap({ Int($0) }),
              (1...31).contains(dayValue), (1...12).contains(month) else { return nil }
        let calendar = Calendar.current
        var components = DateComponents()
        components.day = dayValue
        components.month = month
        if let yearText = groups[2], var year = Int(yearText) {
            if year < 100 { year += 2000 }
            components.year = year
            return calendar.date(from: components)
        }
        components.year = calendar.component(.year, from: day)
        guard let date = calendar.date(from: components) else { return nil }
        return date < day ? calendar.date(byAdding: .year, value: 1, to: date) : date
    }

    /// Uhrzeit in Minuten ("9:30", "9.30 Uhr", "9 Uhr", "um 9").
    static func timeMinutes(_ lower: String) -> Int? {
        let patterns = [
            #"\b(\d{1,2})[:.](\d{2})\s*uhr\b"#,
            #"\b(\d{1,2}):(\d{2})\b"#,
            #"\b(\d{1,2})\s*uhr\b"#,
            #"\bum\s+(\d{1,2})\b"#,
        ]
        for pattern in patterns {
            guard let groups = firstMatch(pattern, in: lower), let hour = Int(groups[0] ?? "") else { continue }
            let minute = groups.count > 1 ? Int(groups[1] ?? "") ?? 0 : 0
            guard (0..<24).contains(hour), (0..<60).contains(minute) else { continue }
            return hour * 60 + minute
        }
        return nil
    }

    /// Erste Fundstelle – Gruppen 1 … n (nicht getroffene optionale Gruppen als `nil`).
    private static func firstMatch(_ pattern: String, in text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > 1 else { return nil }
        return (1..<match.numberOfRanges).map { index -> String? in
            guard let groupRange = Range(match.range(at: index), in: text) else { return nil }
            return String(text[groupRange])
        }
    }

    private static let removals = [
        #"^(ich\s+)?(muss|sollte|will|möchte|wollte|müsste)\s+(noch\s+)?"#,
        #"^(noch|bitte)\s+"#,
        #"^(idee|notiz|gedanke|merken|zur info|info)\b\s*[:\-–]?\s*"#,
        #"\b(am|bis|ab|nächsten|kommenden|diesen)?\s*(montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)s?\b"#,
        #"\b(übermorgen|morgen früh|morgen abend|morgen)\b"#,
        #"\b(in\s+)?(dieser|diese|nächste|nächsten|kommende|die)\s+woche\b"#,
        #"\b(um\s+)?\d{1,2}([:.]\d{2})?\s*uhr\b"#,
        #"\bum\s+\d{1,2}([:.]\d{2})?\b"#,
        #"\b\d{1,2}:\d{2}\b"#,
        #"\b(am\s+)?\d{1,2}\.\d{1,2}\.(\d{2,4})?"#,
    ]

    /// Titel ohne Tages- und Zeitangaben, erster Buchstabe groß.
    static func clean(_ raw: String) -> String {
        var text = raw
        for pattern in removals {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: " ")
        }
        let trimSet = CharacterSet(charactersIn: ".,!?;:-–").union(.whitespacesAndNewlines)
        text = text.split(whereSeparator: { $0 == " " }).joined(separator: " ").trimmingCharacters(in: trimSet)
        guard let first = text.first else { return "" }
        return first.uppercased() + text.dropFirst()
    }

    // MARK: AyriAI

    private static func prompt(_ text: String, day: Date) -> String {
        let next = tomorrow(after: day)
        return """
        Du bist AyriAI in einer deutschen Gesundheits- und Planer-App. Sortiere, was jemand abends beim „Kopf leeren“ \
        diktiert hat.
        Heute ist \(PremiumFormat.weekdayLong(day)), \(isoDay(day)). „Morgen“ ist \(PremiumFormat.weekdayLong(next)), \(isoDay(next)).

        Text:
        ---
        \(text)
        ---

        Antworte nur mit JSON: {"items":[{"text":"kurzer Titel ohne Tages- und Zeitangaben","kind":"task|event|training|note",\
        "date":"yyyy-MM-dd oder null","time":"HH:mm oder null","flexible":false,"detail":"höchstens 3 Wörter oder null"}]}
        Regeln:
        - Jeder Gedanke ist ein Eintrag, Reihenfolge wie im Text, nichts erfinden.
        - task = To-do; ohne genannten Tag gilt morgen. „Diese Woche“ → flexible true und date = morgen.
        - event = Termin mit anderen (Arzt, Treffen, Meeting), meist mit Uhrzeit.
        - training = Sport (Laufen, Gym, Yoga, Rad …).
        - note = Idee oder Info ohne To-do, date null.
        """
    }

    private static func isoDay(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func parse(_ answer: String, day: Date) -> [BrainDumpItem] {
        var body = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = body.firstIndex(of: "{"), let end = body.lastIndex(of: "}"), start < end {
            body = String(body[start...end])
        }
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = json["items"] as? [[String: Any]] else { return [] }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        let next = tomorrow(after: day)
        return raw.compactMap { entry -> BrainDumpItem? in
            guard let text = (entry["text"] as? String)?.trimmed, !text.isEmpty else { return nil }
            let kind = (entry["kind"] as? String).flatMap(BrainDumpItem.Kind.init(rawValue:)) ?? .task
            var item = BrainDumpItem(text: text, kind: kind)
            if kind != .note {
                let parsed = (entry["date"] as? String).flatMap { dayFormatter.date(from: $0) }
                if let parsed, parsed >= start {
                    item.date = calendar.startOfDay(for: parsed)
                } else {
                    item.date = next
                }
                item.minutes = (entry["time"] as? String).flatMap(WeekPlan.minutes)
            }
            if entry["flexible"] as? Bool == true { item.flexible = true }
            if let detail = (entry["detail"] as? String)?.trimmed, !detail.isEmpty, detail.lowercased() != "null" {
                item.detail = detail
            }
            return item
        }
    }
}
