import Foundation

enum FitnessBriefingError: LocalizedError {
    case missingAPIKey
    case noData
    case network(Error)
    case apiError(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Kein Anthropic-API-Schlüssel hinterlegt. Bitte über das Zahnrad-Symbol eintragen."
        case .noData:
            return "Noch nicht genug Gesundheitsdaten für ein Briefing."
        case .network(let error):
            return "Netzwerkfehler: \(error.localizedDescription)"
        case .apiError(let message):
            return "Fehler von der KI-API: \(message)"
        case .empty:
            return "Die KI hat keinen Text zurückgegeben."
        }
    }
}

/// Erstellt ein kurzes, persönliches "Fitness-Briefing" per Claude (Anthropic Messages API, reiner Text
/// ohne Bild) aus den zuletzt berechneten Schlaf-/Erholungs-/Belastungswerten – dieselbe API wie beim
/// Kassenzettel-Scan (`ReceiptScanService`), nur ohne Bild-Content-Block. Kein offizielles
/// Anthropic-Swift-SDK vorhanden, daher ein direkter HTTP-Aufruf.
///
/// Passt sich der Tageszeit an: Abends interessiert eher der bisherige HEUTIGE Tag (Empfehlung für den
/// Feierabend/die kommende Nacht), morgens/tagsüber eher der letzte VOLLSTÄNDIGE Tag von gestern
/// (Empfehlung für den heutigen Tag) – siehe `reviewStrain`/`isEvening`, die der Aufrufer anhand der
/// Uhrzeit befüllt (`FitnessBriefingCard`).
enum FitnessBriefingService {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let model = "claude-opus-5"
    private static let apiVersion = "2023-06-01"

    static func generateBriefing(
        sleep: SleepMetrics?,
        recovery: RecoveryMetrics?,
        reviewStrain: StrainMetrics?,
        isEvening: Bool,
        recentRecovery: [RecoveryMetrics],
        recentStrain: [StrainMetrics],
        apiKey: String
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw FitnessBriefingError.missingAPIKey }
        guard sleep != nil || recovery != nil || reviewStrain != nil else { throw FitnessBriefingError.noData }

        let summary = dataSummary(
            sleep: sleep, recovery: recovery, reviewStrain: reviewStrain, isEvening: isEvening,
            recentRecovery: recentRecovery, recentStrain: recentStrain
        )

        let prompt: String
        if isEvening {
            prompt = """
            Du bist ein persönlicher Fitness- und Erholungs-Coach. Es ist Abend. Hier sind die aktuellen \
            Gesundheitsdaten des Nutzers (aus Apple Health berechnet, WHOOP-ähnliches Modell):

            \(summary)

            Schreibe ein kurzes, persönliches Abend-Briefing auf Deutsch (maximal ca. 120 Wörter, KEIN \
            Markdown, keine Überschriften oder Aufzählungszeichen, nur Fließtext in 2-3 kurzen Absätzen):
            1. Ein knapper Rückblick auf den HEUTIGEN Tag bisher (Belastung/Aktivität) und die letzte Nacht.
            2. Eine konkrete Empfehlung für den restlichen Abend und die kommende Nacht (z.B. noch \
            Sport, Regeneration, Schlafenszeit), damit die Erholung für morgen passt.
            Sprich den Nutzer direkt an ("Du"), freundlich und motivierend, aber ehrlich – falls die Werte \
            schlecht sind, sag das auch klar.
            """
        } else {
            prompt = """
            Du bist ein persönlicher Fitness- und Erholungs-Coach. Es ist Morgen/Tagsüber. Hier sind die \
            aktuellen Gesundheitsdaten des Nutzers (aus Apple Health berechnet, WHOOP-ähnliches Modell):

            \(summary)

            Schreibe ein kurzes, persönliches Morgen-Briefing auf Deutsch (maximal ca. 120 Wörter, KEIN \
            Markdown, keine Überschriften oder Aufzählungszeichen, nur Fließtext in 2-3 kurzen Absätzen):
            1. Ein knapper Rückblick auf den GESTRIGEN Tag (Belastung/Aktivität) und die letzte Nacht (Schlaf, Erholung).
            2. Eine konkrete, umsetzbare Empfehlung für HEUTE (z.B. Trainingsintensität, Regeneration, Schlaf).
            Sprich den Nutzer direkt an ("Du"), freundlich und motivierend, aber ehrlich – falls die Werte \
            schlecht sind, sag das auch klar.
            """
        }

        let requestBody: [String: Any] = [
            "model": model,
            "max_tokens": 600,
            "messages": [
                ["role": "user", "content": prompt]
            ],
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw FitnessBriefingError.network(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FitnessBriefingError.network(URLError(.badServerResponse))
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])
                .flatMap { $0["error"] as? [String: Any] }
                .flatMap { $0["message"] as? String }
                ?? "HTTP \(httpResponse.statusCode)"
            throw FitnessBriefingError.apiError(message)
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let content = json["content"] as? [[String: Any]]
        else {
            throw FitnessBriefingError.empty
        }

        let text = content
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else { throw FitnessBriefingError.empty }
        return text
    }

    private static func dataSummary(
        sleep: SleepMetrics?,
        recovery: RecoveryMetrics?,
        reviewStrain: StrainMetrics?,
        isEvening: Bool,
        recentRecovery: [RecoveryMetrics],
        recentStrain: [StrainMetrics]
    ) -> String {
        var lines: [String] = []

        if let sleep {
            let totalMinutes = Int(sleep.timeAsleep / 60)
            lines.append("Letzte Nacht: \(totalMinutes / 60)h \(totalMinutes % 60)min Schlaf, Sleep-Performance-Score \(Int(sleep.sleepPerformanceScore.rounded()))/100.")
        }
        if let recovery {
            lines.append("Erholung heute: \(Int(recovery.recoveryScore.rounded()))/100 (Zone: \(recovery.recoveryZone.rawValue)).")
            if let rhr = recovery.restingHeartRate {
                lines.append("Ruheherzfrequenz: \(Int(rhr.rounded())) bpm.")
            }
        }
        if let reviewStrain {
            let label = isEvening ? "Bisherige Belastung heute" : "Belastung des letzten vollständigen Tages (gestern)"
            lines.append("\(label): \(String(format: "%.1f", reviewStrain.strainScore))/21.")
            if !reviewStrain.workouts.isEmpty {
                lines.append("Workouts: \(reviewStrain.workouts.map(\.activityName).joined(separator: ", ")).")
            }
        }
        if !recentRecovery.isEmpty {
            let avg = recentRecovery.map(\.recoveryScore).reduce(0, +) / Double(recentRecovery.count)
            lines.append("Durchschnittliche Erholung letzte 7 Tage: \(Int(avg.rounded()))/100.")
        }
        if !recentStrain.isEmpty {
            let avg = recentStrain.map(\.strainScore).reduce(0, +) / Double(recentStrain.count)
            lines.append("Durchschnittliche Belastung letzte 7 Tage: \(String(format: "%.1f", avg))/21.")
        }

        return lines.isEmpty ? "Keine ausreichenden Daten vorhanden." : lines.joined(separator: "\n")
    }
}
