import Foundation

/// Berechnet den kardiovaskulären Strain (0-21) analog zu WHOOP: Zeit in HF-Zonen wird gewichtet aufsummiert
/// und über eine Sättigungskurve (exponentiell abnehmender Grenznutzen) auf die 0-21-Skala gemappt.
/// Dadurch braucht ein Anstieg von 18 auf 19 deutlich mehr Belastung als von 5 auf 6 – wie beim WHOOP-Strain.
enum StrainScoreCalculator {
    /// Kalibriert, sodass ein durchschnittlich aktiver Tag (~45 Min. in Zone 3-4) einen Strain von ca. 10-12 ergibt.
    private static let saturationConstant = 0.09
    private static let maxStrain = 21.0

    static func score(forZoneDurations zoneDurations: [HeartRateZoneDuration]) -> Double {
        let rawLoad = zoneDurations.reduce(0.0) { partial, zoneDuration in
            partial + (zoneDuration.duration / 60) * zoneDuration.zone.strainMultiplier
        }
        let strain = maxStrain * (1 - exp(-saturationConstant * rawLoad))
        return Statistics.clamp(strain, 0, maxStrain)
    }

    static func score(forHeartRateSamples samples: [HeartRateSample], maxHeartRate: Double) -> (score: Double, zoneDurations: [HeartRateZoneDuration]) {
        let zones = HeartRateZoneCalculator.zoneDurations(for: samples, maxHeartRate: maxHeartRate)
        return (score(forZoneDurations: zones), zones)
    }
}
