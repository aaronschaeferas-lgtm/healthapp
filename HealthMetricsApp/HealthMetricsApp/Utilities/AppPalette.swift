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

/// Zentrale Design-Token-Sammlung – EIN festes dunkles Design nach dem **Pulse Design System**
/// (`design/PULSE_UMBAU.md`): dunkler Verlauf `#283339 → #101518`, Flächen `#182025`/`#222C32`, keine
/// Schatten, Farbe = Bedeutung (Teal = Aktion/positiv, Erholung nur in drei Bändern, Belastung Blau, Schlaf
/// Schlaf-Blau), Montserrat für Wörter und Barlow für Zahlen.
///
/// Die Namen stammen noch aus dem Premium-Update (z. B. `accentCoral` = Belastung), damit alle Stellen die
/// neuen Werte ohne Umbenennung übernehmen. Lebt bewusst hier, weil diese Datei als einzige der
/// Design-Tokens in BEIDE Xcode-Targets eingebunden ist (App + `HealthWidgets`, siehe project.yml); im
/// Widget-Prozess fällt `Font.custom` automatisch auf die Systemschrift zurück.
enum AppPalette {
    // MARK: - Flächen

    /// Unteres Ende des Hintergrund-Verlaufs (auch Grundfarbe, wo kein Verlauf möglich ist).
    static let bgApp = Color(hex: "#101518")
    /// Oberes Ende des Hintergrund-Verlaufs.
    static let bgTop = Color(hex: "#283339")
    /// Standard-Hintergrund jedes Screens: 180°, oben hell nach unten dunkel.
    static var bgGradient: LinearGradient {
        LinearGradient(colors: [bgTop, bgApp], startPoint: .top, endPoint: .bottom)
    }
    /// Surface 1: Karten, Listen.
    static let surface = Color(hex: "#182025")
    /// Surface 2: Inputs, gedrückte Zustände, innere Kacheln.
    static let surfaceAlt = Color(hex: "#222C32")
    static let surfaceAltHover = Color(hex: "#2A353C")
    static let tabTrackBg = Color(hex: "#182025")

    // MARK: - Tinte & Text

    /// Rolle "Umrandung/Flächen-Tönung" (dünner, halbtransparenter weißer Überzug).
    static let ink = Color.white.opacity(0.14)
    static let textPrimary = Color.white
    /// Sekundärtext, Labels (64 %).
    static let textSecondary = Color.white.opacity(0.64)
    /// Tertiär: Achsen, Einheiten (50 %).
    static let textMuted = Color.white.opacity(0.5)

    /// Weiche Umrandung für sekundäre/inaktive Elemente (Inputs, inaktive Chips).
    static let border = Color.white.opacity(0.10)
    static let borderAccent = border
    /// Farbe für gestrichelte Trennlinien innerhalb von Listen.
    static let dashedDivider = Color.white.opacity(0.08)
    /// Feine 1-px-Linie (Karten, Trenner) und leichte Flächen-Tönung.
    static let line = Color.white.opacity(0.08)
    static let fill = Color.white.opacity(0.05)

    // MARK: - Funktional & Akzent (Pulse: Farbe = Bedeutung)

    static let fillControl = Color.white.opacity(0.08)

    /// Teal: Calls to Action, Highlights, positive Bewertungen, Schlafbedarf. Text darauf schwarz.
    static let fillSuccess = Color(hex: "#00F19F")
    static let fillSuccessDark = Color(hex: "#00B377")
    /// Schrift auf Teal.
    static let onAccent = Color.black

    /// Schlaf.
    static let accentBlue = Color(hex: "#7BA1BB")
    static let accentBlueDark = Color(hex: "#56798F")

    /// Belastung, Aktivität, Training.
    static let accentCoral = Color(hex: "#0093E7")
    static let accentCoralDark = Color(hex: "#006BAA")

    /// Erholung niedrig, Warnung, Fehler, Zone 5 – sparsam.
    static let accentRed = Color(hex: "#FF0026")
    static let accentRedDark = Color(hex: "#C4001D")

    /// Stress und REM-Schlaf (einzige Zusatz-Datenfarbe außerhalb von Pulse).
    static let lilac = Color(hex: "#A58BD9")

    /// "Mittel" (bis zum AyriAge-Umbau auch AyriAge).
    static let age = Color(hex: "#FFDE00")

    /// Erholung mittel, neutral-negativ.
    static let gold = Color(hex: "#FFDE00")
    static let yellow = Color(hex: "#FFDE00")
    static var purple: Color { lilac }

    // MARK: Erholung – nur diese drei Bänder

    static let recoveryHigh = Color(hex: "#16EC06")
    static let recoveryMedium = Color(hex: "#FFDE00")
    static let recoveryLow = Color(hex: "#FF0026")
    /// Erholungsdaten ohne Bewertung (z. B. HRV-Verlauf).
    static let recoveryNeutral = Color(hex: "#67AEE6")

    /// Bandfarbe zum Erholungswert (0–100): ab 67 hoch, ab 34 mittel, sonst niedrig.
    static func recoveryBand(_ score: Double?) -> Color {
        guard let score else { return recoveryNeutral }
        if score >= 67 { return recoveryHigh }
        if score >= 34 { return recoveryMedium }
        return recoveryLow
    }

    /// "Hoch", "Mittel", "Niedrig".
    static func recoveryBandName(_ score: Double?) -> String {
        guard let score else { return "Offen" }
        if score >= 67 { return "Hoch" }
        if score >= 34 { return "Mittel" }
        return "Niedrig"
    }

    // MARK: Schlafphasen (Pulse-Komponenten)

    static let sleepAwake = Color(hex: "#E6EEF3")
    static let sleepLight = Color(hex: "#4C6677")
    static let sleepDeep = Color(hex: "#7BA1BB")
    static let sleepREM = Color(hex: "#B5CCDB")

    /// Puls-Zonen 1–5: kalt = locker, warm = hart.
    static let zoneColors: [Color] = [Color.white.opacity(0.4), Color(hex: "#67AEE6"), Color(hex: "#0093E7"),
                                      Color(hex: "#FFDE00"), Color(hex: "#FF0026")]

    static var danger: Color { accentCoral }
    static var blue: Color { accentBlue }
    static var teal: Color { fillSuccess }
    static var coral: Color { accentCoral }
    static var success: Color { fillSuccess }
    static var warning: Color { gold }

    // Feste Kennzahl-Farben (Farbregel aus dem Briefing: jede Kennzahl hat genau eine Farbe).
    static var recovery: Color { fillSuccess }
    static var sleep: Color { accentBlue }
    static var strain: Color { accentCoral }
    static var stress: Color { lilac }

    /// Verlauf dunkel → hell, für Balken/Ringe (Fortschritt wächst "heller").
    static func gradient(_ bright: Color, _ dark: Color) -> LinearGradient {
        LinearGradient(colors: [dark, bright], startPoint: .leading, endPoint: .trailing)
    }
    /// Verlauf hell → dunkel (diagonal), für primäre CTA-Buttons.
    static func buttonGradient(_ bright: Color, _ dark: Color) -> LinearGradient {
        LinearGradient(colors: [bright, dark], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var fillSuccessGradient: LinearGradient { gradient(fillSuccess, fillSuccessDark) }
    static var accentBlueGradient: LinearGradient { gradient(accentBlue, accentBlueDark) }
    static var accentCoralGradient: LinearGradient { gradient(accentCoral, accentCoralDark) }

    // MARK: - Pastell-Tints (Badges, Gruppen-Hintergründe)

    static var tintBlue: Color { accentBlue.opacity(0.16) }
    static var tintGreen: Color { fillSuccess.opacity(0.16) }
    static var tintCoral: Color { accentCoral.opacity(0.16) }
    static var tintPeach: Color { gold.opacity(0.14) }
    static var tintPurple: Color { purple.opacity(0.16) }
    static let tintCream = Color.white.opacity(0.06)

    static var detailSleepBg: Color { accentBlue.opacity(0.08) }
    static var detailRecoveryBg: Color { fillSuccess.opacity(0.08) }
    static var detailStrainBg: Color { accentCoral.opacity(0.08) }

    // MARK: - Form

    /// Karten.
    static let radiusCard: CGFloat = 16
    static let radiusInner: CGFloat = 16
    /// Innere Kacheln/Zeilen (`.subTile()`), Inputs.
    static let radiusSub: CGFloat = 8
    static let radiusItem: CGFloat = 8
    /// Sheets, Modals.
    static let radiusSheet: CGFloat = 24
    static let radiusPill: CGFloat = 999

    static let borderWidthCard: CGFloat = 1
    static let borderWidthItem: CGFloat = 1
    static let borderWidthThin: CGFloat = 0.75

    // MARK: - Typografie
    // Montserrat (Wörter) und Barlow (Zahlen) aus Resources/Fonts, per UIAppFonts registriert. `fixedSize`,
    // damit sich die Größen NICHT mit der dynamischen Schriftgröße verändern (Layout mit festen Größen).

    /// Wörter in Montserrat. Übergang: Größen ab 34 pt sind fast immer große Zahlen und gehen an Barlow.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 34 { return number(size, .bold) }
        return .custom(montserratName(for: weight), fixedSize: size)
    }

    /// Zahlen in Barlow (Score 96 · 56 · 32 · 20, jeweils Bold).
    static func number(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .custom(barlowName(for: weight), fixedSize: size)
    }

    /// Überschrift in Montserrat (Versalien und +10 % Laufweite über `.pulseHeadline(size)`).
    static func headline(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .custom(montserratName(for: weight), fixedSize: size)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        font(size, weight)
    }
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        font(size, weight)
    }

    /// Pulse nutzt Montserrat 500–800: dünne Schnitte werden zu Medium.
    private static func montserratName(for weight: Font.Weight) -> String {
        switch weight {
        case .semibold: return "Montserrat-SemiBold"
        case .bold: return "Montserrat-Bold"
        case .heavy, .black: return "Montserrat-ExtraBold"
        default: return "Montserrat-Medium"
        }
    }

    private static func barlowName(for weight: Font.Weight) -> String {
        switch weight {
        case .semibold: return "Barlow-SemiBold"
        case .bold, .heavy, .black: return "Barlow-Bold"
        default: return "Barlow-Medium"
        }
    }
}

/// Der zentrale Karten-Baustein: Surface 1, Radius 16, feine 1-px-Linie – keine Schatten (Pulse: Tiefe nur
/// über hellere Flächen und Linie). `shadowOffset` bleibt nur für bestehende Aufrufe.
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = AppPalette.radiusCard
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(AppPalette.surface, in: shape)
            .overlay(shape.strokeBorder(AppPalette.line, lineWidth: AppPalette.borderWidthCard))
    }
}

/// Innere Kachel/Zeile: weiß 4 % mit 1-px-Linie, Radius 8.
struct SubTileStyle: ViewModifier {
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = AppPalette.radiusSub

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(Color.white.opacity(0.04), in: shape)
            .overlay(shape.strokeBorder(AppPalette.line, lineWidth: 1))
    }
}

/// Pulse-Überschrift: Versalien mit Laufweite (+10 %, Labels +15 %).
struct PulseHeadlineStyle: ViewModifier {
    let size: CGFloat
    var tracking: CGFloat = 0.1

    func body(content: Content) -> some View {
        content
            .textCase(.uppercase)
            .tracking(size * tracking)
    }
}

extension View {
    func playfulCard(padding: CGFloat = 20, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    func subTile(padding: CGFloat = 14, cornerRadius: CGFloat = AppPalette.radiusSub) -> some View {
        modifier(SubTileStyle(padding: padding, cornerRadius: cornerRadius))
    }

    /// Versalien + Laufweite für Überschriften (`size` = Schriftgröße, `tracking` 0,1 bzw. 0,15 für Labels).
    func pulseHeadline(_ size: CGFloat, tracking: CGFloat = 0.1) -> some View {
        modifier(PulseHeadlineStyle(size: size, tracking: tracking))
    }
}

// MARK: - Animationen

extension Animation {
    /// Der durchgängige Auf-/Zuklapp-/Statuswechsel-Übergang: eine ruhige, nicht-federnde Kurve
    /// (`cubic-bezier(.22,1,.36,1)`, 1:1 aus der Vorlage übernommen) – wirkt "flüssig" statt "hüpfend",
    /// wie es zu schwebenden Glasflächen passt.
    static var playful: Animation { .timingCurve(0.22, 1, 0.36, 1, duration: 0.5) }
    /// Für kleinere, schnellere Wechsel (Checkmarks, Chips, Ring-Fortschritt).
    static var playfulQuick: Animation { .timingCurve(0.22, 1, 0.36, 1, duration: 0.32) }
    /// `--ease` aus dem Premium-Briefing: `cubic-bezier(.16,1,.3,1)`.
    static func premium(_ duration: Double) -> Animation { .timingCurve(0.16, 1, 0.3, 1, duration: duration) }
}

/// Button-Stil mit spürbarem Druckgefühl: beim Antippen minimal schrumpfen, dann sanft zurückgleiten –
/// ersetzt `.buttonStyle(.plain)` praktisch überall in der App.
struct PlayfulPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.25), value: configuration.isPressed)
    }
}

/// "Pop"-Transition fürs Erscheinen von Häkchen/Icons bei Statuswechsel (Todo/Einkauf/Satz abgehakt) –
/// startet klein+durchsichtig und federt auf volle Größe, statt einfach da zu sein.
extension AnyTransition {
    static var playfulPop: AnyTransition {
        .scale(scale: 0.4).combined(with: .opacity)
    }

    /// Für aufklappbare Inhalte (Detail-Panels, Kategorie-/Rezept-Zeilen, …): aus dem Unscharfen
    /// "materialisieren" (Weichzeichner + leichtes Herauswachsen statt Verschieben) – wirkt wie Licht,
    /// das durch Glas scharf wird, passend zum ruhigen Glas-Vibe.
    static var playfulExpand: AnyTransition {
        .modifier(
            active: LiquidRevealModifier(blur: 14, opacity: 0, scale: 0.94),
            identity: LiquidRevealModifier(blur: 0, opacity: 1, scale: 1)
        )
    }
}

/// Träger-Modifier für `AnyTransition.playfulExpand`.
private struct LiquidRevealModifier: ViewModifier {
    let blur: CGFloat
    let opacity: Double
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .opacity(opacity)
            .scaleEffect(scale)
    }
}

/// Gestrichelte Trennlinie zwischen Listenzeilen (ersetzt `Rectangle().fill(AppPalette.border)`).
struct DashedDivider: View {
    var color: Color = AppPalette.dashedDivider
    var lineWidth: CGFloat = 2

    var body: some View {
        Rectangle()
            .fill(.clear)
            .frame(height: lineWidth)
            .overlay(
                Rectangle()
                    .stroke(style: StrokeStyle(lineWidth: lineWidth, dash: [5, 4]))
                    .foregroundStyle(color)
            )
    }
}
