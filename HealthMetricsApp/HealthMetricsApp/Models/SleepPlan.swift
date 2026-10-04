import Foundation

/// Schlafplan für die kommende Nacht (`sleepPlan()` aus dem Briefing, Abschnitt 5.2): EINE gemeinsame
/// Berechnung für Abend-Karte, Schlaf-Seite ("Dein Schlafbedarf heute Nacht") und Empfehlungssatz, damit
/// überall dieselben Werte stehen. Der Bedarf nutzt dieselben Bausteine wie der Schlafbedarf der
/// Schlafleistung (`SleepScoreCalculator`): Grundbedarf aus dem Profil + Belastungszuschlag + Anteil der
/// Schlafschuld (Hälfte, max. 45 Min.). Die Weckzeit ist die typische Aufwachzeit der letzten 7 Nächte (Median, auf 5 Min.
/// gerundet; ohne Daten 07:00).
struct SleepPlan: Equatable {
    static let windDownMinutes: Double = 30

    let baseNeed: TimeInterval
    let strainExtra: TimeInterval
    let debtExtra: TimeInterval
    /// Belastung, auf der `strainExtra` beruht (abends die von heute, tagsüber die von gestern).
    let strainReference: Double?
    let wake: Date
    /// Teil 19: Krank-Pause mit eigenen Schlafzeiten → 30 Min. früher ins Bett.
    var pauseExtra: TimeInterval = 0

    var need: TimeInterval { baseNeed + strainExtra + debtExtra + pauseExtra }
    var bedtime: Date { wake.addingTimeInterval(-need) }
    var windDown: Date { bedtime.addingTimeInterval(-Self.windDownMinutes * 60) }

    /// Abendmodus der Startseite: 20:00 bis 03:59 Uhr.
    static func isEvening(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 20 || hour < 4
    }

    static func make(
        profile: UserProfile,
        sleepHistory: [SleepMetrics],
        strainHistory: [StrainMetrics],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> SleepPlan {
        let reference = strainReference(strainHistory: strainHistory, now: now, calendar: calendar)
        let debt = SleepScoreCalculator.debtCarry(trailingSleepDebt: SleepScoreCalculator.trailingSleepDebt(from: sleepHistory, baseline: profile.baselineSleepNeed))
        var wake = wakeDate(sleepHistory: sleepHistory, now: now, calendar: calendar)
        var pauseExtra: TimeInterval = 0
        // Teil 19: Pause am Morgen des Weckers – Wochenende mit eigener Weckzeit, Krank 30 Min. mehr Schlaf.
        if let pause = PauseCenter.pauseAt(wake), pause.effects.sleepTimes {
            if let minutes = pause.wakeMinutes {
                let day = calendar.startOfDay(for: wake)
                wake = calendar.date(byAdding: .minute, value: minutes, to: day) ?? wake
            } else if pause.type == .sick {
                pauseExtra = 30 * 60
            }
        }
        return SleepPlan(
            baseNeed: roundedToFiveMinutes(profile.baselineSleepNeed),
            strainExtra: roundedToFiveMinutes(SleepScoreCalculator.strainBonus(strain: reference)),
            debtExtra: roundedToFiveMinutes(debt),
            strainReference: reference,
            wake: wake,
            pauseExtra: pauseExtra
        )
    }

    /// Abends (bis 03:59 zählt noch zum Vorabend) die Belastung des laufenden Tages, tagsüber die von gestern.
    static func strainReference(strainHistory: [StrainMetrics], now: Date, calendar: Calendar) -> Double? {
        let today = calendar.startOfDay(for: now)
        let hour = calendar.component(.hour, from: now)
        let offset: Int
        if hour >= 20 { offset = 0 } else { offset = -1 }
        guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
        return strainHistory.last { calendar.isDate($0.date, inSameDayAs: day) }?.strainScore
    }

    private static func roundedToFiveMinutes(_ interval: TimeInterval) -> TimeInterval {
        (interval / 300).rounded() * 300
    }

    /// Nächster Wecker: nach Mitternacht (bis 03:59) heute, sonst morgen – zur typischen Aufwachzeit.
    private static func wakeDate(sleepHistory: [SleepMetrics], now: Date, calendar: Calendar) -> Date {
        // Feste Weckzeit aus den Einstellungen (Teil 11) hat Vorrang vor der typischen Aufwachzeit.
        let minutes = AppSettings.wakeMinutes ?? typicalWakeMinutes(sleepHistory: sleepHistory, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let dayOffset = calendar.component(.hour, from: now) < 4 ? 0 : 1
        let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
        return calendar.date(byAdding: .minute, value: minutes, to: day) ?? day.addingTimeInterval(Double(minutes) * 60)
    }

    /// Median der Aufwachzeiten (Minuten seit Mitternacht) der letzten 7 Nächte, auf 5 Min. gerundet.
    static func typicalWakeMinutes(sleepHistory: [SleepMetrics], calendar: Calendar = .current) -> Int {
        let minutes = sleepHistory.suffix(7).compactMap(\.wakeTime).map { date -> Int in
            let components = calendar.dateComponents([.hour, .minute], from: date)
            return (components.hour ?? 0) * 60 + (components.minute ?? 0)
        }
        .filter { $0 >= 3 * 60 && $0 <= 12 * 60 }
        .sorted()
        guard !minutes.isEmpty else { return 7 * 60 }
        let median = minutes[minutes.count / 2]
        return Int((Double(median) / 5).rounded()) * 5
    }

    /// Empfehlungssatz der Abend-Karte.
    var recommendation: String {
        let windDownText = PremiumFormat.time(windDown)
        if strainExtra >= 20 * 60 {
            return "Heute war intensiver als sonst – dein Körper braucht \(Int(strainExtra / 60)) Min. mehr Schlaf. Ab \(windDownText) Bildschirm weglegen."
        }
        if debtExtra >= 15 * 60 {
            return "Du hast noch etwas Schlafschuld – \(Int(debtExtra / 60)) Min. zusätzlich holen sie heute auf. Ab \(windDownText) Bildschirm weglegen."
        }
        return "Ein normaler Tag – mit \(PremiumFormat.duration(need)) h Schlaf startest du morgen erholt. Ab \(windDownText) Bildschirm weglegen."
    }
}
