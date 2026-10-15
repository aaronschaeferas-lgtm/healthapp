import Foundation

/// Claude (Anthropic) als Ersatz für Gemini: Liefert Gemini keine Antwort, wiederholt `FitnessBriefingService`
/// dieselbe Anfrage hier (ohne Gemini-Schlüssel läuft alles direkt hierüber). Direkter HTTP-Aufruf der
/// Messages-API – für Swift gibt es kein offizielles Anthropic-SDK.
///
/// - Modell `claude-opus-5-5`; es denkt immer selbst mit, die Tiefe steuert `effort` (kurze Texte und JSON:
///   `low`, Pläne mit Denkzeit: `medium`).
/// - `fallbacks: "default"`: Lehnen die Sicherheitsfilter eine Anfrage ab, beantwortet sie die API selbst mit
///   einem anderen Claude-Modell (eine Anfrage, keine eigene Logik nötig).
/// - JSON: Die Anweisung steht im System-Prompt; Codeblock-Zäune entfernt `cleanJSON` sicherheitshalber.
enum ClaudeService {
    static let model = "claude-opus-5-5"
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    /// Großzügige Obergrenze (inklusive Denkphase) – bezahlt wird nur, was tatsächlich geschrieben wird.
    private static let maxTokens = 16_000
    private static let jsonSystem = "Antworte ausschließlich mit einem gültigen JSON-Objekt – ohne Markdown, ohne Codeblock, ohne Text davor oder danach."

    enum Effort: String {
        case low, medium
    }

    struct Reply {
        let text: String
        /// Am Längenlimit abgebrochen.
        let truncated: Bool
    }

    // MARK: Anfrage

    /// Ganze Antwort auf einmal (Briefing, JSON, optional mit Foto).
    static func complete(
        prompt: String, apiKey: String, json: Bool, effort: Effort, timeout: TimeInterval, imageJPEG: Data? = nil
    ) async throws -> Reply {
        let request = try makeRequest(prompt: prompt, apiKey: apiKey, json: json, effort: effort, stream: false,
                                      timeout: timeout, imageJPEG: imageJPEG)
        let attempts = 2
        for attempt in 1...attempts {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw FitnessBriefingError.network(URLError(.badServerResponse))
                }
                guard (200..<300).contains(http.statusCode) else {
                    if isRetryable(http.statusCode), attempt < attempts {
                        try await Task.sleep(nanoseconds: 1_500_000_000)
                        continue
                    }
                    throw FitnessBriefingError.apiError(errorMessage(from: data) ?? "HTTP \(http.statusCode)")
                }
                return try parse(data, json: json)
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

    /// Antwort als Stream (Frag AyriAI): `onPartial` bekommt den bisher empfangenen Text.
    static func stream(
        prompt: String, apiKey: String, json: Bool, effort: Effort, timeout: TimeInterval,
        onPartial: @escaping @MainActor (String) -> Void
    ) async throws -> String {
        let request = try makeRequest(prompt: prompt, apiKey: apiKey, json: json, effort: effort, stream: true,
                                      timeout: timeout, imageJPEG: nil)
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
                    if isRetryable(http.statusCode), attempt < attempts {
                        try await Task.sleep(nanoseconds: 1_500_000_000)
                        continue
                    }
                    throw FitnessBriefingError.apiError(errorMessage(from: data) ?? "HTTP \(http.statusCode)")
                }

                var text = ""
                var stopReason: String?
                for try await line in bytes.lines {
                    guard line.hasPrefix("data:") else { continue }
                    let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    guard let data = payload.data(using: .utf8),
                          let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                    switch event["type"] as? String {
                    case "content_block_start":
                        // Ein anderes Claude-Modell übernimmt (Server-Fallback) – Angefangenes verwerfen.
                        if (event["content_block"] as? [String: Any])?["type"] as? String == "fallback" {
                            text = ""
                        }
                    case "content_block_delta":
                        guard let delta = event["delta"] as? [String: Any],
                              delta["type"] as? String == "text_delta",
                              let chunk = delta["text"] as? String, !chunk.isEmpty else { continue }
                        text += chunk
                        let partial = json ? cleanJSONStart(text) : text
                        if !partial.isEmpty { await onPartial(partial) }
                    case "message_delta":
                        if let reason = (event["delta"] as? [String: Any])?["stop_reason"] as? String {
                            stopReason = reason
                        }
                    case "error":
                        let message = (event["error"] as? [String: Any])?["message"] as? String
                        throw FitnessBriefingError.apiError(message ?? "Claude hat den Stream abgebrochen.")
                    default:
                        break
                    }
                }
                if stopReason == "refusal" {
                    throw FitnessBriefingError.apiError("Claude hat die Anfrage abgelehnt.")
                }
                let result = json ? cleanJSON(text) : text.trimmingCharacters(in: .whitespacesAndNewlines)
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

    // MARK: Aufbau & Auswertung

    private static func makeRequest(
        prompt: String, apiKey: String, json: Bool, effort: Effort, stream: Bool, timeout: TimeInterval, imageJPEG: Data?
    ) throws -> URLRequest {
        var content: [[String: Any]] = []
        if let imageJPEG {
            content.append([
                "type": "image",
                "source": ["type": "base64", "media_type": "image/jpeg", "data": imageJPEG.base64EncodedString()],
            ])
        }
        content.append(["type": "text", "text": prompt])
        var body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "messages": [["role": "user", "content": content]],
            "output_config": ["effort": effort.rawValue],
            "fallbacks": "default",
        ]
        if json { body["system"] = jsonSystem }
        if stream { body["stream"] = true }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        // Schlüssel ohne festen Workspace brauchen die Workspace-ID (Einstellungen → Claude-Schlüssel).
        let workspace = APIKeySettingsStore.currentClaudeWorkspace.trimmingCharacters(in: .whitespacesAndNewlines)
        if !workspace.isEmpty {
            request.setValue(workspace, forHTTPHeaderField: "anthropic-workspace-id")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    /// Text-Blöcke der Antwort (Denk-Blöcke übersprungen; nach einem Modellwechsel zählt nur der neue Teil).
    private static func parse(_ data: Data, json: Bool) throws -> Reply {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw FitnessBriefingError.empty
        }
        let stopReason = object["stop_reason"] as? String
        if stopReason == "refusal" {
            throw FitnessBriefingError.apiError("Claude hat die Anfrage abgelehnt.")
        }
        var text = ""
        for block in object["content"] as? [[String: Any]] ?? [] {
            switch block["type"] as? String {
            case "text":
                text += block["text"] as? String ?? ""
            case "fallback":
                text = ""
            default:
                break
            }
        }
        let result = json ? cleanJSON(text) : text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { throw FitnessBriefingError.empty }
        return Reply(text: result, truncated: stopReason == "max_tokens")
    }

    /// 429 (Rate-Limit), 529 (überlastet) und Serverfehler – einmal kurz warten und erneut versuchen.
    private static func isRetryable(_ status: Int) -> Bool {
        status == 429 || status == 529 || (500..<600).contains(status)
    }

    private static func errorMessage(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = object["error"] as? [String: Any],
              let message = error["message"] as? String else { return nil }
        if message.contains("anthropic-workspace-id") {
            return "Der Claude-Schlüssel gehört zu keinem Workspace. In den Einstellungen beim Claude-Schlüssel die Workspace-ID (wrkspc_…) ergänzen oder in der Console einen Schlüssel für einen Workspace anlegen."
        }
        return message
    }

    /// JSON ohne Codeblock-Zäune und ohne Text davor/danach.
    static func cleanJSON(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = text.firstIndex(of: "\n").map { String(text[text.index(after: $0)...]) } ?? ""
        }
        if text.hasSuffix("```") {
            text = String(text.dropLast(3))
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix("{"), !text.hasPrefix("["),
           let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end {
            text = String(text[start...end])
        }
        return text
    }

    /// Anfang eines gestreamten JSON ohne öffnenden Codeblock-Zaun (für Zwischenstände).
    private static func cleanJSONStart(_ raw: String) -> String {
        let text = raw.drop(while: { $0.isWhitespace })
        guard text.hasPrefix("```") else { return String(text) }
        guard let newline = text.firstIndex(of: "\n") else { return "" }
        return String(text[text.index(after: newline)...])
    }
}
