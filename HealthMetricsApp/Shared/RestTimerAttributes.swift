import ActivityKit
import Foundation

/// Attribute/Zustand der Pausentimer-Live-Aktivität (siehe `RestTimerActivityController` in der
/// Haupt-App und `RestTimerLiveActivity` in der Widget-Extension `HealthWidgets`). Muss identisch in
/// beiden Targets kompiliert werden (daher hier in `Shared/`, das von project.yml in beide Targets
/// eingebunden ist) – ActivityKit reicht den Zustand über den Prozess hinweg an die Extension weiter.
struct RestTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exerciseName: String
        var endDate: Date
    }

    /// Für dieselbe Einheit über die ganze Aktivität hinweg konstant (z.B. "Push Einheit").
    var categoryLabel: String
}
