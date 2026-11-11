import SwiftUI

// Heute: Aktivität je Stunde für die Karten Kalorien und Schritte (`NGTodayCards`). Die früheren Vela-Bausteine
// (Fokus-Skala, Metrik-Karten, Jetzt-Slot, Tagesziele) sind mit Nachtgold Phase 3 entfallen.

/// Schritte und aktive Energie je Stunde ab 0 Uhr bis zur laufenden Stunde (leer = noch nichts geladen bzw. keine Daten).
struct TodayActivity: Equatable {
    var steps: [Double] = []
    var active: [Double] = []
}

/// Drücken ohne eigene Fläche: nur leicht verkleinern (Skala, Zeilen).
struct VelaPlainPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? VelaMotion.pressedScale : 1)
            .animation(VelaMotion.press, value: configuration.isPressed)
    }
}
