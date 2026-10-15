import ImageIO
import UIKit

/// Teil 16 · Ein von AyriAI erkannter Posten (Foto oder Beschreibung). Werte gelten für `grams`.
struct AIFoodItem: Identifiable, Equatable {
    var id = UUID()
    /// "Lachsfilet, gegart".
    var name: String
    /// Kurzname für die Pille im Foto ("Lachs").
    var label: String
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var confidence: Double
    /// Mittelpunkt im Foto (0…1, links oben 0/0), falls bekannt.
    var x: Double?
    var y: Double?
    var isLiquid = false

    var isUncertain: Bool { confidence < 0.6 }
    var unit: String { isLiquid ? "ml" : "g" }

    /// Menge ändern – Nährwerte skalieren linear mit.
    mutating func setGrams(_ value: Double) {
        guard value > 0 else { return }
        let factor = grams > 0 ? value / grams : 1
        kcal *= factor
        protein *= factor
        carbs *= factor
        fat *= factor
        grams = value
    }

    /// Als Lebensmittel (je 100 g) für das Tagebuch, gekennzeichnet als Schätzung. Gleicher Name → gleiche
    /// ID, damit "Zuletzt" keine Doppel sammelt.
    var food: FoodItem {
        let factor = grams > 0 ? 100 / grams : 1
        return FoodItem(
            id: "ai:" + name.lowercased(), name: name, brand: nil, source: .ai,
            kcal: kcal * factor, protein: protein * factor, carbs: carbs * factor, fat: fat * factor,
            isLiquid: isLiquid, note: "Schätzung"
        )
    }
}

/// Ausgelesene Nährwerttabelle (je 100 g bzw. 100 ml).
struct NutritionLabelReading {
    var name: String?
    var brand: String?
    var kcal: Double?
    var protein: Double?
    var carbs: Double?
    var sugar: Double?
    var fat: Double?
    var satFat: Double?
    var fiber: Double?
    var salt: Double?
    var serving: Double?
    var package: Double?
    var isLiquid = false
}

/// Teil 16 · AyriAI für Ernährung: Foto-Erkennung, Beschreiben ("2 Eier, Toast mit Butter …") und das
/// Auslesen einer Nährwerttabelle. Läuft über die bestehende Gemini-Anbindung (`FitnessBriefingService`);
/// Fotos werden nur für die Anfrage verkleinert und nicht gespeichert.
enum NutritionAI {
    enum Failure: LocalizedError {
        case missingKey
        case offline
        case unreadable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .missingKey: return "Für AyriAI fehlt der API-Schlüssel (Einstellungen → Kalender & AyriAI)."
            case .offline: return "Keine Verbindung – AyriAI braucht Internet."
            case .unreadable: return "AyriAI konnte das nicht sicher erkennen. Versuch es mit einem schärferen Foto."
            case .failed(let message): return "AyriAI ist gerade nicht erreichbar (\(message))."
            }
        }
    }

    private static let itemSchema = """
    {"items":[{"name":"Lachsfilet, gegart","label":"Lachs","grams":140,"kcal":291,"protein":28,"carbs":0,"fat":19,"confidence":0.86,"liquid":false}]}
    """

    private static let rules = """
    Regeln:
    - name: deutscher Name mit Zubereitung ("Basmatireis, gekocht"); label: 1–2 Wörter ("Reis").
    - grams: geschätzte Menge in Gramm, bei Getränken in ml (dann liquid true).
    - kcal, protein, carbs, fat gelten für genau diese Menge (nicht je 100 g), realistisch nach deutschen Nährwerttabellen.
    - confidence 0–1: unter 0.6, wenn unsicher (Soßen, Dressings, versteckte Fette, verdeckte Zutaten).
    - Höchstens 10 Posten, jeden Bestandteil einzeln (z. B. Brot und Butter getrennt).
    - Nichts Essbares → {"items":[]}.
    Antworte nur mit JSON, ohne weiteren Text.
    """

    /// Foto einer Mahlzeit → Posten mit Position im Bild.
    static func recognize(image: UIImage) async throws -> [AIFoodItem] {
        guard let jpeg = jpeg(image) else { throw Failure.unreadable }
        let prompt = """
        Du bist AyriAI, ein Ernährungsassistent. Erkenne alle Lebensmittel und Getränke auf dem Foto und \
        schätze ihre Menge. Antworte im Format:
        \(itemSchema.replacingOccurrences(of: "\"liquid\":false", with: "\"liquid\":false,\"x\":0.35,\"y\":0.3"))
        x/y: Mittelpunkt des Postens im Bild (0–1, links oben = 0/0).
        \(rules)
        """
        let text = try await request(prompt, image: jpeg)
        return try parseItems(text)
    }

    /// Freitext ("2 Eier, Toast mit Butter und ein Cappuccino") → Posten.
    static func describe(_ description: String) async throws -> [AIFoodItem] {
        let prompt = """
        Du bist AyriAI, ein Ernährungsassistent. Zerlege diese Beschreibung einer Mahlzeit in einzelne Posten \
        mit üblichen Portionsgrößen, wenn keine Menge genannt ist:
        „\(description)“
        Antworte im Format:
        \(itemSchema)
        \(rules)
        """
        let text = try await request(prompt, image: nil)
        return try parseItems(text)
    }

    /// Foto einer Nährwerttabelle → Werte je 100 g.
    static func readLabel(image: UIImage) async throws -> NutritionLabelReading {
        guard let jpeg = jpeg(image, maxSide: 1600) else { throw Failure.unreadable }
        let prompt = """
        Lies die Nährwerttabelle (und, falls sichtbar, Produktname und Marke) auf dem Foto. Gib die Werte je \
        100 g bzw. 100 ml an. Ist nur kJ angegeben, rechne in kcal um (÷ 4,184). Fehlende Werte als null.
        Antworte nur mit JSON im Format:
        {"readable":true,"name":"Skyr Natur","brand":"Milbona","kcal":63,"protein":11,"carbs":4,"sugar":4,"fat":0.2,"satFat":0.1,"fiber":null,"salt":0.1,"serving":150,"package":500,"liquid":false}
        serving/package: Portions- und Packungsgröße in g bzw. ml, falls angegeben. Nicht lesbar → {"readable":false}.
        """
        let text = try await request(prompt, image: jpeg)
        guard let json = object(text), (json["readable"] as? Bool) != false,
              let kcal = number(json["kcal"]) else { throw Failure.unreadable }
        return NutritionLabelReading(
            name: (json["name"] as? String)?.trimmed.nilIfEmpty,
            brand: (json["brand"] as? String)?.trimmed.nilIfEmpty,
            kcal: kcal,
            protein: number(json["protein"]), carbs: number(json["carbs"]), sugar: number(json["sugar"]),
            fat: number(json["fat"]), satFat: number(json["satFat"]), fiber: number(json["fiber"]),
            salt: number(json["salt"]), serving: number(json["serving"]), package: number(json["package"]),
            isLiquid: json["liquid"] as? Bool ?? false
        )
    }

    // MARK: Anfrage

    private static func request(_ prompt: String, image: Data?) async throws -> String {
        let key = APIKeySettingsStore.currentKey
        guard APIKeySettingsStore.hasAnyKey else { throw Failure.missingKey }
        do {
            return try await FitnessBriefingService.generateJSON(
                prompt: prompt, apiKey: key, maxOutputTokens: 2000, thinkingBudget: 0,
                timeout: image == nil ? 25 : 45, retryOnTimeout: false, imageJPEG: image
            )
        } catch FitnessBriefingError.missingAPIKey {
            throw Failure.missingKey
        } catch FitnessBriefingError.network(let error) {
            if let urlError = error as? URLError,
               [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(urlError.code) {
                throw Failure.offline
            }
            throw Failure.failed(error.localizedDescription)
        } catch FitnessBriefingError.apiError(let message) {
            throw Failure.failed(message)
        } catch {
            throw Failure.failed(error.localizedDescription)
        }
    }

    // MARK: Auswerten

    private static func object(_ text: String) -> [String: Any]? {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.hasPrefix("```") {
            body = body.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        }
        if let start = body.firstIndex(of: "{"), let end = body.lastIndex(of: "}"), start < end {
            body = String(body[start...end])
        }
        guard let data = body.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? String { return Double(value.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    private static func parseItems(_ text: String) throws -> [AIFoodItem] {
        guard let json = object(text), let raw = json["items"] as? [[String: Any]] else { throw Failure.unreadable }
        return raw.compactMap { item in
            guard let name = (item["name"] as? String)?.trimmed, !name.isEmpty,
                  let kcal = number(item["kcal"]), kcal >= 0 else { return nil }
            let label = (item["label"] as? String)?.trimmed.nilIfEmpty ?? name.components(separatedBy: ",").first ?? name
            return AIFoodItem(
                name: name, label: label,
                grams: max(0, number(item["grams"]) ?? 0),
                kcal: kcal,
                protein: max(0, number(item["protein"]) ?? 0),
                carbs: max(0, number(item["carbs"]) ?? 0),
                fat: max(0, number(item["fat"]) ?? 0),
                confidence: min(1, max(0, number(item["confidence"]) ?? 0.7)),
                x: number(item["x"]).map { min(1, max(0, $0)) },
                y: number(item["y"]).map { min(1, max(0, $0)) },
                isLiquid: item["liquid"] as? Bool ?? false
            )
        }
    }

    /// Fotos gleich nach der Aufnahme auf höchstens 1600 px verkleinern: ein 12-MP-Foto belegt dekodiert
    /// sonst rund 48 MB, für Anzeige und Erkennung reicht weit weniger.
    static func downscaled(_ image: UIImage, maxSide: CGFloat = 1600) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxSide else { return image }
        let factor = maxSide / longest
        let target = CGSize(width: (pixelWidth * factor).rounded(), height: (pixelHeight * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Mediathek: direkt verkleinert dekodieren, ohne das ganze Foto in voller Größe zu laden.
    static func downscaledImage(data: Data, maxSide: CGFloat = 1600) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// Verkleinert (längste Seite `maxSide`) und als JPEG – spart Zeit und Datenvolumen.
    static func jpeg(_ image: UIImage, maxSide: CGFloat = 1024) -> Data? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.72)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
