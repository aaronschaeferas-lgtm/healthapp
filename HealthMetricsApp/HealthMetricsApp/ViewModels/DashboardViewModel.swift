import Foundation
import HealthKit

/// Lädt HealthKit-Rohdaten, berechnet Sleep/Recovery/Strain über die Calculators und schreibt das Ergebnis in den
/// `HealthKitDataStore`. Die View bindet sich ausschließlich an dieses ViewModel (MVVM).
@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    let dataStore: HealthKitDataStore
    private let healthKitManager: HealthKitManager
    /// Anzahl Tage, die für Baselines (HRV/RHR 30 Tage) und Konsistenz-Score rückwirkend geladen werden.
    private let historyDays: Int

    // `dataStore` ist standardmäßig `nil` statt `= HealthKitDataStore()`, weil ein Default-Parameter-Ausdruck
    // in Swift 6 nicht-isoliert ausgewertet wird und daher keinen @MainActor-Initializer aufrufen darf.
    // Im Init-Body (main-actor-isoliert) ist die Konstruktion dagegen unproblematisch.
    init(dataStore: HealthKitDataStore? = nil, healthKitManager: HealthKitManager = .shared, historyDays: Int = 30) {
        self.dataStore = dataStore ?? HealthKitDataStore()
        self.healthKitManager = healthKitManager
        self.historyDays = historyDays
    }

    func requestAuthorizationAndLoad() async {
        do {
            try await healthKitManager.requestAuthorization()
            dataStore.isAuthorized = true
            applyCharacteristicsToProfile()
            await loadHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        await loadHistory()
    }

    private func applyCharacteristicsToProfile() {
        let characteristics = healthKitManager.fetchCharacteristics()
        dataStore.userProfile.dateOfBirth = dataStore.userProfile.dateOfBirth ?? characteristics.dateOfBirth
        if dataStore.userProfile.biologicalSex == .notSet {
            dataStore.userProfile.biologicalSex = characteristics.biologicalSex
        }
    }

    /// Lädt Tag für Tag (älteste zuerst), da Sleep Need und Konsistenz-Score von den jeweils vorangegangenen
    /// Tagen abhängen. Für Produktionsreife ließe sich das Batch-Fetching pro Metriktyp parallelisieren
    /// (z.B. via TaskGroup) und anschließend lokal pro Tag bucketen – hier zugunsten der Klarheit sequenziell.
    private func loadHistory() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())

            var sleepResults: [SleepMetrics] = []
            var recoveryResults: [RecoveryMetrics] = []
            var strainResults: [StrainMetrics] = []

            let maxHR = dataStore.userProfile.estimatedMaxHeartRate()

            for offset in stride(from: historyDays - 1, through: 0, by: -1) {
                guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }

                let sleep = try await loadSleepMetrics(for: day, history: sleepResults, yesterdayStrain: strainResults.last?.strainScore)
                sleepResults.append(sleep)

                let strain = try await loadStrainMetrics(for: day, maxHeartRate: maxHR)
                strainResults.append(strain)

                let recovery = try await loadRecoveryMetrics(for: day, sleepPerformanceScore: sleep.sleepPerformanceScore, recoveryHistorySoFar: recoveryResults)
                recoveryResults.append(recovery)
            }

            dataStore.sleepHistory = sleepResults
            dataStore.strainHistory = strainResults
            dataStore.recoveryHistory = recoveryResults
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadSleepMetrics(for day: Date, history: [SleepMetrics], yesterdayStrain: Double?) async throws -> SleepMetrics {
        let window = DateHelpers.sleepWindow(for: day)
        let samples = try await healthKitManager.fetchSleepSamples(from: window.start, to: window.end)

        let inBedSamples = samples.filter { $0.stage == .inBed }
        let asleepSamples = samples.filter { [.rem, .core, .deep, .unspecified].contains($0.stage) }
        let awakeSamples = samples.filter { $0.stage == .awake }

        let bedTime = (inBedSamples + asleepSamples).map(\.startDate).min()
        let wakeTime = (inBedSamples + asleepSamples).map(\.endDate).max()

        let timeInBed = inBedSamples.reduce(0) { $0 + $1.duration }
        let timeAsleep = asleepSamples.reduce(0) { $0 + $1.duration }
        let remDuration = samples.filter { $0.stage == .rem }.reduce(0) { $0 + $1.duration }
        let deepDuration = samples.filter { $0.stage == .deep }.reduce(0) { $0 + $1.duration }
        let coreDuration = samples.filter { [.core, .unspecified].contains($0.stage) }.reduce(0) { $0 + $1.duration }
        let awakeDuration = awakeSamples.reduce(0) { $0 + $1.duration }
        // Manche Geräte/Apps liefern keine expliziten "inBed"-Samples, sondern nur Schlafphasen + Wachphasen.
        let effectiveTimeInBed = max(timeInBed, timeAsleep + awakeDuration)

        let trailingDebt = SleepScoreCalculator.trailingSleepDebt(from: history)
        let sleepNeed = SleepScoreCalculator.sleepNeed(
            baseline: dataStore.userProfile.baselineSleepNeed,
            trailingSleepDebt: trailingDebt,
            yesterdayStrain: yesterdayStrain
        )

        let recentBedTimes = history.suffix(3).compactMap(\.bedTime) + [bedTime].compactMap { $0 }
        let recentWakeTimes = history.suffix(3).compactMap(\.wakeTime) + [wakeTime].compactMap { $0 }

        let sufficiency = SleepScoreCalculator.sufficiencyScore(timeAsleep: timeAsleep, sleepNeed: sleepNeed)
        let efficiency = SleepScoreCalculator.efficiencyScore(timeAsleep: timeAsleep, timeInBed: effectiveTimeInBed)
        let consistency = SleepScoreCalculator.consistencyScore(recentBedTimes: recentBedTimes, recentWakeTimes: recentWakeTimes)
        let quality = SleepScoreCalculator.qualityScore(
            remPercentage: timeAsleep > 0 ? remDuration / timeAsleep : 0,
            deepPercentage: timeAsleep > 0 ? deepDuration / timeAsleep : 0,
            awakeDuration: awakeDuration
        )
        let performance = SleepScoreCalculator.performanceScore(sufficiency: sufficiency, consistency: consistency, efficiency: efficiency, quality: quality)

        return SleepMetrics(
            date: day,
            bedTime: bedTime,
            wakeTime: wakeTime,
            stageSamples: samples,
            timeInBed: effectiveTimeInBed,
            timeAsleep: timeAsleep,
            remDuration: remDuration,
            deepDuration: deepDuration,
            coreDuration: coreDuration,
            awakeDuration: awakeDuration,
            sleepNeed: sleepNeed,
            sleepDebt: max(0, sleepNeed - timeAsleep),
            sleepEfficiency: efficiency,
            sleepConsistencyScore: consistency,
            sleepSufficiencyScore: sufficiency,
            sleepQualityScore: quality,
            sleepPerformanceScore: performance
        )
    }

    private func loadStrainMetrics(for day: Date, maxHeartRate: Double) async throws -> StrainMetrics {
        let interval = DateHelpers.dayInterval(for: day)
        let heartRateSamples = try await healthKitManager.fetchHeartRateSamples(from: interval.start, to: interval.end)
        let workoutsRaw = try await healthKitManager.fetchWorkouts(from: interval.start, to: interval.end)

        let (dayScore, dayZones) = StrainScoreCalculator.score(forHeartRateSamples: heartRateSamples, maxHeartRate: maxHeartRate)

        var workoutSummaries: [WorkoutSummary] = []
        for workout in workoutsRaw {
            let workoutHR = heartRateSamples.filter { $0.date >= workout.startDate && $0.date <= workout.endDate }
            let (workoutScore, workoutZones) = StrainScoreCalculator.score(forHeartRateSamples: workoutHR, maxHeartRate: maxHeartRate)
            let avgMax = try await healthKitManager.heartRateStatistics(from: workout.startDate, to: workout.endDate)

            workoutSummaries.append(WorkoutSummary(
                id: UUID(),
                activityName: workout.workoutActivityType.displayName,
                startDate: workout.startDate,
                endDate: workout.endDate,
                // `totalEnergyBurned`/`totalDistance` sind seit iOS 18 deprecated zugunsten von
                // `workout.statistics(for:)`, bleiben aber für die meisten (auch ältere) Workouts zuverlässig befüllt.
                totalEnergyBurned: workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()),
                totalDistance: workout.totalDistance?.doubleValue(for: .meter()),
                averageHeartRate: avgMax.average,
                maxHeartRate: avgMax.max,
                zoneDurations: workoutZones,
                strainContribution: workoutScore
            ))
        }

        let activeEnergy = try await healthKitManager.fetchActiveEnergy(from: interval.start, to: interval.end)
        let distance = try await healthKitManager.fetchDistance(from: interval.start, to: interval.end)

        return StrainMetrics(
            date: day,
            heartRateSamples: heartRateSamples,
            zoneDurations: dayZones,
            workouts: workoutSummaries,
            averageHeartRate: heartRateSamples.isEmpty ? nil : Statistics.mean(heartRateSamples.map(\.bpm)),
            maxHeartRate: heartRateSamples.map(\.bpm).max(),
            activeEnergyBurned: activeEnergy,
            totalDistance: distance,
            strainScore: dayScore
        )
    }

    private func loadRecoveryMetrics(for day: Date, sleepPerformanceScore: Double, recoveryHistorySoFar: [RecoveryMetrics]) async throws -> RecoveryMetrics {
        // Breiteres Fenster (18:00 Vortag – 24:00 heute) statt reinem Kalendertag oder nur der Nacht:
        // HRV/RHR/Atemfrequenz/Hauttemperatur werden vom Watch teils nachts, teils aber auch tagsüber
        // erfasst (z.B. HRV aus Achtsamkeits-/Atmen-Sitzungen) – ein zu enges Fenster verpasst sonst Samples.
        let interval = DateHelpers.recoveryWindow(for: day)

        let hrv = try await healthKitManager.fetchAverageHRV(from: interval.start, to: interval.end)
        let rhr = try await healthKitManager.fetchRestingHeartRate(from: interval.start, to: interval.end)
        let respiratoryRate = try await healthKitManager.fetchRespiratoryRate(from: interval.start, to: interval.end)
        let skinTemp = try await healthKitManager.fetchWristTemperature(from: interval.start, to: interval.end)
        let spo2 = try await healthKitManager.fetchOxygenSaturation(from: interval.start, to: interval.end)
        let bodyWeight = try await healthKitManager.fetchBodyWeight(from: interval.start, to: interval.end)

        let hrvValues = recoveryHistorySoFar.suffix(30).compactMap(\.hrv)
        let rhrValues = recoveryHistorySoFar.suffix(30).compactMap(\.restingHeartRate)
        let respValues = recoveryHistorySoFar.suffix(30).compactMap(\.respiratoryRate)
        let tempValues = recoveryHistorySoFar.suffix(30).compactMap(\.skinTemperature)

        let hrvBaselineMean = hrvValues.count >= 5 ? Statistics.mean(hrvValues) : nil
        let hrvBaselineStdDev = hrvValues.count >= 5 ? Statistics.standardDeviation(hrvValues) : nil
        let rhrBaselineMean = rhrValues.count >= 5 ? Statistics.mean(rhrValues) : nil
        let rhrBaselineStdDev = rhrValues.count >= 5 ? Statistics.standardDeviation(rhrValues) : nil
        let respBaseline = respValues.count >= 5 ? Statistics.mean(respValues) : nil
        let tempBaseline = tempValues.count >= 5 ? Statistics.mean(tempValues) : nil

        let score = RecoveryScoreCalculator.recoveryScore(
            hrv: hrv, hrvBaselineMean: hrvBaselineMean, hrvBaselineStdDev: hrvBaselineStdDev,
            rhr: rhr, rhrBaselineMean: rhrBaselineMean, rhrBaselineStdDev: rhrBaselineStdDev,
            sleepPerformanceScore: sleepPerformanceScore,
            respiratoryRate: respiratoryRate, respiratoryRateBaseline: respBaseline,
            skinTemperature: skinTemp, skinTemperatureBaseline: tempBaseline,
            spo2: spo2
        )

        return RecoveryMetrics(
            date: day,
            hrv: hrv,
            hrvBaselineMean: hrvBaselineMean,
            hrvBaselineStdDev: hrvBaselineStdDev,
            restingHeartRate: rhr,
            rhrBaselineMean: rhrBaselineMean,
            rhrBaselineStdDev: rhrBaselineStdDev,
            respiratoryRate: respiratoryRate,
            respiratoryRateBaseline: respBaseline,
            skinTemperature: skinTemp,
            skinTemperatureBaseline: tempBaseline,
            bloodOxygen: spo2,
            bodyWeightKg: bodyWeight,
            sleepPerformanceScore: sleepPerformanceScore,
            recoveryScore: score
        )
    }
}
