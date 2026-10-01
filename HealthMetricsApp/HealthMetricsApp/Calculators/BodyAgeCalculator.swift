import Foundation

/// Körperalter (Teil 3, Abschnitt 2): Kalenderalter + Summe der Effekte aus neun Faktoren (Schlaf,
/// Fitness, Herz). Jeder Effekt ist eine stückweise lineare Kurve gegen typische Werte verschiedener
/// Altersgruppen, begrenzt auf ±0.6 Jahre. Grundlage sind die Daten bis zum letzten Montag (Aktualisierung
/// "jeden Montag"), Mittelwerte über bis zu 6 Monate. Eine Einschätzung zur Motivation – keine Diagnose.
enum BodyAgeCalculator {
    static let maxEffect = 0.6
    static let minimumDays = 28

    enum Group: String, CaseIterable, Identifiable {
        case sleep, fitness, heart
        var id: String { rawValue }
        var title: String {
            switch self {
            case .sleep: return "Schlaf"
            case .fitness: return "Fitness"
            case .heart: return "Herz"
            }
        }
    }

    enum FactorKey: String {
        case duration, regularity, restorative, vo2, steps, strength, zone2, rhr, hrv
    }

    struct Factor: Identifiable {
        let key: FactorKey
        let group: Group
        let label: String
        let valueText: String
        let optimum: String
        /// Jahre, negativ = jünger.
        let effect: Double
        /// Möglicher Gewinn bis zum besten Wert (≤ 0).
        let bestEffect: Double
        var id: String { key.rawValue }
    }

    /// Rohwerte (Mittel über das Fenster) – Grundlage für Effekte und den Simulator.
    struct Inputs {
        var sleepHours: Double?
        var regularity: Double?
        var restorative: Double?
        var vo2: Double?
        var steps: Double?
        var strengthPerWeek: Double?
        var zoneMinutesPerWeek: Double?
        var rhr: Double?
        var hrv: Double?
    }

    struct Result {
        let cutoff: Date
        let calendarAge: Double
        let inputs: Inputs
        let factors: [Factor]
        var totalEffect: Double { factors.reduce(0) { $0 + $1.effect } }
        var bodyAge: Double { calendarAge + totalEffect }

        func groupEffect(_ group: Group) -> Double {
            factors.filter { $0.group == group }.reduce(0) { $0 + $1.effect }
        }
    }

    struct HistoryPoint: Identifiable {
        let date: Date
        let bodyAge: Double
        let calendarAge: Double
        var id: Date { date }
    }

    // MARK: - Kurven

    /// Stückweise linear zwischen Stützpunkten (x aufsteigend), außerhalb konstant.
    private static func curve(_ x: Double, _ points: [(Double, Double)]) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if x <= first.0 { return first.1 }
        if x >= last.0 { return last.1 }
        for index in 1..<points.count where x <= points[index].0 {
            let (x0, y0) = points[index - 1]
            let (x1, y1) = points[index]
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
        }
        return last.1
    }

    private static func clampEffect(_ value: Double) -> Double {
        Statistics.clamp(value, -maxEffect, maxEffect)
    }

    /// Median-VO₂max je Altersgruppe (grobe Normwerte), Frauen ca. 6 niedriger.
    static func vo2Median(age: Double, sex: UserProfile.BiologicalSex) -> Double {
        let male = curve(age, [(25, 43), (35, 41), (45, 38.5), (55, 35.5), (65, 32)])
        return sex == .female ? male - 6 : male
    }

    /// Typische HRV (ms) je Altersgruppe.
    static func hrvNorm(age: Double) -> Double {
        curve(age, [(25, 55), (35, 45), (45, 36), (55, 30), (65, 25)])
    }

    static func effect(_ key: FactorKey, value: Double, age: Double, sex: UserProfile.BiologicalSex) -> Double {
        let raw: Double
        switch key {
        case .duration: raw = curve(value, [(5.5, 0.6), (6.5, 0.3), (7, 0), (7.4, -0.1), (8.6, -0.1), (9.5, 0.2)])
        case .regularity: raw = curve(value, [(55, 0.6), (81, 0.3), (90, 0), (100, -0.2)])
        case .restorative: raw = curve(value, [(28, 0.35), (34, 0.1), (36, 0), (42, -0.2), (50, -0.3)])
        case .vo2: raw = -(value - vo2Median(age: age, sex: sex)) * 0.15
        case .steps: raw = curve(value, [(3000, 0.5), (5000, 0.3), (8000, 0), (10000, -0.12), (12000, -0.24), (16000, -0.4)])
        case .strength: raw = curve(value, [(0, 0.4), (1, 0.1), (2, -0.15), (3, -0.25)])
        case .zone2: raw = curve(value, [(0, 0.4), (60, 0.25), (150, 0), (300, -0.25)])
        case .rhr: raw = curve(value, [(48, -0.45), (54, -0.3), (60, 0), (65, 0.15), (75, 0.5)])
        case .hrv: raw = curve(value / max(hrvNorm(age: age), 1), [(0.6, 0.4), (0.85, 0.1), (1, 0), (1.3, -0.1), (1.8, -0.25)])
        }
        return clampEffect(raw)
    }

    /// Bester erreichbarer Effekt (für "Dein größter Hebel").
    private static func bestEffect(_ key: FactorKey, age: Double, sex: UserProfile.BiologicalSex) -> Double {
        switch key {
        case .duration: return -0.1
        case .regularity: return -0.2
        case .restorative: return -0.3
        case .vo2: return effect(.vo2, value: vo2Median(age: age, sex: sex) + 6, age: age, sex: sex)
        case .steps: return -0.24
        case .strength: return -0.25
        case .zone2: return -0.25
        case .rhr: return -0.3
        case .hrv: return -0.1
        }
    }

    // MARK: - Berechnung

    /// Montag 00:00 der laufenden Woche – Stichtag für "aktualisiert jeden Montag".
    static func cutoff(now: Date = Date()) -> Date {
        let calendar = DateHelpers.mondayFirstCalendar
        return calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? Calendar.current.startOfDay(for: now)
    }

    static func calendarAge(birthDate: Date, at date: Date) -> Double {
        date.timeIntervalSince(birthDate) / (365.2425 * 86400)
    }

    /// Anzahl Tage mit Schlaf- oder Erholungsdaten vor dem Stichtag.
    static func availableDays(sleepHistory: [SleepMetrics], recoveryHistory: [RecoveryMetrics], before cutoff: Date) -> Int {
        let sleepDays = sleepHistory.filter { $0.date < cutoff && $0.timeAsleep > 0 }.count
        let recoveryDays = recoveryHistory.filter { $0.date < cutoff && ($0.restingHeartRate != nil || $0.heartRateVariability != nil) }.count
        return max(sleepDays, recoveryDays)
    }

    static func inputs(
        from start: Date, to end: Date,
        sleepHistory: [SleepMetrics], recoveryHistory: [RecoveryMetrics], strainHistory: [StrainMetrics],
        strengthDates: [Date]
    ) -> Inputs {
        let sleep = sleepHistory.filter { $0.date >= start && $0.date < end && $0.timeAsleep > 0 }
        let recovery = recoveryHistory.filter { $0.date >= start && $0.date < end }
        let strain = strainHistory.filter { $0.date >= start && $0.date < end }
        let weeks = max(end.timeIntervalSince(start) / (7 * 86400), 1)

        func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : Statistics.mean(values) }

        let restorative = sleep.compactMap { night -> Double? in
            night.timeAsleep > 0 ? (night.deepDuration + night.remDuration) / night.timeAsleep * 100 : nil
        }
        let zoneMinutes = strain.reduce(0.0) { total, day in
            total + day.zoneDurations.filter { $0.zone == .zone2 || $0.zone == .zone3 }.reduce(0) { $0 + $1.duration } / 60
        }
        let stepsValues = strain.compactMap(\.steps).filter { $0 > 0 }
        let strengthCount = strengthDates.filter { $0 >= start && $0 < end }.count
        let lastVO2 = recoveryHistory.last { $0.date < end && $0.vo2Max != nil }?.vo2Max

        return Inputs(
            sleepHours: mean(sleep.map { $0.timeAsleep / 3600 }),
            regularity: mean(sleep.map(\.sleepConsistencyScore)),
            restorative: mean(restorative),
            vo2: lastVO2,
            steps: mean(stepsValues),
            strengthPerWeek: Double(strengthCount) / weeks,
            zoneMinutesPerWeek: strain.isEmpty ? nil : zoneMinutes / (Double(strain.count) / 7),
            rhr: mean(recovery.compactMap(\.restingHeartRate)),
            hrv: mean(recovery.compactMap(\.heartRateVariability))
        )
    }

    static func factors(_ inputs: Inputs, age: Double, sex: UserProfile.BiologicalSex) -> [Factor] {
        var result: [Factor] = []
        func add(_ key: FactorKey, _ group: Group, _ label: String, _ value: Double?, _ text: (Double) -> String, _ optimum: String) {
            guard let value else { return }
            result.append(Factor(
                key: key, group: group, label: label, valueText: text(value), optimum: optimum,
                effect: effect(key, value: value, age: age, sex: sex), bestEffect: bestEffect(key, age: age, sex: sex)
            ))
        }
        add(.duration, .sleep, "Schlafdauer", inputs.sleepHours, { "Ø " + PremiumFormat.duration($0 * 3600) + " h" }, "Optimal: 7–9 h")
        add(.regularity, .sleep, "Regelmäßigkeit", inputs.regularity, { "\(Int($0.rounded())) %" }, "Optimal: über 90 %")
        add(.restorative, .sleep, "Erholsamer Schlaf", inputs.restorative, { "\(Int($0.rounded())) %" }, "Tief + REM · optimal über 40 %")

        let median = vo2Median(age: age, sex: sex)
        let vo2Text: String
        if let vo2 = inputs.vo2, vo2 >= median + 4 { vo2Text = "Top 25 % in deiner Altersgruppe" }
        else if let vo2 = inputs.vo2, vo2 >= median { vo2Text = "Über dem Schnitt deiner Altersgruppe" }
        else { vo2Text = "Schnitt deiner Altersgruppe: \(PremiumFormat.fix(median))" }
        add(.vo2, .fitness, "VO₂max", inputs.vo2, { PremiumFormat.fix($0) }, vo2Text)
        add(.steps, .fitness, "Schritte", inputs.steps, { "Ø " + PremiumFormat.num($0) }, "Optimal: über 8.000 am Tag")
        add(.strength, .fitness, "Krafttraining", inputs.strengthPerWeek, { PremiumFormat.fix($0) + "× / Woche" }, "Optimal: 2× oder mehr")
        add(.zone2, .fitness, "Zone 2–3", inputs.zoneMinutesPerWeek, { "\(Int($0.rounded())) Min. / Woche" }, "Optimal: über 150 Min.")
        add(.rhr, .heart, "Ruhepuls", inputs.rhr, { "\(Int($0.rounded())) bpm" }, "Optimal: unter 60 bpm")
        let hrvText = inputs.hrv.map { $0 >= hrvNorm(age: age) ? "über deinem Altersschnitt" : "unter deinem Altersschnitt" } ?? ""
        add(.hrv, .heart, "HRV", inputs.hrv, { "\(Int($0.rounded())) ms" }, hrvText)
        return result
    }

    /// Körperalter zum Stichtag (Fenster: bis zu 6 Monate davor).
    static func result(
        birthDate: Date, sex: UserProfile.BiologicalSex, cutoff: Date,
        sleepHistory: [SleepMetrics], recoveryHistory: [RecoveryMetrics], strainHistory: [StrainMetrics],
        strengthDates: [Date], windowDays: Int = 182
    ) -> Result {
        let start = cutoff.addingTimeInterval(-Double(windowDays) * 86400)
        let values = inputs(from: start, to: cutoff, sleepHistory: sleepHistory, recoveryHistory: recoveryHistory,
                            strainHistory: strainHistory, strengthDates: strengthDates)
        let age = calendarAge(birthDate: birthDate, at: cutoff)
        return Result(cutoff: cutoff, calendarAge: age, inputs: values, factors: factors(values, age: age, sex: sex))
    }

    /// Verlauf alle 2 Wochen, jeweils aus den 4 Wochen davor (braucht mind. 14 Tage Daten im Fenster).
    static func history(
        birthDate: Date, sex: UserProfile.BiologicalSex, cutoff: Date,
        sleepHistory: [SleepMetrics], recoveryHistory: [RecoveryMetrics], strainHistory: [StrainMetrics],
        strengthDates: [Date]
    ) -> [HistoryPoint] {
        var points: [HistoryPoint] = []
        for step in stride(from: 26, through: 0, by: -1) {
            let end = cutoff.addingTimeInterval(-Double(step) * 14 * 86400)
            let start = end.addingTimeInterval(-28 * 86400)
            guard availableDays(sleepHistory: sleepHistory.filter { $0.date >= start }, recoveryHistory: recoveryHistory.filter { $0.date >= start }, before: end) >= 14 else { continue }
            let values = inputs(from: start, to: end, sleepHistory: sleepHistory, recoveryHistory: recoveryHistory,
                                strainHistory: strainHistory, strengthDates: strengthDates)
            let age = calendarAge(birthDate: birthDate, at: end)
            let total = factors(values, age: age, sex: sex).reduce(0) { $0 + $1.effect }
            points.append(HistoryPoint(date: end, bodyAge: age + total, calendarAge: age))
        }
        return points
    }

    /// Alterungstempo: Veränderung des Körperalters pro Kalenderjahr (1.0 = im Takt der Zeit), aus dem
    /// Verlauf bis `date` über bis zu 6 Monate (mind. 8 Wochen). `nil`, wenn der Verlauf zu kurz ist.
    static func pace(history: [HistoryPoint], at date: Date) -> Double? {
        let upTo = history.filter { $0.date <= date.addingTimeInterval(86400) }
        guard let last = upTo.last else { return nil }
        let earliestAllowed = last.date.addingTimeInterval(-183 * 86400)
        guard let first = upTo.first(where: { $0.date >= earliestAllowed }) else { return nil }
        let years = last.date.timeIntervalSince(first.date) / (365.2425 * 86400)
        guard years >= 8.0 / 52 else { return nil }
        let value = (last.bodyAge - first.bodyAge) / years
        return Statistics.clamp((value * 10).rounded() / 10, 0, 2)
    }
}
