import Foundation

/// Lädt Gesundheits-Rohdaten (Google Health API für alle Metriken außer Ernährung, siehe
/// `GoogleHealthService`/`GoogleHealthConfig`; Apple Health nur noch für konsumierte Kalorien, siehe
/// `HealthKitManager`), berechnet Sleep/Recovery/Strain über die Calculators und schreibt das Ergebnis
/// in den `HealthKitDataStore`. Die View bindet sich ausschließlich an dieses ViewModel (MVVM).
@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    let dataStore: HealthKitDataStore
    private let healthKitManager: HealthKitManager
    private let googleHealthAuth: GoogleHealthAuthManager
    private let googleHealthService: GoogleHealthService
    /// Anzahl Tage, die für Baselines (RHR 30 Tage) und Konsistenz-Score rückwirkend geladen werden.
    private let historyDays: Int

    // `dataStore` ist standardmäßig `nil` statt `= HealthKitDataStore()`, weil ein Default-Parameter-Ausdruck
    // in Swift 6 nicht-isoliert ausgewertet wird und daher keinen @MainActor-Initializer aufrufen darf.
    // Im Init-Body (main-actor-isoliert) ist die Konstruktion dagegen unproblematisch. `googleHealthAuth`
    // hat aus demselben Grund keinen Default – `DashboardView` konstruiert die (geteilte) Instanz selbst.
    init(dataStore: HealthKitDataStore? = nil, healthKitManager: HealthKitManager = .shared, googleHealthAuth: GoogleHealthAuthManager, historyDays: Int = 30) {
        self.dataStore = dataStore ?? HealthKitDataStore()
        self.healthKitManager = healthKitManager
        self.googleHealthAuth = googleHealthAuth
        self.googleHealthService = GoogleHealthService(auth: googleHealthAuth)
        self.historyDays = historyDays
    }

    func requestAuthorizationAndLoad() async {
        do {
            // Nur noch für Ernährung nötig – die HealthKit-Berechtigungsabfrage betrifft ausschließlich
            // `dietaryEnergyConsumed` (siehe HealthKitManager.readTypes).
            try await healthKitManager.requestAuthorization()
            dataStore.isAuthorized = true
            await applyGoogleProfileToUser()
            await loadHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        await loadHistory()
    }

    private func applyGoogleProfileToUser() async {
        guard googleHealthAuth.isConnected, dataStore.userProfile.dateOfBirth == nil else { return }
        // Die Google Health API liefert nur das Alter in Jahren, kein Geburtsdatum – für die
        // Tanaka-Formel (siehe UserProfile.estimatedMaxHeartRate) reicht ein synthetisches Geburtsdatum
        // mit demselben Alter.
        guard let age = try? await googleHealthService.fetchProfile() else { return }
        dataStore.userProfile.dateOfBirth = Calendar.current.date(byAdding: .year, value: -age, to: Date())
    }

    /// Lädt Tag für Tag (älteste zuerst), da Sleep Need und Konsistenz-Score von den jeweils vorangegangenen
    /// Tagen abhängen – die Tage selbst bleiben deshalb bewusst sequenziell. Innerhalb eines Tages laufen
    /// die einzelnen Netzwerk-Abfragen (siehe loadSleepMetrics/loadStrainMetrics/loadRecoveryMetrics) aber
    /// parallel (`async let`), da sie bei der Google Health API (anders als den früheren, sehr schnellen
    /// lokalen HealthKit-Abfragen) sonst über 30 Tage × mehrere Aufrufe spürbar Wartezeit summieren.
    private func loadHistory() async {
        isLoading = true
        defer { isLoading = false }

        guard googleHealthAuth.isConnected else {
            errorMessage = "Bitte verbinde zuerst Google Health in den Einstellungen (Zahnrad oben)."
            return
        }

        let loadStart = Date()
        do {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())

            var sleepResults: [SleepMetrics] = []
            var recoveryResults: [RecoveryMetrics] = []
            var strainResults: [StrainMetrics] = []

            let maxHR = dataStore.userProfile.estimatedMaxHeartRate()

            for offset in stride(from: historyDays - 1, through: 0, by: -1) {
                guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
                #if DEBUG
                let dayStart = Date()
                defer { print("[GoogleHealth] Tag \(offset) fertig nach \(Int(Date().timeIntervalSince(dayStart) * 1000))ms (gesamt seit Start: \(Int(Date().timeIntervalSince(loadStart)))s)") }
                #endif

                // Sleep und Strain hängen nicht voneinander ab (Recovery aber vom Sleep-Score) – gleichzeitig starten.
                async let sleepTask = loadSleepMetrics(for: day, history: sleepResults, yesterdayStrain: strainResults.last?.strainScore)
                async let strainTask = loadStrainMetrics(for: day, maxHeartRate: maxHR)

                let sleep = try await sleepTask
                sleepResults.append(sleep)

                let recovery = try await loadRecoveryMetrics(for: day, sleepPerformanceScore: sleep.sleepPerformanceScore, recoveryHistorySoFar: recoveryResults)
                recoveryResults.append(recovery)

                let strain = try await strainTask
                strainResults.append(strain)
            }

            dataStore.sleepHistory = sleepResults
            dataStore.strainHistory = strainResults
            dataStore.recoveryHistory = recoveryResults

            WidgetSyncService.sync(dataStore: dataStore)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadSleepMetrics(for day: Date, history: [SleepMetrics], yesterdayStrain: Double?) async throws -> SleepMetrics {
        let window = DateHelpers.sleepWindow(for: day)
        let samples = try await googleHealthService.fetchSleepSamples(from: window.start, to: window.end)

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
        // Google liefert keine expliziten "in bed"-Samples (nur Schlafphasen + Wachphasen), analog zu
        // Apps/Geräten ohne solche Samples in der ursprünglichen HealthKit-Variante.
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
        // Unabhängige Netzwerk-Abfragen gleichzeitig statt nacheinander starten – bei einer REST-API wie
        // Google Health (anders als den früheren, sehr schnellen lokalen HealthKit-Abfragen) summiert sich
        // sequenzielle Latenz sonst über 30 Tage × mehrere Aufrufe pro Tag zu spürbaren Wartezeiten.
        async let heartRateSamplesTask = googleHealthService.fetchHeartRateSamples(from: interval.start, to: interval.end)
        async let workoutsRawTask = googleHealthService.fetchWorkouts(from: interval.start, to: interval.end)
        async let activeEnergyTask = googleHealthService.fetchActiveEnergy(from: interval.start, to: interval.end)
        async let distanceTask = googleHealthService.fetchDistance(from: interval.start, to: interval.end)
        async let dietaryEnergyTask = healthKitManager.fetchDietaryEnergy(from: interval.start, to: interval.end)

        let heartRateSamples = try await heartRateSamplesTask
        let workoutsRaw = try await workoutsRawTask
        let activeEnergy = try await activeEnergyTask
        let distance = try await distanceTask
        let dietaryEnergy = try await dietaryEnergyTask

        let (dayScore, dayZones) = StrainScoreCalculator.score(forHeartRateSamples: heartRateSamples, maxHeartRate: maxHeartRate)

        // Pro Workout eine weitere Netzwerk-Anfrage (heartRateStatistics) – bewusst sequenziell (meist nur
        // 0-4 Workouts/Tag, der Löwenanteil der Wartezeit steckt in den obigen 5 Abfragen).
        var workoutSummaries: [WorkoutSummary] = []
        for workout in workoutsRaw {
            let workoutHR = heartRateSamples.filter { $0.date >= workout.startDate && $0.date <= workout.endDate }
            let (workoutScore, workoutZones) = StrainScoreCalculator.score(forHeartRateSamples: workoutHR, maxHeartRate: maxHeartRate)
            let avgMax = try await googleHealthService.heartRateStatistics(from: workout.startDate, to: workout.endDate)

            workoutSummaries.append(WorkoutSummary(
                id: UUID(),
                activityName: workout.activityName,
                startDate: workout.startDate,
                endDate: workout.endDate,
                totalEnergyBurned: workout.totalEnergyBurned,
                totalDistance: workout.totalDistance,
                averageHeartRate: avgMax.average,
                maxHeartRate: avgMax.max,
                zoneDurations: workoutZones,
                strainContribution: workoutScore
            ))
        }

        return StrainMetrics(
            date: day,
            heartRateSamples: heartRateSamples,
            zoneDurations: dayZones,
            workouts: workoutSummaries,
            averageHeartRate: heartRateSamples.isEmpty ? nil : Statistics.mean(heartRateSamples.map(\.bpm)),
            maxHeartRate: heartRateSamples.map(\.bpm).max(),
            activeEnergyBurned: activeEnergy,
            totalDistance: distance,
            dietaryEnergyConsumed: dietaryEnergy,
            strainScore: dayScore
        )
    }

    private func loadRecoveryMetrics(for day: Date, sleepPerformanceScore: Double, recoveryHistorySoFar: [RecoveryMetrics]) async throws -> RecoveryMetrics {
        // Breiteres Fenster (18:00 Vortag – 24:00 heute) statt reinem Kalendertag oder nur der Nacht:
        // RHR/Atemfrequenz/Hauttemperatur werden vom Wearable teils nachts, teils aber auch tagsüber
        // erfasst – ein zu enges Fenster verpasst sonst Werte.
        let interval = DateHelpers.recoveryWindow(for: day)

        // Wie in loadStrainMetrics: unabhängige Abfragen gleichzeitig statt nacheinander.
        async let rhrTask = googleHealthService.fetchRestingHeartRate(from: interval.start, to: interval.end)
        async let respiratoryRateTask = googleHealthService.fetchRespiratoryRate(from: interval.start, to: interval.end)
        async let skinTempTask = googleHealthService.fetchWristTemperature(from: interval.start, to: interval.end)
        async let spo2Task = googleHealthService.fetchOxygenSaturation(from: interval.start, to: interval.end)
        async let bodyWeightTask = googleHealthService.fetchBodyWeight(from: interval.start, to: interval.end)
        async let vo2MaxTask = googleHealthService.fetchVO2Max(from: interval.start, to: interval.end)

        let rhr = try await rhrTask
        let respiratoryRate = try await respiratoryRateTask
        let skinTemp = try await skinTempTask
        let spo2 = try await spo2Task
        let bodyWeight = try await bodyWeightTask
        let vo2Max = try await vo2MaxTask

        let rhrValues = recoveryHistorySoFar.suffix(30).compactMap(\.restingHeartRate)
        let respValues = recoveryHistorySoFar.suffix(30).compactMap(\.respiratoryRate)
        let tempValues = recoveryHistorySoFar.suffix(30).compactMap(\.skinTemperature)

        let rhrBaselineMean = rhrValues.count >= 5 ? Statistics.mean(rhrValues) : nil
        let rhrBaselineStdDev = rhrValues.count >= 5 ? Statistics.standardDeviation(rhrValues) : nil
        let respBaseline = respValues.count >= 5 ? Statistics.mean(respValues) : nil
        let tempBaseline = tempValues.count >= 5 ? Statistics.mean(tempValues) : nil

        let score = RecoveryScoreCalculator.recoveryScore(
            rhr: rhr, rhrBaselineMean: rhrBaselineMean, rhrBaselineStdDev: rhrBaselineStdDev,
            sleepPerformanceScore: sleepPerformanceScore,
            respiratoryRate: respiratoryRate, respiratoryRateBaseline: respBaseline,
            skinTemperature: skinTemp, skinTemperatureBaseline: tempBaseline,
            spo2: spo2
        )

        return RecoveryMetrics(
            date: day,
            restingHeartRate: rhr,
            rhrBaselineMean: rhrBaselineMean,
            rhrBaselineStdDev: rhrBaselineStdDev,
            respiratoryRate: respiratoryRate,
            respiratoryRateBaseline: respBaseline,
            skinTemperature: skinTemp,
            skinTemperatureBaseline: tempBaseline,
            bloodOxygen: spo2,
            bodyWeightKg: bodyWeight,
            vo2Max: vo2Max,
            sleepPerformanceScore: sleepPerformanceScore,
            recoveryScore: score
        )
    }
}
