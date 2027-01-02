import Foundation

/// Reine Rechen- und Formatierhilfen für die Trainingsaufzeichnung (Teil 14) – ohne Zustand, daher gut
/// testbar (`TrainingMathTests`).
enum TrainingMath {
    /// Größte Lücke zwischen zwei Pulswerten, die noch als durchgehend gilt.
    static let maxGap: TimeInterval = 10

    // MARK: Kalorien (Keytel 2005)

    /// kcal pro Minute aus dem Puls (Keytel et al. 2005).
    static func keytelKcalPerMinute(heartRate: Double, weightKg: Double, age: Double, sex: UserProfile.BiologicalSex) -> Double {
        let joules: Double
        if sex == .female {
            joules = -20.4022 + 0.4472 * heartRate - 0.1263 * weightKg + 0.074 * age
        } else {
            joules = -55.0969 + 0.6309 * heartRate + 0.1988 * weightKg + 0.2017 * age
        }
        return max(0, joules / 4.184)
    }

    /// Kalorien über die Pulswerte (Lücken über 10 s zählen nicht).
    static func calories(_ samples: [HRPoint], weightKg: Double, age: Double, sex: UserProfile.BiologicalSex) -> Double {
        var total: Double = 0
        for (current, next) in zip(samples, samples.dropFirst()) {
            let seconds = next.t.timeIntervalSince(current.t)
            guard seconds > 0, seconds <= maxGap else { continue }
            total += keytelKcalPerMinute(heartRate: Double(current.bpm), weightKg: weightKg, age: age, sex: sex) * seconds / 60
        }
        return total
    }

    // MARK: Zonen (50/60/70/80/90 % der maximalen Herzfrequenz)

    /// Zone 0…4 (für Zone 1…5), `nil` unter 50 %.
    static func zoneIndex(bpm: Double, maxHeartRate: Double) -> Int? {
        guard maxHeartRate > 0, let zone = HeartRateZoneCalculator.zone(forPercentOfMax: bpm / maxHeartRate) else { return nil }
        return zone.rawValue - 1
    }

    /// Untere Grenze der Zone (0…4) in bpm.
    static func zoneLower(_ index: Int, maxHeartRate: Double) -> Int {
        Int((maxHeartRate * (0.5 + 0.1 * Double(index))).rounded())
    }

    /// Position 0…1 auf einer 5-Segment-Zonenleiste (50–100 % Max-Puls).
    static func zoneBarPosition(bpm: Double, maxHeartRate: Double) -> Double {
        guard maxHeartRate > 0 else { return 0 }
        return min(max((bpm / maxHeartRate - 0.5) / 0.5, 0), 1)
    }

    /// Sekunden je Zone 1…5.
    static func zoneDurations(_ samples: [HRPoint], maxHeartRate: Double) -> [TimeInterval] {
        var durations = Array(repeating: TimeInterval(0), count: 5)
        for (current, next) in zip(samples, samples.dropFirst()) {
            let seconds = next.t.timeIntervalSince(current.t)
            guard seconds > 0, seconds <= maxGap, let zone = zoneIndex(bpm: Double(current.bpm), maxHeartRate: maxHeartRate) else { continue }
            durations[zone] += seconds
        }
        return durations
    }

    /// Anteil des Zeitraums, der mit Pulswerten abgedeckt ist (Lücken bis 2 Min. zählen als abgedeckt).
    static func coverage(_ dates: [Date], start: Date, end: Date, maxGap: TimeInterval = 120) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        let sorted = dates.filter { $0 >= start && $0 <= end }.sorted()
        var covered: TimeInterval = 0
        for (current, next) in zip(sorted, sorted.dropFirst()) {
            let gap = next.timeIntervalSince(current)
            if gap <= maxGap { covered += gap }
        }
        return min(1, covered / total)
    }

    // MARK: Intervalle

    struct IntervalState: Equatable {
        /// 1-basiert.
        var round: Int
        var rounds: Int
        var isWork: Bool
        /// Restsekunden der laufenden Phase.
        var remaining: Int
        var finished: Bool
    }

    static func intervalState(activeSeconds: TimeInterval, work: Int, rest: Int, rounds: Int) -> IntervalState {
        let work = max(work, 1), rest = max(rest, 0), rounds = max(rounds, 1)
        let cycle = Double(work + rest)
        let elapsed = max(activeSeconds, 0)
        // Die letzte Runde endet nach der Arbeitsphase.
        let total = cycle * Double(rounds) - Double(rest)
        if elapsed >= total {
            return IntervalState(round: rounds, rounds: rounds, isWork: false, remaining: 0, finished: true)
        }
        let index = Int(elapsed / cycle)
        let within = elapsed - Double(index) * cycle
        let isWork = within < Double(work)
        let remaining = isWork ? Double(work) - within : cycle - within
        return IntervalState(round: index + 1, rounds: rounds, isWork: isWork, remaining: Int(remaining.rounded(.up)), finished: false)
    }

    // MARK: Formatierung

    /// "23:41" bzw. "1:02:03".
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// Pace "5:38" (Sekunden pro km); unplausible Werte → "–:––".
    static func pace(_ secondsPerKm: Double?) -> String {
        guard let secondsPerKm, secondsPerKm.isFinite, secondsPerKm > 60, secondsPerKm < 60 * 60 else { return "–:––" }
        let total = Int(secondsPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Deutsche Dezimalzahl ("4,12").
    static func decimal(_ value: Double, _ digits: Int) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// Gewicht ohne überflüssige Nachkommastelle ("62,5", "60").
    static func kgText(_ kg: Double) -> String {
        kg.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(kg)) : decimal(kg, 1)
    }

    /// Sprechbare Pace ("5 Minuten 44").
    static func spokenPace(_ secondsPerKm: Double) -> String {
        let total = Int(secondsPerKm.rounded())
        let minutes = total / 60, seconds = total % 60
        return seconds == 0 ? "\(minutes) Minuten" : "\(minutes) Minuten \(seconds)"
    }

    // MARK: Abschluss

    /// Titel nach Ergebnis: Ziel erreicht/Bestwert → "Starker Lauf."/"Starke Einheit.", > 70 % in Zone 1–2 →
    /// "Lockere Einheit.", sonst "Gute Einheit.".
    static func summaryTitle(type: WorkoutType, strong: Bool, zoneDurations: [TimeInterval]) -> String {
        if strong { return type == .laufen ? "Starker Lauf." : "Starke Einheit." }
        let total = zoneDurations.reduce(0, +)
        if total > 0, zoneDurations.count >= 2, (zoneDurations[0] + zoneDurations[1]) / total > 0.7 {
            return "Lockere Einheit."
        }
        return "Gute Einheit."
    }

    /// Ob der Puls sich in der Pause erholt hat: ≥ 30 bpm unter der Satzspitze oder unter Zone 2.
    static func isRecovered(current: Int, peak: Int?, maxHeartRate: Double) -> Bool {
        if let peak, peak - current >= 30 { return true }
        return Double(current) < maxHeartRate * 0.6
    }
}
