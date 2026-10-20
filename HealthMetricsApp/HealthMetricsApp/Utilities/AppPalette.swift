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

/// Übergangsschicht für den Vela-Overhaul (`design/vela/DESIGN.md`): Alle alten Namen bleiben, damit die
/// App weiter kompiliert, liefern aber nur noch Vela-Werte aus `VelaTokens.swift`. Neue Oberflächen nutzen
/// direkt `VelaColor`, `VelaFont`, `VelaSpace`, `VelaRadius`; diese Datei verschwindet in Phase 6.
///
/// Lebt bewusst hier, weil sie (wie `VelaTokens.swift`) in BEIDE Xcode-Targets eingebunden ist
/// (App + `HealthWidgets`, siehe project.yml).
enum AppPalette {
    private typealias P = VelaPrimitive

    // MARK: - Flächen

    static let bgApp = VelaColor.bgBase
    static let bgTop = VelaColor.bgBase
    /// Vela kennt keine Verläufe: beide Enden sind die Grundfläche.
    static var bgGradient: LinearGradient {
        LinearGradient(colors: [bgTop, bgApp], startPoint: .top, endPoint: .bottom)
    }
    static let surface = VelaColor.bgSurface
    static let surfaceAlt = VelaColor.bgRaised
    static let surfaceAltHover = VelaColor.bgOverlay
    static let tabTrackBg = VelaColor.bgSurface

    // MARK: - Tinte & Text

    static let ink = VelaColor.dataBaseline
    static let textPrimary = VelaColor.textPrimary
    static let textSecondary = VelaColor.textSecondary
    static let textMuted = VelaColor.textTertiary

    static let border = VelaColor.borderDefault
    static let borderAccent = border
    static let dashedDivider = VelaColor.borderSubtle
    static let line = VelaColor.borderSubtle
    static let fill = VelaColor.dataGrid

    // MARK: - Funktional & Akzent

    static let fillControl = VelaColor.borderDefault

    /// Bisher Teal-Aktion – in Vela ist Interaktion neutral: Chalk-Fläche mit Ink-Text.
    static let fillSuccess = VelaColor.actionPrimary
    static let fillSuccessDark = VelaColor.actionPrimaryPressed
    static let onAccent = VelaColor.textInverse

    /// Schlaf → Tide.
    static let accentBlue = VelaColor.accentRecovery
    static let accentBlueDark = P.tide600

    /// Belastung → Ember.
    static let accentCoral = VelaColor.accentStrain
    static let accentCoralDark = P.ember600

    /// Fehler und destruktive Aktionen.
    static let accentRed = VelaColor.statusCritical
    static let accentRedDark = P.critical900

    /// Stress gehört in Vela zu Ember.
    static let lilac = VelaColor.accentStrain

    static let age = VelaColor.stateMid
    static let gold = VelaColor.stateMid
    static let yellow = VelaColor.stateMid
    static var purple: Color { lilac }

    // MARK: Scores – drei Zustände

    static let recoveryHigh = VelaColor.stateHigh
    static let recoveryMedium = VelaColor.stateMid
    static let recoveryLow = VelaColor.stateLow
    static let recoveryNeutral = VelaColor.accentRecovery

    /// Zustandsfarbe zum Score (0–100): ab 67 hoch, ab 34 mittel, sonst niedrig.
    static func recoveryBand(_ score: Double?) -> Color {
        guard let score else { return recoveryNeutral }
        return VelaColor.state(for: score)
    }

    /// "Hoch", "Mittel", "Niedrig".
    static func recoveryBandName(_ score: Double?) -> String {
        guard let score else { return "Offen" }
        if score >= 67 { return "Hoch" }
        if score >= 34 { return "Mittel" }
        return "Niedrig"
    }

    // MARK: Schlafphasen

    static let sleepAwake = VelaColor.sleepAwake
    static let sleepLight = VelaColor.sleepCore
    static let sleepDeep = VelaColor.sleepDeep
    static let sleepREM = VelaColor.sleepREM

    /// Puls-Zonen 1–5.
    static let zoneColors: [Color] = VelaColor.zones

    static var danger: Color { accentCoral }
    static var blue: Color { accentBlue }
    static var teal: Color { fillSuccess }
    static var coral: Color { accentCoral }
    static var success: Color { fillSuccess }
    static var warning: Color { gold }

    // Feste Kennzahl-Farben: Erholung/Schlaf → Tide, Belastung/Stress → Ember.
    static var recovery: Color { VelaColor.accentRecovery }
    static var sleep: Color { VelaColor.accentRecovery }
    static var strain: Color { VelaColor.accentStrain }
    static var stress: Color { VelaColor.accentStrain }

    /// Vela kennt keine Verläufe: beide Enden tragen dieselbe (helle) Farbe.
    static func gradient(_ bright: Color, _ dark: Color) -> LinearGradient {
        LinearGradient(colors: [bright, bright], startPoint: .leading, endPoint: .trailing)
    }
    static func buttonGradient(_ bright: Color, _ dark: Color) -> LinearGradient {
        LinearGradient(colors: [bright, bright], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var fillSuccessGradient: LinearGradient { gradient(fillSuccess, fillSuccessDark) }
    static var accentBlueGradient: LinearGradient { gradient(accentBlue, accentBlueDark) }
    static var accentCoralGradient: LinearGradient { gradient(accentCoral, accentCoralDark) }

    // MARK: - Tints (Chip-Gründe)

    static var tintBlue: Color { VelaColor.stateHighTint }
    static var tintGreen: Color { VelaColor.bgRaised }
    static var tintCoral: Color { VelaColor.stateLowTint }
    static var tintPeach: Color { VelaColor.stateMidTint }
    static var tintPurple: Color { VelaColor.stateLowTint }
    static let tintCream = VelaColor.bgRaised

    static var detailSleepBg: Color { VelaColor.bgSurface }
    static var detailRecoveryBg: Color { VelaColor.bgSurface }
    static var detailStrainBg: Color { VelaColor.bgSurface }

    // MARK: - Form

    static let radiusCard: CGFloat = VelaRadius.xl
    static let radiusInner: CGFloat = VelaRadius.xl
    static let radiusSub: CGFloat = VelaRadius.md
    static let radiusItem: CGFloat = VelaRadius.md
    static let radiusSheet: CGFloat = VelaRadius.xxl
    static let radiusPill: CGFloat = 999

    static let borderWidthCard: CGFloat = 1
    static let borderWidthItem: CGFloat = 1
    static let borderWidthThin: CGFloat = 0.75

    // MARK: - Typografie (Geist)
    // Übergang: feste Größen (`fixedSize`) wie bisher, damit bestehende Layouts nicht brechen. Die neuen
    // Vela-Bausteine nutzen `VelaFont` mit Dynamic Type.

    /// Wörter in Geist. Größen ab 34 pt sind fast immer Kennzahlen und gehen an `number`.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 34 { return number(size) }
        return .custom(geistName(for: weight), fixedSize: size)
    }

    /// Zahlen in Geist: groß leicht (Vela: 200–300), klein in der gewünschten Stärke.
    static func number(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        if size >= 60 { return .custom(VelaFontName.ultraLight, fixedSize: size) }
        if size >= 28 { return .custom(VelaFontName.light, fixedSize: size) }
        return .custom(geistName(for: weight), fixedSize: size)
    }

    /// Überschrift in Geist Medium (Vela: Satzschreibung, keine Versalien).
    static func headline(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .custom(VelaFontName.medium, fixedSize: size)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        font(size, weight)
    }
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        font(size, weight)
    }

    /// Geist reicht bis SemiBold (600): kräftigere Schnitte werden zu SemiBold.
    private static func geistName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin: return VelaFontName.ultraLight
        case .light: return VelaFontName.light
        case .medium: return VelaFontName.medium
        case .semibold, .bold, .heavy, .black: return VelaFontName.semiBold
        default: return VelaFontName.regular
        }
    }
}

/// Der zentrale Karten-Baustein: Vela-Ebene 1 (Surface, Radius 22, Haarlinie) – keine Schatten.
/// `shadowOffset` bleibt nur für bestehende Aufrufe.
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

/// Innere Kachel/Zeile: Vela-Ebene 2 (Raised) mit Haarlinie.
struct SubTileStyle: ViewModifier {
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = AppPalette.radiusSub

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(VelaColor.bgRaised, in: shape)
            .overlay(shape.strokeBorder(AppPalette.line, lineWidth: 1))
    }
}

/// Früher Pulse-Versalien. Vela setzt Überschriften in Satzschreibung ohne Laufweite – der Modifier bleibt
/// bis Phase 6 als wirkungslose Hülle, damit bestehende Aufrufe kompilieren.
struct PulseHeadlineStyle: ViewModifier {
    let size: CGFloat
    var tracking: CGFloat = 0.1

    func body(content: Content) -> some View {
        content
    }
}

extension View {
    func playfulCard(padding: CGFloat = 20, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    func subTile(padding: CGFloat = 14, cornerRadius: CGFloat = AppPalette.radiusSub) -> some View {
        modifier(SubTileStyle(padding: padding, cornerRadius: cornerRadius))
    }

    /// Früher Versalien + Laufweite; unter Vela ohne Wirkung (Satzschreibung).
    func pulseHeadline(_ size: CGFloat, tracking: CGFloat = 0.1) -> some View {
        modifier(PulseHeadlineStyle(size: size, tracking: tracking))
    }
}

// MARK: - Animationen

extension Animation {
    /// Der durchgängige Auf-/Zuklapp-/Statuswechsel-Übergang: eine ruhige, nicht-federnde Kurve
    /// (`cubic-bezier(.22,1,.36,1)`, 1:1 aus der Vorlage übernommen) – wirkt "flüssig" statt "hüpfend",
    /// wie es zu schwebenden Glasflächen passt.
    /// Vela: Standardkurve 240 ms (DESIGN.md §2.6).
    static var playful: Animation { VelaMotion.standard }
    /// Für kleinere, schnellere Wechsel (Checkmarks, Chips, Ring-Fortschritt).
    static var playfulQuick: Animation { VelaMotion.standard(VelaMotion.fast) }
    /// `--ease` aus dem Premium-Briefing: `cubic-bezier(.16,1,.3,1)`.
    /// Vela: Standardkurve, höchstens 360 ms – lange Einblendungen gibt es nicht mehr.
    static func premium(_ duration: Double) -> Animation { VelaMotion.standard(min(duration, VelaMotion.slow)) }
}

/// Button-Stil mit spürbarem Druckgefühl: beim Antippen minimal schrumpfen, dann sanft zurückgleiten –
/// ersetzt `.buttonStyle(.plain)` praktisch überall in der App.
struct PlayfulPressStyle: ButtonStyle {
    var scale: CGFloat = VelaMotion.pressedScale

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? max(scale, VelaMotion.pressedScale) : 1)
            .animation(VelaMotion.press, value: configuration.isPressed)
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
            active: LiquidRevealModifier(blur: 0, opacity: 0, scale: 0.98),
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
