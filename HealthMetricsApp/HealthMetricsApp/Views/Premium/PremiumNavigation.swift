import SwiftUI

/// Die neuen Unterseiten des Premium-Updates. Sie öffnen sich als eigene Ebene über der Startseite
/// (die dahinter auf 96 % schrumpft und abdunkelt – iOS-Sheet-Gefühl), siehe `DashboardView`.
enum PremiumScreen: Identifiable, Equatable {
    case sleep, recovery, strain, stress, review, checkIn
    // Teil 3: Planer-Unterseiten
    case journal, routines
    /// Einzelner Journal-Eintrag ("yyyy-MM-dd").
    case journalEntry(String)
    /// Teil 16: Ziele und Trends der Ernährung (Teil 21: über dem Tab "Ernährung").
    case nutritionGoals, nutritionTrends
    /// Teil 21: AyriAge-Seite (Details der AyriAge-Karte auf "Heute").
    case age
    /// Teil 20: Ziel-Detail (aus "Mein Ziel" auf Heute).
    case goal(UUID)
    /// Vela: Archiv der Wochenrückblicke (Tab Körper) und der Rückblick einer früheren Woche (Wochenbeginn).
    case reviewArchive
    case reviewWeek(Date)
    /// Vela: Vitalwert-Detail (aus der Vitalwerte-Liste im Tab Körper).
    case vital(VitalzeichenCard.TrendMetricKey)
    /// Vela: Gewicht und Schritte (ersetzen GoalDetailView).
    case weight, steps
    /// Nachtgold: Mahlzeit eines Tages (Tag, Mahlzeit-ID) und Nährwerte eines Tages.
    case nutritionMeal(String, Int)
    case nutrients(String)
    /// Nachtgold (Tag): Termin-Seite und Kalender (Planer ab einem Tag).
    case event(PlannerEvent)
    case calendar(Date)

    var id: String {
        switch self {
        case .sleep: return "sleep"
        case .recovery: return "recovery"
        case .strain: return "strain"
        case .stress: return "stress"
        case .review: return "review"
        case .checkIn: return "checkIn"
        case .journal: return "journal"
        case .routines: return "routines"
        case .journalEntry(let key): return "journal-" + key
        case .age: return "age"
        case .nutritionGoals: return "nutrition-goals"
        case .nutritionTrends: return "nutrition-trends"
        case .goal(let id): return "goal-" + id.uuidString
        case .reviewArchive: return "review-archive"
        case .reviewWeek(let start): return "review-" + WeeklyReview.weekKey(for: start)
        case .vital(let key): return "vital-" + key.rawValue
        case .weight: return "weight"
        case .steps: return "steps"
        case .nutritionMeal(let day, let meal): return "meal-\(day)-\(meal)"
        case .nutrients(let day): return "nutrients-" + day
        case .event(let event): return "event-" + event.id
        case .calendar: return "calendar"
        }
    }
}

/// Bewertungen, die mehrere Seiten gemeinsam nutzen (Hero-Texte, Zielbereich der Belastung).
enum PremiumInsights {
    /// Zielbereich der Belastung abhängig von der Erholung (Briefing 6.3).
    static func strainTarget(forRecovery recovery: Double?) -> ClosedRange<Double> {
        guard let recovery else { return 8...12 }
        if recovery >= 67 { return 12...15 }
        if recovery >= 34 { return 8...12 }
        return 0...8
    }

    static func recoveryStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 67 { return "Gut erholt" }
        if value >= 34 { return "Mittel" }
        return "Niedrig"
    }

    static func recoveryZoneColor(_ value: Double) -> Color {
        VelaColor.score(value)
    }

    static func strainStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 15 { return "Hoch" }
        if value >= 9 { return "Mittel" }
        return "Niedrig"
    }

    static func sleepStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 85 { return "Sehr gut" }
        if value >= 70 { return "Schlafleistung" }
        if value >= 50 { return "Ausbaufähig" }
        return "Zu wenig"
    }

    /// Mittelwert der letzten `days` Werte (Wochenansicht "Ø 7 Tage").
    static func average(_ values: [Double], days: Int = 7) -> Double? {
        let recent = Array(values.suffix(days))
        return recent.isEmpty ? nil : Statistics.mean(recent)
    }
}
