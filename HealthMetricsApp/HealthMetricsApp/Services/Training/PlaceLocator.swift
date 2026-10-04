import CoreLocation
import Foundation
import MapKit

/// Teil 18 · Einmaliger Standort (Ort anlegen, Ankunft bei geöffneter App) und Ortssuche für "Meine Orte".
@MainActor
final class PlaceLocator: NSObject, CLLocationManagerDelegate {
    static let shared = PlaceLocator()

    private let manager = CLLocationManager()
    private var waiting: [CheckedContinuation<CLLocation?, Never>] = []
    private var authWaiting: [CheckedContinuation<Void, Never>] = []

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    var authorization: CLAuthorizationStatus { manager.authorizationStatus }
    var lastKnown: CLLocation? { manager.location }

    /// Aktueller Standort (fragt bei Bedarf "Beim Verwenden" an). `nil` ohne Erlaubnis oder nach 10 s.
    func current() async -> CLLocation? {
        if manager.authorizationStatus == .notDetermined {
            await withCheckedContinuation { continuation in
                authWaiting.append(continuation)
                manager.requestWhenInUseAuthorization()
            }
        }
        guard [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus) else { return nil }
        if let recent = manager.location, recent.timestamp.timeIntervalSinceNow > -60, recent.horizontalAccuracy < 100 {
            return recent
        }
        return await withCheckedContinuation { continuation in
            waiting.append(continuation)
            manager.requestLocation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                self?.finish(with: nil)
            }
        }
    }

    /// Bei geöffneter App und Standort nur "Beim Verwenden": Ankunft/Abfahrt an "Meine Orte" protokollieren
    /// (es wird hier nie gefragt).
    func checkPlaces() async {
        let store = TrainingDetectionStore.shared
        // Mit Standort "Immer" übernimmt die Ortsüberwachung (CLMonitor) – kein zusätzlicher GPS-Abruf.
        guard store.settings.enabled, store.settings.usePlaces, !store.places.isEmpty,
              manager.authorizationStatus == .authorizedWhenInUse,
              let location = await current() else { return }
        for place in store.places {
            if place.contains(location) {
                LiveTrainingDetection.shared.arrived(at: place)
            } else {
                store.recordDeparture(from: place.id)
            }
        }
    }

    /// Ortssuche ("Fitnessstudio Musterstraße").
    static func search(_ query: String, near location: CLLocation?) async -> [MKMapItem] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let location {
            request.region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 20_000, longitudinalMeters: 20_000)
        }
        let response = try? await MKLocalSearch(request: request).start()
        return Array((response?.mapItems ?? []).prefix(8))
    }

    private func finish(with location: CLLocation?) {
        let pending = waiting
        waiting = []
        pending.forEach { $0.resume(returning: location) }
    }

    // Der Manager wurde auf dem Main-Thread angelegt → Delegate-Aufrufe kommen auf dem Main-Thread.
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        MainActor.assumeIsolated { self.finish(with: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { self.finish(with: nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            guard status != .notDetermined else { return }
            let pending = self.authWaiting
            self.authWaiting = []
            pending.forEach { $0.resume() }
        }
    }
}
