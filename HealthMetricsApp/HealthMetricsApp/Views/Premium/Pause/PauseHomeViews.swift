import SwiftUI
import UIKit

/// Texte der Pause (Band, Headline, Datumsangaben im Stil "Fr, 9. Okt").
enum PauseText {
    private static let months = ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"]

    /// "Fr, 9. Okt"
    static func day(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        let month = months[max(0, min(11, (components.month ?? 1) - 1))]
        return "\(WeekPlan.weekdayShort(date)), \(components.day ?? 1). \(month)"
    }

    /// "Urlaub · Tag 5 von 10" bzw. "Krank · Tag 3".
    static func bandTitle(_ pause: ActivePause, now: Date) -> String {
        let day = max(1, pause.day(at: now))
        if let count = pause.dayCount { return "\(pause.title) · Tag \(min(day, count)) von \(count)" }
        return "\(pause.title) · Tag \(day)"
    }

    /// "Ziele und Erinnerungen pausiert · bis So, 18. Okt"
    static func bandSubtitle(_ pause: ActivePause) -> String {
        let effects = pause.effects
        let what: String
        switch (effects.trainingGoal || effects.calorieGoal, effects.reminders) {
        case (true, true): what = "Ziele und Erinnerungen pausiert"
        case (true, false): what = "Ziele pausiert"
        case (false, true): what = "Erinnerungen pausiert"
        case (false, false): what = "Gemessen wird weiter"
        }
        if let end = pause.end { return "\(what) · bis \(day(end.addingTimeInterval(-1)))" }
        return pause.type == .sick ? "\(what) · bis du fit bist" : "\(what) · bis du sie beendest"
    }

    /// "Wochenende · bis So 20:00"
    static func weekendBand(_ pause: ActivePause) -> String {
        guard let end = pause.end else { return pause.title }
        return "\(pause.title) · bis \(WeekPlan.weekdayShort(end)) \(PremiumFormat.time(end))"
    }

    /// Weiche Headline der Tagesform ohne Leistungsdruck (nicht am Wochenende).
    static func headline(recovery: Double?, pause: ActivePause) -> String? {
        switch pause.type {
        case .weekend:
            return nil
        case .sick:
            return "Gute Besserung – Ruhe hat heute Vorrang."
        case .vacation, .custom:
            guard let recovery else { return "Heute ohne Ziele – genieß den Tag." }
            if recovery >= 67 { return "Gut erholt – genieß den Tag." }
            if recovery >= 34 { return "Solide erholt – lass den Tag einfach laufen." }
            return "Dein Körper bittet um Ruhe – gönn sie dir."
        }
    }

    /// Startseiten-Look: Atmosphäre mit dem Akzent der Pause tönen (höchstens 20 %, Wochenende nicht).
    static func tinted(_ colors: (Color, Color), pause: ActivePause?) -> (Color, Color) {
        guard let pause, pause.type != .weekend else { return colors }
        return (mix(colors.0, pause.type.color, 0.2), mix(colors.1, pause.type.color, 0.2))
    }

    private static func mix(_ base: Color, _ accent: Color, _ amount: CGFloat) -> Color {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        guard UIColor(base).getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              UIColor(accent).getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return base }
        return Color(.sRGB, red: r1 + (r2 - r1) * amount, green: g1 + (g2 - g1) * amount, blue: b1 + (b2 - b1) * amount, opacity: a1)
    }
}

// MARK: - Pausen-Band

// MARK: - Heute · ohne Ziele

