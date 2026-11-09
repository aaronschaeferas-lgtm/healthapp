import SwiftUI
import UIKit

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
    /// Bot-Avatar „Ghost“ (AyriAI): Körper, Schattenseite der Schichten und Augen (aus bot-avatars).
    static let botGhost = Color(velaHex: 0xF4F2FA)
    static let botGhostFar = Color(velaHex: 0xD2CAED)
    static let botInk = Color(velaHex: 0x1E1A33)
    /// Abdunklung unter Dialogen/Bearbeiten-Modus und Grund für Bedienelemente über dem Kamerabild.
    static let scrim = Color.black.opacity(0.55)
}

extension VelaFont {
    /// label in Regular (Untertitel, Meter-Beschriftung).
    static var labelRegular: Font {
        Font(NGFont.uiFont(size: UIFontMetrics(forTextStyle: .footnote).scaledValue(for: 13), weight: 400, tabular: false))
    }
}

/// Deutsche Zahlen nach DESIGN.md §2.2: 8,7 · 12.480 · echtes Minus (−) · Delta immer mit Vorzeichen, ± bei null.
enum VelaFormat {
    private static let locale = Locale(identifier: "de_DE")

    /// Dezimalzahl mit Komma, z. B. „8,7“.
    static func decimal(_ value: Double, _ decimals: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(decimals)).locale(locale))
            .replacingOccurrences(of: "-", with: "−")
    }

    /// Ganze Zahl mit Tausenderpunkt, z. B. „12.480“.
    static func integer(_ value: Double) -> String {
        value.rounded().formatted(.number.precision(.fractionLength(0)).locale(locale))
            .replacingOccurrences(of: "-", with: "−")
    }

    /// Delta mit Vorzeichen, z. B. „+6“, „−1,4“, „± 0“.
    static func signed(_ value: Double, _ decimals: Int = 0) -> String {
        let factor = pow(10, Double(decimals))
        if (value * factor).rounded() == 0 { return "± " + decimal(0, decimals) }
        return (value > 0 ? "+" : "−") + decimal(abs(value), decimals)
    }

    /// Bereich, z. B. „12–15“ bzw. „10,5–14“.
    static func range(_ range: ClosedRange<Double>) -> String {
        func short(_ value: Double) -> String {
            value.rounded() == value ? integer(value) : decimal(value, 1)
        }
        return short(range.lowerBound) + "–" + short(range.upperBound)
    }
}

// MARK: - Bewegung: Karte wird Seite

extension VelaMotion {
    /// Karte wird Seite wie der App-Start auf dem Home-Bildschirm: kaum überschwingende Feder.
    static let launch = Animation.spring(response: 0.5, dampingFraction: 0.88)
    /// Zurück in die Karte: etwas kürzer und ruhiger.
    static let launchClose = Animation.spring(response: 0.44, dampingFraction: 0.92)
}
