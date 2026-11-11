import CoreLocation
import Foundation
import MapKit

/// Nachtgold · Wege für „Losgehen“ (E5): Fahrzeit von hier zum Ort eines Termins aus Apple Karten (`MKDirections`),
/// Verkehrsmittel aus den Routinen. Abgefragt beim Öffnen des Tabs und höchstens alle 60 Minuten je Termin,
/// zwischengespeichert (UserDefaults `hm.travel.cache`). Ohne Ort, Standort oder Netz gilt die feste Wegzeit.
@MainActor
final class TravelTimes: ObservableObject {
    static let shared = TravelTimes()

    private struct Entry: Codable {
        var minutes: Int
        var fetched: Date
        var mode: String
    }

    private static let cacheKey = "hm.travel.cache"

    /// Wegzeit in Minuten je Termin-ID.
    @Published private(set) var minutes: [String: Int] = [:]

    private var cache: [String: Entry] = [:]
    private var running: Set<String> = []

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.cacheKey),
           let decoded = try? JSONDecoder().decode([String: Entry].self, from: data) {
            let dayAgo = Date().addingTimeInterval(-24 * 3600)
            cache = decoded.filter { $0.value.fetched > dayAgo }
            minutes = cache.mapValues(\.minutes)
        }
    }

    /// Wege für die Termine außer Haus (ab jetzt) aktualisieren.
    func update(events: [PlannerEvent], mode: CommuteMode?, isAway: (PlannerEvent) -> Bool) async {
        let now = Date()
        let modeKey = mode?.rawValue ?? "car"
        let targets = events.filter { isAway($0) && $0.start > now && $0.start.timeIntervalSince(now) < 18 * 3600 }
        for event in targets {
            if let entry = cache[event.id], entry.mode == modeKey, now.timeIntervalSince(entry.fetched) < 3600 { continue }
            guard !running.contains(event.id) else { continue }
            running.insert(event.id)
            defer { running.remove(event.id) }
            guard let destination = await destination(for: event) else { continue }
            guard let value = await travelMinutes(to: destination, mode: mode, arrival: event.start) else { continue }
            cache[event.id] = Entry(minutes: value, fetched: Date(), mode: modeKey)
            minutes[event.id] = value
        }
        persist()
    }

    private func destination(for event: PlannerEvent) async -> MKMapItem? {
        if let latitude = event.latitude, let longitude = event.longitude {
            return MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        }
        guard let address = event.location, !address.isEmpty else { return nil }
        let placemarks = try? await CLGeocoder().geocodeAddressString(address)
        guard let placemark = placemarks?.first else { return nil }
        return MKMapItem(placemark: MKPlacemark(placemark: placemark))
    }

    private func travelMinutes(to destination: MKMapItem, mode: CommuteMode?, arrival: Date) async -> Int? {
        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = destination
        switch mode {
        case .walk, .bike: request.transportType = .walking
        case .transit: request.transportType = .transit
        case .car, nil: request.transportType = .automobile
        }
        request.arrivalDate = arrival
        guard let response = try? await MKDirections(request: request).calculateETA() else { return nil }
        var seconds = response.expectedTravelTime
        // Apple Karten kennt kein Rad für Fahrzeiten: grob ein Drittel der Gehzeit.
        if mode == .bike { seconds /= 3.2 }
        return max(1, Int((seconds / 60).rounded(.up)))
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(cache) {
            UserDefaults.standard.set(data, forKey: Self.cacheKey)
        }
    }
}
