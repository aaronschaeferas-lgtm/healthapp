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
            SleepDataNotificationService.notifyNewSleepData()
        }
        return true
    }
}
