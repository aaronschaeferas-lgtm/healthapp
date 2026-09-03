import SwiftUI

extension Color {
    /// Erzeugt eine Color aus einem Hex-String wie "#16181C" oder "16181C".
    init(hex: String) {
        let hexString = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var rgbValue: UInt64 = 0
        Scanner(string: hexString).scanHexInt64(&rgbValue)
        let r = Double((rgbValue >> 16) & 0xFF) / 255
        let g = Double((rgbValue >> 8) & 0xFF) / 255
        let b = Double(rgbValue & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

/// Feste, dunkle Farbpalette – bewusst nicht Light/Dark-adaptiv. Werte sind 1:1 aus den
/// CSS-Design-Tokens des "Trainingsavatar"-Mockups (`training_avatar_section.html`) übernommen,
/// das damit als autoritative Quelle für das gesamte App-Design gilt (nicht nur die neue Karte).
enum AppPalette {
    static let bgApp = Color(hex: "#0B0C0E")
    static let surface = Color(hex: "#16181C")           // --surface-card
    static let surfaceAlt = Color(hex: "#1D2024")         // --surface-card-alt
    static let surfaceAltHover = Color(hex: "#24272C")    // --surface-card-alt-hover

    static let border = Color.white.opacity(0.08)         // --border
    static let borderAccent = Color.white.opacity(0.14)   // --border-strong

    static let textPrimary = Color(hex: "#F5F5F3")
    static let textSecondary = Color(hex: "#A8A8A2")
    static let textMuted = Color(hex: "#6E6E68")

    static let fillControl = Color(hex: "#3A3C40")         // --fill-control: untrainierte Muskelgruppe
    static let fillSuccess = Color(hex: "#4E9E82")         // --fill-success: trainiert / erledigt

    static let accentBlue = Color(hex: "#5B8FCC")
    static let accentCoral = Color(hex: "#C06B45")
    /// Höchste Rang-Stufe im Trainingsavatar-Abzeichen ("TRUE ALPHA SIGMA") – kein eigenes
    /// :root-Token im Mockup, dort direkt als Hex im JS-Stage-Array verwendet.
    static let gold = Color(hex: "#D9A441")

    // Für die Health-Dashboard-Karte (Ringe/Scores) beibehalten, jetzt auf die neuen,
    // autoritativen Tokens gemappt. purple/warning sind eigene Ergänzungen (REM-Schlafphase bzw.
    // "Wert verschlechtert"-Trend), da das Mockup dafür keine eigenen Tokens definiert.
    static let blue = accentBlue
    static let teal = fillSuccess
    static let coral = accentCoral
    static let purple = Color(red: 0.66, green: 0.56, blue: 0.98)
    static let success = fillSuccess
    static let warning = Color(red: 1.00, green: 0.65, blue: 0.20)

    static let radiusCard: CGFloat = 20
    static let radiusItem: CGFloat = 14
    static let radiusPill: CGFloat = 999
}
