import Foundation

/// Teil 16 · Open Food Facts (ODbL, kostenlos): Textsuche und Barcode für Markenprodukte. Ergebnisse
/// werden im Speicher zwischengespeichert; gewählte Produkte merkt sich der `NutritionStore` dauerhaft.
actor OpenFoodFactsService {
    static let shared = OpenFoodFactsService()

    enum LookupError: Error {
        case offline
        case notFound
        case failed
    }

    private var searchCache: [String: [FoodItem]] = [:]
    private var productCache: [String: FoodItem] = [:]

    private static let userAgent = "HealthMetrics/1.0 (iOS; Vela Health)"
    private static let fields = "code,product_name,product_name_de,brands,nutriments,serving_size,serving_quantity,product_quantity,quantity"

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.httpAdditionalHeaders = ["User-Agent": OpenFoodFactsService.userAgent]
        return URLSession(configuration: config)
    }()

    /// Textsuche (deutsche Produkte bevorzugt).
    func search(_ query: String) async throws -> [FoodItem] {
        let key = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard key.count >= 2 else { return [] }
        if let cached = searchCache[key] { return cached }
        var components = URLComponents(string: "https://de.openfoodfacts.org/cgi/search.pl")!
        components.queryItems = [
            URLQueryItem(name: "search_terms", value: key),
            URLQueryItem(name: "search_simple", value: "1"),
            URLQueryItem(name: "action", value: "process"),
            URLQueryItem(name: "json", value: "1"),
            URLQueryItem(name: "page_size", value: "25"),
            URLQueryItem(name: "sort_by", value: "unique_scans_n"),
            URLQueryItem(name: "fields", value: Self.fields),
        ]
        guard let url = components.url else { return [] }
        let data = try await fetch(url)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let products = json["products"] as? [[String: Any]] else { throw LookupError.failed }
        let items = products.compactMap(Self.item)
        searchCache[key] = items
        return items
    }

    /// Produkt per Barcode (EAN-13, EAN-8, UPC).
    func product(barcode: String) async throws -> FoodItem {
        if let cached = productCache[barcode] { return cached }
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json?fields=\(Self.fields)") else {
            throw LookupError.failed
        }
        let data = try await fetch(url)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["status"] as? Int) == 1, var product = json["product"] as? [String: Any] else {
            throw LookupError.notFound
        }
        if product["code"] == nil { product["code"] = barcode }
        guard let item = Self.item(product) else { throw LookupError.notFound }
        productCache[barcode] = item
        return item
    }

    private func fetch(_ url: URL) async throws -> Data {
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse else { throw LookupError.failed }
            if http.statusCode == 404 { throw LookupError.notFound }
            guard (200..<300).contains(http.statusCode) else { throw LookupError.failed }
            return data
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .timedOut].contains(error.code) {
            throw LookupError.offline
        }
    }

    // MARK: Umwandlung

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? String { return Double(value.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    static func item(_ product: [String: Any]) -> FoodItem? {
        guard let nutriments = product["nutriments"] as? [String: Any] else { return nil }
        let name = ((product["product_name_de"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (product["product_name"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let kcal = number(nutriments["energy-kcal_100g"]) ?? number(nutriments["energy_100g"]).map { $0 / 4.184 }
        guard let kcal, kcal >= 0 else { return nil }
        let code = (product["code"] as? String) ?? UUID().uuidString
        let brand = (product["brands"] as? String)?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespaces) }

        // Liquid, wenn die Packungsgröße in ml/l angegeben ist.
        let quantity = (product["quantity"] as? String)?.lowercased() ?? ""
        let isLiquid = quantity.contains("ml") || quantity.hasSuffix(" l") || quantity.hasSuffix("cl")
        var units: [FoodUnit] = []
        if let serving = number(product["serving_quantity"]), serving > 0 {
            units.append(FoodUnit(name: "Portion (\(NutritionFormat.amount(serving)) \(isLiquid ? "ml" : "g"))", grams: serving))
        }
        if let package = number(product["product_quantity"]), package > 0, package != units.first?.grams {
            units.append(FoodUnit(name: "Packung (\(NutritionFormat.amount(package)) \(isLiquid ? "ml" : "g"))", grams: package))
        }

        var micros: [FoodMicro] = []
        for (key, label, unit, reference) in [
            ("calcium_100g", "Calcium", "mg", 800.0), ("iron_100g", "Eisen", "mg", 14.0),
            ("magnesium_100g", "Magnesium", "mg", 375.0), ("potassium_100g", "Kalium", "mg", 2000.0),
            ("vitamin-c_100g", "Vitamin C", "mg", 80.0), ("vitamin-d_100g", "Vitamin D", "µg", 5.0),
        ] {
            // Open Food Facts liefert Mineralstoffe in Gramm.
            if let grams = number(nutriments[key]), grams > 0 {
                let amount = unit == "µg" ? grams * 1_000_000 : grams * 1000
                micros.append(FoodMicro(name: label, amount: amount, unit: unit, reference: reference))
            }
        }

        return FoodItem(
            id: "off:" + code, name: name, brand: brand, source: .off,
            kcal: kcal,
            protein: number(nutriments["proteins_100g"]) ?? 0,
            carbs: number(nutriments["carbohydrates_100g"]) ?? 0,
            fat: number(nutriments["fat_100g"]) ?? 0,
            fiber: number(nutriments["fiber_100g"]),
            sugar: number(nutriments["sugars_100g"]),
            satFat: number(nutriments["saturated-fat_100g"]),
            salt: number(nutriments["salt_100g"]),
            units: units, isLiquid: isLiquid, barcode: code,
            micros: micros.isEmpty ? nil : micros
        )
    }
}
