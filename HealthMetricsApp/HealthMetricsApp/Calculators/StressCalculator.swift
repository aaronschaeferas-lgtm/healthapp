import Foundation

/// Stresswert 0–3 (Briefing 6.4): vergleicht die Herzfrequenz in Ruhe laufend mit der persönlichen
/// Baseline der letzten 14 Tage; Bewegung und Workouts werden herausgerechnet, die HRV des Tages
/// verschiebt den Wert leicht.
///
/// Vorgehen je Viertelstunde:
/// 1. Nicht gewertet (`nil`), wenn sie ein Workout (inkl. 10 Min. Nachlauf) berührt, wenn in ihr
///    mindestens `movementSteps` Schritte liegen (Gehen hebt den Puls aus gutem Grund) oder wenn es
///    keine Pulswerte gibt.
/// 2. Sonst: Median-Puls der Viertelstunde, eingeordnet zwischen der persönlichen "ruhigen" (10. Perzentil)
///    und "aktivierten" (90. Perzentil) Tages-Herzfrequenz in Ruhe, gemittelt über die 14 Vortage.
///    Ruhig → 0, aktiviert → 2.3 (Beginn "Hoch"), darüber bis 3.
/// 3. HRV des Tages unter der eigenen Baseline → bis zu +0.4, darüber → bis zu −0.3.
enum StressCalculator {
    /// Ab so vielen Schritten pro Viertelstunde gilt sie als Bewegung (≈ 2–3 Min. Gehen).
    static let movementSteps: Double = 250
    static let baselineDays = 14
    /// Kleinste Spanne zwischen ruhig und aktiviert (bpm) – verhindert, dass wenige bpm schon "Hoch" sind.
    private static let minimumSpan: Double = 8
    private static let workoutTail: TimeInterval = 10 * 60

    /// Schritt-Viertelstunden werden als ganzzahliger Schlüssel (Sekunden seit 1970 / 900) geführt.
    static func bucketKey(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 / StressDay.bucketSeconds).rounded(.down))
    }

    private struct DayStats {
        let calmLow: Double
        let calmHigh: Double
    }

    /// Stresstage für die letzten `days` Kalendertage (ältester zuerst). Braucht die Herzfrequenz der
    /// Tage davor für die Baseline, daher wird `strainHistory` komplett übergeben.
    static func history(
        strainHistory: [StrainMetrics],
        recoveryHistory: [RecoveryMetrics],
        stepBuckets: [Int: Double],
        days: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [StressDay] {
        let relevant = Array(strainHistory.suffix(days + baselineDays))
        guard !relevant.isEmpty else { return [] }

        var stats: [Date: DayStats] = [:]
        for day in relevant {
            let start = calendar.startOfDay(for: day.date)
            if let dayStats = dailyStats(for: day, dayStart: start, stepBuckets: stepBuckets, calendar: calendar) {
                stats[start] = dayStats
            }
        }

        var result: [StressDay] = []
        for day in relevant.suffix(days) {
            let start = calendar.startOfDay(for: day.date)
            let previous = (1...baselineDays).compactMap { offset -> DayStats? in
                guard let date = calendar.date(byAdding: .day, value: -offset, to: start) else { return nil }
                return stats[date]
            }
            // Zu wenige Vortage (z.B. ganz neue Nutzung): den Tag selbst mit einbeziehen.
            let baseline = previous.count >= 3 ? previous : previous + [stats[start]].compactMap { $0 }
            let recovery = recoveryHistory.first { calendar.isDate($0.date, inSameDayAs: start) }
            result.append(stressDay(
                for: day, dayStart: start, baseline: baseline, hrvShift: hrvShift(recovery),
                stepBuckets: stepBuckets, now: now
            ))
        }
        return result
    }

    // MARK: - Einzelschritte

    private static func excludedIntervals(for day: StrainMetrics) -> [DateInterval] {
        day.workouts.compactMap { workout in
            let start = workout.startDate.addingTimeInterval(-2 * 60)
            let end = workout.endDate.addingTimeInterval(workoutTail)
            return end > start ? DateInterval(start: start, end: end) : nil
        }
    }

    private static func isExcluded(bucketStart: Date, excluded: [DateInterval], stepBuckets: [Int: Double]) -> Bool {
        let bucketEnd = bucketStart.addingTimeInterval(StressDay.bucketSeconds)
        if excluded.contains(where: { $0.start < bucketEnd && $0.end > bucketStart }) { return true }
        return (stepBuckets[bucketKey(bucketStart)] ?? 0) >= movementSteps
    }

    /// Ruhige Tages-Herzfrequenz (06:00–23:00, ohne Bewegung/Workouts): 10. und 90. Perzentil.
    private static func dailyStats(for day: StrainMetrics, dayStart: Date, stepBuckets: [Int: Double], calendar: Calendar) -> DayStats? {
        let excluded = excludedIntervals(for: day)
        let from = dayStart.addingTimeInterval(Double(StressDay.dayStartHour) * 3600)
        let to = dayStart.addingTimeInterval(23 * 3600)
        var calm: [Double] = []
        for sample in day.heartRateSamples where sample.date >= from && sample.date < to {
            let offset = sample.date.timeIntervalSince(dayStart)
            let bucketStart = dayStart.addingTimeInterval((offset / StressDay.bucketSeconds).rounded(.down) * StressDay.bucketSeconds)
            if !isExcluded(bucketStart: bucketStart, excluded: excluded, stepBuckets: stepBuckets) {
                calm.append(sample.bpm)
            }
        }
        guard calm.count >= 20 else { return nil }
        calm.sort()
        return DayStats(calmLow: percentile(calm, 0.10), calmHigh: percentile(calm, 0.90))
    }

    private static func percentile(_ sorted: [Double], _ p: Double) -> Double {
        let index = Int((Double(sorted.count - 1) * p).rounded())
        return sorted[max(0, min(sorted.count - 1, index))]
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }

    /// HRV relativ zur eigenen Baseline: 20 % darunter → +0.3, 20 % darüber → −0.3 (gedeckelt).
    private static func hrvShift(_ recovery: RecoveryMetrics?) -> Double {
        guard let hrv = recovery?.heartRateVariability,
              let baseline = recovery?.heartRateVariabilityBaseline, baseline > 0 else { return 0 }
        let relative = (hrv - baseline) / baseline
        return Statistics.clamp(-relative * 1.5, -0.3, 0.4)
    }

    private static func stressDay(
        for day: StrainMetrics,
        dayStart: Date,
        baseline: [DayStats],
        hrvShift: Double,
        stepBuckets: [Int: Double],
        now: Date
    ) -> StressDay {
        let workouts = day.workouts.map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) }
        guard !baseline.isEmpty else {
            return StressDay(date: dayStart, values: Array(repeating: nil, count: StressDay.bucketsPerDay), workouts: workouts)
        }
        let low = Statistics.mean(baseline.map(\.calmLow))
        let high = Statistics.mean(baseline.map(\.calmHigh))
        let span = max(high - low, minimumSpan)
        let excluded = excludedIntervals(for: day)

        var grouped = Array(repeating: [Double](), count: StressDay.bucketsPerDay)
        for sample in day.heartRateSamples {
            let index = Int((sample.date.timeIntervalSince(dayStart) / StressDay.bucketSeconds).rounded(.down))
            guard index >= 0, index < StressDay.bucketsPerDay else { continue }
            grouped[index].append(sample.bpm)
        }

        var values: [Double?] = []
        values.reserveCapacity(StressDay.bucketsPerDay)
        for index in 0..<StressDay.bucketsPerDay {
            let bucketStart = dayStart.addingTimeInterval(Double(index) * StressDay.bucketSeconds)
            guard bucketStart < now, !grouped[index].isEmpty,
                  !isExcluded(bucketStart: bucketStart, excluded: excluded, stepBuckets: stepBuckets) else {
                values.append(nil)
                continue
            }
            let raw = 2.3 * (median(grouped[index]) - low) / span + hrvShift
            values.append(Statistics.clamp(raw, 0, 3))
        }
        return StressDay(date: dayStart, values: values, workouts: workouts)
    }
}
