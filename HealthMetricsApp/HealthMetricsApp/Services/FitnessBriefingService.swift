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
            return "Kein Gemini-API-Schlüssel hinterlegt. Bitte über das Zahnrad-Symbol eintragen (kostenlos über aistudio.google.com)."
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

/// Erstellt ein kurzes, persönliches "Fitness-Briefing" per Gemini (Google AI Studio, kostenlose
/// Generative-Language-API, reiner Text ohne Bild) aus den zuletzt berechneten Schlaf-/Erholungs-/
/// Belastungswerten. Kein offizielles Google-Swift-SDK eingebunden, daher ein direkter HTTP-Aufruf.
///
/// Passt sich der Tageszeit an: Abends interessiert eher der bisherige HEUTIGE Tag (Empfehlung für den
/// Feierabend/die kommende Nacht), morgens/tagsüber eher der letzte VOLLSTÄNDIGE Tag von gestern
/// (Empfehlung für den heutigen Tag) – siehe `reviewStrain`/`isEvening`, die der Aufrufer anhand der
/// Uhrzeit befüllt (`FitnessBriefingRow`).
enum FitnessBriefingService {
    // "gemini-flash-latest" ist ein von Google gepflegter Alias auf das jeweils aktuelle Flash-Modell –
    // so bleibt der Coach automatisch auf dem neuesten kostenlosen Modell, ohne dass hier eine konkrete
    // Versionsnummer veraltet.
    private static let endpoint = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent")!
    private static let maxAttempts = 4

    static func generateBriefing(
        sleep: SleepMetrics?,
        recovery: RecoveryMetrics?,
        reviewStrain: StrainMetrics?,
        isEvening: Bool,
        recentRecovery: [RecoveryMetrics],
        recentStrain: [StrainMetrics],
        apiKey: String,
        checkIn: String? = nil,
        nutrition: String? = nil
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw FitnessBriefingError.missingAPIKey }
        guard sleep != nil || recovery != nil || reviewStrain != nil else { throw FitnessBriefingError.noData }

        var summary = dataSummary(
            sleep: sleep, recovery: recovery, reviewStrain: reviewStrain, isEvening: isEvening,
            recentRecovery: recentRecovery, recentStrain: recentStrain
        )
        // Morgen-Check-in (subjektives Empfinden) – der Coach soll es aufgreifen, z.B. Muskelkater.
        if let checkIn, !checkIn.isEmpty {
            summary += "\n\nMorgen-Check-in des Nutzers (eigenes Empfinden – geh im Text konkret darauf ein, z.B. " +
                "Muskelkater → passende Trainingswahl, Gestern-Faktoren wie Alkohol oder spätes Essen → Schlaf, " +
                "Anspannung → Pausen): \(checkIn)"
        }
        // Teil 16: Ernährung (Vortag bzw. heute, montags die smarte Anpassung) – höchstens ein Satz im Text.
        if let nutrition, !nutrition.isEmpty {
            summary += "\n\nErnährung (nur kurz aufgreifen, wenn es passt; eine Ziel-Anpassung immer in einem Satz nennen): \(nutrition)"
        }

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
            "contents": [
                ["parts": [["text": prompt]]]
            ],
            "generationConfig": [
                // Großzügig: Manche Modell-Versionen zählen ihre (nicht abschaltbare) Denkphase mit – bei 600
                // brach der Text sonst mitten im Satz ab. Die Länge steuert der Prompt.
                "maxOutputTokens": 1500,
                // Ein kurzes Fließtext-Briefing braucht kein Reasoning – ohne diese Bremse hängt sich
                // Gemini teils lange in unsichtbaren "Denk"-Tokens auf, was nur Latenz kostet.
                "thinkingConfig": ["thinkingBudget": 0],
            ],
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Header statt "?key=..." in der URL, damit der Schlüssel nicht in Proxy-/Server-Zugriffslogs
        // landet, die typischerweise die Anfrage-URL, aber nicht den Body/Header mitloggen.
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let data = try await performRequestWithRetry(request)

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = json["candidates"] as? [[String: Any]],
            let firstCandidate = candidates.first,
            let content = firstCandidate["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]]
        else {
            throw FitnessBriefingError.empty
        }

        var text = parts
            .compactMap { $0["text"] as? String }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Trotzdem am Limit abgebrochen → beim letzten vollständigen Satz enden statt mitten im Wort.
        if (firstCandidate["finishReason"] as? String) == "MAX_TOKENS" {
            text = completeSentences(text)
        }
        guard !text.isEmpty else { throw FitnessBriefingError.empty }
        return text
    }

    /// Strukturierte Antwort (JSON) über dieselbe Gemini-Anbindung – genutzt von der Wochenplanung
    /// (Teil 10) und Frag AyriAI (Teil 12). Gibt den rohen JSON-Text zurück; Prüfung übernimmt der Aufrufer.
    /// - `thinkingBudget`: Denkzeit des Modells (0 = aus, deutlich schneller).
    /// - `timeout`: Wartezeit auf die Antwort. Bei einer Zeitüberschreitung wird nur mit
    ///   `retryOnTimeout` erneut versucht – sonst würde der Nutzer ein Vielfaches warten.
    /// - `imageJPEG`: optionales Foto (Teil 16: Foto-Erkennung, Nährwerttabelle).
    static func generateJSON(
        prompt: String, apiKey: String, maxOutputTokens: Int = 3000,
        thinkingBudget: Int = 512, timeout: TimeInterval = 20, retryOnTimeout: Bool = true,
        imageJPEG: Data? = nil
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw FitnessBriefingError.missingAPIKey }

        var parts: [[String: Any]] = []
        if let imageJPEG {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": imageJPEG.base64EncodedString()]])
        }
        parts.append(["text": prompt])
        let requestBody: [String: Any] = [
            "contents": [
                ["parts": parts]
            ],
            "generationConfig": [
                "maxOutputTokens": maxOutputTokens,
                "responseMimeType": "application/json",
                // Etwas Denkzeit hilft beim Einhalten der Regeln, bleibt aber knapp (Analyse-Schritt wartet).
                "thinkingConfig": ["thinkingBudget": thinkingBudget],
            ],
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let data = try await performRequestWithRetry(request, retryOnTimeout: retryOnTimeout)
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = json["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]]
        else {
            throw FitnessBriefingError.empty
        }
        let text = parts.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw FitnessBriefingError.empty }
        return text
    }

    /// Ruft die Gemini-API auf und wiederholt bei 503 ("Model overloaded", im Test tatsächlich
    /// aufgetreten) bzw. 429 (Rate-Limit) mit exponentiellem Backoff – gleiches Muster wie
    /// `GoogleHealthService.performRequestWithRetry`. Alle anderen Fehler werfen sofort.
    private static func performRequestWithRetry(_ request: URLRequest, retryOnTimeout: Bool = true) async throws -> Data {
        var lastError: Error = FitnessBriefingError.network(URLError(.badServerResponse))

        for attempt in 1...maxAttempts {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw FitnessBriefingError.network(URLError(.badServerResponse))
                }
                if (200..<300).contains(httpResponse.statusCode) {
                    return data
                }
                let message = extractErrorMessage(from: data) ?? "HTTP \(httpResponse.statusCode)"
                if (httpResponse.statusCode == 503 || httpResponse.statusCode == 429), attempt < maxAttempts {
                    lastError = FitnessBriefingError.apiError(message)
                    try await Task.sleep(nanoseconds: UInt64(pow(2.0, Double(attempt - 1))) * 1_000_000_000)
                    continue
                }
                throw FitnessBriefingError.apiError(message)
            } catch let error as FitnessBriefingError {
                throw error
            } catch {
                lastError = FitnessBriefingError.network(error)
                let timedOut = (error as? URLError)?.code == .timedOut
                if attempt == maxAttempts || (timedOut && !retryOnTimeout) { throw lastError }
                try await Task.sleep(nanoseconds: UInt64(pow(2.0, Double(attempt - 1))) * 1_000_000_000)
            }
        }
        throw lastError
    }

    // MARK: Streaming (Frag AyriAI)

    /// Schnelles, leichtes Modell für Frag AyriAI – kurze Antworten brauchen kein großes Modell.
    static let liteModel = "gemini-flash-lite-latest"
    private static let fallbackModel = "gemini-flash-latest"
    /// Das leichte Modell hat in dieser Sitzung schon abgelehnt → gleich das bisherige nehmen.
    @MainActor private static var liteRejected = false

    /// Strukturierte Antwort als Stream (Server-Sent Events): `onPartial` bekommt den bisher empfangenen
    /// Rohtext, sobald er eintrifft – so erscheinen die ersten Worte nach ein bis zwei Sekunden. Ohne
    /// Denkphase; bei "überlastet" (503/429) ein zweiter Versuch. Lehnt das leichte Modell die Anfrage ab
    /// (400 "invalid argument", z.B. weil es die Denkphasen-Einstellung nicht kennt) oder ist es nicht
    /// verfügbar (404), geht es mit dem bisherigen Modell weiter – und das leichte Modell wird für den
    /// Rest der Sitzung übersprungen.
    static func streamJSON(
        prompt: String, apiKey: String, model requested: String = liteModel, maxOutputTokens: Int = 2500,
        timeout: TimeInterval = 60, onPartial: @escaping @MainActor (String) -> Void
    ) async throws -> String {
        let rejected = await MainActor.run { liteRejected }
        let model = requested == liteModel && rejected ? fallbackModel : requested
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw FitnessBriefingError.missingAPIKey }
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):streamGenerateContent?alt=sse") else {
            throw FitnessBriefingError.empty
        }
        let requestBody: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "maxOutputTokens": maxOutputTokens,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingBudget": 0],
            ],
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let attempts = 2
        for attempt in 1...attempts {
            do {
                let (bytes, response) = try await URLSession.shared.bytes(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw FitnessBriefingError.network(URLError(.badServerResponse))
                }
                guard (200..<300).contains(http.statusCode) else {
                    var data = Data()
                    for try await byte in bytes { data.append(byte) }
                    let message = extractErrorMessage(from: data) ?? "HTTP \(http.statusCode)"
                    if http.statusCode == 400 || http.statusCode == 404, model != fallbackModel {
                        await MainActor.run { liteRejected = true }
                        return try await streamJSON(prompt: prompt, apiKey: apiKey, model: fallbackModel,
                                                    maxOutputTokens: maxOutputTokens, timeout: timeout, onPartial: onPartial)
                    }
                    if http.statusCode == 503 || http.statusCode == 429, attempt < attempts {
                        try await Task.sleep(nanoseconds: 1_000_000_000)
                        continue
                    }
                    throw FitnessBriefingError.apiError(message)
                }

                var text = ""
                for try await line in bytes.lines {
                    guard line.hasPrefix("data:") else { continue }
                    let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    guard let data = payload.data(using: .utf8),
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let candidate = (json["candidates"] as? [[String: Any]])?.first,
                          let content = candidate["content"] as? [String: Any],
                          let parts = content["parts"] as? [[String: Any]] else { continue }
                    let chunk = parts.compactMap { $0["text"] as? String }.joined()
                    guard !chunk.isEmpty else { continue }
                    text += chunk
                    await onPartial(text)
                }
                let result = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !result.isEmpty else { throw FitnessBriefingError.empty }
                return result
            } catch let error as FitnessBriefingError {
                throw error
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                let timedOut = (error as? URLError)?.code == .timedOut
                if attempt == attempts || timedOut { throw FitnessBriefingError.network(error) }
                try await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        throw FitnessBriefingError.empty
    }

    /// Schneidet einen abgebrochenen Text nach dem letzten vollständigen Satz ab (sofern dabei nicht mehr als
    /// die Hälfte verloren geht).
    static func completeSentences(_ text: String) -> String {
        guard let end = text.lastIndex(where: { ".!?".contains($0) }) else { return text }
        let trimmed = String(text[...end])
        return trimmed.count >= text.count / 2 ? trimmed : text
    }

    private static func extractErrorMessage(from data: Data) -> String? {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let error = json["error"] as? [String: Any],
            let message = error["message"] as? String
        else { return nil }
        return message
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

extension FitnessBriefingService {
    /// Teil 16: Kalorien/Protein gegen Ziel (abends heute, sonst gestern), montags die smarte Anpassung.
    @MainActor
    static func nutritionSummary(evening: Bool, now: Date = Date()) -> String? {
        let store = NutritionStore.shared
        let goals = NutritionGoals.shared
        let todayKey = NutritionStore.dayKey(for: now)
        var dayKey = todayKey
        if !evening, let today = CheckInDay.date(todayKey),
           let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) {
            dayKey = CheckInDay.key(yesterday)
        }
        var parts: [String] = []
        let totals = store.totals(on: dayKey)
        if totals.kcal > 0 {
            let targets = goals.targets(on: dayKey)
            parts.append("\(evening ? "Heute bisher" : "Gestern") \(Int(totals.kcal)) von \(Int(targets.kcal)) kcal, Protein \(Int(totals.protein)) von \(Int(targets.protein)) g.")
        }
        let isMonday = Calendar.current.component(.weekday, from: now) == 2
        if isMonday, goals.settings.smartAdjust, let note = goals.settings.adjustmentNote {
            parts.append("Smarte Anpassung dieser Woche: " + note.replacingOccurrences(of: "**", with: ""))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// Ab 17 Uhr gilt ein Abruf als "abends" – dann ist der heutige Tag die Basis, davor der gestrige.
    static func isEveningRequest(_ date: Date = Date()) -> Bool {
        Calendar.current.component(.hour, from: date) >= 17
    }

    /// Dieselbe Anfrage wie "Neu erstellen" im Fitness-Briefing der Startseite – genutzt vom Briefing selbst
    /// und von AyriAI in der Morgen-Tour (kein eigener Endpunkt).
    static func generateForNow(
        sleep: SleepMetrics?,
        recovery: RecoveryMetrics?,
        todayStrain: StrainMetrics?,
        yesterdayStrain: StrainMetrics?,
        recentRecovery: [RecoveryMetrics],
        recentStrain: [StrainMetrics],
        checkIn: CheckInEntry?,
        apiKey: String
    ) async throws -> String {
        let evening = isEveningRequest()
        return try await generateBriefing(
            sleep: sleep,
            recovery: recovery,
            reviewStrain: evening ? todayStrain : (yesterdayStrain ?? todayStrain),
            isEvening: evening,
            recentRecovery: recentRecovery,
            recentStrain: recentStrain,
            apiKey: apiKey,
            // Teil 17: Klartext plus das Feld `checkin` (Skalen 1–5, Anspannung 1–4).
            checkIn: checkIn.flatMap { entry in
                entry.hasAnswers ? CheckInText.promptSummary(for: entry) + "\ncheckin: " + CheckInText.apiJSON(for: entry) : nil
            },
            nutrition: await nutritionSummary(evening: evening)
        )
    }
}
