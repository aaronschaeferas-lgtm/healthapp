import SwiftUI

// Tab „Tag“ öffnen und Termine/Wetter auffrischen (früher Leiste „Als Nächstes“, Tag planen, Abend-Intro).
extension DashboardView {
    /// Termine und Wetter für Heute und den Tab „Tag“ – nur mit schon erteilten Freigaben (Heute fragt nicht).
    func refreshDayContext() async {
        await calendarService.refreshIfAuthorized(trainingNames: trainingStore.templates.map(\.name))
        await weatherService.refreshIfAuthorized()
    }

    /// Öffnet den Tab „Tag“ (Mitteilungen des Planers, Einstellungen). Er zeigt immer die Phase, die zur Uhrzeit passt.
    func openPlanner() {
        closeAllScreens()
        if tab != .day { selectTab(.day) }
    }
}
