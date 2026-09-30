import Foundation

/// "Dein Einfluss" auf der Erholungsseite (Briefing 7.4): Für jeden Tag aus Schritt 3 des Check-ins
/// ("Gestern") und "8+ Std. im Bett" (aus den Schlafdaten) wird verglichen, wie hoch die Erholung am
/// Folgetag – also am Morgen des Check-ins – MIT diesem Tag im Schnitt war gegenüber OHNE:
/// `effekt = (Ø mit − Ø ohne) / Ø ohne` in Prozent. Angezeigt erst ab 14 Check-ins insgesamt und je Tag
/// ab 3 Vorkommen (und 3 Tagen ohne), nach Betrag sortiert, höchstens 4 Zeilen.
enum CheckInInfluence {
    static let minimumCheckIns = 14
    static let minimumOccurrences = 3

    struct Row: Identifiable, Equatable {
        let tag: String
        let count: Int
        /// Prozent relativ zum Ohne-Wert, z.B. −14.
        let effect: Double
        var id: String { tag }
    }

    struct Result: Equatable {
        /// Check-ins, für deren Tag ein Erholungswert vorliegt.
        let usableCheckIns: Int
        let totalCheckIns: Int
        let rows: [Row]

        var isUnlocked: Bool { totalCheckIns >= CheckInInfluence.minimumCheckIns }
        var remaining: Int { max(0, CheckInInfluence.minimumCheckIns - totalCheckIns) }
    }

    static func compute(
        entries: [CheckInEntry],
        recoveryHistory: [RecoveryMetrics],
        sleepHistory: [SleepMetrics],
        calendar: Calendar = .current
    ) -> Result {
        var samples: [(tags: Set<String>, recovery: Double)] = []
        for entry in entries {
            guard let date = CheckInDay.date(entry.day),
                  let recovery = recoveryHistory.last(where: { calendar.isDate($0.date, inSameDayAs: date) }) else { continue }
            var tags = Set(entry.yesterday)
            if let sleep = sleepHistory.last(where: { calendar.isDate($0.date, inSameDayAs: date) }),
               sleep.timeInBed >= 8 * 3600 {
                tags.insert(CheckInOptions.longInBedTag)
            }
            samples.append((tags, recovery.recoveryScore))
        }

        guard entries.count >= minimumCheckIns else {
            return Result(usableCheckIns: samples.count, totalCheckIns: entries.count, rows: [])
        }

        let allTags = Set(samples.flatMap(\.tags))
        var rows: [Row] = []
        for tag in allTags {
            let with = samples.filter { $0.tags.contains(tag) }.map(\.recovery)
            let without = samples.filter { !$0.tags.contains(tag) }.map(\.recovery)
            guard with.count >= minimumOccurrences, without.count >= minimumOccurrences else { continue }
            let withoutMean = Statistics.mean(without)
            guard withoutMean > 0 else { continue }
            let effect = (Statistics.mean(with) - withoutMean) / withoutMean * 100
            rows.append(Row(tag: tag, count: with.count, effect: effect))
        }
        rows.sort { abs($0.effect) > abs($1.effect) }
        return Result(usableCheckIns: samples.count, totalCheckIns: entries.count, rows: Array(rows.prefix(4)))
    }
}
