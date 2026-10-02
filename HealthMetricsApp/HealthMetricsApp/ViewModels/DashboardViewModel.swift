import Foundation

/// Lädt Gesundheits-Rohdaten und berechnet Sleep/Recovery/Strain über die Calculators, schreibt das
/// Ergebnis in den `HealthKitDataStore`. Schlaf/Erholung: zwei Quellen (siehe `HealthDataProvider`,
/// `provider(for:)`) – Google Health für heute/gestern (geringere Sync-Verzögerung, der eigentliche Grund
/// für die Anbindung), Apple Health für alles Ältere (die komplette Historie über die noch junge
/// Google Health API abzufragen sprengte deren Standard-Kontingent, HTTP 503). Belastung (Strain) läuft
/// bewusst IMMER über Apple Health, unabhängig vom Tag – siehe `loadStrainMetrics` für den Hintergrund
/// (Fitbit/Google Health misst außerhalb aktiver Trainings zu spärlich für den Zonen-Algorithmus).
/// Ernährung (konsumierte Kalorien) läuft ebenfalls immer über Apple Health, da Google dafür keinen
/// Lese-Scope hat. Die View bindet sich ausschließlich an dieses ViewModel (MVVM).
@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    /// Der gesicherte Verlauf reicht schon bis heute – die Startseite kann sofort Werte zeigen,
    /// während im Hintergrund die letzten Tage frisch geladen werden.
    @Published private(set) var hasCurrentCachedData = false

    let dataStore: HealthKitDataStore
    private let healthKitManager: HealthKitManager
    private let googleHealthAuth: GoogleHealthAuthManager
    private let googleHealthService: GoogleHealthService
    /// Anzahl Tage, die für Baselines (RHR 30 Tage) und Konsistenz-Score rückwirkend geladen werden.
    /// 182 Tage (statt vormals 30), damit die "6 Monate"-Ansicht im Vitalzeichen-Verlauf echte Daten
    /// zeigt statt nur der letzten 30 Tage – macht jeden Refresh spürbar langsamer (deutlich mehr
    /// sequenzielle HealthKit/Google-Health-Abfragen), aber das war die explizite Nutzerentscheidung.
    private let historyDays: Int
    /// Beim allerersten Laden (oder nach langer Pause) zuerst nur so viele Tage – der Rest bis
    /// `historyDays` kommt still im Hintergrund dazu (`startBackfill`).
    private static let initialDays = 30
    /// Diese letzten Tage werden bei jedem Laden frisch abgefragt (heute, gestern, vorgestern: Google
    /// Health für heute/gestern, nachträgliche Syncs); ältere Tage kommen aus dem gesicherten Verlauf.
    private static let refreshedDays = 3
    /// Einstellungen, unter denen der aktuelle Verlauf im `dataStore` berechnet wurde.
    private var historyConfig: HealthHistoryConfig?
    /// Jeder Ladevorgang bekommt eine neue Nummer – ein überholter (z.B. zweites Pull-to-Refresh)
    /// schreibt sein Ergebnis dann nicht mehr in den Store.
    private var loadGeneration = 0
    private var backfillTask: Task<Void, Never>?
    /// Google-Puls je Workout-Zeitraum, damit nicht jedes Laden/Pull-to-Refresh erneut anfragt (siehe
    /// `googleWorkoutHeartRate`).
    private var googleWorkoutHeartRateCache: [DateInterval: (fetchedAt: Date, samples: [HeartRateSample])] = [:]

    // `dataStore` ist standardmäßig `nil` statt `= HealthKitDataStore()`, weil ein Default-Parameter-Ausdruck
    // in Swift 6 nicht-isoliert ausgewertet wird und daher keinen @MainActor-Initializer aufrufen darf.
    // Im Init-Body (main-actor-isoliert) ist die Konstruktion dagegen unproblematisch. `googleHealthAuth`
    // hat aus demselben Grund keinen Default – `DashboardView` konstruiert die (geteilte) Instanz selbst.
    init(dataStore: HealthKitDataStore? = nil, healthKitManager: HealthKitManager = .shared, googleHealthAuth: GoogleHealthAuthManager, historyDays: Int = 182) {
        self.dataStore = dataStore ?? HealthKitDataStore()
        self.healthKitManager = healthKitManager
        self.googleHealthAuth = googleHealthAuth
        self.googleHealthService = GoogleHealthService(auth: googleHealthAuth)
        self.historyDays = historyDays
    }

    func requestAuthorizationAndLoad() async {
        do {
            try await healthKitManager.requestAuthorization()
            dataStore.isAuthorized = true
            await restoreCachedHistory()
            applyHealthCharacteristics()
            await applyGoogleProfileToUser()
            await applyHeightToUser()
            applySettingsToProfile()
            await loadHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Manuell eingetragenes Gewicht: schreibt nach Apple Health (siehe `HealthKitManager.saveBodyWeight`)
    /// und lädt danach die Historie neu, damit es sofort in Ziele/Vitalzeichen auftaucht, statt erst beim
    /// nächsten Pull-to-Refresh.
    func saveWeight(_ kilograms: Double) async {
        do {
            try await healthKitManager.saveBodyWeight(kilograms)
            await loadHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        applySettingsToProfile()
        await loadHistory()
    }

    /// Werte aus den Einstellungen (Teil 11) haben Vorrang: Grundbedarf, Größe, Geburtsdatum.
    func applySettingsToProfile() {
        var profile = dataStore.userProfile
        AppSettings.apply(to: &profile)
        if profile != dataStore.userProfile { dataStore.userProfile = profile }
    }

    // MARK: - Live-Krafttraining nach Apple Health

    /// Überträgt beendete Live-Krafttrainings nach Apple Health – aber nur VOLLSTÄNDIG: mit lückenlosem
    /// Pulsverlauf vom Anfang bis zum Ende. Der Puls kommt von der Uhr und erreicht Google Health (bzw.
    /// Apple Health) erst mit Verzögerung, daher wird bei jedem Laden/Öffnen der App erneut geprüft:
    /// - Pulswerte liegen schon lückenlos in Apple Health → nur das Workout + kcal schreiben (Puls nicht doppelt).
    /// - Sonst lückenlos in Google Health → Workout + kcal + diese Pulswerte schreiben.
    /// - Noch unvollständig → später erneut versuchen; nach 72 Stunden aufgeben (`.incomplete`).
    /// Gibt es für den Zeitraum schon ein Workout in Apple Health (z.B. von einer Uhr), wird nichts doppelt
    /// geschrieben. Fehler (z.B. keine Berechtigung, kein Netz) lassen die Einheit einfach wartend.
    func exportPendingLiveWorkouts(store: TrainingAvatarStore) async {
        let pending = store.pendingHealthExports
        guard !pending.isEmpty, healthKitManager.canWriteWorkouts else { return }
        let now = Date()

        for session in pending {
            guard let end = session.endedAt else { continue }
            let start = session.date
            // Kurzer Vorlauf, damit die Uhr überhaupt synchronisieren konnte.
            guard now.timeIntervalSince(end) >= 5 * 60 else { continue }

            do {
                if try await healthKitManager.hasExportedWorkout(sessionID: session.id) {
                    store.setHealthExport(.exported, for: session.id)
                    continue
                }
                if try await healthKitManager.hasWorkout(overlapping: start, end: end) {
                    store.setHealthExport(.alreadyInHealth, for: session.id)
                    continue
                }

                let window = (start: start.addingTimeInterval(-60), end: end.addingTimeInterval(60))
                var heartRates: [HeartRateSample]?
                var writeHeartRates = false
                let appleSamples = try await healthKitManager.fetchHeartRateSamples(from: window.start, to: window.end)
                if WorkoutEnergyCalculator.isComplete(appleSamples, start: start, end: end) {
                    heartRates = appleSamples
                } else if googleHealthAuth.isConnected,
                          let googleSamples = try? await googleHealthService.fetchHeartRateSamples(from: window.start, to: window.end),
                          WorkoutEnergyCalculator.isComplete(googleSamples, start: start, end: end) {
                    heartRates = googleSamples
                    writeHeartRates = true
                }

                guard let heartRates else {
                    if now.timeIntervalSince(end) > 72 * 3600 {
                        store.setHealthExport(.incomplete, for: session.id)
                    }
                    continue
                }

                let inWorkout = heartRates.filter { $0.date >= start && $0.date <= end }
                let weight = dataStore.recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
                let kcal = WorkoutEnergyCalculator.activeEnergy(samples: inWorkout, start: start, end: end, profile: dataStore.userProfile, weightKg: weight)
                try await healthKitManager.saveStrengthWorkout(
                    sessionID: session.id, start: start, end: end,
                    heartRates: inWorkout, writeHeartRates: writeHeartRates, activeEnergyKcal: kcal
                )
                store.setHealthExport(.exported, for: session.id)
            } catch {
                #if DEBUG
                print("[LiveWorkout] Übertragung nach Health fehlgeschlagen: \(error.localizedDescription)")
                #endif
                continue
            }
        }
    }

    /// Echtes Geburtsdatum/Geschlecht aus Apple Health (falls dort hinterlegt) – genauer als das aus dem
    /// Google-Alter abgeleitete Datum, wichtig fürs Körperalter (Kalenderalter auf die Nachkommastelle).
    private func applyHealthCharacteristics() {
        let characteristics = healthKitManager.fetchCharacteristics()
        if let dateOfBirth = characteristics.dateOfBirth {
            dataStore.userProfile.dateOfBirth = dateOfBirth
        }
        if characteristics.biologicalSex != .notSet {
            dataStore.userProfile.biologicalSex = characteristics.biologicalSex
        }
    }

    private func applyGoogleProfileToUser() async {
        guard googleHealthAuth.isConnected, dataStore.userProfile.dateOfBirth == nil else { return }
        // Die Google Health API liefert nur das Alter in Jahren, kein Geburtsdatum – für die
        // Tanaka-Formel (siehe UserProfile.estimatedMaxHeartRate) reicht ein synthetisches Geburtsdatum
        // mit demselben Alter.
        guard let age = try? await googleHealthService.fetchProfile() else { return }
        dataStore.userProfile.dateOfBirth = Calendar.current.date(byAdding: .year, value: -age, to: Date())
    }

    /// Körpergröße für BMI/Grundumsatz (siehe `EnergyBalanceCalculator`) – ändert sich praktisch nie,
    /// daher genügt ein einmaliger Abruf statt eines Teils der täglichen Historie-Schleife.
    private func applyHeightToUser() async {
        guard dataStore.userProfile.heightCm == nil else { return }
        dataStore.userProfile.heightCm = try? await healthKitManager.fetchHeight()
    }

    /// Google Health nur für heute/gestern (und nur wenn verbunden) – Apple Health für alles Ältere.
    /// Ohne Google-Verbindung läuft die App komplett über Apple Health weiter (kein Hard-Blocker mehr).
    private func provider(for day: Date, today: Date, calendar: Calendar) -> HealthDataProvider {
        guard googleHealthAuth.isConnected else { return healthKitManager }
        let daysAgo = calendar.dateComponents([.day], from: day, to: today).day ?? Int.max
        return daysAgo <= 1 ? googleHealthService : healthKitManager
    }

    /// Ergebnisse der Tagesschleife, älteste zuerst; alle drei Reihen haben dieselben Tage.
    private struct DayResults {
        var sleep: [SleepMetrics] = []
        var recovery: [RecoveryMetrics] = []
        var strain: [StrainMetrics] = []
    }

    private var currentHistoryConfig: HealthHistoryConfig {
        HealthHistoryConfig(
            maxHeartRate: dataStore.userProfile.estimatedMaxHeartRate(),
            googleConnected: googleHealthAuth.isConnected
        )
    }

    /// Gesicherten Verlauf sofort anzeigen (noch vor dem ersten Abruf).
    private func restoreCachedHistory() async {
        guard dataStore.sleepHistory.isEmpty, let snapshot = await HealthHistoryCache.load(),
              !snapshot.sleep.isEmpty, dataStore.sleepHistory.isEmpty else { return }
        historyConfig = snapshot.config
        dataStore.sleepHistory = snapshot.sleep
        dataStore.strainHistory = snapshot.strain
        dataStore.recoveryHistory = snapshot.recovery
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        await loadStress(today: today, calendar: calendar)
        if let last = snapshot.sleep.last?.date, calendar.isDate(last, inSameDayAs: today) {
            hasCurrentCachedData = true
        }
    }

    /// Lädt Tag für Tag (älteste zuerst), da Sleep Need und Konsistenz-Score von den jeweils vorangegangenen
    /// Tagen abhängen – die Tage selbst bleiben deshalb bewusst sequenziell. Innerhalb eines Tages laufen
    /// die einzelnen Netzwerk-Abfragen (siehe loadSleepMetrics/loadStrainMetrics/loadRecoveryMetrics) aber
    /// parallel (`async let`), da sie für die beiden Google-Health-Tage sonst spürbar Wartezeit summieren.
    ///
    /// Abgefragt werden nur die Tage, die noch fehlen: Ältere Tage stammen aus dem gesicherten Verlauf
    /// (`HealthHistoryCache`), frisch geladen werden nur die letzten `refreshedDays`. Ohne gesicherten
    /// Verlauf (erster Start, lange Pause, geänderte Einstellungen) zuerst die letzten `initialDays`,
    /// danach im Hintergrund der Rest bis `historyDays`.
    private func loadHistory() async {
        backfillTask?.cancel()
        backfillTask = nil
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        // Ein überholtes Laden beendet die Ladeanzeige nicht – das macht das neueste.
        defer { if generation == loadGeneration { isLoading = false } }

        let loadStart = Date()
        do {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            guard let windowStart = calendar.date(byAdding: .day, value: -(historyDays - 1), to: today),
                  let refreshFrom = calendar.date(byAdding: .day, value: -(Self.refreshedDays - 1), to: today),
                  let initialStart = calendar.date(byAdding: .day, value: -(Self.initialDays - 1), to: today) else { return }
            let config = currentHistoryConfig

            // HRV & Co. der letzten 30 Tage am Stück aus Google Health (siehe
            // `GoogleHealthService.fetchDailyVitals`) – damit stammen heutiger Wert UND die 30-Tage-Baseline
            // aus derselben Quelle, statt heute Google (RMSSD) mit einer Apple-Health-Historie zu vergleichen.
            var googleVitals: GoogleDailyVitalsBatch?
            if googleHealthAuth.isConnected,
               let vitalsStart = calendar.date(byAdding: .day, value: -(Self.googleVitalsWindowDays - 1), to: today) {
                googleVitals = await googleHealthService.fetchDailyVitals(fromDay: vitalsStart, throughDay: today, calendar: calendar)
            }

            let seed = reusableDays(config: config, from: windowStart, before: refreshFrom, today: today, calendar: calendar)
            let firstDay = seed.sleep.last.flatMap { calendar.date(byAdding: .day, value: 1, to: $0.date) }
                ?? max(windowStart, initialStart)
            let computed = try await computeDays(from: firstDay, through: today, seed: seed, googleVitals: googleVitals, today: today, calendar: calendar)
            guard generation == loadGeneration else { return }
            #if DEBUG
            print("[History] \(computed.sleep.count - seed.sleep.count) Tage abgefragt, \(seed.sleep.count) aus dem Speicher (\(Int(Date().timeIntervalSince(loadStart) * 1000))ms)")
            #endif

            apply(computed, config: config)
            await loadStress(today: today, calendar: calendar)
            saveHistoryCache()

            if let first = computed.sleep.first?.date, first > windowStart,
               let lastMissing = calendar.date(byAdding: .day, value: -1, to: first) {
                startBackfill(from: windowStart, through: lastMissing, googleVitals: googleVitals, generation: generation, today: today, calendar: calendar)
            }
        } catch is CancellationError {
            // Abgebrochen (z.B. neues Laden gestartet) – der bisherige Verlauf bleibt stehen.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Bereits berechnete Tage im Zeitraum [`start`, `before`), sofern unter denselben Einstellungen
    /// berechnet, lückenlos und nicht zu alt (sonst lieber frisch: erst 30 Tage, Rest im Hintergrund).
    private func reusableDays(config: HealthHistoryConfig, from start: Date, before end: Date, today: Date, calendar: Calendar) -> DayResults {
        guard historyConfig == config else { return DayResults() }
        let keep: (Date) -> Bool = { $0 >= start && $0 < end }
        let seed = DayResults(
            sleep: dataStore.sleepHistory.filter { keep($0.date) },
            recovery: dataStore.recoveryHistory.filter { keep($0.date) },
            strain: dataStore.strainHistory.filter { keep($0.date) }
        )
        guard let lastDay = seed.sleep.last?.date,
              seed.recovery.count == seed.sleep.count, seed.strain.count == seed.sleep.count,
              seed.recovery.last?.date == lastDay, seed.strain.last?.date == lastDay,
              let gap = calendar.dateComponents([.day], from: lastDay, to: today).day,
              gap <= Self.initialDays else { return DayResults() }
        return seed
    }

    /// Fragt die Tage `first`…`last` ab und hängt sie an `seed` an (dessen Tage dienen als Vorgeschichte
    /// für Schlafbedarf und Baselines). Liefert `seed` + neue Tage.
    private func computeDays(from first: Date, through last: Date, seed: DayResults, googleVitals: GoogleDailyVitalsBatch?, today: Date, calendar: Calendar) async throws -> DayResults {
        var results = seed
        let maxHR = dataStore.userProfile.estimatedMaxHeartRate()
        var nextDay = first
        while nextDay <= last {
            try Task.checkCancellation()
            // Unveränderliche Kopie – `async let` darf keine veränderliche Variable einfangen.
            let day = nextDay
            #if DEBUG
            let dayStart = Date()
            #endif
            let dayProvider = provider(for: day, today: today, calendar: calendar)
            let sleepHistory = results.sleep
            let yesterdayStrain = results.strain.last?.strainScore

            // Puls fehlender Trainings aus Google Health nur für die letzte Woche nachholen (Kontingent).
            let daysAgo = calendar.dateComponents([.day], from: day, to: today).day ?? Int.max
            let googleHeartRate = googleHealthAuth.isConnected && daysAgo <= 6

            // Sleep und Strain hängen nicht voneinander ab (Recovery aber vom Sleep-Score) – gleichzeitig starten.
            async let sleepTask = loadSleepMetrics(for: day, provider: dayProvider, history: sleepHistory, yesterdayStrain: yesterdayStrain)
            async let strainTask = loadStrainMetrics(for: day, maxHeartRate: maxHR, googleHeartRateFallback: googleHeartRate)

            let sleep = try await sleepTask
            results.sleep.append(sleep)

            let recovery = try await loadRecoveryMetrics(for: day, provider: dayProvider, googleVitals: googleVitals, sleepPerformanceScore: sleep.sleepPerformanceScore, recoveryHistorySoFar: results.recovery)
            results.recovery.append(recovery)

            let strain = try await strainTask
            results.strain.append(strain)
            #if DEBUG
            print("[History] \(day.formatted(date: .numeric, time: .omitted)) fertig nach \(Int(Date().timeIntervalSince(dayStart) * 1000))ms")
            #endif

            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            nextDay = next
        }
        return results
    }

    /// Schreibt den Verlauf in den Store – vorher werden Schlafbedarf, Teilscores und Baselines aller Tage
    /// aus den Rohwerten neu berechnet, damit gesicherte und frische Tage zusammenpassen (und ein
    /// geänderter Schlaf-Grundbedarf sofort für den ganzen Verlauf gilt).
    private func apply(_ results: DayResults, config: HealthHistoryConfig) {
        var sleep = results.sleep
        var recovery = results.recovery
        rescore(sleep: &sleep, recovery: &recovery, strain: results.strain)
        dataStore.sleepHistory = sleep
        dataStore.strainHistory = results.strain
        dataStore.recoveryHistory = recovery
        historyConfig = config
    }

    /// Abgeleitete Werte aller Tage neu berechnen – rein im Speicher, ohne Abfragen.
    private func rescore(sleep: inout [SleepMetrics], recovery: inout [RecoveryMetrics], strain: [StrainMetrics]) {
        guard sleep.count == recovery.count, sleep.count == strain.count else { return }
        for index in sleep.indices {
            let night = scoredSleep(
                sleep[index],
                history: Array(sleep[max(0, index - 3)..<index]),
                yesterdayStrain: index > 0 ? strain[index - 1].strainScore : nil
            )
            sleep[index] = night
            recovery[index] = scoredRecovery(recovery[index], sleepPerformanceScore: night.sleepPerformanceScore, history: recovery[..<index])
        }
    }

    /// Ältere Tage still nachladen (nach dem ersten Start oder einer langen Pause). Bricht ab, sobald ein
    /// neues Laden beginnt; das nächste Laden setzt dann an derselben Stelle wieder an.
    private func startBackfill(from first: Date, through last: Date, googleVitals: GoogleDailyVitalsBatch?, generation: Int, today: Date, calendar: Calendar) {
        backfillTask = Task { [weak self] in
            guard let self else { return }
            guard let older = try? await self.computeDays(from: first, through: last, seed: DayResults(), googleVitals: googleVitals, today: today, calendar: calendar),
                  !Task.isCancelled, generation == self.loadGeneration, let config = self.historyConfig,
                  let expectedFirst = calendar.date(byAdding: .day, value: 1, to: last),
                  let currentFirst = self.dataStore.sleepHistory.first?.date,
                  calendar.isDate(currentFirst, inSameDayAs: expectedFirst) else { return }
            #if DEBUG
            print("[History] \(older.sleep.count) ältere Tage im Hintergrund nachgeladen")
            #endif
            let combined = DayResults(
                sleep: older.sleep + self.dataStore.sleepHistory,
                recovery: older.recovery + self.dataStore.recoveryHistory,
                strain: older.strain + self.dataStore.strainHistory
            )
            self.apply(combined, config: config)
            await self.loadStress(today: today, calendar: calendar)
            self.saveHistoryCache()
            if generation == self.loadGeneration { self.backfillTask = nil }
        }
    }

    private func saveHistoryCache() {
        guard let historyConfig else { return }
        HealthHistoryCache.save(
            sleep: dataStore.sleepHistory,
            recovery: dataStore.recoveryHistory,
            strain: dataStore.strainHistory,
            config: historyConfig
        )
    }

    /// Stresswerte der letzten 28 Tage (Wochenansicht, Wochenrückblick samt Vorwoche, Wochentags-Muster).
    /// Die Herzfrequenz liegt schon in `strainHistory`; zusätzlich werden nur die Schritte je Viertelstunde
    /// in EINER Abfrage geholt, um Bewegung herauszurechnen (inkl. 14 Tage Vorlauf für die Baseline).
    private func loadStress(today: Date, calendar: Calendar) async {
        let days = 28
        guard let start = calendar.date(byAdding: .day, value: -(days + StressCalculator.baselineDays), to: today) else { return }
        let steps = (try? await healthKitManager.fetchStepBuckets(from: start, to: Date())) ?? [:]
        dataStore.stressHistory = StressCalculator.history(
            strainHistory: dataStore.strainHistory,
            recoveryHistory: dataStore.recoveryHistory,
            stepBuckets: steps,
            days: days,
            now: Date(),
            calendar: calendar
        )
    }

    private func loadSleepMetrics(for day: Date, provider: HealthDataProvider, history: [SleepMetrics], yesterdayStrain: Double?) async throws -> SleepMetrics {
        let window = DateHelpers.sleepWindow(for: day)
        let samples = try await provider.fetchSleepSamples(from: window.start, to: window.end)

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
        // Google Health liefert keine expliziten "in bed"-Samples (nur Schlafphasen + Wachphasen) – dieser
        // Fallback greift dann automatisch, genau wie bei Apple-Health-Quellen ohne solche Samples.
        let effectiveTimeInBed = max(timeInBed, timeAsleep + awakeDuration)

        let night = SleepMetrics(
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
            sleepNeed: 0,
            sleepDebt: 0,
            sleepEfficiency: 0,
            sleepConsistencyScore: 0,
            sleepSufficiencyScore: 0,
            sleepQualityScore: 0,
            sleepPerformanceScore: 0
        )
        return scoredSleep(night, history: history, yesterdayStrain: yesterdayStrain)
    }

    /// Schlafbedarf und Scores einer Nacht aus ihren Rohwerten (Dauern, Bett-/Aufwachzeit) und den
    /// Vornächten – ohne Abfragen, daher auch für gesicherte Tage nutzbar (siehe `rescore`).
    private func scoredSleep(_ night: SleepMetrics, history: [SleepMetrics], yesterdayStrain: Double?) -> SleepMetrics {
        let baseline = dataStore.userProfile.baselineSleepNeed
        let trailingDebt = SleepScoreCalculator.trailingSleepDebt(from: history, baseline: baseline)
        let sleepNeed = SleepScoreCalculator.sleepNeed(
            baseline: baseline,
            trailingSleepDebt: trailingDebt,
            yesterdayStrain: yesterdayStrain
        )

        let recentBedTimes = history.suffix(3).compactMap(\.bedTime) + [night.bedTime].compactMap { $0 }
        let recentWakeTimes = history.suffix(3).compactMap(\.wakeTime) + [night.wakeTime].compactMap { $0 }

        let sufficiency = SleepScoreCalculator.sufficiencyScore(timeAsleep: night.timeAsleep, sleepNeed: sleepNeed)
        let efficiency = SleepScoreCalculator.efficiencyScore(timeAsleep: night.timeAsleep, timeInBed: night.timeInBed)
        let consistency = SleepScoreCalculator.consistencyScore(recentBedTimes: recentBedTimes, recentWakeTimes: recentWakeTimes)
        let quality = SleepScoreCalculator.qualityScore(
            remPercentage: night.remPercentage,
            deepPercentage: night.deepPercentage,
            awakeDuration: night.awakeDuration
        )

        var result = night
        result.sleepNeed = sleepNeed
        result.sleepDebt = max(0, sleepNeed - night.timeAsleep)
        result.sleepEfficiency = efficiency
        result.sleepConsistencyScore = consistency
        result.sleepSufficiencyScore = sufficiency
        result.sleepQualityScore = quality
        result.sleepPerformanceScore = SleepScoreCalculator.performanceScore(sufficiency: sufficiency, consistency: consistency, efficiency: efficiency, quality: quality)
        return result
    }

    /// Belastung läuft bewusst IMMER über Apple Health, unabhängig vom Tag (anders als Schlaf/Erholung,
    /// siehe `provider(for:)`): Der Strain-Score braucht durchgehende Herzfrequenz-Samples mit engen
    /// Abständen (siehe `HeartRateZoneCalculator`), Fitbit/Google Health liefert die außerhalb aktiver
    /// Trainings zu spärlich dafür – selbst mit großzügigerer Lücken-Toleranz blieb der Wert nahe 0.
    ///
    /// Ausnahme Trainings (`googleHeartRateFallback`): Hat Apple Health für ein Training keinen lückenlosen
    /// Puls (z.B. weil die Sync-App nur das Training, nicht den Puls überträgt), kommen die Pulswerte für
    /// genau diesen Zeitraum aus Google Health – dort misst die Uhr beim Sport dicht. Fehlten sie in Apple
    /// Health ganz, werden sie dorthin geschrieben.
    private func loadStrainMetrics(for day: Date, maxHeartRate: Double, googleHeartRateFallback: Bool = false) async throws -> StrainMetrics {
        let interval = DateHelpers.dayInterval(for: day)
        // Unabhängige Abfragen gleichzeitig statt nacheinander starten.
        async let heartRateSamplesTask = healthKitManager.fetchHeartRateSamples(from: interval.start, to: interval.end)
        async let workoutsRawTask = healthKitManager.fetchWorkouts(from: interval.start, to: interval.end)
        async let activeEnergyTask = healthKitManager.fetchActiveEnergy(from: interval.start, to: interval.end)
        async let distanceTask = healthKitManager.fetchDistance(from: interval.start, to: interval.end)
        async let stepsTask = healthKitManager.fetchSteps(from: interval.start, to: interval.end)
        async let dietaryEnergyTask = healthKitManager.fetchDietaryEnergy(from: interval.start, to: interval.end)

        var heartRateSamples = try await heartRateSamplesTask
        let workoutsRaw = try await workoutsRawTask
        let activeEnergy = try await activeEnergyTask
        let distance = try await distanceTask
        let steps = try await stepsTask
        let dietaryEnergy = try await dietaryEnergyTask

        // Pro Workout eine weitere Netzwerk-Anfrage (heartRateStatistics) – bewusst sequenziell (meist nur
        // 0-4 Workouts/Tag, der Löwenanteil der Wartezeit steckt in den obigen 5 Abfragen).
        var workoutSummaries: [WorkoutSummary] = []
        var googleWindows: [DateInterval] = []
        var googleSamples: [HeartRateSample] = []
        for workout in workoutsRaw {
            var workoutHR = heartRateSamples.filter { $0.date >= workout.startDate && $0.date <= workout.endDate }
            var usesGoogle = false
            if googleHeartRateFallback, workout.endDate > workout.startDate,
               !WorkoutEnergyCalculator.isComplete(workoutHR, start: workout.startDate, end: workout.endDate),
               let google = await googleWorkoutHeartRate(start: workout.startDate, end: workout.endDate) {
                let inWindow = google.filter { $0.date >= workout.startDate && $0.date <= workout.endDate }.sorted { $0.date < $1.date }
                if inWindow.count >= 2, inWindow.count > workoutHR.count {
                    if workoutHR.isEmpty {
                        // Schreibfehler (z.B. keine Berechtigung) sollen das Laden nicht abbrechen.
                        try? await healthKitManager.saveHeartRateSamples(inWindow)
                    }
                    workoutHR = inWindow
                    usesGoogle = true
                    googleWindows.append(DateInterval(start: workout.startDate, end: workout.endDate))
                    googleSamples += inWindow
                }
            }
            let (workoutScore, workoutZones) = StrainScoreCalculator.score(forHeartRateSamples: workoutHR, maxHeartRate: maxHeartRate)
            let avgMax: (average: Double?, max: Double?)
            if usesGoogle {
                avgMax = (Statistics.mean(workoutHR.map(\.bpm)), workoutHR.map(\.bpm).max())
            } else {
                let stats = try await healthKitManager.heartRateStatistics(from: workout.startDate, to: workout.endDate)
                avgMax = (stats.average, stats.max)
            }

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

        // Pulswerte aus Google Health ersetzen in den Trainingszeiträumen die (lückenhaften) aus Apple Health –
        // für Tages-Belastung, Pulskurve und Stress.
        if !googleSamples.isEmpty {
            heartRateSamples = (heartRateSamples.filter { sample in !googleWindows.contains { $0.contains(sample.date) } } + googleSamples)
                .sorted { $0.date < $1.date }
        }
        let (dayScore, dayZones) = StrainScoreCalculator.score(forHeartRateSamples: heartRateSamples, maxHeartRate: maxHeartRate)

        return StrainMetrics(
            date: day,
            heartRateSamples: heartRateSamples,
            zoneDurations: dayZones,
            workouts: workoutSummaries,
            averageHeartRate: heartRateSamples.isEmpty ? nil : Statistics.mean(heartRateSamples.map(\.bpm)),
            maxHeartRate: heartRateSamples.map(\.bpm).max(),
            activeEnergyBurned: activeEnergy,
            totalDistance: distance,
            steps: steps,
            dietaryEnergyConsumed: dietaryEnergy,
            strainScore: dayScore
        )
    }

    /// Google-Puls für einen Workout-Zeitraum, zwischengespeichert: Ein Abruf gilt 15 Minuten (Google
    /// synchronisiert die Uhr mit Verzögerung nach) – lag das Workout beim Abruf schon über 24 h zurück,
    /// ist der Stand endgültig und wird nicht mehr neu angefragt.
    private func googleWorkoutHeartRate(start: Date, end: Date) async -> [HeartRateSample]? {
        let key = DateInterval(start: start, end: end)
        if let cached = googleWorkoutHeartRateCache[key],
           cached.fetchedAt.timeIntervalSince(end) > 24 * 3600 || Date().timeIntervalSince(cached.fetchedAt) < 15 * 60 {
            return cached.samples
        }
        guard let samples = try? await googleHealthService.fetchHeartRateSamples(from: start, to: end) else { return nil }
        googleWorkoutHeartRateCache[key] = (Date(), samples)
        return samples
    }

    /// Zeitraum, für den die täglichen Erholungs-Biomarker direkt (am Stück) aus Google Health kommen –
    /// deckt genau das 30-Tage-Baseline-Fenster des Erholungs-Scores und der Vitalzeichen-Normalbereiche ab.
    private static let googleVitalsWindowDays = 30

    /// Liefert einen Erholungs-Biomarker für `day`: aus dem Google-Sammelabruf, sofern der Tag in dessen
    /// Zeitraum liegt und die Metrik erfolgreich geladen wurde – auch wenn Google für diesen Tag keinen Wert
    /// hat (dann `nil`, bewusst KEIN Rückfall auf Apple Health, um keine zweite Messmethode in die Baseline
    /// zu mischen). Sonst (ältere Tage, keine Google-Verbindung, Abruf fehlgeschlagen) wie bisher über den
    /// tagesabhängigen `provider`.
    private func recoveryVital(_ vital: DailyVital, day: Date, interval: DateInterval, provider: HealthDataProvider, googleVitals: GoogleDailyVitalsBatch?) async throws -> Double? {
        if let googleVitals, googleVitals.covers(day), let values = googleVitals.values[vital] {
            return values[Calendar.current.startOfDay(for: day)]
        }
        switch vital {
        case .heartRateVariability: return try await provider.fetchHeartRateVariability(from: interval.start, to: interval.end)
        case .restingHeartRate: return try await provider.fetchRestingHeartRate(from: interval.start, to: interval.end)
        case .respiratoryRate: return try await provider.fetchRespiratoryRate(from: interval.start, to: interval.end)
        case .oxygenSaturation: return try await provider.fetchOxygenSaturation(from: interval.start, to: interval.end)
        case .skinTemperature: return try await provider.fetchWristTemperature(from: interval.start, to: interval.end)
        }
    }

    private func loadRecoveryMetrics(for day: Date, provider: HealthDataProvider, googleVitals: GoogleDailyVitalsBatch?, sleepPerformanceScore: Double, recoveryHistorySoFar: [RecoveryMetrics]) async throws -> RecoveryMetrics {
        // Breiteres Fenster (18:00 Vortag – 24:00 heute) statt reinem Kalendertag oder nur der Nacht:
        // RHR/Atemfrequenz/Hauttemperatur werden vom Wearable teils nachts, teils aber auch tagsüber
        // erfasst – ein zu enges Fenster verpasst sonst Werte.
        let interval = DateHelpers.recoveryWindow(for: day)

        // Wie in loadStrainMetrics: unabhängige Abfragen gleichzeitig statt nacheinander.
        async let rhrTask = recoveryVital(.restingHeartRate, day: day, interval: interval, provider: provider, googleVitals: googleVitals)
        async let hrvTask = recoveryVital(.heartRateVariability, day: day, interval: interval, provider: provider, googleVitals: googleVitals)
        async let respiratoryRateTask = recoveryVital(.respiratoryRate, day: day, interval: interval, provider: provider, googleVitals: googleVitals)
        async let skinTempTask = recoveryVital(.skinTemperature, day: day, interval: interval, provider: provider, googleVitals: googleVitals)
        async let spo2Task = recoveryVital(.oxygenSaturation, day: day, interval: interval, provider: provider, googleVitals: googleVitals)
        // Immer Apple Health statt des tagesabhängigen `provider` (wie bei `fetchDietaryEnergy` unten) –
        // manuell eingetragenes Gewicht (`saveWeight`) landet ausschließlich in Apple Health, nie in
        // Google Fit. Läse man an "heute"/"gestern" stattdessen über Google Health (siehe `provider(for:)`),
        // würde ein frisch gespeicherter Wert dort schlicht nie auftauchen.
        async let bodyWeightTask = healthKitManager.fetchBodyWeight(from: interval.start, to: interval.end)
        async let vo2MaxTask = provider.fetchVO2Max(from: interval.start, to: interval.end)

        let rhr = try await rhrTask
        let hrv = try await hrvTask
        // Schreibt den Tageswert (egal ob ursprünglich von Google Health oder Apple Health) nach Apple
        // Health zurück – nötig, da der Nutzer kein Apple Watch nutzt und Apple Health sonst gar keine
        // eigenen HRV-Werte hätte. `saveHeartRateVariabilityIfNeeded` überspringt Tage, für die schon ein
        // Sample existiert, daher ist der wiederholte Aufruf bei jedem Refresh unproblematisch. `try?`,
        // da ein Schreibfehler (z.B. verweigerte Berechtigung) das Laden der restlichen Werte nicht
        // abbrechen soll.
        if let hrv {
            try? await healthKitManager.saveHeartRateVariabilityIfNeeded(hrv, date: day)
        }
        let respiratoryRate = try await respiratoryRateTask
        // Schreibt die Hauttemperatur NICHT nach Apple Health zurück (siehe HealthKitManager.shareTypes /
        // saveWristTemperatureIfNeeded – das Anfordern dieser Schreibberechtigung hat die App beim Start
        // abstürzen lassen, vermutlich weil Apple das grundsätzlich nicht erlaubt).
        let skinTemp = try await skinTempTask
        let spo2 = try await spo2Task
        let bodyWeight = try await bodyWeightTask
        let vo2Max = try await vo2MaxTask

        let measured = RecoveryMetrics(
            date: day,
            restingHeartRate: rhr,
            rhrBaselineMean: nil,
            rhrBaselineStdDev: nil,
            heartRateVariability: hrv,
            heartRateVariabilityBaseline: nil,
            heartRateVariabilityBaselineStdDev: nil,
            respiratoryRate: respiratoryRate,
            respiratoryRateBaseline: nil,
            skinTemperature: skinTemp,
            skinTemperatureBaseline: nil,
            bloodOxygen: spo2,
            bodyWeightKg: bodyWeight,
            vo2Max: vo2Max,
            sleepPerformanceScore: nil,
            recoveryScore: 0
        )
        return scoredRecovery(measured, sleepPerformanceScore: sleepPerformanceScore, history: recoveryHistorySoFar[...])
    }

    /// Baselines und Erholungs-Score eines Tages aus seinen Messwerten und den 30 Vortagen – ohne Abfragen,
    /// daher auch für gesicherte Tage nutzbar (siehe `rescore`).
    private func scoredRecovery(_ day: RecoveryMetrics, sleepPerformanceScore: Double, history: ArraySlice<RecoveryMetrics>) -> RecoveryMetrics {
        let rhrValues = history.suffix(30).compactMap(\.restingHeartRate)
        let hrvValues = history.suffix(30).compactMap(\.heartRateVariability)
        let respValues = history.suffix(30).compactMap(\.respiratoryRate)
        let tempValues = history.suffix(30).compactMap(\.skinTemperature)

        let respBaseline = respValues.count >= 5 ? Statistics.mean(respValues) : nil
        let tempBaseline = tempValues.count >= 5 ? Statistics.mean(tempValues) : nil

        var result = day
        result.rhrBaselineMean = rhrValues.count >= 5 ? Statistics.mean(rhrValues) : nil
        result.rhrBaselineStdDev = rhrValues.count >= 5 ? Statistics.standardDeviation(rhrValues) : nil
        result.heartRateVariabilityBaseline = hrvValues.count >= 5 ? Statistics.mean(hrvValues) : nil
        result.heartRateVariabilityBaselineStdDev = hrvValues.count >= 5 ? Statistics.standardDeviation(hrvValues) : nil
        result.respiratoryRateBaseline = respBaseline
        result.skinTemperatureBaseline = tempBaseline
        // VO2max wird von Apple/Google nicht täglich neu gemessen (typischerweise alle paar Tage bis
        // Wochen) – an Tagen ohne frischen Wert den letzten bekannten Wert übernehmen, statt eine Lücke
        // in Kachel/Verlauf zu zeigen.
        result.vo2Max = day.vo2Max ?? history.last(where: { $0.vo2Max != nil })?.vo2Max
        result.sleepPerformanceScore = sleepPerformanceScore
        result.recoveryScore = RecoveryScoreCalculator.recoveryScore(
            rhr: day.restingHeartRate, rhrHistory: rhrValues,
            hrv: day.heartRateVariability, hrvHistory: hrvValues,
            sleepPerformanceScore: sleepPerformanceScore,
            respiratoryRate: day.respiratoryRate, respiratoryRateBaseline: respBaseline,
            skinTemperature: day.skinTemperature, skinTemperatureBaseline: tempBaseline,
            spo2: day.bloodOxygen
        )
        return result
    }
}
