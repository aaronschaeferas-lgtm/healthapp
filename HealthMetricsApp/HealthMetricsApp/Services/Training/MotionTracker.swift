import CoreMotion
import Foundation

/// Schrittzähler und Höhenmesser während Cardio (Teil 14): Schritte, Kadenz und – auf dem Laufband bzw.
/// bei schwachem GPS – die Distanz als Schätzung; Höhenmeter über den Barometer.
@MainActor
final class MotionTracker {
    /// Schritte, Distanz (m) und Kadenz (Schritte/min) seit `start`.
    var onPedometer: ((_ steps: Int, _ meters: Double?, _ cadence: Int?) -> Void)?
    /// Aufsummierte Höhenmeter (nur bergauf) seit `start`.
    var onElevation: ((_ gain: Double, _ relative: Double) -> Void)?

    private let pedometer = CMPedometer()
    private let altimeter = CMAltimeter()
    private var running = false
    private var anchor: Double?
    private var gain: Double = 0

    /// Ohne Beschreibung in der Info.plist würde iOS beim Zugriff abstürzen.
    private var isAllowed: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NSMotionUsageDescription") != nil
    }

    func start(from date: Date, elevationGain: Double = 0) {
        guard !running, isAllowed else { return }
        running = true
        gain = elevationGain
        anchor = nil
        if CMPedometer.isStepCountingAvailable() {
            pedometer.startUpdates(from: date) { [weak self] data, _ in
                guard let data else { return }
                let steps = data.numberOfSteps.intValue
                let meters = data.distance?.doubleValue
                let cadence = data.currentCadence.map { Int(($0.doubleValue * 60).rounded()) }
                Task { @MainActor in self?.onPedometer?(steps, meters, cadence) }
            }
        }
        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
                guard let data else { return }
                let relative = data.relativeAltitude.doubleValue
                MainActor.assumeIsolated { self?.altitude(relative) }
            }
        }
    }

    /// Distanz (m) aus dem Schrittzähler für einen vergangenen Zeitraum (bis 7 Tage zurück).
    static func distance(from start: Date, to end: Date) async -> Double? {
        guard CMPedometer.isDistanceAvailable(),
              Bundle.main.object(forInfoDictionaryKey: "NSMotionUsageDescription") != nil else { return nil }
        let pedometer = CMPedometer()
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                // Hält den Schrittzähler bis zur Antwort am Leben.
                withExtendedLifetime(pedometer) {}
                continuation.resume(returning: data?.distance?.doubleValue)
            }
        }
    }

    func stop() {
        guard running else { return }
        running = false
        pedometer.stopUpdates()
        altimeter.stopRelativeAltitudeUpdates()
    }

    /// Bergauf zählt erst ab 1 m über dem letzten Tiefpunkt (Barometer-Rauschen), bergab setzt den Anker nach.
    private func altitude(_ relative: Double) {
        guard let current = anchor else {
            anchor = relative
            return
        }
        if relative - current >= 1 {
            gain += relative - current
            anchor = relative
        } else if relative < current {
            anchor = relative
        }
        onElevation?(gain, relative)
    }
}
