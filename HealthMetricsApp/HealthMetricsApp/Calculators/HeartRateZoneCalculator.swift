import Foundation

enum HeartRateZoneCalculator {
    /// Maximale Lücke zwischen zwei Messwerten, die noch als "durchgehend getragen" zählt (größere Lücken
    /// = Gerät nicht getragen / keine Messung, wird ignoriert, um Strain nicht künstlich aufzublähen).
    /// Ursprünglich 5 Minuten (auf Apple Watch/HealthKit kalibriert, sehr dichte Samples). Fitbit über
    /// Google Health misst außerhalb aktiver Trainings spürbar seltener – bei 5 Minuten fiel dort praktisch
    /// der ganze Tag durchs Raster (Strain nahe 0 trotz Training). 15 Minuten ist immer noch eng genug, um
    /// "Uhr abgelegt" zuverlässig zu erkennen, lässt Fitbits gröberes Intervall aber durch.
    private static let maxGapSeconds: TimeInterval = 15 * 60

    /// Verteilt kontinuierliche HF-Samples auf die 5 HF-Zonen (%HRmax) und summiert die jeweilige Verweildauer.
    static func zoneDurations(for samples: [HeartRateSample], maxHeartRate: Double) -> [HeartRateZoneDuration] {
        guard samples.count > 1, maxHeartRate > 0 else {
            return HeartRateZone.allCases.map { HeartRateZoneDuration(zone: $0, duration: 0) }
        }
        let sorted = samples.sorted { $0.date < $1.date }
        var totals: [HeartRateZone: TimeInterval] = [:]
        #if DEBUG
        var ignoredGapCount = 0
        var usedGapCount = 0
        #endif

        for i in 0..<(sorted.count - 1) {
            let current = sorted[i]
            let next = sorted[i + 1]
            let gap = next.date.timeIntervalSince(current.date)
            guard gap > 0, gap <= maxGapSeconds else {
                #if DEBUG
                if gap > maxGapSeconds { ignoredGapCount += 1 }
                #endif
                continue
            }

            let percentOfMax = current.bpm / maxHeartRate
            guard let zone = zone(forPercentOfMax: percentOfMax) else { continue }
            totals[zone, default: 0] += gap
            #if DEBUG
            usedGapCount += 1
            #endif
        }

        #if DEBUG
        print("[Strain] \(sorted.count) HF-Samples, \(usedGapCount) Lücken verwendet, \(ignoredGapCount) Lücken >\(Int(maxGapSeconds/60))min ignoriert")
        #endif

        return HeartRateZone.allCases.map { zone in
            HeartRateZoneDuration(zone: zone, duration: totals[zone] ?? 0)
        }
    }

    static func zone(forPercentOfMax percent: Double) -> HeartRateZone? {
        guard percent >= HeartRateZone.zone1.lowerBoundPercent else { return nil }
        for zone in HeartRateZone.allCases where percent < zone.upperBoundPercent {
            return zone
        }
        return .zone5
    }
}
