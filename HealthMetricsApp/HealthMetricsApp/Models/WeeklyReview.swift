import Foundation

/// Wochenrückblick (Briefing 6.5), komplett aus den vorhandenen Daten berechnet: Kennzahlen gegen die
/// Vorwoche, Belastung & Erholung je Tag, Training, Bettzeiten, Höhepunkte, Check-in-Tags und ein daraus
/// abgeleiteter Fokus für die nächste Woche. Die Woche läuft Montag–Sonntag; angezeigt wird sonntags die
/// laufende, sonst die zuletzt abgeschlossene Woche.
struct WeeklyReview {
    struct Day: Identifiable {
        let date: Date
        let recovery: Double?
        let strain: Double?
        let sleep: TimeInterval?
        let stress: Double?
        /// Bettzeit der Nacht VOR diesem Tag als Dezimalstunden (nach Mitternacht > 24, z.B. 24.3 = 00:18).
        let bedtimeHours: Double?
        var id: Date { date }
    }

    struct TypeShare: Identifiable {
        let type: WorkoutType
        let count: Int
        let minutes: Int
        var id: WorkoutType { type }
    }

    struct TagCount: Identifiable {
        let tag: String
        let count: Int
        var id: String { tag }
    }

    struct Focus {
        let title: String
        let reason: String
    }

    let weekStart: Date
    let weekEnd: Date
    let weekNumber: Int
    /// Kennung für "schon gesehen", z.B. "2026-W40".
    let key: String
    let days: [Day]

    let recoveryAverage: Double?
    let previousRecoveryAverage: Double?
    let sleepAverage: TimeInterval?
    let previousSleepAverage: TimeInterval?
    let strainSum: Double?
    let previousStrainSum: Double?
    let stressAverage: Double?
    let previousStressAverage: Double?

    let headline: String
    let summary: String
    let strainRecoveryInsight: String?

    let trainingDone: Int
    let trainingGoal: Int
    let trainingMinutes: Int
    let trainingByType: [TypeShare]

    let bedtimeMedian: Double?
    let bedtimeSpreadMinutes: Int?

    let mostRecovered: Day?
    let hardest: Day?
    let calmest: Day?

    let checkInDays: Int
    let checkInTags: [TagCount]

    let focus: Focus
    /// Vela: Ø-Belastung der Vorwoche (Tage mit Wert) für „Belastung Ø“.
    var previousStrainAverage: Double? = nil

    // MARK: - Zeitraum

    /// Sonntag ab 17:00 (zeitgleich mit der Wochenplanung) bis Montag 23:59 erscheint der Hinweis auf der
    /// Startseite.
    static func isHintWindow(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        return (weekday == 1 && hour >= 17) || weekday == 2
    }

    /// Montag der Rückblick-Woche: sonntags die laufende, sonst die zuletzt abgeschlossene Woche.
    static func reviewWeekStart(now: Date, calendar: Calendar = .current) -> Date {
        let mondayCalendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: now)
        let currentStart = mondayCalendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let isSunday = calendar.component(.weekday, from: now) == 1
        if isSunday { return calendar.startOfDay(for: currentStart) }
        return calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: currentStart)) ?? currentStart
    }

    static func weekKey(for weekStart: Date) -> String {
        let iso = Calendar(identifier: .iso8601)
        let week = iso.component(.weekOfYear, from: weekStart)
        let year = iso.component(.yearForWeekOfYear, from: weekStart)
        return "\(year)-W\(week)"
    }

    // MARK: - Aufbau

    static func build(
        now: Date = Date(),
        sleepHistory: [SleepMetrics],
        recoveryHistory: [RecoveryMetrics],
        strainHistory: [StrainMetrics],
        stressHistory: [StressDay],
        workoutRows: [WorkoutDisplayEntry],
        trainingDone: Int,
        trainingGoal: Int,
        checkIns: [CheckInEntry],
        calendar: Calendar = .current
    ) -> WeeklyReview {
        let start = reviewWeekStart(now: now, calendar: calendar)
        let dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let previousStart = calendar.date(byAdding: .day, value: -7, to: start) ?? start
        let previousDates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: previousStart) }

        func day(_ date: Date) -> Day {
            let sleep = sleepHistory.last { calendar.isDate($0.date, inSameDayAs: date) }
            return Day(
                date: date,
                recovery: recoveryHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.recoveryScore,
                strain: strainHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.strainScore,
                sleep: sleep.flatMap { $0.timeAsleep > 0 ? $0.timeAsleep : nil },
                stress: stressHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.average,
                bedtimeHours: sleep?.bedTime.map { bedtimeHours($0, calendar: calendar) }
            )
        }

        let days = dates.map(day)
        let previousDays = previousDates.map(day)

        let recoveryAverage = mean(days.compactMap(\.recovery))
        let sleepAverage = mean(days.compactMap(\.sleep))
        let strainValues = days.compactMap(\.strain)
        let strainSum: Double? = strainValues.isEmpty ? nil : strainValues.reduce(0, +)
        let previousStrainValues = previousDays.compactMap(\.strain)
        let stressAverage = mean(days.compactMap(\.stress))

        let bedtimes = days.compactMap(\.bedtimeHours)
        let bedtimeMedian = median(bedtimes)
        let spread: Int? = bedtimeMedian.flatMap { median in
            bedtimes.count >= 3 ? Int((bedtimes.map { abs($0 - median) }.max() ?? 0) * 60) : nil
        }

        let weekRows = workoutRows.filter { $0.date >= start && $0.date < (calendar.date(byAdding: .day, value: 7, to: start) ?? start) }
        var shares: [WorkoutType: (count: Int, minutes: Int)] = [:]
        for row in weekRows {
            let current = shares[row.type] ?? (0, 0)
            shares[row.type] = (current.count + 1, current.minutes + row.durationMinutes)
        }
        let typeShares = shares.map { TypeShare(type: $0.key, count: $0.value.count, minutes: $0.value.minutes) }
            .sorted { $0.minutes > $1.minutes }

        let weekKeys = Set(dates.map { CheckInDay.key($0) })
        let weekCheckIns = checkIns.filter { weekKeys.contains($0.day) }
        var tagCounts: [String: Int] = [:]
        for entry in weekCheckIns {
            for tag in entry.yesterday { tagCounts[tag, default: 0] += 1 }
        }
        let tags = tagCounts.map { TagCount(tag: $0.key, count: $0.value) }
            .sorted { $0.count == $1.count ? $0.tag < $1.tag : $0.count > $1.count }

        let focus = focusSuggestion(
            bedtimeMedian: bedtimeMedian, spread: spread, sleepAverage: sleepAverage,
            sleepNeed: mean(sleepHistory.filter { sleep in dates.contains { calendar.isDate(sleep.date, inSameDayAs: $0) } }.map(\.sleepNeed)),
            trainingDone: trainingDone, trainingGoal: trainingGoal, stressAverage: stressAverage,
            sleepHistory: sleepHistory, recoveryHistory: recoveryHistory, calendar: calendar
        )

        let headline = makeHeadline(
            recoveryAverage: recoveryAverage, weekStart: start, recoveryHistory: recoveryHistory,
            trainingDone: trainingDone, trainingGoal: trainingGoal, calendar: calendar
        )

        return WeeklyReview(
            weekStart: start,
            weekEnd: dates.last ?? start,
            weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: start),
            key: weekKey(for: start),
            days: days,
            recoveryAverage: recoveryAverage,
            previousRecoveryAverage: mean(previousDays.compactMap(\.recovery)),
            sleepAverage: sleepAverage,
            previousSleepAverage: mean(previousDays.compactMap(\.sleep)),
            strainSum: strainSum,
            previousStrainSum: previousStrainValues.isEmpty ? nil : previousStrainValues.reduce(0, +),
            stressAverage: stressAverage,
            previousStressAverage: mean(previousDays.compactMap(\.stress)),
            headline: headline,
            summary: makeSummary(
                trainingDone: trainingDone, trainingGoal: trainingGoal,
                sleepAverage: sleepAverage, previousSleepAverage: mean(previousDays.compactMap(\.sleep)),
                recoveryAverage: recoveryAverage, focusKind: focus.kind
            ),
            strainRecoveryInsight: makeStrainInsight(days: days),
            trainingDone: trainingDone,
            trainingGoal: trainingGoal,
            trainingMinutes: weekRows.reduce(0) { $0 + $1.durationMinutes },
            trainingByType: typeShares,
            bedtimeMedian: bedtimeMedian,
            bedtimeSpreadMinutes: spread,
            mostRecovered: days.filter { $0.recovery != nil }.max { ($0.recovery ?? 0) < ($1.recovery ?? 0) },
            hardest: days.filter { $0.strain != nil }.max { ($0.strain ?? 0) < ($1.strain ?? 0) },
            calmest: days.filter { $0.stress != nil }.min { ($0.stress ?? 0) < ($1.stress ?? 0) },
            checkInDays: weekCheckIns.count,
            checkInTags: Array(tags.prefix(4)),
            focus: focus.focus,
            previousStrainAverage: mean(previousStrainValues)
        )
    }

    // MARK: - Hilfen

    static func bedtimeHours(_ date: Date, calendar: Calendar = .current) -> Double {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hours = Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60
        return hours < 12 ? hours + 24 : hours
    }

    /// "23:12" aus Dezimalstunden (auch > 24).
    static func clockText(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded()) % (24 * 60)
        return String(format: "%02d:%02d", totalMinutes / 60, totalMinutes % 60)
    }

    private static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : Statistics.mean(values)
    }

    private static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }

    private static func makeHeadline(
        recoveryAverage: Double?, weekStart: Date, recoveryHistory: [RecoveryMetrics],
        trainingDone: Int, trainingGoal: Int, calendar: Calendar
    ) -> String {
        if let current = recoveryAverage {
            // Vorwochen rückwärts durchgehen, bis eine mindestens gleich gute Woche kommt.
            var weeksBack = 1
            var comparedWeeks = 0
            var betterWeekStart: Date?
            while weeksBack <= 26 {
                guard let start = calendar.date(byAdding: .day, value: -7 * weeksBack, to: weekStart),
                      let end = calendar.date(byAdding: .day, value: 7, to: start) else { break }
                let values = recoveryHistory.filter { $0.date >= start && $0.date < end }.map(\.recoveryScore)
                if values.count >= 4 {
                    comparedWeeks += 1
                    if Statistics.mean(values) >= current {
                        betterWeekStart = start
                        break
                    }
                }
                weeksBack += 1
            }
            if let betterWeekStart, weeksBack >= 3 {
                return "Deine stärkste Woche seit \(PremiumFormat.monthName(betterWeekStart))."
            }
            if betterWeekStart == nil, comparedWeeks >= 8 {
                return "Deine stärkste Woche seit Monaten."
            }
        }
        if trainingDone < trainingGoal {
            let missing = trainingGoal - trainingDone
            return missing == 1 ? "Solide Woche – ein Training fehlte." : "Solide Woche – \(missing) Trainings fehlten."
        }
        return "Eine ausgeglichene Woche."
    }

    private enum FocusKind { case bedtime, sleep, training, stress, keep }

    private static func makeSummary(
        trainingDone: Int, trainingGoal: Int, sleepAverage: TimeInterval?, previousSleepAverage: TimeInterval?,
        recoveryAverage: Double?, focusKind: FocusKind
    ) -> String {
        var parts: [String] = []
        parts.append(trainingDone >= trainingGoal ? "Alle \(trainingGoal) Einheiten geschafft" : "\(trainingDone) von \(trainingGoal) Einheiten geschafft")
        if let sleepAverage, let previousSleepAverage {
            let diff = sleepAverage - previousSleepAverage
            if diff >= 10 * 60 { parts.append("mehr geschlafen als in der Vorwoche") }
            else if diff <= -10 * 60 { parts.append("weniger geschlafen als in der Vorwoche") }
            else { parts.append("ähnlich viel geschlafen wie in der Vorwoche") }
        }
        var sentence = parts.joined(separator: ", ")
        if let recoveryAverage {
            let phrase = recoveryAverage >= 67 ? "dabei gut erholt" : (recoveryAverage >= 50 ? "solide erholt" : "eher wenig erholt")
            sentence += " und \(phrase)"
        }
        sentence += "."
        switch focusKind {
        case .bedtime: sentence += " Einziger Ausreißer: die Bettzeit."
        case .sleep: sentence += " Ausbaufähig: die Schlafdauer."
        case .stress: sentence += " Ausbaufähig: dein Stresslevel."
        case .training, .keep: break
        }
        return sentence
    }

    private static func makeStrainInsight(days: [Day]) -> String? {
        guard let hardestIndex = days.indices.filter({ days[$0].strain != nil }).max(by: { (days[$0].strain ?? 0) < (days[$1].strain ?? 0) }),
              let strain = days[hardestIndex].strain else { return nil }
        let name = PremiumFormat.weekdayLong(days[hardestIndex].date)
        let strainText = PremiumFormat.fix(strain)
        guard hardestIndex < days.count - 1 else {
            return "Dein härtester Tag war der \(name) (\(strainText)) – plane danach bewusst Erholung ein."
        }
        if let recoveredIndex = days.indices.first(where: { $0 > hardestIndex && (days[$0].recovery ?? 0) >= 67 }) {
            let gap = recoveredIndex - hardestIndex
            let when = gap == 1 ? "schon am Folgetag" : "erst am \(PremiumFormat.weekdayLong(days[recoveredIndex].date))"
            return "Nach dem harten \(name) (\(strainText)) warst du \(when) wieder voll erholt – \(gap == 1 ? "ein Tag Regeneration reicht dir" : "\(gap) Tage Regeneration nach harten Einheiten passen zu dir")."
        }
        if let next = days[hardestIndex + 1].recovery {
            return "Nach dem harten \(name) (\(strainText)) lag deine Erholung am Folgetag bei \(Int(next.rounded())) % – danach lohnt sich ein ruhiger Tag."
        }
        return nil
    }

    private static func focusSuggestion(
        bedtimeMedian: Double?, spread: Int?, sleepAverage: TimeInterval?, sleepNeed: Double?,
        trainingDone: Int, trainingGoal: Int, stressAverage: Double?,
        sleepHistory: [SleepMetrics], recoveryHistory: [RecoveryMetrics], calendar: Calendar
    ) -> (focus: Focus, kind: FocusKind) {
        if let bedtimeMedian, let spread, spread >= 45 {
            let target = (bedtimeMedian * 2).rounded(.down) / 2
            let targetText = target.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(target) % 24) Uhr" : "\(clockText(target)) Uhr"
            // Bettzeit vor dem Ziel vs. danach: Erholung am Morgen danach (letzte 28 Nächte).
            var early: [Double] = []
            var late: [Double] = []
            for sleep in sleepHistory.suffix(28) {
                guard let bed = sleep.bedTime,
                      let recovery = recoveryHistory.last(where: { calendar.isDate($0.date, inSameDayAs: sleep.date) }) else { continue }
                if bedtimeHours(bed, calendar: calendar) < target { early.append(recovery.recoveryScore) }
                else { late.append(recovery.recoveryScore) }
            }
            var reason = "Regelmäßige Bettzeiten sind einer der stärksten Hebel für deine Erholung."
            if early.count >= 3, late.count >= 3 {
                let diff = Statistics.mean(early) - Statistics.mean(late)
                if diff >= 3 {
                    reason = "An Tagen mit Bettzeit vor \(targetText) lag deine Erholung im Schnitt \(Int(diff.rounded())) Punkte höher."
                }
            }
            return (Focus(title: "Vor \(targetText) ins Bett – an 5 von 7 Abenden.", reason: reason), .bedtime)
        }
        if let sleepAverage, let sleepNeed, sleepNeed - sleepAverage >= 30 * 60 {
            let deficit = Int(((sleepNeed - sleepAverage) / 60).rounded())
            return (Focus(title: "Jede Nacht 30 Min. mehr Schlaf.", reason: "Du lagst diese Woche im Schnitt \(deficit) Min. unter deinem Schlafbedarf."), .sleep)
        }
        if trainingDone < trainingGoal {
            return (Focus(title: "\(trainingGoal) Einheiten fest einplanen.", reason: "Diese Woche waren es \(trainingDone) von \(trainingGoal) – feste Termine im Kalender helfen."), .training)
        }
        if let stressAverage, stressAverage >= 1.5 {
            return (Focus(title: "Zwei bewusste Pausen pro Tag.", reason: "Dein Stress lag im Schnitt bei \(PremiumFormat.fix(stressAverage)) – kurze Pausen ohne Bildschirm senken ihn spürbar."), .stress)
        }
        return (Focus(title: "Die Routine halten.", reason: "Schlaf, Training und Erholung waren im Gleichgewicht – genau so weiter."), .keep)
    }
}
