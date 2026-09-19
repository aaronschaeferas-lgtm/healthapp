import Foundation
import HealthKit

enum HealthKitError: LocalizedError {
    case notAvailable
    case authorizationFailed(Error)

    var errorDescription: String? {
        switch self {
        case .notAvailable:
            return "HealthKit ist auf diesem Gerät nicht verfügbar."
        case .authorizationFailed(let error):
            return "HealthKit-Autorisierung fehlgeschlagen: \(error.localizedDescription)"
        }
    }
}

/// Nur noch für Ernährungsdaten (konsumierte Kalorien) zuständig – alle anderen Metriken kommen über
/// `GoogleHealthService` (Google Health API), da die Google Health API dafür keinen Lese-Scope anbietet
/// (siehe `GoogleHealthConfig`). Klassische completion-basierte HK-APIs werden per
/// `withCheckedThrowingContinuation` als async/await zugänglich gemacht.
final class HealthKitManager {
    static let shared = HealthKitManager()

    private let healthStore = HKHealthStore()

    private init() {}

    var isHealthDataAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var readTypes: Set<HKObjectType> {
        [HKObjectType.quantityType(forIdentifier: .dietaryEnergyConsumed)!]
    }

    func requestAuthorization() async throws {
        guard isHealthDataAvailable else { throw HealthKitError.notAvailable }
        do {
            try await healthStore.requestAuthorization(toShare: [], read: readTypes)
        } catch {
            throw HealthKitError.authorizationFailed(error)
        }
    }

    private func runStatisticsQuery(type: HKQuantityType, predicate: NSPredicate, options: HKStatisticsOptions) async throws -> HKStatistics? {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: options) { _, statistics, error in
                // HKStatisticsQuery liefert bei komplett fehlenden Werten (z.B. neues Gerät, noch keine
                // einzige Messung) `HKError.noData` statt einfach `nil` statistics zurück – das ist
                // kein echter Fehler, sondern gleichbedeutend mit "kein Wert vorhanden".
                if let error = error as NSError?, error.domain == HKErrorDomain, error.code == HKError.Code.errorNoData.rawValue {
                    continuation.resume(returning: nil)
                } else if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: statistics)
                }
            }
            healthStore.execute(query)
        }
    }

    private func predicate(from start: Date, to end: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictStartDate])
    }

    // MARK: - Ernährung

    /// Über Health (App/Drittanbieter wie MyFitnessPal) erfasste konsumierte Kalorien eines Tages.
    func fetchDietaryEnergy(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .dietaryEnergyConsumed)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .kilocalorie())
    }
}
