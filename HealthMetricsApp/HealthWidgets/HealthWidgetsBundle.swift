import WidgetKit
import SwiftUI

@main
struct HealthWidgetsBundle: WidgetBundle {
    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Widget {
        DailyRingsWidget()
        SleepDetailWidget()
        RestTimerLiveActivity()
    }
}
