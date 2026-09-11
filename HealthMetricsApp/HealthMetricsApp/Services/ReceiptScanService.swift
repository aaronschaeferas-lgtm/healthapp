import Foundation

enum ReceiptScanError: LocalizedError {
    case missingAPIKey
    case invalidImage
    case network(Error)
    case apiError(String)
    case unparseable

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Kein Anthropic-API-Schlüssel hinterlegt. Bitte über das Zahnrad-Symbol eintragen."
        case .invalidImage:
            return "Das Foto konnte nicht gelesen werden."
        case .network(let error):
            return "Netzwerkfehler: \(error.localizedDescription)"
        case .apiError(let message):
            return "Fehler von der KI-API: \(message)"
        case .unparseable:
            return "Die Antwort der KI konnte nicht als Artikelliste gelesen werden."
        }
    }
}

/// Liest einen Kassenzettel per Claude Vision aus (Anthropic Messages API, `POST /v1/messages` mit
/// einem Bild-Content-Block) und liefert die erkannten Positionen als `PurchaseItem`-Liste. Es gibt
/// kein offizielles Anthropic-Swift-SDK, daher ein direkter HTTP-Aufruf statt eines SDK-Clients.
enum ReceiptScanService {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let model = "claude-opus-5"
    private static let apiVersion = "2023-06-01"

    private struct ExtractedItem: Decodable {
        var name: String
        var price: Double
        var qty: Int
    }

    static func scanReceipt(imageData: Data, apiKey: String) async throws -> [PurchaseItem] {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw ReceiptScanError.missingAPIKey }

        let prompt = """
        Das Bild zeigt einen Kassenzettel von einem Einkauf. Lies alle gekauften Artikel-Positionen \
        aus (keine Pfand-, Rabatt- oder Summenzeilen). Antworte AUSSCHLIESSLICH mit einem JSON-Array, \
        ohne Erklärtext und ohne Markdown-Codeblock, in diesem Format:
        [{"name": "Produktname", "price": 1.99, "qty": 1}]

        - "name": Produktname wie auf dem Kassenzettel (ggf. leicht lesbar gekürzt/normalisiert).
        - "qty": Menge, falls nicht explizit angegeben 1.
        - "price": Preis PRO STÜCK in Euro als Dezimalzahl mit Punkt. Zeigt der Kassenzettel nur den \
        Gesamtpreis für die Menge, teile ihn durch "qty".
        """

        let requestBody: [String: Any] = [
            "model": model,
            "max_tokens": 2048,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        [
                            "type": "image",
                            "source": [
                                "type": "base64",
                                "media_type": "image/jpeg",
                                "data": imageData.base64EncodedString(),
                            ],
                        ],
                        ["type": "text", "text": prompt],
                    ],
                ]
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
            throw ReceiptScanError.network(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ReceiptScanError.network(URLError(.badServerResponse))
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])
                .flatMap { $0["error"] as? [String: Any] }
                .flatMap { $0["message"] as? String }
                ?? "HTTP \(httpResponse.statusCode)"
            throw ReceiptScanError.apiError(message)
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let content = json["content"] as? [[String: Any]]
        else {
            throw ReceiptScanError.unparseable
        }

        let text = content
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()

        guard
            let jsonArrayString = extractJSONArray(from: text),
            let arrayData = jsonArrayString.data(using: .utf8),
            let items = try? JSONDecoder().decode([ExtractedItem].self, from: arrayData)
        else {
            throw ReceiptScanError.unparseable
        }

        return items.map { PurchaseItem(name: $0.name, price: $0.price, qty: max(1, $0.qty)) }
    }

    /// Schneidet den ersten `[...]`-JSON-Array-Abschnitt aus der Modellantwort heraus, falls trotz
    /// Anweisung noch umgebender Text oder Markdown-Fences vorhanden sind.
    private static func extractJSONArray(from text: String) -> String? {
        guard let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]"), start < end else {
            return nil
        }
        return String(text[start...end])
    }
}
