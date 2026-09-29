import Foundation

/// Aktivenergie und Puls-Vollständigkeit für live aufgezeichnete Krafttrainings (siehe
/// `DashboardViewModel.exportPendingLiveWorkouts`).
enum WorkoutEnergyCalculator {
    /// Größte erlaubte Lücke zwischen zwei Pulswerten, damit der Verlauf als vollständig gilt.
    static let maxHeartRateGap: TimeInterval = 5 * 60
    /// Wie weit der erste/letzte Pulswert vom Trainingsbeginn/-ende entfernt sein darf.
    static let edgeTolerance: TimeInterval = 3 * 60

    /// Vollständig = Werte vom Anfang bis zum Ende des Trainings, ohne Lücke über 5 Minuten. Nur dann wird
    /// das Workout nach Apple Health geschrieben (ausdrücklicher Wunsch: nur vollständig).
    static func isComplete(_ samples: [HeartRateSample], start: Date, end: Date) -> Bool {
        let sorted = samples.filter { $0.date >= start.addingTimeInterval(-60) && $0.date <= end.addingTimeInterval(60) }.sorted { $0.date < $1.date }
        guard sorted.count >= 2, let first = sorted.first, let last = sorted.last else { return false }
        guard first.date <= start.addingTimeInterval(edgeTolerance), last.date >= end.addingTimeInterval(-edgeTolerance) else { return false }
        return zip(sorted, sorted.dropFirst()).allSatisfy { $1.date.timeIntervalSince($0.date) <= maxHeartRateGap }
    }

    /// Aktivenergie aus dem Pulsverlauf nach Keytel et al. (2005) – der etablierte Standard für
    /// pulsbasierte Kalorienschätzung (auch Grundlage vieler Wearables) –, abzüglich des Grundumsatzes
    /// (Mifflin-St-Jeor), weil Apple Health "Aktive Energie" getrennt vom Ruheverbrauch führt.
    static func activeEnergy(samples: [HeartRateSample], start: Date, end: Date, profile: UserProfile, weightKg: Double?) -> Double {
        let sorted = samples.filter { $0.date >= start && $0.date <= end }.sorted { $0.date < $1.date }
        guard sorted.count >= 2 else { return 0 }
        let weight = weightKg ?? 75
        let age = Double(profile.age ?? 30)
        let bmrPerMinute = EnergyBalanceCalculator.basalMetabolicRate(
            weightKg: weight, heightCm: profile.heightCm ?? 175, age: Int(age), biologicalSex: profile.biologicalSex
        ) / 1440

        var total: Double = 0
        for (current, next) in zip(sorted, sorted.dropFirst()) {
            let minutes = next.date.timeIntervalSince(current.date) / 60
            guard minutes > 0, minutes * 60 <= maxHeartRateGap else { continue }
            let gross = grossKcalPerMinute(heartRate: current.bpm, weightKg: weight, age: age, sex: profile.biologicalSex)
            total += max(0, gross - bmrPerMinute) * minutes
        }
        return total
    }

    private static func grossKcalPerMinute(heartRate hr: Double, weightKg w: Double, age a: Double, sex: UserProfile.BiologicalSex) -> Double {
        let male = (-55.0969 + 0.6309 * hr + 0.1988 * w + 0.2017 * a) / 4.184
        let female = (-20.4022 + 0.4472 * hr - 0.1263 * w + 0.074 * a) / 4.184
        switch sex {
        case .male: return male
        case .female: return female
        case .other, .notSet: return (male + female) / 2
        }
    }
}
