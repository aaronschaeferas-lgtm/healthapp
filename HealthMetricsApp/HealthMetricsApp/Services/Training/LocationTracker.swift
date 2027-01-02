import CoreLocation
import Foundation

/// GPS für Cardio draußen (Teil 14): läuft schon im Setup und Countdown warm, zeichnet auch im Hintergrund
/// bzw. bei gesperrtem Bildschirm weiter (Hintergrundmodus "location", Berechtigung "Beim Verwenden").
/// Liefert jede Position an `onLocation` (für Distanz, Route, Auto-Pause) und den GPS-Status für die Pillen.
@MainActor
final class LocationTracker: NSObject, ObservableObject {
    enum Status: Equatable {
        case off, waiting, ready, weak, denied
    }

    @Published private(set) var status: Status = .off
    /// Horizontale Genauigkeit der letzten Position in Metern.
    @Published private(set) var accuracy: Double?
    @Published private(set) var lastLocation: CLLocation?

    var onLocation: ((CLLocation) -> Void)?

    private let manager = CLLocationManager()
    private var running = false
    private var background = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
    }

    /// Positionen holen (fragt beim ersten Mal nach der Berechtigung).
    func start() {
        guard !running else { return }
        running = true
        switch manager.authorizationStatus {
        case .notDetermined:
            status = .waiting
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            status = .denied
        default:
            status = accuracy == nil ? .waiting : status
            manager.startUpdatingLocation()
        }
    }

    /// Für die laufende Aufzeichnung: auch im Hintergrund weiter.
    func setRecording(_ recording: Bool) {
        background = recording
        // Ohne Hintergrundmodus "location" in der Info.plist würde das Setzen abstürzen.
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
        guard modes.contains("location") else { return }
        manager.allowsBackgroundLocationUpdates = recording
        manager.showsBackgroundLocationIndicator = recording
    }

    func stop() {
        guard running else { return }
        running = false
        setRecording(false)
        manager.stopUpdatingLocation()
        status = .off
        accuracy = nil
    }

    /// "GPS · ±4 m", "Warte auf GPS …".
    var label: String {
        switch status {
        case .off: return "GPS aus"
        case .waiting: return "Warte auf GPS …"
        case .ready: return accuracy.map { "GPS · ±\(Int($0.rounded())) m" } ?? "GPS bereit"
        case .weak: return "GPS schwach"
        case .denied: return "Kein Standortzugriff"
        }
    }

    private func handle(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0 else { return }
        accuracy = location.horizontalAccuracy
        lastLocation = location
        status = location.horizontalAccuracy <= 20 ? .ready : .weak
        onLocation?(location)
    }

    private func authorizationChanged(_ authorization: CLAuthorizationStatus) {
        guard running else { return }
        switch authorization {
        case .authorizedWhenInUse, .authorizedAlways:
            if status == .denied || status == .waiting { status = .waiting }
            manager.startUpdatingLocation()
            if background { setRecording(true) }
        case .denied, .restricted:
            status = .denied
        default:
            break
        }
    }
}

// Der Manager wurde auf dem Main-Thread erzeugt und liefert daher auch dort.
extension LocationTracker: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            for location in locations { self.handle(location) }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let authorization = manager.authorizationStatus
        MainActor.assumeIsolated { self.authorizationChanged(authorization) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
