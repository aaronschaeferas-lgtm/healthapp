import Foundation

enum HeartRateZoneCalculator {
    /// Verteilt kontinuierliche HF-Samples auf die 5 HF-Zonen (%HRmax) und summiert die jeweilige Verweildauer.
    static func zoneDurations(for samples: [HeartRateSample], maxHeartRate: Double) -> [HeartRateZoneDuration] {
        guard samples.count > 1, maxHeartRate > 0 else {
            return HeartRateZone.allCases.map { HeartRateZoneDuration(zone: $0, duration: 0) }
        }
        let sorted = samples.sorted { $0.date < $1.date }
        var totals: [HeartRateZone: TimeInterval] = [:]

        for i in 0..<(sorted.count - 1) {
            let current = sorted[i]
            let next = sorted[i + 1]
            let gap = next.date.timeIntervalSince(current.date)
            // Große Lücken (Gerät nicht getragen / keine Messung) ignorieren, um Strain nicht künstlich aufzublähen.
            guard gap > 0, gap <= 5 * 60 else { continue }

            let percentOfMax = current.bpm / maxHeartRate
            guard let zone = zone(forPercentOfMax: percentOfMax) else { continue }
            totals[zone, default: 0] += gap
        }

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
