import Foundation

enum Statistics {
    static func mean(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let avg = mean(values)
        let variance = values.reduce(0) { $0 + pow($1 - avg, 2) } / Double(values.count - 1)
        return variance.squareRoot()
    }

    static func zScore(value: Double, mean: Double, standardDeviation: Double) -> Double {
        guard standardDeviation > 0 else { return 0 }
        return (value - mean) / standardDeviation
    }

    static func sigmoid(_ z: Double, slope: Double = 1.0) -> Double {
        1.0 / (1.0 + exp(-slope * z))
    }

    /// 100 Punkte beim Idealwert, linear abfallend auf 0 bei ±2×Toleranz. Für Zielkorridore wie REM-/Tiefschlafanteil.
    static func triangularScore(value: Double, ideal: Double, tolerance: Double) -> Double {
        guard tolerance > 0 else { return value == ideal ? 100 : 0 }
        let distance = abs(value - ideal)
        let score = 100.0 * (1.0 - distance / (2 * tolerance))
        return clamp(score, 0, 100)
    }

    static func clamp<T: Comparable>(_ value: T, _ lower: T, _ upper: T) -> T {
        min(max(value, lower), upper)
    }
}
