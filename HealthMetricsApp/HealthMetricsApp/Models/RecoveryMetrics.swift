import Foundation

/// Aggregierte und berechnete Erholungswerte für einen Tag (WHOOP-ähnliches "Recovery"-Modell).
struct RecoveryMetrics: Codable, Equatable {
    enum RecoveryZone: String, Codable {
        case green, yellow, red
    }

    var date: Date

    var restingHeartRate: Double?
    var rhrBaselineMean: Double?
    var rhrBaselineStdDev: Double?

    var respiratoryRate: Double?
    var respiratoryRateBaseline: Double?

    var skinTemperature: Double?     // °C, z.B. Apple Watch "Sleeping Wrist Temperature"
    var skinTemperatureBaseline: Double?

    var bloodOxygen: Double?         // SpO2 in %

    /// Körpergewicht in kg – fließt nicht in den Recovery-Score ein, wird nur für die "Ziele"-Trendkarte
    /// mitgeführt (im selben Tagesfenster wie RHR abgefragt).
    var bodyWeightKg: Double?

    /// VO2max in mL/(kg·min) – fließt nicht in den Recovery-Score ein, wird nur für die "Ziele"-Trendkarte
    /// mitgeführt (im selben Tagesfenster wie RHR abgefragt).
    var vo2Max: Double?

    /// Sleep-Performance-Score der vorangegangenen Nacht – fließt als Modifikator in den Recovery-Score ein.
    var sleepPerformanceScore: Double?

    var recoveryScore: Double        // 0-100

    var recoveryZone: RecoveryZone {
        switch recoveryScore {
        case 67...100: return .green
        case 34..<67: return .yellow
        default: return .red
        }
    }
}
