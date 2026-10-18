import SwiftUI

// Ergänzungen zu `VelaTokens.swift` für einzelne Komponenten, deren Werte DESIGN.md direkt als Primitive nennt.
// Views nutzen auch hier nur diese semantischen Namen.

extension VelaColor {
    /// Knopf des ausgeschalteten Toggles (chalk.70).
    static let toggleKnobOff = VelaPrimitive.chalk70
    /// Strecke zwischen zwei Markern auf dem Maßstab (tide.600).
    static let scaleSpan = VelaPrimitive.tide600
    /// Kalender-Heatmap: vier Stufen Tide (900/800/600/400).
    static let heatLevels: [Color] = [VelaPrimitive.tide900, VelaPrimitive.tide800, VelaPrimitive.tide600, VelaPrimitive.tide400]
    /// Stress-Abschnitte: ruhig ink.4 → leicht ember.800 → mittel ember.600 → hoch ember.400.
    static let stressLevels: [Color] = [VelaPrimitive.ink4, VelaPrimitive.ember800, VelaPrimitive.ember600, VelaPrimitive.ember400]
    /// Zahl in der Zonen-Marke und auf Chalk-Flächen.
    static let onData = VelaPrimitive.ink0
}

extension VelaFont {
    /// label in Regular (Untertitel, Meter-Beschriftung).
    static let labelRegular = Font.custom(VelaFontName.regular, size: 13, relativeTo: .footnote)
}
