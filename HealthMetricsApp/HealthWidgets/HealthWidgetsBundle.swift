import WidgetKit
import SwiftUI

@main
struct HealthWidgetsBundle: WidgetBundle {
    var body: some Widget {
        RestTimerLiveActivity()
        LiveWorkoutLiveActivity()
    }
}
