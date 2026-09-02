import SwiftUI

/// Feste, dunkle Farbpalette für die Health-Dashboard-Karte – bewusst nicht Light/Dark-adaptiv,
/// analog zu den CSS-Variablen (--surface-1, --text-primary, --c-blue, ...) im Referenz-Mockup.
enum AppPalette {
    static let surface = Color(white: 0.11)
    static let border = Color.white.opacity(0.10)
    static let borderAccent = Color.white.opacity(0.22)
    static let fillControl = Color.white.opacity(0.10)

    static let textPrimary = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.68)
    static let textMuted = Color.white.opacity(0.45)

    static let blue = Color(red: 0.35, green: 0.62, blue: 0.93)
    static let teal = Color(red: 0.20, green: 0.80, blue: 0.72)
    static let coral = Color(red: 1.00, green: 0.44, blue: 0.38)
    static let purple = Color(red: 0.66, green: 0.56, blue: 0.98)

    static let success = Color(red: 0.30, green: 0.80, blue: 0.45)
    static let warning = Color(red: 1.00, green: 0.65, blue: 0.20)
}
