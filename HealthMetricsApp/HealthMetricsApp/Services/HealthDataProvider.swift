import Foundation

/// Gemeinsame Schnittstelle für `GoogleHealthService` und `HealthKitManager`, damit `DashboardViewModel`
/// pro Tag zwischen beiden Quellen wählen kann (aktuell: Google Health für heute/gestern wegen geringerer
/// Sync-Verzögerung, Apple Health für alles Ältere – siehe `DashboardViewModel.provider(for:)`), ohne an
/// jeder einzelnen Abrufstelle zu verzweigen.
protocol HealthDataProvider {
    func fetchSleepSamples(from start: Date, to end: Date) async throws -> [SleepStageSample]
    func fetchHeartRateSamples(from start: Date, to end: Date) async throws -> [HeartRateSample]
    func fetchRestingHeartRate(from start: Date, to end: Date) async throws -> Double?
    func fetchHeartRateVariability(from start: Date, to end: Date) async throws -> Double?
    func heartRateStatistics(from start: Date, to end: Date) async throws -> (average: Double?, max: Double?)
    func fetchRespiratoryRate(from start: Date, to end: Date) async throws -> Double?
    func fetchOxygenSaturation(from start: Date, to end: Date) async throws -> Double?
    func fetchWristTemperature(from start: Date, to end: Date) async throws -> Double?
    func fetchBodyWeight(from start: Date, to end: Date) async throws -> Double?
    func fetchActiveEnergy(from start: Date, to end: Date) async throws -> Double?
    func fetchDistance(from start: Date, to end: Date) async throws -> Double?
    func fetchSteps(from start: Date, to end: Date) async throws -> Double?
    func fetchWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutSample]
    func fetchVO2Max(from start: Date, to end: Date) async throws -> Double?
}
