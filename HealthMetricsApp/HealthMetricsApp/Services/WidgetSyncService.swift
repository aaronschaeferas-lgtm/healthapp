import Foundation
import WidgetKit

/// Baut aus den aktuellen Tageswerten (`HealthKitDataStore`) einen `WidgetSnapshot`, speichert ihn in
/// der App-Group und stößt einen Neuaufbau der Home-Screen-Widgets an. Wird nach jedem erfolgreichen
/// Datenabgleich aufgerufen (siehe `DashboardViewModel`).
@MainActor
enum WidgetSyncService {
    static func sync(dataStore: HealthKitDataStore) {
        guard let sleep = dataStore.today else { return }
        let recovery = dataStore.todayRecovery
        let strain = dataStore.todayStrain

        let totalMinutes = Int(sleep.timeAsleep / 60)
        let zone = recovery?.recoveryZone

        let snapshot = WidgetSnapshot(
            sleepScore: Int(sleep.sleepPerformanceScore.rounded()),
            recoveryScore: Int((recovery?.recoveryScore ?? 0).rounded()),
            recoveryZoneLabel: zoneLabel(zone),
            strainScore: strain?.strainScore ?? 0,
            statusText: statusText(for: zone),
            sleepHours: totalMinutes / 60,
            sleepMinutes: totalMinutes % 60,
            bedTime: sleep.bedTime,
            wakeTime: sleep.wakeTime,
            awakePercent: fraction(sleep.awakeDuration, of: sleep.timeInBed),
            lightPercent: fraction(sleep.coreDuration, of: sleep.timeInBed),
            deepPercent: fraction(sleep.deepDuration, of: sleep.timeInBed),
            remPercent: fraction(sleep.remDuration, of: sleep.timeInBed),
            sleepPerformancePercent: Int(sleep.sleepPerformanceScore.rounded()),
            deepSleepPercent: Int((sleep.deepPercentage * 100).rounded())
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func fraction(_ value: TimeInterval, of total: TimeInterval) -> Double {
        total > 0 ? Statistics.clamp(value / total, 0, 1) : 0
    }

    private static func zoneLabel(_ zone: RecoveryMetrics.RecoveryZone?) -> String {
        switch zone {
        case .green: return "gut"
        case .yellow: return "mittel"
        case .red: return "niedrig"
        case nil: return "–"
        }
    }

    private static func statusText(for zone: RecoveryMetrics.RecoveryZone?) -> String {
        switch zone {
        case .green: return "Bereit für Training"
        case .yellow: return "Locker angehen heute"
        case .red: return "Erholung hat Vorrang"
        case nil: return "Noch keine Daten"
        }
    }
}
