import Foundation
import CoreLocation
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

/// Kapselt sämtlichen Zugriff auf Apple Health (HealthKit). Seit dem Umstieg auf die Google Health API
/// (siehe `GoogleHealthService`) nur noch fürs Lesen zuständig für: Ernährungsdaten (dort gibt es keinen
/// Google-Lese-Scope) und historische Werte älter als 1 Tag (für "heute"/"gestern" liefert
/// `GoogleHealthService` mit geringerer Verzögerung – siehe `DashboardViewModel.provider(for:)`; 30 Tage
/// Historie komplett über die noch sehr junge Google Health API abzufragen sprengte deren
/// Standard-Kontingent). Konform zu `HealthDataProvider`, damit `DashboardViewModel` beide Quellen
/// austauschbar behandeln kann. Zusätzlich der einzige Schreibpfad der App: manuell eingetragenes
/// Gewicht landet über `saveBodyWeight`, in der App aufgezeichnete Trainings über `saveAppWorkout`, die berechnete Herzfrequenzvariabilität über
/// `saveHeartRateVariabilityIfNeeded` und die Hauttemperatur über `saveWristTemperatureIfNeeded` auch in
/// Apple Health (die Google Health API bleibt rein lesend angebunden). Klassische completion-basierte
/// HK-APIs werden per `withCheckedThrowingContinuation` als async/await zugänglich gemacht.
final class HealthKitManager: HealthDataProvider {
    static let shared = HealthKitManager()

    private let healthStore = HKHealthStore()

    private init() {}

    var isHealthDataAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Die Schreib-Typen der App: manuell eingetragenes Gewicht (siehe `saveBodyWeight`) und die pro Tag
    /// berechnete Herzfrequenzvariabilität (siehe `saveHeartRateVariabilityIfNeeded`) – beide landen
    /// zusätzlich in Apple Health, damit sie auch dort (und für andere Health-Apps) verfügbar sind.
    /// `appleSleepingWristTemperature` bewusst NICHT hier (siehe `saveWristTemperatureIfNeeded`) – Apple
    /// erlaubt Drittanbieter-Apps vermutlich gar nicht, diesen "apple*"-Wert selbst zu schreiben (er wird
    /// intern aus Apple-Watch-Sensordaten abgeleitet), und das Anfordern einer Schreibberechtigung dafür
    /// führte beim App-Start zu einem sofortigen Absturz ohne verwertbare Fehlermeldung. Baut die Typen
    /// über `compactMap` statt per Force-Unwrap (`!`) auf: `HKObjectType.quantityType(forIdentifier:)`
    /// kann für einzelne Identifier auf manchen Geräten/OS-Ständen `nil` liefern – ein `!` würde dann bei
    /// JEDEM App-Start knallhart abstürzen, statt den einen Typ einfach wegzulassen.
    ///
    /// Seit Teil 14 zusätzlich: Workouts, Herzfrequenz, Aktivenergie, Distanzen und Routen – für die in der
    /// App aufgezeichneten Trainings (siehe `saveAppWorkout`). Alles Standard-Typen, die jede Trainings-App
    /// schreiben darf.
    private var shareTypes: Set<HKSampleType> {
        let identifiers: [HKQuantityTypeIdentifier] = [
            .bodyMass, .heartRateVariabilitySDNN, .heartRate, .activeEnergyBurned,
            .distanceWalkingRunning, .distanceCycling, .distanceSwimming,
        ] + Self.foodTypes
        var types = Set<HKSampleType>(identifiers.compactMap { HKObjectType.quantityType(forIdentifier: $0) })
        types.insert(HKObjectType.workoutType())
        types.insert(HKSeriesType.workoutRoute())
        return types
    }

    /// Teil 16: Nährwerte, die die App als Nahrung (`HKCorrelation` .food) schreibt.
    private static let foodTypes: [HKQuantityTypeIdentifier] = [
        .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal,
        .dietaryFatSaturated, .dietarySugar, .dietaryFiber, .dietarySodium, .dietaryWater,
    ]

    private var readTypes: Set<HKObjectType> {
        let quantityIdentifiers: [HKQuantityTypeIdentifier] = [
            .heartRate, .restingHeartRate, .heartRateVariabilitySDNN, .respiratoryRate, .oxygenSaturation,
            .appleSleepingWristTemperature, .bodyMass, .activeEnergyBurned, .distanceWalkingRunning,
            .stepCount, .vo2Max, .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates,
            .dietaryFatTotal, .height, .flightsClimbed, .appleExerciseTime,
        ]
        var types = Set<HKObjectType>(quantityIdentifiers.compactMap { HKObjectType.quantityType(forIdentifier: $0) })
        if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleepType)
        }
        types.insert(HKObjectType.workoutType())
        if let dateOfBirthType = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) {
            types.insert(dateOfBirthType)
        }
        if let biologicalSexType = HKObjectType.characteristicType(forIdentifier: .biologicalSex) {
            types.insert(biologicalSexType)
        }
        return types
    }

    func requestAuthorization() async throws {
        guard isHealthDataAvailable else { throw HealthKitError.notAvailable }
        do {
            try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
        } catch {
            throw HealthKitError.authorizationFailed(error)
        }
    }

    // MARK: - Schreiben

    /// Speichert einen manuell in der App eingetragenen Gewichtswert als neues `HKQuantitySample` in
    /// Apple Health. HealthKit verrät bei erteilter Schreibberechtigung aus Datenschutzgründen nicht, ob
    /// der Nutzer sie tatsächlich gewährt hat – `healthStore.save` schlägt in dem Fall nicht fehl, das
    /// Sample landet nur nicht in Health. Es bleibt trotzdem lokal in `RecoveryMetrics` sichtbar, da der
    /// Aufrufer (siehe `DashboardViewModel.saveWeight`) danach die Anzeige aktualisiert.
    func saveBodyWeight(_ kilograms: Double, date: Date = Date()) async throws {
        let type = HKObjectType.quantityType(forIdentifier: .bodyMass)!
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await healthStore.save(sample)
    }

    /// Schreibt die für einen Tag berechnete Herzfrequenzvariabilität (egal ob ursprünglich über Google
    /// Health oder Apple Health ermittelt, siehe `DashboardViewModel.loadRecoveryMetrics`) als eigenes
    /// Sample nach Apple Health zurück – nötig, weil der Nutzer kein Apple Watch nutzt und Apple Health
    /// von sich aus keine HRV-Werte hat, andere Health-Apps davon aber profitieren sollen. Überspringt
    /// Tage, für die bereits ein Sample existiert (z.B. beim nächsten Refresh desselben Tages oder beim
    /// erneuten Laden der Historie), um keine Duplikate anzuhäufen.
    func saveHeartRateVariabilityIfNeeded(_ milliseconds: Double, date: Date) async throws {
        let type = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return }

        let existing = try await runSampleQuery(type: type, predicate: predicate(from: dayStart, to: dayEnd, strict: false))
        guard existing.isEmpty else { return }

        let quantity = HKQuantity(unit: HKUnit.secondUnit(with: .milli), doubleValue: milliseconds)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await healthStore.save(sample)
    }

    /// Schreibt einen Hauttemperatur-Wert (egal ob ursprünglich über Google Health oder Apple Health
    /// ermittelt, siehe `DashboardViewModel.loadRecoveryMetrics`) als "Temperatur am Handgelenk"
    /// (`appleSleepingWristTemperature`) nach Apple Health zurück – analog zu
    /// `saveHeartRateVariabilityIfNeeded`, aus demselben Grund (Nutzer ohne Apple Watch hätte sonst gar
    /// keine eigenen Hauttemperatur-Samples in Apple Health, andere Health-Apps sollen aber davon
    /// profitieren). Überspringt Tage, für die bereits ein Sample existiert, um keine Duplikate anzuhäufen.
    ///
    /// AKTUELL NICHT AUFGERUFEN (siehe `shareTypes`): das Anfordern der Schreibberechtigung für
    /// `appleSleepingWristTemperature` hat beim App-Start zu einem sofortigen Absturz geführt (vermutlich,
    /// weil Apple Drittanbieter-Apps das Schreiben dieses Werts grundsätzlich nicht erlaubt). Bleibt als
    /// fertige Funktion stehen, falls sich das als false positive herausstellt und der Aufruf wieder
    /// aktiviert werden kann.
    func saveWristTemperatureIfNeeded(_ celsius: Double, date: Date) async throws {
        guard let type = HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature) else { return }
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return }

        let existing = try await runSampleQuery(type: type, predicate: predicate(from: dayStart, to: dayEnd, strict: false))
        guard existing.isEmpty else { return }

        let quantity = HKQuantity(unit: .degreeCelsius(), doubleValue: celsius)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await healthStore.save(sample)
    }

    // MARK: - Live-Krafttraining nach Health schreiben

    /// Ob der Nutzer der App erlaubt hat, Workouts zu schreiben.
    var canWriteWorkouts: Bool {
        healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
    }

    /// Ob diese Einheit schon einmal als Workout gespeichert wurde (Kennung über `HKMetadataKeyExternalUUID`).
    func hasExportedWorkout(sessionID: UUID) async throws -> Bool {
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [sessionID.uuidString])
        let found = try await runSampleQuery(type: HKObjectType.workoutType(), predicate: predicate)
        return !found.isEmpty
    }

    /// Teil 14: Speichert ein in der App aufgezeichnetes Training als vollständiges Workout – mit dem live
    /// gemessenen Puls (höchstens ein Wert je 5 s), Aktivenergie, Distanz, Pausen und (draußen) der Route.
    func saveAppWorkout(_ export: AppWorkoutExport) async throws {
        guard canWriteWorkouts else { return }
        if try await hasExportedWorkout(sessionID: export.sessionID) { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = export.activityType
        configuration.locationType = export.indoor ? .indoor : .outdoor
        if export.activityType == .swimming {
            configuration.swimmingLocationType = .pool
            configuration.lapLength = HKQuantity(unit: .meter(), doubleValue: Double(export.poolLength ?? 25))
        }
        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: configuration, device: .local())
        try await performBuilderStep { builder.beginCollection(withStart: export.start, completion: $0) }

        var samples: [HKSample] = []
        if export.writeHeartRates, let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate),
           healthStore.authorizationStatus(for: heartRateType) == .sharingAuthorized {
            let unit = HKUnit.count().unitDivided(by: .minute())
            var lastDate: Date?
            for sample in export.heartRates.sorted(by: { $0.date < $1.date }) {
                if let lastDate, sample.date.timeIntervalSince(lastDate) < 5 { continue }
                lastDate = sample.date
                samples.append(HKQuantitySample(type: heartRateType, quantity: HKQuantity(unit: unit, doubleValue: sample.bpm), start: sample.date, end: sample.date))
            }
        }
        if export.activeEnergyKcal > 0, let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
           healthStore.authorizationStatus(for: energyType) == .sharingAuthorized {
            samples.append(HKQuantitySample(type: energyType, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: export.activeEnergyKcal), start: export.start, end: export.end))
        }
        if export.distanceMeters > 0, let distanceType = export.distanceType,
           healthStore.authorizationStatus(for: distanceType) == .sharingAuthorized {
            samples.append(HKQuantitySample(type: distanceType, quantity: HKQuantity(unit: .meter(), doubleValue: export.distanceMeters), start: export.start, end: export.end))
        }
        if !samples.isEmpty {
            try await performBuilderStep { builder.add(samples, completion: $0) }
        }
        let events = export.pauses.flatMap { pause -> [HKWorkoutEvent] in
            var events = [HKWorkoutEvent(type: .pause, dateInterval: DateInterval(start: pause.start, duration: 0), metadata: nil)]
            if let end = pause.end {
                events.append(HKWorkoutEvent(type: .resume, dateInterval: DateInterval(start: end, duration: 0), metadata: nil))
            }
            return events
        }
        if !events.isEmpty {
            try await performBuilderStep { builder.addWorkoutEvents(events, completion: $0) }
        }
        let metadata: [String: Any] = [HKMetadataKeyExternalUUID: export.sessionID.uuidString, HKMetadataKeyIndoorWorkout: export.indoor]
        try await performBuilderStep { builder.addMetadata(metadata, completion: $0) }
        try await performBuilderStep { builder.endCollection(withEnd: export.end, completion: $0) }

        let workout: HKWorkout? = try await withCheckedThrowingContinuation { continuation in
            builder.finishWorkout { workout, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: workout) }
            }
        }
        guard let workout, !export.route.isEmpty,
              healthStore.authorizationStatus(for: HKSeriesType.workoutRoute()) == .sharingAuthorized else { return }
        let routeBuilder = HKWorkoutRouteBuilder(healthStore: healthStore, device: .local())
        try await performBuilderStep { routeBuilder.insertRouteData(export.route, completion: $0) }
        let _: Void = try await withCheckedThrowingContinuation { continuation in
            routeBuilder.finishRoute(with: workout, metadata: nil) { _, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    /// Macht einen completion-basierten `HKWorkoutBuilder`-Schritt awaitbar.
    private func performBuilderStep(_ step: (@escaping @Sendable (Bool, Error?) -> Void) -> Void) async throws {
        let _: Void = try await withCheckedThrowingContinuation { continuation in
            step { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if !success {
                    continuation.resume(throwing: HealthKitError.notAvailable)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    /// Liefert Geburtsdatum/Geschlecht für die individuelle Maximalherzfrequenz-Schätzung. Fehlt der Nutzer diese
    /// Angaben in der Health-App, kommen `nil`/`.notSet` zurück und der Aufrufer fällt auf Defaults zurück.
    func fetchCharacteristics() -> (dateOfBirth: Date?, biologicalSex: UserProfile.BiologicalSex) {
        let dateOfBirth = try? healthStore.dateOfBirthComponents().date
        let sex: UserProfile.BiologicalSex
        switch try? healthStore.biologicalSex().biologicalSex {
        case .male: sex = .male
        case .female: sex = .female
        case .other: sex = .other
        default: sex = .notSet
        }
        return (dateOfBirth, sex)
    }

    // MARK: - Generische Query-Helfer

    private func runSampleQuery(type: HKSampleType, predicate: NSPredicate) async throws -> [HKSample] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: sort) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: samples ?? [])
                }
            }
            healthStore.execute(query)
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

    /// `strict: false` erlaubt Samples, die das Zeitfenster überlappen (z.B. Schlaf über Mitternacht hinweg).
    private func predicate(from start: Date, to end: Date, strict: Bool = true) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: start, end: end, options: strict ? [.strictStartDate] : [])
    }

    // MARK: - Schlaf

    func fetchSleepSamples(from start: Date, to end: Date) async throws -> [SleepStageSample] {
        let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let samples = try await runSampleQuery(type: type, predicate: predicate(from: start, to: end, strict: false))
        return samples.compactMap { sample in
            guard let categorySample = sample as? HKCategorySample,
                  let value = HKCategoryValueSleepAnalysis(rawValue: categorySample.value) else { return nil }
            let stage: SleepStage
            switch value {
            case .inBed: stage = .inBed
            case .awake: stage = .awake
            case .asleepREM: stage = .rem
            case .asleepCore: stage = .core
            case .asleepDeep: stage = .deep
            case .asleepUnspecified: stage = .unspecified
            @unknown default: stage = .unspecified
            }
            return SleepStageSample(startDate: categorySample.startDate, endDate: categorySample.endDate, stage: stage)
        }
    }

    // MARK: - Herzfrequenz

    func fetchHeartRateSamples(from start: Date, to end: Date) async throws -> [HeartRateSample] {
        let type = HKObjectType.quantityType(forIdentifier: .heartRate)!
        let unit = HKUnit.count().unitDivided(by: .minute())
        let samples = try await runSampleQuery(type: type, predicate: predicate(from: start, to: end))
        return samples.compactMap { sample in
            guard let quantitySample = sample as? HKQuantitySample else { return nil }
            return HeartRateSample(date: quantitySample.startDate, bpm: quantitySample.quantity.doubleValue(for: unit))
        }
    }

    func fetchRestingHeartRate(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .restingHeartRate)!
        let unit = HKUnit.count().unitDivided(by: .minute())
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        return stats?.averageQuantity()?.doubleValue(for: unit)
    }

    /// SDNN-basierte Herzfrequenzvariabilität in ms (Apples Standardmaß, "Heart Rate Variability" in der
    /// Health-App). Andere Messmethode als Googles RMSSD, aber für den gegen die eigene Baseline
    /// verglichenen Recovery-Score gleichwertig nutzbar (siehe RecoveryScoreCalculator).
    func fetchHeartRateVariability(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
        let unit = HKUnit.secondUnit(with: .milli)
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        return stats?.averageQuantity()?.doubleValue(for: unit)
    }

    func heartRateStatistics(from start: Date, to end: Date) async throws -> (average: Double?, max: Double?) {
        let type = HKObjectType.quantityType(forIdentifier: .heartRate)!
        let unit = HKUnit.count().unitDivided(by: .minute())
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: [.discreteAverage, .discreteMax])
        return (stats?.averageQuantity()?.doubleValue(for: unit), stats?.maximumQuantity()?.doubleValue(for: unit))
    }

    // MARK: - Atemfrequenz

    func fetchRespiratoryRate(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .respiratoryRate)!
        let unit = HKUnit.count().unitDivided(by: .minute())
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        return stats?.averageQuantity()?.doubleValue(for: unit)
    }

    // MARK: - SpO2

    func fetchOxygenSaturation(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .oxygenSaturation)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        guard let fraction = stats?.averageQuantity()?.doubleValue(for: .percent()) else { return nil }
        return fraction * 100
    }

    // MARK: - Hauttemperatur

    func fetchWristTemperature(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        return stats?.averageQuantity()?.doubleValue(for: .degreeCelsius())
    }

    // MARK: - Körpergewicht

    /// `.discreteMostRecent` statt `.discreteAverage`: das Abfragefenster (`recoveryWindow`, 18:00 Vortag
    /// bis Mitternacht) kann mehrere Gewichts-Samples enthalten (z.B. eine ältere Waage-Synchronisierung
    /// vom Vortag plus der frisch in der App eingetragene Wert) – ein Durchschnitt hätte dann einen Wert
    /// zwischen beiden gezeigt, der weder in Apple Health noch in Google Health so auftaucht (die zeigen
    /// beide den jeweils neuesten Messwert). Analog zu `fetchHeight`, das aus demselben Grund ebenfalls
    /// den letzten statt eines gemittelten Werts nimmt.
    func fetchBodyWeight(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .bodyMass)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .mostRecent)
        return stats?.mostRecentQuantity()?.doubleValue(for: .gramUnit(with: .kilo))
    }

    // MARK: - Aktivität

    func fetchActiveEnergy(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .kilocalorie())
    }

    func fetchDistance(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .meter())
    }

    func fetchSteps(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .stepCount)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .count())
    }

    /// Anzahl gestiegener Stockwerke ("Etagen" in der Health-App).
    func fetchFlightsClimbed(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .flightsClimbed)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .count())
    }

    /// "Aktiv"-Minuten (Apple nennt das intern "Trainingszeit"/`appleExerciseTime`, sichtbar in der
    /// Health-App als "Trainingsminuten" – dieselbe Metrik, die auch im Move-Ring-Trio auftaucht).
    func fetchExerciseMinutes(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .appleExerciseTime)!
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .minute())
    }

    /// Schritte pro Stunde für einen einzelnen Kalendertag (für die "Aktivität"-Tagesansicht in
    /// `GoalDetailView`) – 24 nacheinander abgefragte Stundenfenster statt einer
    /// `HKStatisticsCollectionQuery`, um den bereits vorhandenen `runStatisticsQuery`-Helfer
    /// wiederzuverwenden statt eine zweite Query-Art einzuführen. Alles rein lokale HealthKit-Abfragen
    /// (kein Netzwerk), 24 davon nacheinander bleiben unter einer Sekunde.
    func fetchHourlySteps(for day: Date) async throws -> [(hour: Int, steps: Double)] {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        let type = HKObjectType.quantityType(forIdentifier: .stepCount)!

        var results: [(hour: Int, steps: Double)] = []
        for hour in 0..<24 {
            guard
                let hourStart = calendar.date(byAdding: .hour, value: hour, to: dayStart),
                let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourStart)
            else { continue }
            let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: hourStart, to: hourEnd), options: .cumulativeSum)
            results.append((hour, stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0))
        }
        return results
    }

    /// Aktive Energie (kcal) pro Stunde für einen Kalendertag – für die Kalorien-Karte auf Heute (Nachtgold
    /// `HourBars`). Gleiches Muster wie `fetchHourlySteps`; Stunden nach `until` werden nicht abgefragt.
    func fetchHourlyActiveEnergy(for day: Date, until: Date = Date()) async throws -> [(hour: Int, kcal: Double)] {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!

        var results: [(hour: Int, kcal: Double)] = []
        for hour in 0..<24 {
            guard
                let hourStart = calendar.date(byAdding: .hour, value: hour, to: dayStart),
                let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourStart),
                hourStart <= until
            else { continue }
            let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: hourStart, to: hourEnd), options: .cumulativeSum)
            results.append((hour: hour, kcal: stats?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0))
        }
        return results
    }

    /// Schritte je Viertelstunde (Schlüssel: `StressCalculator.bucketKey`) über einen längeren Zeitraum in
    /// EINER `HKStatisticsCollectionQuery` – Grundlage dafür, Bewegung aus dem Stresswert herauszurechnen.
    /// Viertelstunden ohne Schritte fehlen im Ergebnis.
    func fetchStepBuckets(from start: Date, to end: Date) async throws -> [Int: Double] {
        let type = HKObjectType.quantityType(forIdentifier: .stepCount)!
        var interval = DateComponents()
        interval.minute = 15
        let anchor = Calendar.current.startOfDay(for: start)
        let samplePredicate = predicate(from: start, to: end)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: samplePredicate,
                options: .cumulativeSum,
                anchorDate: anchor,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let nsError = error as NSError? {
                    if nsError.domain == HKErrorDomain, nsError.code == HKError.Code.errorNoData.rawValue {
                        continuation.resume(returning: [:])
                    } else {
                        continuation.resume(throwing: nsError)
                    }
                    return
                }
                var result: [Int: Double] = [:]
                collection?.enumerateStatistics(from: start, to: end) { statistics, _ in
                    if let sum = statistics.sumQuantity()?.doubleValue(for: .count()), sum > 0 {
                        result[StressCalculator.bucketKey(statistics.startDate)] = sum
                    }
                }
                continuation.resume(returning: result)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Körpermaße

    /// Zuletzt in Apple Health erfasste Körpergröße in cm – ändert sich bei Erwachsenen praktisch nie,
    /// daher `.mostRecent` über ein großzügiges Zeitfenster statt eines Tages-Durchschnitts.
    func fetchHeight() async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .height)!
        let tenYearsAgo = Calendar.current.date(byAdding: .year, value: -10, to: Date()) ?? .distantPast
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: tenYearsAgo, to: Date(), strict: false), options: .mostRecent)
        return stats?.mostRecentQuantity()?.doubleValue(for: .meterUnit(with: .centi))
    }

    // MARK: - Ernährung

    /// Über Health (App/Drittanbieter wie MyFitnessPal) erfasste konsumierte Kalorien eines Tages. Die
    /// einzige Metrik, die dauerhaft über Apple Health läuft – die Google Health API hat dafür keinen
    /// Lese-Scope (siehe `GoogleHealthConfig`).
    ///
    /// Teil 16: Standardmäßig nur, was diese App selbst geschrieben hat (das Ernährungstagebuch ist die
    /// Quelle) – `onlyThisApp: false` nur für die einmalige Übernahme früherer Werte.
    func fetchDietaryEnergy(from start: Date, to end: Date, onlyThisApp: Bool = true) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .dietaryEnergyConsumed)!
        var filter = predicate(from: start, to: end)
        if onlyThisApp {
            filter = NSCompoundPredicate(andPredicateWithSubpredicates: [filter, HKQuery.predicateForObjects(from: HKSource.default())])
        }
        let stats = try await runStatisticsQuery(type: type, predicate: filter, options: .cumulativeSum)
        return stats?.sumQuantity()?.doubleValue(for: .kilocalorie())
    }

    /// Teil 16: Speichert einen Eintrag des Ernährungstagebuchs als Nahrung (Energie + Makros + Ballaststoffe,
    /// Zucker, gesättigte Fettsäuren, Natrium aus Salz) und liefert die Kennung zum späteren Löschen.
    func saveFood(_ entry: FoodEntry) async throws -> UUID? {
        guard let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else { return nil }
        let date = entry.ts
        let metadata: [String: Any] = [HKMetadataKeyFoodType: entry.name, HKMetadataKeyExternalUUID: entry.id.uuidString]
        var samples = Set<HKSample>()
        func add(_ identifier: HKQuantityTypeIdentifier, _ value: Double?, _ unit: HKUnit) {
            guard let value, value > 0, let type = HKObjectType.quantityType(forIdentifier: identifier),
                  healthStore.authorizationStatus(for: type) == .sharingAuthorized else { return }
            samples.insert(HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: value), start: date, end: date, metadata: metadata))
        }
        add(.dietaryEnergyConsumed, entry.kcal, .kilocalorie())
        add(.dietaryProtein, entry.protein, .gram())
        add(.dietaryCarbohydrates, entry.carbs, .gram())
        add(.dietaryFatTotal, entry.fat, .gram())
        add(.dietaryFatSaturated, entry.satFat, .gram())
        add(.dietarySugar, entry.sugar, .gram())
        add(.dietaryFiber, entry.fiber, .gram())
        // Salz = Natrium × 2,5
        add(.dietarySodium, entry.salt.map { $0 / 2.5 }, .gram())
        guard !samples.isEmpty else { return nil }
        let correlation = HKCorrelation(type: foodType, start: date, end: date, objects: samples, metadata: metadata)
        try await healthStore.save(correlation)
        return correlation.uuid
    }

    /// Nachtgold · Wasser: ein Glas als `dietaryWater` (ml); liefert die Kennung zum späteren Entfernen.
    func saveWater(ml: Double, date: Date) async throws -> UUID? {
        guard let type = HKObjectType.quantityType(forIdentifier: .dietaryWater),
              healthStore.authorizationStatus(for: type) == .sharingAuthorized else { return nil }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: ml),
                                      start: date, end: date)
        try await healthStore.save(sample)
        return sample.uuid
    }

    /// Entfernt einen einzelnen, von der App geschriebenen Wert (z. B. ein Glas Wasser).
    func deleteSample(_ id: UUID) async {
        guard let type = HKObjectType.quantityType(forIdentifier: .dietaryWater) else { return }
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: HKQuery.predicateForObject(with: id))],
            sortDescriptors: [], limit: 1
        )
        guard let sample = try? await descriptor.result(for: healthStore).first else { return }
        try? await healthStore.delete(sample)
    }

    /// Teil 16: Entfernt eine zuvor gespeicherte Nahrung samt ihrer Einzelwerte.
    func deleteFood(_ id: UUID) async {
        guard let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else { return }
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.correlation(type: foodType, predicate: HKQuery.predicateForObject(with: id))],
            sortDescriptors: [], limit: 1
        )
        guard let correlation = try? await descriptor.result(for: healthStore).first else { return }
        let objects: [HKObject] = [correlation] + Array(correlation.objects)
        try? await healthStore.delete(objects)
    }

    // MARK: - Workouts

    /// Bildet `HKWorkout` auf den provider-neutralen `HealthWorkoutSample`-Typ ab (siehe
    /// `GoogleHealthService`), damit `DashboardViewModel` beide Quellen identisch behandeln kann.
    func fetchWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutSample] {
        let type = HKObjectType.workoutType()
        let samples = try await runSampleQuery(type: type, predicate: predicate(from: start, to: end))
        return samples.compactMap { sample in
            guard let workout = sample as? HKWorkout else { return nil }
            return HealthWorkoutSample(
                activityName: workout.workoutActivityType.displayName,
                startDate: workout.startDate,
                endDate: workout.endDate,
                // `totalEnergyBurned`/`totalDistance` sind seit iOS 18 deprecated zugunsten von
                // `workout.statistics(for:)`, bleiben aber für die meisten (auch ältere) Workouts zuverlässig befüllt.
                totalEnergyBurned: workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()),
                totalDistance: workout.totalDistance?.doubleValue(for: .meter())
            )
        }
    }

    /// Details eines Lauf-/Geh-Workouts für die Detailansicht (`WorkoutDetailView`): Kilometer-Splits aus den
    /// einzelnen Distanz-Samples (die Uhr schreibt während des Trainings laufend kurze Teilstrecken – der
    /// Zeitpunkt, an dem die aufsummierte Strecke die nächste volle 1.000 m überschreitet, wird innerhalb
    /// des jeweiligen Samples linear interpoliert), Schritte (→ Kadenz) und Höhenmeter aus den
    /// Workout-Metadaten. Rein lokale HealthKit-Abfragen, erst beim Öffnen der Detailansicht ausgeführt.
    func fetchRunDetails(from start: Date, to end: Date) async throws -> RunDetails {
        guard let distanceType = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) else {
            return RunDetails(splits: [], steps: nil, elevationGainMeters: nil)
        }
        let window = predicate(from: start, to: end, strict: false)
        let samples = try await runSampleQuery(type: distanceType, predicate: window)
            .compactMap { $0 as? HKQuantitySample }
            .filter { $0.startDate >= start.addingTimeInterval(-60) && $0.endDate <= end.addingTimeInterval(60) }

        var splits: [RunSplit] = []
        var cumulative: Double = 0
        var splitStart = start
        var splitStartDistance: Double = 0
        for sample in samples {
            let meters = sample.quantity.doubleValue(for: .meter())
            guard meters > 0 else { continue }
            let sampleDuration = sample.endDate.timeIntervalSince(sample.startDate)
            var consumed: Double = 0
            while cumulative + (meters - consumed) >= splitStartDistance + 1000 {
                let needed = splitStartDistance + 1000 - cumulative
                consumed += needed
                cumulative += needed
                let crossing = sample.startDate.addingTimeInterval(sampleDuration * consumed / meters)
                splits.append(RunSplit(distanceMeters: 1000, start: splitStart, end: crossing))
                splitStart = crossing
                splitStartDistance = cumulative
            }
            cumulative += meters - consumed
        }
        let remainder = cumulative - splitStartDistance
        if remainder >= 50, let lastEnd = samples.last?.endDate {
            splits.append(RunSplit(distanceMeters: remainder, start: splitStart, end: min(lastEnd, end)))
        }

        var steps: Double?
        if let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) {
            let stats = try await runStatisticsQuery(type: stepType, predicate: predicate(from: start, to: end), options: .cumulativeSum)
            steps = stats?.sumQuantity()?.doubleValue(for: .count())
        }

        let workouts = try await runSampleQuery(type: HKObjectType.workoutType(), predicate: window).compactMap { $0 as? HKWorkout }
        let workout = workouts.min { abs($0.startDate.timeIntervalSince(start)) < abs($1.startDate.timeIntervalSince(start)) }
        let elevation = (workout?.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter())

        return RunDetails(splits: splits, steps: steps, elevationGainMeters: elevation)
    }

    // MARK: - VO2max

    func fetchVO2Max(from start: Date, to end: Date) async throws -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: .vo2Max)!
        let unit = HKUnit(from: "mL/(kg*min)")
        let stats = try await runStatisticsQuery(type: type, predicate: predicate(from: start, to: end), options: .discreteAverage)
        return stats?.averageQuantity()?.doubleValue(for: unit)
    }
}

/// Ein Teilabschnitt eines Laufs (volle 1.000 m, der letzte ggf. kürzer).
struct RunSplit: Hashable {
    let distanceMeters: Double
    let start: Date
    let end: Date
    var duration: TimeInterval { end.timeIntervalSince(start) }
    /// Sekunden pro Kilometer.
    var pace: Double { distanceMeters > 0 ? duration / distanceMeters * 1000 : 0 }
}

struct RunDetails {
    let splits: [RunSplit]
    let steps: Double?
    let elevationGainMeters: Double?
}

/// Deutsche Anzeigenamen für `HKWorkoutActivityType`.
private extension HKWorkoutActivityType {
    var displayName: String {
        switch self {
        case .running: return "Laufen"
        case .walking: return "Gehen"
        case .cycling: return "Radfahren"
        case .swimming: return "Schwimmen"
        case .functionalStrengthTraining: return "Funktionelles Krafttraining"
        case .traditionalStrengthTraining: return "Krafttraining"
        case .yoga: return "Yoga"
        case .highIntensityIntervalTraining: return "HIIT"
        case .coreTraining: return "Core-Training"
        case .elliptical: return "Crosstrainer"
        case .rowing: return "Rudern"
        case .soccer: return "Fußball"
        case .basketball: return "Basketball"
        case .tennis: return "Tennis"
        case .hiking: return "Wandern"
        case .mixedCardio: return "Cardio (gemischt)"
        case .stairClimbing: return "Treppensteigen"
        case .dance: return "Tanzen"
        case .pilates: return "Pilates"
        default: return "Training"
        }
    }
}

/// Teil 14: Alles, was für ein in der App aufgezeichnetes Training nach Apple Health geht.
struct AppWorkoutExport {
    let sessionID: UUID
    let activityType: HKWorkoutActivityType
    let indoor: Bool
    let start: Date
    let end: Date
    let pauses: [WorkoutPause]
    let heartRates: [HeartRateSample]
    /// Puls mitschreiben – nicht, wenn er ohnehin schon aus Apple Health stammt.
    let writeHeartRates: Bool
    let activeEnergyKcal: Double
    let distanceMeters: Double
    let distanceType: HKQuantityType?
    let poolLength: Int?
    let route: [CLLocation]

    init(workout: ActiveWorkout, end: Date, activeEnergyKcal: Double) {
        sessionID = workout.id
        start = workout.startedAt
        self.end = end
        pauses = workout.pauses
        heartRates = workout.heartRate.map { HeartRateSample(date: $0.t, bpm: Double($0.bpm)) }
        writeHeartRates = true
        self.activeEnergyKcal = activeEnergyKcal
        poolLength = workout.type == .schwimmen ? (workout.prefs?.poolLength ?? 25) : nil
        let mode = workout.prefs?.mode
        indoor = mode != .outdoor
        activityType = Self.hkActivityType(workout.type)
        distanceType = Self.hkDistanceType(workout.type)
        distanceMeters = distanceType == nil ? 0 : workout.distanceKm * 1000
        route = mode == .outdoor ? workout.route.map { point in
            CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon),
                altitude: point.alt ?? 0, horizontalAccuracy: 5, verticalAccuracy: point.alt == nil ? -1 : 10, timestamp: point.t
            )
        } : []
    }

    /// Nachgetragenes Training (Teil 14b).
    init(sessionID: UUID, type: WorkoutType, start: Date, end: Date, heartRates: [HeartRateSample],
         writeHeartRates: Bool, activeEnergyKcal: Double, distanceKm: Double?) {
        self.sessionID = sessionID
        activityType = Self.hkActivityType(type)
        indoor = ![.laufen, .rad, .gehen].contains(type)
        self.start = start
        self.end = end
        pauses = []
        self.heartRates = heartRates
        self.writeHeartRates = writeHeartRates
        self.activeEnergyKcal = activeEnergyKcal
        distanceType = Self.hkDistanceType(type)
        distanceMeters = distanceType == nil ? 0 : (distanceKm ?? 0) * 1000
        poolLength = type == .schwimmen ? 25 : nil
        route = []
    }

    private static func hkActivityType(_ type: WorkoutType) -> HKWorkoutActivityType {
        switch type {
        case .kraft: return .traditionalStrengthTraining
        case .laufen: return .running
        case .rad: return .cycling
        case .gehen: return .walking
        case .schwimmen: return .swimming
        case .hiit: return .highIntensityIntervalTraining
        case .yoga: return .flexibility
        case .sonst: return .other
        }
    }

    private static func hkDistanceType(_ type: WorkoutType) -> HKQuantityType? {
        switch type {
        case .laufen, .gehen: return HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)
        case .rad: return HKObjectType.quantityType(forIdentifier: .distanceCycling)
        case .schwimmen: return HKObjectType.quantityType(forIdentifier: .distanceSwimming)
        default: return nil
        }
    }
}
