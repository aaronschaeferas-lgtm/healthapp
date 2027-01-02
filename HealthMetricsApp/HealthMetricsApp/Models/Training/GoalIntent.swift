import Foundation

/// Teil 20 · Frag AyriAI: "Ich will im Dezember 10 km unter 55 laufen" bzw. "Mein Ziel: Bankdrücken 100 kg bis
/// März" – erkennt ein Ziel mit Datum lokal (ohne Wartezeit) und schlägt "Ziel anlegen" vor.
struct AskGoalSuggestion: Equatable {
    enum Status: Equatable { case open, created }

    var preset: GoalPreset
    var status: Status = .open

    /// "10 km unter 55:00 · So, 13. Dez".
    var summary: String {
        var parts: [String] = []
        switch preset.kind {
        case .run:
            var text = GoalFormat.distance(preset.distanceKm ?? 10)
            if let seconds = preset.targetSeconds { text += " unter \(GoalFormat.time(seconds))" }
            parts.append(text)
        case .strength:
            parts.append("\(preset.exercise ?? "Kraft") \(GoalFormat.kg(preset.targetKg ?? 0))")
        case .custom:
            parts.append("Eigenes Ziel")
        }
        if let date = preset.date { parts.append(GoalFormat.dayShort(date)) }
        return parts.joined(separator: " · ")
    }
}

enum GoalIntentParser {
    private static let months = ["januar", "februar", "märz", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "dezember"]
    private static let exercises = ["Bankdrücken", "Kniebeuge", "Kreuzheben", "Schulterdrücken", "Klimmzüge"]

    static func parse(_ text: String, now: Date = Date()) -> GoalPreset? {
        let lower = text.lowercased()
        let monthIndex = months.firstIndex { lower.contains($0) }
        let goalWords = ["ziel", "wettkampf", "event", "stadtlauf", "halbmarathon", "marathon"]
        guard monthIndex != nil || goalWords.contains(where: { lower.contains($0) }) else { return nil }
        guard ["ich will", "ich möchte", "ich würde gern", "mein ziel", "ziel:", "schaffen", "laufen", "drücken", "heben"]
            .contains(where: { lower.contains($0) }) else { return nil }

        var preset = GoalPreset()
        if let exercise = exercises.first(where: { lower.contains($0.lowercased()) }),
           let kg = number(before: "kg", in: lower) {
            preset.kind = .strength
            preset.exercise = exercise
            preset.targetKg = kg
        } else {
            if lower.contains("halbmarathon") || lower.contains("halb-marathon") {
                preset.distanceKm = 21.0975
            } else if lower.contains("marathon") {
                preset.distanceKm = 42.195
            } else if let km = number(before: "km", in: lower), (1...100).contains(km) {
                preset.distanceKm = km
            } else {
                return nil
            }
            preset.targetSeconds = targetTime(in: lower, distance: preset.distanceKm ?? 10)
        }
        if let monthIndex { preset.date = date(month: monthIndex + 1, now: now) }
        return preset
    }

    /// Zweiter Sonntag des Monats (frühestens in zwei Wochen, sonst im nächsten Jahr).
    static func date(month: Int, now: Date) -> Date? {
        let calendar = Calendar.current
        let earliest = calendar.date(byAdding: .day, value: 14, to: calendar.startOfDay(for: now)) ?? now
        let year = calendar.component(.year, from: now)
        for candidateYear in [year, year + 1] {
            var components = DateComponents(year: candidateYear, month: month, weekday: 1, weekdayOrdinal: 2)
            components.hour = 9
            if let date = calendar.date(from: components), date >= earliest { return date }
        }
        return nil
    }

    /// "unter 55", "unter 55:00", "in 1:50", "unter 4 Stunden".
    static func targetTime(in text: String, distance: Double) -> Double? {
        guard let groups = firstMatch(#"(?:unter|in|bis)\s*(\d{1,2})(?::(\d{2}))?(?::(\d{2}))?\s*(h|std|stunden|min)?"#, in: text),
              let firstText = groups.first ?? nil, let first = Double(firstText) else { return nil }
        let second = groups.count > 1 ? groups[1].flatMap { Double($0) } : nil
        let third = groups.count > 2 ? groups[2].flatMap { Double($0) } : nil
        let unit = groups.count > 3 ? groups[3]?.lowercased() : nil
        if let second, let third { return first * 3600 + second * 60 + third }
        let hours = unit.map { $0.hasPrefix("h") || $0.hasPrefix("std") || $0.hasPrefix("stunde") } ?? (distance >= 21 && first <= 6)
        if let second { return hours ? first * 3600 + second * 60 : first * 60 + second }
        return hours ? first * 3600 : first * 60
    }

    private static func number(before unit: String, in text: String) -> Double? {
        guard let groups = firstMatch(#"(\d+(?:[.,]\d+)?)\s*"# + unit, in: text),
              let raw = groups.first ?? nil else { return nil }
        return Double(raw.replacingOccurrences(of: ",", with: "."))
    }

    /// Gruppen des ersten Treffers (nicht gefundene optionale Gruppen als `nil`).
    private static func firstMatch(_ pattern: String, in text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }
}
