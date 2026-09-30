import Foundation

enum DateHelpers {
    /// Kalender mit explizit auf Montag gesetztem Wochenbeginn – unabhängig von der Geräte-Region, die
    /// `Calendar.current.firstWeekday` je nach eingestelltem Land auf Sonntag oder sogar Samstag setzen
    /// kann. Für den Trainingsbereich (TrainingAvatarStore, TrainingAvatarCard, WorkoutsView,
    /// TrainingDevelopmentView) ist "diese Woche" explizit als Montag–Sonntag gefordert, unabhängig von
    /// der Region – ein `Calendar.current` mit z.B. Samstag als erstem Wochentag hätte sonst z.B. einen
    /// Samstag fälschlich der "laufenden Woche" eines darauffolgenden Montags zugerechnet.
    static let mondayFirstCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }()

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

    /// Fenster für Erholungs-Biomarker (RHR, Atemfrequenz, Hauttemperatur, SpO2): 18:00 Vortag bis
    /// 24:00 aktueller Tag. Bewusst breiter als `sleepWindow` (endet dort schon um 12:00) – diese Werte
    /// werden bei vielen Nutzern nicht nur automatisch nachts erfasst, sondern auch tagsüber. Ein zu
    /// enges Fenster lässt solche Werte fälschlich als "keine Daten" erscheinen, obwohl sie in Apple
    /// Health vorhanden sind.
    static func recoveryWindow(for date: Date, calendar: Calendar = .current) -> DateInterval {
        DateInterval(start: sleepWindow(for: date, calendar: calendar).start, end: dayInterval(for: date, calendar: calendar).end)
    }

    /// Minuten relativ zu 12:00 Uhr Mittag als stabile Referenz, damit Schlaf-/Aufwachzeiten rund um Mitternacht
    /// ohne Sprungstelle für Konsistenz-Berechnungen (Standardabweichung) verglichen werden können.
    static func minutesFromNoonReference(_ date: Date, calendar: Calendar = .current) -> Double {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let minutesSinceMidnight = Double((comps.hour ?? 0) * 60 + (comps.minute ?? 0))
        // 12:00 → 0, 23:00 → 660, 01:00 → 780, 11:59 → 1439: durchgehend ohne Sprung über Mitternacht.
        // (Vorher wurde nur bei < −720 umgerechnet – das trat nie ein, sodass 23:00 bei +660 und 01:00 bei
        // −660 landete und Bettzeiten rund um Mitternacht die Konsistenz künstlich verschlechterten.)
        let minutesFromNoon = minutesSinceMidnight - 12 * 60
        return minutesFromNoon < 0 ? minutesFromNoon + 24 * 60 : minutesFromNoon
    }
}
