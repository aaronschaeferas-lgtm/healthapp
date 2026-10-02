import SwiftUI

/// Inhalte der Morgen-Tour (Teil 7) – alles aus denselben Quellen wie Startseite und Detailseiten
/// (Schlaf/Erholung/Vitalzeichen aus `HealthKitDataStore`, Bettzeit aus `SleepPlan`, Tag aus Kalender,
/// Wetter und Planer). Wird beim Öffnen der Tour einmal berechnet. `@MainActor`, weil Planer-Store und
/// Vitalzeichen-Konfiguration auf dem Haupt-Thread leben.
@MainActor
struct MorningTourData {
    struct Sleep {
        let hours: Int
        let minutes: Int
        let headline: String
        let samples: [SleepStageSample]
        let start: Date?
        let end: Date?
        let performance: String
        let deep: String
        let need: String
        /// "46 Min. unter Bedarf – heute um " + Bettzeit + " ins Bett."
        let hintPrefix: String
        let bedtime: String
    }

    struct Factor: Identifiable {
        let id: String
        let icon: String
        let title: String
        let value: String
        let fraction: Double
        let color: Color
        let verdict: String
    }

    struct Recovery {
        let score: Double
        let status: String
        let headline: String
        let factors: [Factor]
    }

    struct Vital: Identifiable {
        let id: String
        let label: String
        let value: String
        let unit: String
        /// `nil` = kein Normalbereich (zu wenig Verlauf).
        let state: VitalStatusState?
        let color: Color
        let isAbnormal: Bool
    }

    struct Vitals {
        let tiles: [Vital]
        var normalCount: Int { tiles.filter { !$0.isAbnormal }.count }
        let hint: (icon: String, text: String)?
    }

    struct Row: Identifiable {
        let id: String
        let icon: String
        let color: Color
        let title: String
        let subtitle: String
    }

    struct Day {
        let headline: String
        let target: ClosedRange<Double>
        let targetNote: String
        let rows: [Row]
    }

    struct KeyPoint: Identifiable {
        let id: String
        let icon: String
        let color: Color
        let text: String
    }

    let dateText: String
    let greeting: String
    let sleep: Sleep?
    let recovery: Recovery?
    let vitals: Vitals
    let day: Day
    let keyPoints: [KeyPoint]

    // MARK: - Aufbau

    static func make(
        name: String,
        dataStore: HealthKitDataStore,
        sleepPlan: SleepPlan,
        events: [PlannerEvent],
        calendarGranted: Bool,
        weather: DayWeather?,
        planner: PlannerStore,
        now: Date = Date()
    ) -> MorningTourData {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"

        let hour = Calendar.current.component(.hour, from: now)
        let salutation = hour < 12 ? "Guten Morgen" : (hour < 18 ? "Guten Tag" : "Guten Abend")
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let recoveryMetrics = dataStore.todayRecovery
        let context = PlannerDayContext(date: now, events: events, weather: weather, routines: planner.routines)
        let vitals = makeVitals(dataStore.recoveryHistory)

        return MorningTourData(
            dateText: formatter.string(from: now),
            greeting: trimmedName.isEmpty ? salutation : "\(salutation), \(trimmedName)",
            sleep: makeSleep(dataStore.today, plan: sleepPlan),
            recovery: recoveryMetrics.map(makeRecovery),
            vitals: vitals,
            day: makeDay(recovery: recoveryMetrics?.recoveryScore, context: context, calendarGranted: calendarGranted, planner: planner, now: now),
            keyPoints: makeKeyPoints(recovery: recoveryMetrics?.recoveryScore, training: context.training, plan: sleepPlan, vitals: vitals)
        )
    }

    private static func hm(_ interval: TimeInterval) -> String {
        let minutes = Int((interval / 60).rounded())
        return String(format: "%d:%02d h", minutes / 60, minutes % 60)
    }

    private static func makeSleep(_ sleep: SleepMetrics?, plan: SleepPlan) -> Sleep? {
        guard let sleep, sleep.timeAsleep > 0 else { return nil }
        let total = Int((sleep.timeAsleep / 60).rounded())
        let score = sleep.sleepPerformanceScore
        let prefix: String
        if score >= 85 { prefix = "Erholsame Nacht" }
        else if score >= 70 { prefix = "Ordentliche Nacht" }
        else if score >= 50 { prefix = "Durchwachsene Nacht" }
        else { prefix = "Kurze Nacht" }
        let headline = deepMostlyEarly(sleep) ? "\(prefix) – viel Tiefschlaf in der ersten Hälfte." : "\(prefix)."
        let missing = Int(((sleep.sleepNeed - sleep.timeAsleep) / 60).rounded())
        return Sleep(
            hours: total / 60,
            minutes: total % 60,
            headline: headline,
            samples: sleep.stageSamples,
            start: sleep.bedTime,
            end: sleep.wakeTime,
            performance: "\(Int(score.rounded())) %",
            deep: hm(sleep.deepDuration),
            need: hm(sleep.sleepNeed),
            hintPrefix: missing > 5 ? "\(missing) Min. unter Bedarf – heute um " : "Bedarf gedeckt – heute um ",
            bedtime: PremiumFormat.time(plan.bedtime)
        )
    }

    private static func deepMostlyEarly(_ sleep: SleepMetrics) -> Bool {
        guard let start = sleep.bedTime, let end = sleep.wakeTime, sleep.deepDuration > 0 else { return false }
        let middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
        let early = sleep.stageSamples.filter { $0.stage == .deep }.reduce(0.0) { total, sample in
            total + max(0, min(sample.endDate, middle).timeIntervalSince(sample.startDate))
        }
        return early / sleep.deepDuration >= 0.6
    }

    private static func makeRecovery(_ recovery: RecoveryMetrics) -> Recovery {
        let score = recovery.recoveryScore
        let headline: String
        if score >= 67 { headline = "Dein Körper ist bereit für Belastung." }
        else if score >= 34 { headline = "Solide, aber nicht voll erholt." }
        else { headline = "Dein Körper braucht heute Erholung." }

        var factors: [Factor] = []
        if let hrv = recovery.heartRateVariability {
            let mean = recovery.heartRateVariabilityBaseline ?? hrv
            let percent = mean > 0 ? (hrv - mean) / mean : 0
            let sd = max(recovery.heartRateVariabilityBaselineStdDev ?? mean * 0.1, mean * 0.07)
            let z = sd > 0 ? (hrv - mean) / sd : 0
            let (verdict, color) = verdict(z: z, percent: percent * 100, higherIsBetter: true)
            factors.append(Factor(id: "hrv", icon: "heart", title: "HRV", value: "\(Int(hrv.rounded())) ms",
                                  fraction: Statistics.clamp(0.5 + percent * 2.5, 0.08, 1), color: color, verdict: verdict))
        }
        if let rhr = recovery.restingHeartRate {
            let mean = recovery.rhrBaselineMean ?? rhr
            let sd = max(recovery.rhrBaselineStdDev ?? 2, 1.5)
            let z = (rhr - mean) / sd
            let percent = mean > 0 ? (rhr - mean) / mean : 0
            let verdict: String
            let color: Color
            if z > 1 { verdict = "erhöht (\(PremiumFormat.signed(rhr - mean)) bpm)"; color = AppPalette.accentCoral }
            else if z < -1 { verdict = "niedriger als sonst"; color = AppPalette.fillSuccess }
            else { verdict = "typisch"; color = AppPalette.accentBlue }
            factors.append(Factor(id: "rhr", icon: "heart", title: "Ruhepuls", value: "\(Int(rhr.rounded())) bpm",
                                  fraction: Statistics.clamp(0.55 - percent * 2.5, 0.08, 1), color: color, verdict: verdict))
        }
        if let rate = recovery.respiratoryRate {
            let base = recovery.respiratoryRateBaseline ?? rate
            let diff = rate - base
            let verdict: String
            let color: Color
            if diff > 1 { verdict = "erhöht (\(PremiumFormat.signed(diff, decimals: 1)) /min)"; color = AppPalette.accentCoral }
            else if diff < -1 { verdict = "niedriger als sonst"; color = AppPalette.accentCoral }
            else { verdict = "typisch"; color = AppPalette.accentBlue }
            factors.append(Factor(id: "resp", icon: "lungs", title: "Atemfrequenz", value: "\(PremiumFormat.fix(rate)) /min",
                                  fraction: Statistics.clamp(0.5 + (base > 0 ? diff / base : 0) * 2.5, 0.08, 1), color: color, verdict: verdict))
        }
        return Recovery(score: score, status: PremiumInsights.recoveryStatus(score), headline: headline, factors: factors)
    }

    private static func verdict(z: Double, percent: Double, higherIsBetter: Bool) -> (String, Color) {
        if z > 1 {
            return ("+\(Int(percent.rounded())) % über deinem Normalbereich", higherIsBetter ? AppPalette.fillSuccess : AppPalette.accentCoral)
        }
        if z < -1 {
            return ("−\(Int(abs(percent).rounded())) % unter deinem Normalbereich", higherIsBetter ? AppPalette.accentCoral : AppPalette.fillSuccess)
        }
        return ("typisch", AppPalette.accentBlue)
    }

    private static func makeVitals(_ history: [RecoveryMetrics]) -> Vitals {
        let today = history.last
        let baseline = Array(history.dropLast().suffix(30))
        var tiles: [Vital] = []
        for key in VitalzeichenCard.gridOrder {
            guard let value = today?[keyPath: key.keyPath()] else { continue }
            let status = vitalBaselineStatus(values: baseline.compactMap { $0[keyPath: key.keyPath()] })
            let state = status?.state(for: value)
            let color = state?.color(higherIsBetter: key.higherIsBetter) ?? AppPalette.fillSuccess
            let unit: String
            switch key {
            case .respiratoryRate: unit = "/min"
            case .vo2max: unit = ""
            default: unit = key.unit
            }
            tiles.append(Vital(
                id: key.rawValue, label: key.label,
                value: key.decimals == 0 ? "\(Int(value.rounded()))" : PremiumFormat.fix(value, key.decimals),
                unit: unit, state: state,
                color: state == .typical || state == nil ? AppPalette.fillSuccess : color,
                isAbnormal: state != nil && state != .typical && color == AppPalette.accentRed
            ))
        }
        let firstAbnormal = tiles.first(where: \.isAbnormal)
        return Vitals(tiles: tiles, hint: firstAbnormal.map { hint(for: $0) })
    }

    private static func hint(for vital: Vital) -> (icon: String, text: String) {
        let high = vital.state == .high
        switch vital.id {
        case VitalzeichenCard.TrendMetricKey.skinTemperature.rawValue:
            return ("thermometer.medium", high
                    ? "Hauttemperatur leicht erhöht – oft harmlos. Bleibt sie morgen hoch, sag ich dir Bescheid."
                    : "Hauttemperatur niedriger als sonst – meist harmlos, z. B. durch ein kühles Schlafzimmer.")
        case VitalzeichenCard.TrendMetricKey.rhr.rawValue:
            return ("heart", "Ruhepuls erhöht – oft ein Zeichen für Belastung, Alkohol oder einen beginnenden Infekt. Heute lieber etwas ruhiger angehen.")
        case VitalzeichenCard.TrendMetricKey.hrv.rawValue:
            return ("waveform.path.ecg", "HRV unter deinem Normalbereich – dein Nervensystem ist noch beansprucht. Plane heute etwas mehr Erholung ein.")
        case VitalzeichenCard.TrendMetricKey.respiratoryRate.rawValue:
            return ("lungs", "Atemfrequenz außerhalb deines Normalbereichs – das tritt oft ein bis zwei Tage vor Erkältungssymptomen auf.")
        case VitalzeichenCard.TrendMetricKey.bloodOxygen.rawValue:
            return ("drop", "Sauerstoffsättigung niedriger als sonst – einzelne Nächte sind meist harmlos. Bei Wiederholung im Blick behalten.")
        default:
            return ("figure.run", "VO₂max unter deinem Schnitt – der Wert schwankt über Wochen, ein einzelner Tag sagt wenig.")
        }
    }

    private static func makeDay(recovery: Double?, context: PlannerDayContext, calendarGranted: Bool, planner: PlannerStore, now: Date) -> Day {
        let target = PremiumInsights.strainTarget(forRecovery: recovery)
        let training = context.training
        let trainingText = training.map { "\(PlannerDayContext.shortTitle($0.title)) um \(PremiumFormat.time($0.start))" }

        let headline: String
        switch (recovery, trainingText) {
        case let (r?, t?) where r >= 67: headline = "Grünes Licht für \(t)."
        case let (r?, t?) where r >= 34: headline = "\(t) – heute moderat dosieren."
        case let (_?, t?): headline = "\(t)? Heute lieber locker."
        case let (r?, nil) where r >= 67: headline = "Ein guter Tag für eine intensive Einheit."
        case let (r?, nil) where r >= 34: headline = "Heute moderat trainieren."
        case (_?, nil): headline = "Heute steht Erholung im Vordergrund."
        default: headline = "Dein Tag im Überblick."
        }

        let note: String
        if let recovery {
            let level = recovery >= 67 ? "darfst du heute intensiv trainieren." : (recovery >= 34 ? "ist heute moderates Training ideal." : "solltest du dich heute schonen.")
            note = "Bei \(Int(recovery.rounded())) % Erholung \(level)"
        } else {
            note = "Sobald deine Erholung da ist, passt sich das Ziel an."
        }

        var rows: [Row] = []
        if let training {
            // Einheit aus dem Wochenplan (Teil 10): bei deutlich schlechterer Erholung lieber verschieben.
            let fromPlan = training.id.hasPrefix("weekplan-")
            let subtitle: String
            if fromPlan, let recovery, recovery < 34 {
                subtitle = "Aus deinem Wochenplan – bei \(Int(recovery.rounded())) % Erholung lieber verschieben oder leichter"
            } else if fromPlan {
                subtitle = "Aus deinem Wochenplan"
            } else {
                subtitle = "Vorschlag aus deiner Erholung"
            }
            rows.append(Row(id: "training", icon: "dumbbell", color: AppPalette.fillSuccess,
                            title: "\(PlannerDayContext.shortTitle(training.title)) · \(PremiumFormat.time(training.start))",
                            subtitle: subtitle))
        } else if let recovery {
            rows.append(Row(id: "training", icon: "dumbbell", color: AppPalette.fillSuccess,
                            title: "Kein Training geplant",
                            subtitle: recovery >= 67 ? "Deine Erholung reicht für eine intensive Einheit" : "Ein lockerer Spaziergang tut trotzdem gut"))
        }
        if calendarGranted {
            let meetings = context.timedEvents.filter { $0.kind != .training }
            if let first = meetings.first {
                var subtitle = "erster um \(PremiumFormat.time(first.start))"
                if context.firstAway != nil { subtitle += " · Abfahrt \(PremiumFormat.time(context.departure))" }
                rows.append(Row(id: "events", icon: "calendar", color: AppPalette.age,
                                title: "\(meetings.count) Termin\(meetings.count == 1 ? "" : "e")", subtitle: subtitle))
            } else {
                rows.append(Row(id: "events", icon: "calendar", color: AppPalette.age, title: "Keine Termine", subtitle: "Ein freier Tag im Kalender"))
            }
        }
        if let weather = context.weather {
            if let rain = weather.rainFrom {
                let hasUmbrella = context.extraEntries.contains { $0.item.condition == .rain }
                rows.append(Row(id: "weather", icon: "cloud.rain", color: AppPalette.accentBlue,
                                title: "\(weather.temperature)° · Regen ab \(Calendar.current.component(.hour, from: rain)) Uhr",
                                subtitle: hasUmbrella ? "Schirm steht im Los-Check" : "Denk an einen Schirm"))
            } else {
                rows.append(Row(id: "weather", icon: weather.symbol, color: AppPalette.accentBlue,
                                title: "\(weather.temperature)° · \(weather.summary)", subtitle: "Kein Regen in Sicht"))
            }
        }
        let entries = context.allEntries
        if !entries.isEmpty {
            let state = planner.state(for: now)
            let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
            if state.departedAt != nil || done == entries.count {
                rows.append(Row(id: "los", icon: "bag", color: AppPalette.accentCoral, title: "Los-Check erledigt", subtitle: "Alles dabei"))
            } else {
                let open = context.extraEntries.first { state.checks[$0.id.uuidString] != true }
                    ?? entries.first { state.checks[$0.id.uuidString] != true }
                rows.append(Row(id: "los", icon: "bag", color: AppPalette.accentCoral,
                                title: "Los-Check \(done)/\(entries.count)",
                                subtitle: open.map { "\($0.item.label) nicht vergessen" } ?? "Abfahrt \(PremiumFormat.time(context.departure))"))
            }
        }
        return Day(headline: headline, target: target, targetNote: note, rows: rows)
    }

    private static func makeKeyPoints(recovery: Double?, training: PlannerEvent?, plan: SleepPlan, vitals: Vitals) -> [KeyPoint] {
        var points: [KeyPoint] = []
        let trainingName = training.map { "\(PlannerDayContext.shortTitle($0.title)) \(PremiumFormat.time($0.start))" }
        if let recovery {
            let text: String
            if recovery >= 67 { text = trainingName.map { "Intensiv trainieren: \($0)" } ?? "Intensive Einheit möglich" }
            else if recovery >= 34 { text = trainingName.map { "Moderat trainieren: \($0)" } ?? "Heute moderat trainieren" }
            else { text = trainingName.map { "Locker bleiben: \($0)" } ?? "Heute Erholung" }
            points.append(KeyPoint(id: "training", icon: "dumbbell", color: AppPalette.fillSuccess, text: text))
        }
        points.append(KeyPoint(id: "bed", icon: "moon", color: AppPalette.accentBlue, text: "Heute \(PremiumFormat.time(plan.bedtime)) ins Bett"))
        if let abnormal = vitals.tiles.first(where: \.isAbnormal) {
            let label = abnormal.label == "Hauttemp." ? "Hauttemperatur" : abnormal.label
            points.append(KeyPoint(id: "vital", icon: "thermometer.medium", color: Color(hex: "FF7A7A"), text: "Im Blick: \(label)"))
        }
        return points
    }
}
