import SwiftUI

// Teil 13 · Der Planer folgt dem Tag: vier Phasen statt eines Umschalters, abgeleitet aus Weckzeit und
// Bettzeit (Einstellungen bzw. `SleepPlan`) statt fester Uhrzeiten.

enum PlannerPhase: String, CaseIterable {
    case morning, day, evening, night

    var title: String {
        switch self {
        case .morning: return "Dein Morgen"
        case .day: return "Dein Tag"
        case .evening: return "Dein Abend"
        case .night: return "Gute Nacht"
        }
    }

    var label: String {
        switch self {
        case .morning: return "Morgen"
        case .day: return "Tag"
        case .evening: return "Abend"
        case .night: return "Nacht"
        }
    }

    var icon: String {
        switch self {
        case .morning: return "sun.max"
        case .day: return "scope"
        case .evening: return "moon"
        case .night: return "moon.stars"
        }
    }

    var color: Color {
        switch self {
        // Pulse: Phasen neutral (Unterscheidung über Icon), die Nacht gehört zum Schlaf.
        case .morning, .day, .evening: return VelaColor.textPrimary
        case .night: return VelaColor.accentRecovery
        }
    }
}

/// Aktuelle Phase samt Grenzen. Alle Zeiten beziehen sich auf den logischen Tag: Zwischen Mitternacht und
/// Wecker − 90 Min. gehört alles noch zum Vortag.
struct PlannerPhaseInfo: Equatable {
    let phase: PlannerPhase
    /// Ende der aktuellen Phase (nächster Wechsel).
    let until: Date
    /// Kalendertag, zu dem die Phase gehört (Top 3, Routine, Rückblick, Journal).
    let logicalDay: Date
    let morningEnd: Date
    let eveningStart: Date
    let bedtime: Date
    /// Beginn des nächsten Morgens (Wecker − 90 Min.).
    let nightEnd: Date
}

enum PlannerPhaseCalculator {
    private static let wakeKey = "hm.plan.lastWakeMinutes"
    private static let bedKey = "hm.plan.lastBedMinutes"

    /// Phase aus Weck- und Bettzeit (Minuten seit Mitternacht), nach den Regeln aus Teil 13:
    /// Morgen = Wecker − 90 Min. bis max(12:00, Wecker + 4 Std.), Tag bis Bett − 3 Std., Abend bis Bett,
    /// Nacht bis Wecker − 90 Min.
    static func compute(now: Date, wakeMinutes: Int, bedMinutes: Int, calendar: Calendar = .current) -> PlannerPhaseInfo {
        let wake = wakeMinutes
        var bed = bedMinutes
        if bed <= wake { bed += 1440 }                 // Bettzeit nach Mitternacht (z.B. 00:30)
        let dayStart = wake - 90
        let components = calendar.dateComponents([.hour, .minute], from: now)
        var t = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        var dayOffset = 0
        if t < dayStart {                              // gehört noch zum Vortag
            t += 1440
            dayOffset = -1
        }
        let morningEnd = max(720, wake + 240)
        let eveningStart = max(morningEnd, bed - 180)  // sehr kurze Tage: Tag-Phase entfällt
        let phase: PlannerPhase
        let until: Int
        if t < morningEnd {
            phase = .morning
            until = morningEnd
        } else if t < eveningStart {
            phase = .day
            until = eveningStart
        } else if t < bed {
            phase = .evening
            until = bed
        } else {
            phase = .night
            until = dayStart + 1440
        }

        let logicalDay = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now)) ?? now
        func date(_ minutes: Int) -> Date {
            calendar.date(byAdding: .minute, value: minutes, to: logicalDay) ?? logicalDay
        }
        return PlannerPhaseInfo(
            phase: phase,
            until: date(until),
            logicalDay: logicalDay,
            morningEnd: date(morningEnd),
            eveningStart: date(eveningStart),
            bedtime: date(bed),
            nightEnd: date(dayStart + 1440)
        )
    }

    /// Phase für jetzt. Mit `plan` aus dem Schlafplan (Weckzeit + Bettzeit inkl. Schlafbedarf); die Werte
    /// werden gemerkt, damit auch Stellen ohne Gesundheitsdaten (App-Start) dieselbe Phase sehen.
    static func current(now: Date = Date(), plan: SleepPlan? = nil, calendar: Calendar = .current) -> PlannerPhaseInfo {
        let defaults = UserDefaults.standard
        let wake: Int
        let bed: Int
        if let plan {
            wake = minutes(of: plan.wake, calendar: calendar)
            bed = minutes(of: plan.bedtime, calendar: calendar)
            if defaults.object(forKey: wakeKey) as? Int != wake { defaults.set(wake, forKey: wakeKey) }
            if defaults.object(forKey: bedKey) as? Int != bed { defaults.set(bed, forKey: bedKey) }
        } else {
            wake = AppSettings.wakeMinutes ?? (defaults.object(forKey: wakeKey) as? Int) ?? 7 * 60
            let fallbackBed = ((wake - Int(AppSettings.sleepNeed / 60)) % 1440 + 1440) % 1440
            bed = (defaults.object(forKey: bedKey) as? Int) ?? fallbackBed
        }
        return compute(now: now, wakeMinutes: wake, bedMinutes: bed, calendar: calendar)
    }

    private static func minutes(of date: Date, calendar: Calendar) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}
