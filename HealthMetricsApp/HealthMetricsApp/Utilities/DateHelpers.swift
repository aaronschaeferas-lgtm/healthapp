import Foundation

enum DateHelpers {
    static func startOfDay(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date)
    }

    static func dayInterval(for date: Date, calendar: Calendar = .current) -> DateInterval {
        let start = startOfDay(date, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        return DateInterval(start: start, end: end)
    }

    /// Nachtfenster 18:00 (Vortag) bis 12:00 (aktueller Tag), damit eine Schlafepisode dem richtigen Kalendertag zugeordnet wird,
    /// unabhängig davon, ob der Nutzer vor oder nach Mitternacht einschläft.
    static func sleepWindow(for date: Date, calendar: Calendar = .current) -> DateInterval {
        let day = startOfDay(date, calendar: calendar)
        let previousDay = calendar.date(byAdding: .day, value: -1, to: day)!
        let start = calendar.date(byAdding: .hour, value: 18, to: previousDay)!
        let end = calendar.date(byAdding: .hour, value: 12, to: day)!
        return DateInterval(start: start, end: end)
    }

    /// Fenster für Erholungs-Biomarker (HRV, RHR, Atemfrequenz, Hauttemperatur, SpO2): 18:00 Vortag bis
    /// 24:00 aktueller Tag. Bewusst breiter als `sleepWindow` (endet dort schon um 12:00) – HRV wird bei
    /// vielen Nutzern nicht nur automatisch nachts erfasst, sondern auch tagsüber (z.B. Achtsamkeits-/
    /// Atmen-Sitzungen). Ein zu enges Fenster lässt solche Werte fälschlich als "keine Daten" erscheinen,
    /// obwohl sie in Apple Health vorhanden sind.
    static func recoveryWindow(for date: Date, calendar: Calendar = .current) -> DateInterval {
        DateInterval(start: sleepWindow(for: date, calendar: calendar).start, end: dayInterval(for: date, calendar: calendar).end)
    }

    /// Minuten relativ zu 12:00 Uhr Mittag als stabile Referenz, damit Schlaf-/Aufwachzeiten rund um Mitternacht
    /// ohne Sprungstelle für Konsistenz-Berechnungen (Standardabweichung) verglichen werden können.
    static func minutesFromNoonReference(_ date: Date, calendar: Calendar = .current) -> Double {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let minutesSinceMidnight = Double((comps.hour ?? 0) * 60 + (comps.minute ?? 0))
        let minutesFromNoon = minutesSinceMidnight - 12 * 60
        return minutesFromNoon < -12 * 60 ? minutesFromNoon + 24 * 60 : minutesFromNoon
    }
}
