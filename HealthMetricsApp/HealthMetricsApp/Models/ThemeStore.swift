import Foundation
import WidgetKit

/// Hält das aktuell gewählte App-Design als `@Published`-Wert für die Einstellungen-UI und spiegelt
/// es in `AppPalette.theme` – dem statischen Wert, den alle Views tatsächlich beim Zeichnen lesen
/// (siehe `AppTheme`/`AppPalette.swift` für die Begründung, warum das kein `@Published`-Wert selbst
/// ist und in der App-Group statt in `UserDefaults.standard` persistiert wird). `DashboardView`
/// erzwingt bei einem Wechsel per `.id(themeStore.current)` einen kompletten Neuaufbau der
/// View-Hierarchie, damit jede `AppPalette.xxx`-Abfrage neu ausgewertet wird.
@MainActor
final class ThemeStore: ObservableObject {
    @Published var current: AppTheme {
        didSet {
            AppPalette.theme = current
            current.persist()
            // Ohne diesen Anstoß würden die Home-Screen-Widgets erst beim nächsten regulären
            // WidgetKit-Refresh (kann Minuten dauern) vom neuen Design erfahren, obwohl sie über die
            // App-Group (siehe AppTheme.persist()) sofort denselben Wert lesen könnten.
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    init() {
        let theme = AppTheme.persisted()
        self.current = theme
        AppPalette.theme = theme
    }
}
