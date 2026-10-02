import Foundation

/// Datenabruf über die Google Health API (`health.googleapis.com/v4`) – ersetzt `HealthKitManager` für
/// alle Metriken außer Ernährung (siehe `GoogleHealthConfig` für den fehlenden Lese-Scope dafür). Die
/// Funktionsnamen/-signaturen spiegeln bewusst `HealthKitManager` 1:1, damit `DashboardViewModel` beim
/// Umstieg kaum Struktur ändern musste. Alle Feldnamen/Filter-Pfade/Scopes sind direkt aus dem
/// offiziellen Discovery-Dokument der API übernommen (`https://health.googleapis.com/$discovery/rest?version=v4`),
/// nicht geraten.
@MainActor
final class GoogleHealthService: HealthDataProvider {
    private let auth: GoogleHealthAuthManager

    init(auth: GoogleHealthAuthManager) {
        self.auth = auth
    }

    /// Führt eine Anfrage aus und wiederholt sie bei `503`/`429` (Googles eigene Empfehlung für diese
    /// Statuscodes: mit exponentiellem Backoff erneut versuchen, da es sich meist um vorübergehende
    /// Überlastung/Kontingent-Drosselung handelt, nicht um einen dauerhaften Fehler).
    private static func performRequestWithRetry(_ request: URLRequest, label: String, maxAttempts: Int = 4) async throws -> Data {
        var lastStatusCode = -1
        var lastData = Data()
        for attempt in 0 ..< maxAttempts {
            let requestStart = Date()
            let (data, response) = try await URLSession.shared.data(for: request)
            let elapsedMs = Int(Date().timeIntervalSince(requestStart) * 1000)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            #if DEBUG
            print("[GoogleHealth] \(label) (\(elapsedMs)ms, Versuch \(attempt + 1)/\(maxAttempts)) -> HTTP \(statusCode), \(data.count) bytes")
            if statusCode < 200 || statusCode >= 300 || data.count < 40 {
                print("[GoogleHealth] Body: \(String(data: data, encoding: .utf8) ?? "<nicht lesbar>")")
            }
            #endif
            if statusCode >= 200 && statusCode < 300 {
                return data
            }
            lastStatusCode = statusCode
            lastData = data
            guard statusCode == 503 || statusCode == 429 else {
                throw GoogleHealthError.requestFailed(statusCode, extractErrorMessage(from: data))
            }
            if attempt < maxAttempts - 1 {
                let delaySeconds = pow(2.0, Double(attempt))
                try await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            }
        }
        throw GoogleHealthError.requestFailed(lastStatusCode, extractErrorMessage(from: lastData))
    }

    // MARK: - Generischer Datenpunkt-Abruf (mit Pagination)

    private func fetchAllDataPoints(dataType: String, filter: String, maxPages: Int = 8) async throws -> [GoogleDataPoint] {
        var results: [GoogleDataPoint] = []
        var pageToken: String?
        var pagesFetched = 0

        repeat {
            let token = try await auth.validAccessToken()
            var components = URLComponents(string: "\(GoogleHealthConfig.apiBaseURL)/users/me/dataTypes/\(dataType)/dataPoints")!
            var items = [URLQueryItem(name: "filter", value: filter)]
            if let pageToken {
                items.append(URLQueryItem(name: "pageToken", value: pageToken))
            }
            components.queryItems = items

            var request = URLRequest(url: components.url!)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 15

            let data = try await Self.performRequestWithRetry(request, label: "GET \(dataType)")
            let decoded = try JSONDecoder().decode(GoogleDataPointsResponse.self, from: data)
            results.append(contentsOf: decoded.dataPoints ?? [])
            pageToken = (decoded.nextPageToken?.isEmpty == false) ? decoded.nextPageToken : nil
            pagesFetched += 1
        } while pageToken != nil && pagesFetched < maxPages

        return results
    }

    // MARK: - Schlaf

    func fetchSleepSamples(from start: Date, to end: Date) async throws -> [SleepStageSample] {
        let filter = "sleep.interval.civil_end_time >= \"\(Self.civil(start))\" AND sleep.interval.civil_end_time < \"\(Self.civil(end))\""
        let points = try await fetchAllDataPoints(dataType: "sleep", filter: filter)
        var samples: [SleepStageSample] = []
        for point in points {
            guard let stages = point.sleep?.stages else { continue }
            for stage in stages {
                guard let stageStart = Self.parseDate(stage.startTime), let stageEnd = Self.parseDate(stage.endTime) else { continue }
                samples.append(SleepStageSample(startDate: stageStart, endDate: stageEnd, stage: Self.mapSleepStage(stage.type)))
            }
        }
        return samples
    }

    // MARK: - Herzfrequenz

    func fetchHeartRateSamples(from start: Date, to end: Date) async throws -> [HeartRateSample] {
        let filter = "heart_rate.sample_time.physical_time >= \"\(Self.rfc3339(start))\" AND heart_rate.sample_time.physical_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "heart-rate", filter: filter, maxPages: 12)
        return points.compactMap { point in
            guard let hr = point.heartRate,
                  let bpmString = hr.beatsPerMinute, let bpm = Double(bpmString),
                  let time = Self.parseDate(hr.sampleTime?.physicalTime) else { return nil }
            return HeartRateSample(date: time, bpm: bpm)
        }
    }

    func fetchRestingHeartRate(from start: Date, to end: Date) async throws -> Double? {
        let filter = "daily_resting_heart_rate.date >= \"\(Self.isoDate(Self.singleDayLowerBound(before: end)))\" AND daily_resting_heart_rate.date < \"\(Self.isoDate(end))\""
        let points = try await fetchAllDataPoints(dataType: "daily-resting-heart-rate", filter: filter)
        let values = points.compactMap { $0.dailyRestingHeartRate?.beatsPerMinute.flatMap(Double.init) }
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    /// RMSSD-basierte Herzfrequenzvariabilität ("daily-heart-rate-variability", `averageHeartRateVariabilityMilliseconds`).
    func fetchHeartRateVariability(from start: Date, to end: Date) async throws -> Double? {
        let filter = "daily_heart_rate_variability.date >= \"\(Self.isoDate(Self.singleDayLowerBound(before: end)))\" AND daily_heart_rate_variability.date < \"\(Self.isoDate(end))\""
        let points = try await fetchAllDataPoints(dataType: "daily-heart-rate-variability", filter: filter)
        let values = points.compactMap(\.dailyHeartRateVariability?.averageHeartRateVariabilityMilliseconds)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    func heartRateStatistics(from start: Date, to end: Date) async throws -> (average: Double?, max: Double?) {
        let samples = try await fetchHeartRateSamples(from: start, to: end)
        guard !samples.isEmpty else { return (nil, nil) }
        let bpms = samples.map(\.bpm)
        return (Statistics.mean(bpms), bpms.max())
    }

    // MARK: - Tageswerte der Erholungs-Biomarker am Stück

    /// Lädt die täglichen Erholungs-Biomarker (HRV, Ruhepuls, Atemfrequenz, SpO2, Hauttemperatur) für einen
    /// ganzen Zeitraum mit EINER Anfrage pro Metrik statt einer pro Tag. Zwei Gründe:
    /// 1. Die persönliche 30-Tage-Baseline (Normalbereich, Erholungs-Score) soll komplett aus derselben
    ///    Quelle stammen wie der heutige Wert – vorher kamen nur heute/gestern aus Google Health (RMSSD),
    ///    alle älteren Tage aus Apple Health (dort je nach Quelle SDNN oder nur die von dieser App
    ///    zurückgeschriebenen Werte, teils mit Lücken). Die gemischte Baseline hat den Vergleich verzerrt.
    /// 2. 30 Einzelanfragen pro Metrik würden das Google-Kontingent sprengen (siehe Kopfkommentar in
    ///    `DashboardViewModel`), 5 Sammelanfragen nicht.
    /// Eine fehlgeschlagene Metrik fehlt im Ergebnis einfach (`values[vital] == nil`) – der Aufrufer fällt
    /// dann für genau diese Metrik auf den bisherigen Einzelabruf zurück, statt alles abzubrechen.
    func fetchDailyVitals(fromDay firstDay: Date, throughDay lastDay: Date, calendar: Calendar = .current) async -> GoogleDailyVitalsBatch {
        let first = calendar.startOfDay(for: firstDay)
        let last = calendar.startOfDay(for: lastDay)
        let endExclusive = calendar.date(byAdding: .day, value: 1, to: last) ?? last
        var batch = GoogleDailyVitalsBatch(firstDay: first, lastDay: last, values: [:])

        for vital in DailyVital.allCases {
            let field = vital.googleFilterField
            let filter = "\(field).date >= \"\(Self.isoDate(first))\" AND \(field).date < \"\(Self.isoDate(endExclusive))\""
            guard let points = try? await fetchAllDataPoints(dataType: vital.googleDataType, filter: filter) else { continue }

            var perDay: [Date: [Double]] = [:]
            for point in points {
                guard let entry = Self.dailyValue(of: vital, in: point),
                      let day = entry.date?.startOfDay(calendar: calendar) else { continue }
                perDay[day, default: []].append(entry.value)
            }
            batch.values[vital] = perDay.mapValues { Statistics.mean($0) }
        }
        return batch
    }

    private static func dailyValue(of vital: DailyVital, in point: GoogleDataPoint) -> (date: GoogleDate?, value: Double)? {
        switch vital {
        case .heartRateVariability:
            guard let item = point.dailyHeartRateVariability, let value = item.averageHeartRateVariabilityMilliseconds else { return nil }
            return (item.date, value)
        case .restingHeartRate:
            guard let item = point.dailyRestingHeartRate, let value = item.beatsPerMinute.flatMap(Double.init) else { return nil }
            return (item.date, value)
        case .respiratoryRate:
            guard let item = point.dailyRespiratoryRate, let value = item.breathsPerMinute else { return nil }
            return (item.date, value)
        case .oxygenSaturation:
            guard let item = point.dailyOxygenSaturation, let value = item.averagePercentage else { return nil }
            return (item.date, value)
        case .skinTemperature:
            guard let item = point.dailySleepTemperatureDerivations, let value = item.nightlyTemperatureCelsius else { return nil }
            return (item.date, value)
        }
    }

    // MARK: - Atemfrequenz

    func fetchRespiratoryRate(from start: Date, to end: Date) async throws -> Double? {
        let filter = "daily_respiratory_rate.date >= \"\(Self.isoDate(Self.singleDayLowerBound(before: end)))\" AND daily_respiratory_rate.date < \"\(Self.isoDate(end))\""
        let points = try await fetchAllDataPoints(dataType: "daily-respiratory-rate", filter: filter)
        let values = points.compactMap(\.dailyRespiratoryRate?.breathsPerMinute)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    // MARK: - SpO2

    func fetchOxygenSaturation(from start: Date, to end: Date) async throws -> Double? {
        let filter = "daily_oxygen_saturation.date >= \"\(Self.isoDate(Self.singleDayLowerBound(before: end)))\" AND daily_oxygen_saturation.date < \"\(Self.isoDate(end))\""
        let points = try await fetchAllDataPoints(dataType: "daily-oxygen-saturation", filter: filter)
        let values = points.compactMap(\.dailyOxygenSaturation?.averagePercentage)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    // MARK: - Hauttemperatur

    func fetchWristTemperature(from start: Date, to end: Date) async throws -> Double? {
        let filter = "daily_sleep_temperature_derivations.date >= \"\(Self.isoDate(Self.singleDayLowerBound(before: end)))\" AND daily_sleep_temperature_derivations.date < \"\(Self.isoDate(end))\""
        let points = try await fetchAllDataPoints(dataType: "daily-sleep-temperature-derivations", filter: filter)
        let values = points.compactMap(\.dailySleepTemperatureDerivations?.nightlyTemperatureCelsius)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    // MARK: - Körpergewicht

    func fetchBodyWeight(from start: Date, to end: Date) async throws -> Double? {
        let filter = "weight.sample_time.physical_time >= \"\(Self.rfc3339(start))\" AND weight.sample_time.physical_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "weight", filter: filter)
        let values = points.compactMap(\.weight?.weightGrams).map { $0 / 1000 }
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    // MARK: - Aktivität

    func fetchActiveEnergy(from start: Date, to end: Date) async throws -> Double? {
        let filter = "active_energy_burned.interval.start_time >= \"\(Self.rfc3339(start))\" AND active_energy_burned.interval.start_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "active-energy-burned", filter: filter)
        let values = points.compactMap(\.activeEnergyBurned?.kcal)
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    func fetchDistance(from start: Date, to end: Date) async throws -> Double? {
        let filter = "distance.interval.start_time >= \"\(Self.rfc3339(start))\" AND distance.interval.start_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "distance", filter: filter)
        let values = points.compactMap { $0.distance?.millimeters.flatMap(Double.init) }.map { $0 / 1000 }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    func fetchSteps(from start: Date, to end: Date) async throws -> Double? {
        let filter = "steps.interval.start_time >= \"\(Self.rfc3339(start))\" AND steps.interval.start_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "steps", filter: filter)
        let values = points.compactMap { $0.steps?.count.flatMap(Double.init) }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    // MARK: - Workouts

    func fetchWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutSample] {
        let filter = "exercise.interval.civil_start_time >= \"\(Self.civil(start))\" AND exercise.interval.civil_start_time < \"\(Self.civil(end))\""
        let points = try await fetchAllDataPoints(dataType: "exercise", filter: filter)
        return points.compactMap { point in
            guard let exercise = point.exercise,
                  let start = Self.parseDate(exercise.interval?.startTime),
                  let end = Self.parseDate(exercise.interval?.endTime) else { return nil }
            return HealthWorkoutSample(
                activityName: (exercise.exerciseType ?? "OTHER").googleExerciseDisplayName,
                startDate: start,
                endDate: end,
                totalEnergyBurned: exercise.metricsSummary?.caloriesKcal,
                totalDistance: exercise.metricsSummary?.distanceMillimeters.map { $0 / 1000 }
            )
        }
    }

    // MARK: - VO2max

    func fetchVO2Max(from start: Date, to end: Date) async throws -> Double? {
        let filter = "vo2_max.sample_time.physical_time >= \"\(Self.rfc3339(start))\" AND vo2_max.sample_time.physical_time < \"\(Self.rfc3339(end))\""
        let points = try await fetchAllDataPoints(dataType: "vo2-max", filter: filter)
        let values = points.compactMap(\.vo2Max?.vo2Max)
        return values.isEmpty ? nil : Statistics.mean(values)
    }

    // MARK: - Profil (nur Alter, siehe GoogleHealthConfig – kein Geburtsdatum/Geschlecht in der API)

    func fetchProfile() async throws -> Int? {
        let token = try await auth.validAccessToken()
        var request = URLRequest(url: URL(string: "\(GoogleHealthConfig.apiBaseURL)/users/me/profile")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        let data = try await Self.performRequestWithRetry(request, label: "GET profile")
        return try JSONDecoder().decode(GoogleProfile.self, from: data).age
    }

    /// Google-API-Fehlerantworten haben die Form `{"error":{"code":403,"message":"...","status":"..."}}` –
    /// dieser Klartext ist viel aussagekräftiger als ein reiner HTTP-Statuscode (z.B. "fehlender Scope"
    /// vs. "ungültiger Filter-Ausdruck").
    private static func extractErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = json["error"] as? [String: Any] else { return nil }
        return error["message"] as? String
    }

    // MARK: - Zeit-/Datumsformatierung

    /// RFC-3339-Zeitstempel (UTC, "Z"-Suffix) für physische Zeitfilter (Sample-/Intervall-Datentypen).
    private static func rfc3339(_ date: Date) -> String {
        plainISOFormatter.string(from: date)
    }

    /// Lokale Wanduhrzeit ohne Zeitzonen-Suffix, für "civil time"-Filter (z.B. Schlaf-/Exercise-Sessions).
    private static func civil(_ date: Date) -> String {
        civilFormatter.timeZone = .current
        return civilFormatter.string(from: date)
    }

    /// Reines Datum (ohne Uhrzeit) für Tages-Zusammenfassungs-Datentypen (RHR, Atemfrequenz, SpO2, …).
    private static func isoDate(_ date: Date) -> String {
        isoDateFormatter.timeZone = .current
        return isoDateFormatter.string(from: date)
    }

    // Einmal angelegt statt pro Wert – beim Laden werden Hunderte Zeitstempel formatiert/gelesen.
    // Die lokalen Formate bekommen vor jeder Nutzung die aktuelle Zeitzone (Reisen).
    private static let plainISOFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let fractionalISOFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let civilFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    private static let isoDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Für "daily_*"-Datentypen (Tages-Zusammenfassungen, per `date`-Feld statt Uhrzeit gefiltert): das
    /// von `DashboardViewModel` übergebene `start` stammt aus `DateHelpers.recoveryWindow` und reicht
    /// bewusst bis 18:00 des VORTAGS zurück (für die zeitbasierten Apple-Health-Abfragen gedacht, die ein
    /// breiteres Fenster brauchen). Ein date-Filter `date >= isoDate(start)` würde dadurch zusätzlich den
    /// Vortages-Datensatz mit reinziehen und beide Tage zu einem einzigen, irreführend gemittelten Wert
    /// verschmelzen (z.B. HRV "heute" und "gestern" zeigen dann denselben Mittelwert aus beiden echten
    /// Tageswerten, statt der beiden unterschiedlichen Werte). `end` ist dagegen immer exakt Mitternacht
    /// nach dem Zieltag – ein Tag davor ist daher zuverlässig genau der Zieltag selbst.
    private static func singleDayLowerBound(before end: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -1, to: end) ?? end
    }

    private static func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        if let date = fractionalISOFormatter.date(from: string) { return date }
        return plainISOFormatter.date(from: string)
    }

    private static func mapSleepStage(_ type: String?) -> SleepStage {
        switch type {
        case "AWAKE": return .awake
        case "REM": return .rem
        case "DEEP": return .deep
        case "LIGHT": return .core
        case "ASLEEP", "RESTLESS": return .unspecified
        default: return .unspecified
        }
    }
}

/// Provider-neutraler Ersatz für `HKWorkout` (das nicht außerhalb von HealthKit konstruierbar ist).
struct HealthWorkoutSample {
    var activityName: String
    var startDate: Date
    var endDate: Date
    var totalEnergyBurned: Double?   // kcal
    var totalDistance: Double?       // Meter
}

// MARK: - Response-Modelle (direkt aus dem Discovery-Dokument übernommene Feldnamen)

private struct GoogleDataPointsResponse: Decodable {
    // Google lässt "dataPoints" offenbar ganz weg statt "[]" zu senden, wenn nichts zur Filterabfrage
    // passt – als Pflichtfeld deklariert brach das Decoding dann mit "Die Daten konnten nicht gelesen
    // werden, da sie fehlen" bei jeder leeren Antwort ab (was praktisch jede Antwort betraf).
    let dataPoints: [GoogleDataPoint]?
    let nextPageToken: String?
}

/// Ausschnitt des `DataPoint`-Union-Typs – nur die Felder, die diese App tatsächlich abfragt.
struct GoogleDataPoint: Decodable {
    let sleep: GoogleSleep?
    let heartRate: GoogleHeartRate?
    let dailyRestingHeartRate: GoogleDailyRestingHeartRate?
    let dailyHeartRateVariability: GoogleDailyHeartRateVariability?
    let dailyRespiratoryRate: GoogleDailyRespiratoryRate?
    let dailyOxygenSaturation: GoogleDailyOxygenSaturation?
    let dailySleepTemperatureDerivations: GoogleDailySleepTemperatureDerivations?
    let weight: GoogleWeight?
    let activeEnergyBurned: GoogleActiveEnergyBurned?
    let distance: GoogleDistance?
    let steps: GoogleSteps?
    let exercise: GoogleExercise?
    let vo2Max: GoogleVO2Max?
}

struct GoogleObservationSampleTime: Decodable {
    let physicalTime: String?
}

struct GoogleSleepStage: Decodable {
    let startTime: String?
    let endTime: String?
    let type: String?
}

struct GoogleSleep: Decodable {
    let stages: [GoogleSleepStage]?
}

struct GoogleHeartRate: Decodable {
    let sampleTime: GoogleObservationSampleTime?
    let beatsPerMinute: String?
}

struct GoogleDailyRestingHeartRate: Decodable {
    let date: GoogleDate?
    let beatsPerMinute: String?
}

struct GoogleDailyHeartRateVariability: Decodable {
    let date: GoogleDate?
    let averageHeartRateVariabilityMilliseconds: Double?
}

struct GoogleDailyRespiratoryRate: Decodable {
    let date: GoogleDate?
    let breathsPerMinute: Double?
}

struct GoogleDailyOxygenSaturation: Decodable {
    let date: GoogleDate?
    let averagePercentage: Double?
}

struct GoogleDailySleepTemperatureDerivations: Decodable {
    let date: GoogleDate?
    let nightlyTemperatureCelsius: Double?
}

struct GoogleWeight: Decodable {
    let weightGrams: Double?
}

struct GoogleActiveEnergyBurned: Decodable {
    let kcal: Double?
}

struct GoogleDistance: Decodable {
    let millimeters: String?
}

struct GoogleSteps: Decodable {
    let count: String?
}

struct GoogleVO2Max: Decodable {
    let vo2Max: Double?
}

struct GoogleExerciseInterval: Decodable {
    let startTime: String?
    let endTime: String?
}

struct GoogleExerciseMetricsSummary: Decodable {
    let caloriesKcal: Double?
    // Korrekt geschriebenes Feld laut aktuellem Discovery-Schema ("MetricsSummary.distanceMillimeters",
    // number/double) – ein älteres Google-Codelab-Beispiel zeigte fälschlich "distanceMillimiters" (Tippfehler)
    // als Ganzzahl; hier bewusst gegen das aktuelle, live geladene Schema statt das Codelab-Beispiel gebaut.
    let distanceMillimeters: Double?
    let steps: String?
    let averagePaceSecondsPerMeter: Double?
    let averageHeartRateBeatsPerMinute: String?
    let activeZoneMinutes: String?
}

struct GoogleExercise: Decodable {
    let interval: GoogleExerciseInterval?
    let exerciseType: String?
    let metricsSummary: GoogleExerciseMetricsSummary?
    let displayName: String?
}

/// `google.type.Date` (Kalenderdatum in der Zeitzone des Nutzers) – das `date`-Feld der daily-*-Datentypen.
struct GoogleDate: Decodable {
    let year: Int?
    let month: Int?
    let day: Int?

    func startOfDay(calendar: Calendar = .current) -> Date? {
        guard let year, let month, let day, year > 0, month > 0, day > 0 else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day)).map { calendar.startOfDay(for: $0) }
    }
}

/// Die täglichen Erholungs-Biomarker, die `GoogleHealthService.fetchDailyVitals` am Stück lädt.
enum DailyVital: CaseIterable, Hashable {
    case heartRateVariability, restingHeartRate, respiratoryRate, oxygenSaturation, skinTemperature

    var googleDataType: String {
        switch self {
        case .heartRateVariability: return "daily-heart-rate-variability"
        case .restingHeartRate: return "daily-resting-heart-rate"
        case .respiratoryRate: return "daily-respiratory-rate"
        case .oxygenSaturation: return "daily-oxygen-saturation"
        case .skinTemperature: return "daily-sleep-temperature-derivations"
        }
    }

    var googleFilterField: String { googleDataType.replacingOccurrences(of: "-", with: "_") }
}

/// Ergebnis von `GoogleHealthService.fetchDailyVitals`: pro erfolgreich geladener Metrik eine Zuordnung
/// Kalendertag (Tagesbeginn) → Tageswert. Fehlt eine Metrik ganz, ist ihr Abruf fehlgeschlagen.
struct GoogleDailyVitalsBatch {
    let firstDay: Date
    let lastDay: Date
    var values: [DailyVital: [Date: Double]]

    func covers(_ day: Date, calendar: Calendar = .current) -> Bool {
        let start = calendar.startOfDay(for: day)
        return start >= firstDay && start <= lastDay
    }
}

struct GoogleProfile: Decodable {
    let age: Int?
}

// `GoogleHealthError` ist in GoogleHealthAuthManager.swift definiert (dort auch für den Token-Austausch
// verwendet) – hier bewusst nicht erneut deklariert.
