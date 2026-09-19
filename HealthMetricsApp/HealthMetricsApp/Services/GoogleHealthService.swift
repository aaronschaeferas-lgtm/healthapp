import Foundation

/// Datenabruf über die Google Health API (`health.googleapis.com/v4`). Aktuell nur der verifizierte
/// `exercise`-Datentyp (siehe `GoogleHealthConfig` für Details zum noch offenen Rest) – bewusst generisch
/// gehalten (`fetchRawDataPoints`), damit weitere Datentypen (Herzfrequenz, Schlaf, Gewicht, VO2max)
/// ergänzt werden können, sobald deren genaue Datentyp-Namen und Scopes bestätigt sind.
@MainActor
final class GoogleHealthService {
    private let auth: GoogleHealthAuthManager

    init(auth: GoogleHealthAuthManager) {
        self.auth = auth
    }

    /// Rohe Datenpunkte für einen beliebigen Datentyp-Pfad (z.B. "exercise"), optional gefiltert
    /// (Filter-Syntax siehe Google-Doku, z.B. `exercise.interval.civil_start_time >= "2026-02-22T00:00:00"`).
    func fetchRawDataPoints(dataType: String, filter: String? = nil) async throws -> Data {
        let token = try await auth.validAccessToken()

        var components = URLComponents(string: "\(GoogleHealthConfig.apiBaseURL)/users/me/dataTypes/\(dataType)/dataPoints")!
        if let filter {
            components.queryItems = [URLQueryItem(name: "filter", value: filter)]
        }

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200 ..< 300).contains(httpResponse.statusCode) else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw GoogleHealthError.requestFailed(statusCode)
        }
        return data
    }

    /// Trainingseinheiten (inkl. eingebetteter Puls-/Kalorien-Zusammenfassung pro Einheit) seit einem
    /// gegebenen Zeitpunkt. `since` wird als "civil start time" (lokale Zeit ohne Zeitzonen-Suffix)
    /// übergeben, exakt wie im Google-Codelab-Beispiel.
    func fetchExercise(since: Date? = nil) async throws -> [GoogleExerciseDataPoint] {
        var filter: String?
        if let since {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            let civilTime = formatter.string(from: since).replacingOccurrences(of: "Z", with: "")
            filter = "exercise.interval.civil_start_time >= \"\(civilTime)\""
        }
        let data = try await fetchRawDataPoints(dataType: "exercise", filter: filter)
        let decoder = JSONDecoder()
        let response = try decoder.decode(GoogleExerciseDataPointsResponse.self, from: data)
        return response.dataPoints
    }
}

// MARK: - Response models (exercise)

struct GoogleExerciseDataPointsResponse: Decodable {
    let dataPoints: [GoogleExerciseDataPoint]
}

struct GoogleExerciseDataPoint: Decodable, Identifiable {
    let name: String
    let dataSource: GoogleDataSource
    let exercise: GoogleExercise

    var id: String { name }
}

struct GoogleDataSource: Decodable {
    let recordingMethod: String?
    let platform: String?
}

struct GoogleExercise: Decodable {
    let interval: GoogleExerciseInterval
    let exerciseType: String?
    let metricsSummary: GoogleExerciseMetricsSummary?
    let displayName: String?
    let activeDuration: String?
}

struct GoogleExerciseInterval: Decodable {
    let startTime: String
    let endTime: String
}

struct GoogleExerciseMetricsSummary: Decodable {
    let caloriesKcal: Double?
    let distanceMillimiters: Int?
    let steps: String?
    let averagePaceSecondsPerMeter: Double?
    let averageHeartRateBeatsPerMinute: String?
    let activeZoneMinutes: String?
}
