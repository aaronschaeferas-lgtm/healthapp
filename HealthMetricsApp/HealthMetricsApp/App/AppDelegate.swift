import UIKit

/// Registriert beim App-Start einen `HKObserverQuery` für Schlafdaten (siehe
/// `HealthKitManager.observeNewSleepData`) inkl. Background Delivery, damit der Nutzer per lokaler
/// Push-Benachrichtigung informiert wird, sobald neue Schlafdaten aus Health einsynchronisiert
/// wurden – auch wenn die App gerade im Hintergrund ist. Ein `UIApplicationDelegateAdaptor` ist dafür
/// nötig, da eine reine SwiftUI-`App` keinen zuverlässigen Launch-Hook für die frühe
/// HealthKit-Registrierung bietet.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        SleepDataNotificationService.requestAuthorization()

        guard HealthKitManager.shared.isHealthDataAvailable else { return true }
        HealthKitManager.shared.observeNewSleepData {
            // Der Observer-Callback läuft nicht garantiert auf dem Main Thread (UI-Benachrichtigung/
            // NotificationCenter-Post sollen das aber sein).
            DispatchQueue.main.async {
                SleepDataNotificationService.notifyNewSleepDataIfNeededToday()
                // Lädt die Health-Daten sofort neu, sobald HealthKit neue Werte meldet, statt auf ein
                // manuelles Pull-to-Refresh zu warten – das eigentliche Watch→iPhone-Sync-Tempo liegt
                // aber außerhalb der Kontrolle dieser App.
                NotificationCenter.default.post(name: .healthDataDidUpdateInBackground, object: nil)
            }
        }
        return true
    }
}
