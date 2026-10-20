import SwiftUI

/// Stufen des Stresswerts (Skala 0–3), jeweils mit fester Farbe (Briefing 6.4).
enum StressLevel: Int, CaseIterable, Identifiable {
    case calm, low, medium, high

    var id: Int { rawValue }

    init(value: Double) {
        switch value {
        case ..<0.5: self = .calm
        case ..<1.5: self = .low
        case ..<2.3: self = .medium
        default: self = .high
        }
    }

    var label: String {
        switch self {
        case .calm: return "Ruhe"
        case .low: return "Niedrig"
        case .medium: return "Mittel"
        case .high: return "Hoch"
        }
    }

    var color: Color {
        switch self {
        case .calm: return VelaColor.accentRecovery
        case .low: return VelaColor.accentStrain
        case .medium: return VelaColor.stateMid
        case .high: return VelaColor.statusCritical
        }
    }
}

/// Stresswerte eines Kalendertags in Viertelstunden (96 Werte ab 00:00). `nil` = nicht gewertet: keine
/// Pulswerte, Bewegung (viele Schritte) oder Workout – siehe `StressCalculator`.
struct StressDay: Equatable {
    static let bucketSeconds: TimeInterval = 15 * 60
    static let bucketsPerDay = 96
    /// Ab hier zählt ein Tag für Durchschnitt/Verteilung (die Nacht bildet der Schlaf ab, nicht der Stress).
    static let dayStartHour = 6

    let date: Date
    let values: [Double?]
    /// Workouts des Tages (für die hinterlegten Bereiche im Verlauf).
    let workouts: [DateInterval]

    func bucketStart(_ index: Int) -> Date {
        date.addingTimeInterval(Double(index) * Self.bucketSeconds)
    }

    private var firstDayBucket: Int { Self.dayStartHour * 4 }

    /// Alle gewerteten Viertelstunden ab 06:00.
    var dayValues: [Double] {
        values.dropFirst(firstDayBucket).compactMap { $0 }
    }

    var average: Double? {
        let values = dayValues
        guard values.count >= 4 else { return nil }
        return Statistics.mean(values)
    }

    /// Letzter gewerteter Wert samt Zeitpunkt.
    var latest: (value: Double, at: Date)? {
        guard let index = values.lastIndex(where: { $0 != nil }), let value = values[index] else { return nil }
        return (value, bucketStart(index))
    }

    /// Anteil der gewerteten Viertelstunden ab 06:00 je Stufe (Summe 1).
    var distribution: [StressLevel: Double] {
        let values = dayValues
        guard !values.isEmpty else { return [:] }
        var counts: [StressLevel: Double] = [:]
        for value in values { counts[StressLevel(value: value), default: 0] += 1 }
        return counts.mapValues { $0 / Double(values.count) }
    }

    /// Viertelstunden von 06:00 bis `end` (inkl. nicht gewerteter) für die Verlaufsdiagramme.
    func buckets(until end: Date) -> [(start: Date, value: Double?)] {
        var result: [(start: Date, value: Double?)] = []
        for index in firstDayBucket..<min(values.count, Self.bucketsPerDay) {
            let start = bucketStart(index)
            guard start < end else { break }
            result.append((start, values[index]))
        }
        return result
    }

    /// Mittelwert der gewerteten Viertelstunden in `[start, end)`.
    func average(from start: Date, to end: Date) -> Double? {
        var collected: [Double] = []
        for index in 0..<values.count {
            let bucket = bucketStart(index)
            guard bucket >= start, bucket < end, let value = values[index] else { continue }
            collected.append(value)
        }
        return collected.isEmpty ? nil : Statistics.mean(collected)
    }
}
