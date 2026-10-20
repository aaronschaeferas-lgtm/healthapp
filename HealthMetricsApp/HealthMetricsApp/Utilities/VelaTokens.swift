//
//  VelaTokens.swift
//  Vela Design System 1.0 – einzige Quelle für Farben, Schrift, Abstände, Radien, Tiefe, Bewegung, Haptik.
//
//  Regeln:
//  • Views verwenden NUR die semantischen Tokens (VelaColor.bg…, .text…, .accent…, .state…),
//    nie die Primitive (VelaPrimitive.*) und nie Color(hex:) / Color.white.opacity(...).
//  • Dieses File ersetzt AppPalette.swift (auch im Widget-Target HealthWidgets einbinden).
//  • Dark only. Die App setzt .preferredColorScheme(.dark).
//

import SwiftUI
import UIKit

// MARK: - Hex-Helfer (privat, um Konflikte mit bestehendem Color(hex:) zu vermeiden)

extension Color {
    init(velaHex hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

// MARK: - Primitive (nur hier verwenden)

enum VelaPrimitive {
    // Ink – Flächen
    static let ink0 = Color(velaHex: 0x0A0B0D)
    static let ink1 = Color(velaHex: 0x131417)
    static let ink2 = Color(velaHex: 0x1A1B1F)
    static let ink3 = Color(velaHex: 0x232429)
    static let ink4 = Color(velaHex: 0x2E3036)
    static let ink5 = Color(velaHex: 0x3C3E45)
    // Chalk – Text und Primäraktion
    static let chalk100 = Color(velaHex: 0xF2F2EF)
    static let chalk70  = Color(velaHex: 0xA4A7AD)
    static let chalk55  = Color(velaHex: 0x8A8E96)
    static let chalk40  = Color(velaHex: 0x666971)
    static let chalk30  = Color(velaHex: 0x4E5157)
    // Tide – Erholung, positiv, Fokus
    static let tide300 = Color(velaHex: 0xB9E3EE)
    static let tide400 = Color(velaHex: 0x8FD0E2)
    static let tide600 = Color(velaHex: 0x5E9FB3)
    static let tide800 = Color(velaHex: 0x24424B)
    static let tide900 = Color(velaHex: 0x14252A)
    // Ember – Belastung, Achtung
    static let ember300 = Color(velaHex: 0xF6B48C)
    static let ember400 = Color(velaHex: 0xEE8A52)
    static let ember600 = Color(velaHex: 0xB9622F)
    static let ember800 = Color(velaHex: 0x4A2816)
    static let ember900 = Color(velaHex: 0x28170E)
    // Stone – Mitte · Critical – nur Systemfehler
    static let stone400 = Color(velaHex: 0xBDB6A6)
    static let stone800 = Color(velaHex: 0x37342D)
    static let critical400 = Color(velaHex: 0xF06A5E)
    static let critical900 = Color(velaHex: 0x321512)
}

// MARK: - Semantische Farben

enum VelaColor {
    private typealias P = VelaPrimitive

    // Hintergrund / Ebenen (elevation 0–3)
    static let bgBase    = P.ink0          // App-Hintergrund
    static let bgSurface = P.ink1          // Karten, Listen
    static let bgRaised  = P.ink2          // Inputs, Elemente auf Karten
    static let bgOverlay = P.ink3          // Sheets, Toasts, aktives Segment
    static let bgPressed = P.ink4          // Pressed, leere Teilstriche
    static let bgLive    = Color.black     // nur Live-Workout (OLED)

    // Linien
    static let borderSubtle  = Color.white.opacity(0.06)
    static let borderDefault = Color.white.opacity(0.10)
    static let borderStrong  = Color.white.opacity(0.18)

    // Text (alle ≥ 4,5:1 auf base/surface/raised; tertiary nicht auf overlay < 4,7)
    static let textPrimary   = P.chalk100
    static let textSecondary = P.chalk70
    static let textTertiary  = P.chalk55
    static let textDisabled  = P.chalk30
    static let textInverse   = P.ink0     // auf Chalk-Flächen (Primary Button)

    // Interaktion
    static let actionPrimary        = P.chalk100   // Primary Button, Toggle an
    static let actionPrimaryPressed = Color(velaHex: 0xD6D6D2)
    static let focusRing            = P.tide300

    // Bedeutung
    static let accentRecovery = P.tide400   // Erholung, Schlaf, Fortschritt
    static let accentStrain   = P.ember400  // Belastung, Stress, Herzfrequenz
    static let stateHigh      = P.tide400   // Score 67–100
    static let stateMid       = P.stone400  // Score 34–66
    static let stateLow       = P.ember400  // Score 0–33
    static let stateHighText  = P.tide300   // Text auf Tint
    static let stateLowText   = P.ember300
    static let stateHighTint  = P.tide900   // Chip-Grund
    static let stateMidTint   = P.stone800
    static let stateLowTint   = P.ember900
    static let statusCritical     = P.critical400
    static let statusCriticalTint = P.critical900

    // Daten
    static let dataNeutral  = P.chalk40                 // nicht ausgewählte Balken (≥ 3:1)
    static let dataGrid     = Color.white.opacity(0.05) // Rasterlinien
    static let dataBaseline = Color.white.opacity(0.14) // Nulllinie
    static let dataTickEmpty = P.ink4                   // leere Skala-Striche
    static let normalBand   = P.tide400.opacity(0.07)   // persönlicher Normalbereich
    static let normalBandEdge = P.tide400.opacity(0.30)
    static let targetBand   = P.ember400.opacity(0.08)  // Zielbereich Belastung

    // Herzfrequenzzonen (kühl → warm; Zonennummer immer mit anzeigen)
    static let zone1 = Color(velaHex: 0x61808C)
    static let zone2 = P.tide600
    static let zone3 = P.stone400
    static let zone4 = P.ember400
    static let zone5 = P.ember300
    static let zones: [Color] = [zone1, zone2, zone3, zone4, zone5]

    // Schlafphasen
    static let sleepDeep  = Color(velaHex: 0x3E7486)
    static let sleepCore  = P.tide600
    static let sleepREM   = P.tide300
    static let sleepAwake = P.stone400

    /// Zustand eines 0–100-Scores
    /// Stimmung/Anspannung (Check-in, Abend) – eigener Name, Wert wie `stateMid`.
    static let mood = P.stone400

    /// Zustandsfarbe zum optionalen Score; ohne Wert Tide.
    static func score(_ score: Double?) -> Color {
        guard let score else { return accentRecovery }
        return state(for: score)
    }

    static func state(for score: Double) -> Color {
        score >= 67 ? stateHigh : (score >= 34 ? stateMid : stateLow)
    }
}

// MARK: - Typografie (Geist, Dynamic Type über relativeTo)

enum VelaFontName {
    static let ultraLight = "Geist-UltraLight" // 200
    static let light      = "Geist-Light"      // 300
    static let regular    = "Geist-Regular"    // 400
    static let medium     = "Geist-Medium"     // 500
    static let semiBold   = "Geist-SemiBold"   // 600 – nur Badges-Zahlen
}

enum VelaFont {
    // Kennzahlen – immer .monospacedDigit() (tabellarische Ziffern) anwenden
    static let displayLive = Font.custom(VelaFontName.ultraLight, size: 112, relativeTo: .largeTitle) // Live-Workout
    static let displayXL   = Font.custom(VelaFontName.ultraLight, size: 88,  relativeTo: .largeTitle) // Hero-Score
    static let displayL    = Font.custom(VelaFontName.ultraLight, size: 64,  relativeTo: .largeTitle) // Readout Detail
    static let displayM    = Font.custom(VelaFontName.light,      size: 48,  relativeTo: .title)      // Begleitwert live
    static let displayS    = Font.custom(VelaFontName.light,      size: 36,  relativeTo: .title)      // Metrik-Karte
    // Struktur
    static let titleL  = Font.custom(VelaFontName.medium,  size: 30, relativeTo: .largeTitle) // Screen-Titel
    static let titleM  = Font.custom(VelaFontName.medium,  size: 20, relativeTo: .title3)     // Abschnitt, Sheet
    static let titleS  = Font.custom(VelaFontName.medium,  size: 17, relativeTo: .headline)   // Karten-Titel, Button L
    static let bodyL   = Font.custom(VelaFontName.regular, size: 17, relativeTo: .body)
    static let bodyM   = Font.custom(VelaFontName.regular, size: 15, relativeTo: .subheadline)
    static let label   = Font.custom(VelaFontName.medium,  size: 13, relativeTo: .footnote)
    static let caption = Font.custom(VelaFontName.regular, size: 12, relativeTo: .caption)
    static let micro   = Font.custom(VelaFontName.medium,  size: 11, relativeTo: .caption2)   // Achsen
    static let tab     = Font.custom(VelaFontName.medium,  size: 10, relativeTo: .caption2)

    /// Laufweite in pt für die Display-Stufen (SwiftUI .tracking)
    static func tracking(forSize size: CGFloat) -> CGFloat {
        switch size {
        case 100...: return -0.05 * size
        case 80..<100: return -0.045 * size
        case 60..<80: return -0.04 * size
        case 30..<60: return -0.03 * size
        case 20..<30: return -0.02 * size
        default: return 0
        }
    }

    // Größen, die sich aus dem Layout ergeben (Ringe, Live Activity, Avatare): fest, ohne Dynamic Type.
    // Für alles mit fester Stufe gelten die Text-Stile oben.

    /// Wörter in Geist; ab 34 pt als Kennzahl (`number`).
    static func sized(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 34 { return number(size, weight) }
        return .custom(geistName(for: weight), fixedSize: size)
    }

    /// Zahlen in Geist: groß leicht (200–300), klein in der gewünschten Stärke.
    static func number(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 60 { return .custom(VelaFontName.ultraLight, fixedSize: size) }
        if size >= 28 { return .custom(VelaFontName.light, fixedSize: size) }
        return .custom(geistName(for: weight), fixedSize: size)
    }

    /// SF Symbol in einer aus dem Layout abgeleiteten Größe.
    static func symbol(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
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

// Hilfs-Modifier: Zahl + Einheit (Einheit ≈ 30 % der Zahl, secondary, gleiche Grundlinie)
struct VelaValue: View {
    let value: String
    let unit: String?
    var font: Font = VelaFont.displayS
    var unitFont: Font = VelaFont.bodyM
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(font).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
            if let unit { Text(unit).font(unitFont).foregroundStyle(VelaColor.textSecondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Abstände (4-pt-Raster) und Layout

enum VelaSpace {
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 20
    static let s6: CGFloat = 24
    static let s8: CGFloat = 32
    static let s10: CGFloat = 40
    static let s12: CGFloat = 48
    static let s16: CGFloat = 64
}

enum VelaLayout {
    static let margin: CGFloat = 20        // Seitenrand
    static let gutter: CGFloat = 12        // Abstand zwischen Karten
    static let sectionGap: CGFloat = 24    // zwischen Abschnitten
    static let hitTarget: CGFloat = 44     // minimales Touch-Target
    static let tabBarHeight: CGFloat = 50  // + Safe Area unten
}

// MARK: - Radien (continuous corners)

enum VelaRadius {
    static let xs: CGFloat = 4     // Balken, Progress
    static let sm: CGFloat = 8     // Badges, Tooltips
    static let md: CGFloat = 12    // Inputs, Segmented außen
    static let lg: CGFloat = 14    // Buttons
    static let xl: CGFloat = 22    // Karten
    static let xxl: CGFloat = 30   // Sheets (oben)
    /// Verschachtelt: innen = außen − Innenabstand
    static func inner(outer: CGFloat, padding: CGFloat) -> CGFloat { max(0, outer - padding) }
}

extension Shape where Self == RoundedRectangle {
    static func vela(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }
}

// MARK: - Elevation (Helligkeit + Haarlinie, Schatten nur Overlay)

enum VelaElevation: Int {
    case base = 0, surface, raised, overlay

    var fill: Color {
        switch self {
        case .base: return VelaColor.bgBase
        case .surface: return VelaColor.bgSurface
        case .raised: return VelaColor.bgRaised
        case .overlay: return VelaColor.bgOverlay
        }
    }
    var stroke: Color {
        switch self {
        case .base: return .clear
        case .surface: return VelaColor.borderSubtle
        case .raised, .overlay: return VelaColor.borderDefault
        }
    }
}

extension View {
    /// Karten-/Flächenstil gemäß Elevation
    func velaSurface(_ e: VelaElevation = .surface, radius: CGFloat = VelaRadius.xl) -> some View {
        self
            .background(e.fill, in: .vela(radius))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(e.stroke, lineWidth: 1))
            .shadow(color: e == .overlay ? .black.opacity(0.55) : .clear, radius: e == .overlay ? 32 : 0, y: e == .overlay ? 24 : 0)
    }

    /// Fokusring 2 pt in focus.ring mit 2 pt Abstand
    func velaFocusRing(_ isFocused: Bool, radius: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: radius + 4, style: .continuous)
                .strokeBorder(isFocused ? VelaColor.focusRing : .clear, lineWidth: 2)
                .padding(-4)
        )
    }
}

// MARK: - Bewegung

enum VelaMotion {
    // Dauern (Sekunden)
    static let instant: Double = 0.10   // Press-Feedback
    static let fast: Double    = 0.16   // Toggle, Farbe, Exit, Zahlen-Crossfade
    static let base: Double    = 0.24   // Segment, Crossfade, Toast
    static let slow: Double    = 0.36   // Chart-Morph, Zeitraumwechsel
    static let reveal: Double  = 0.64   // Skala füllt sich (nur erstes Öffnen am Tag)
    static let moment: Double  = 0.90   // Meilenstein-Choreografie gesamt

    // Kurven
    static let standard = Animation.timingCurve(0.2, 0, 0, 1, duration: base)
    static func standard(_ d: Double) -> Animation { .timingCurve(0.2, 0, 0, 1, duration: d) }
    static func enter(_ d: Double = base) -> Animation { .timingCurve(0.05, 0.7, 0.1, 1, duration: d) }
    static func exit(_ d: Double = fast) -> Animation { .timingCurve(0.3, 0, 0.8, 0.15, duration: d) }
    static let sheet = Animation.spring(response: 0.42, dampingFraction: 0.86)
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.9)
    /// Gleiten (sheet-Kurve als Zeitkurve) – z. B. die Linie der Tab Bar.
    static func glide(_ d: Double) -> Animation { .timingCurve(0.32, 0.72, 0, 1, duration: d) }

    /// Pressed-Skalierung
    static let pressedScale: CGFloat = 0.98
    /// Skala-Reveal: Versatz pro Teilstrich
    static let tickStagger: Double = 0.010
}

// Reduce Motion: Bewegung → Crossfade 160 ms
extension View {
    func velaAnimation<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(VelaReduceMotionAnimation(animation: animation, value: value))
    }
}

private struct VelaReduceMotionAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let animation: Animation
    let value: V
    func body(content: Content) -> some View {
        content.animation(reduce ? .easeInOut(duration: VelaMotion.fast) : animation, value: value)
    }
}

// MARK: - Haptik (Abspielen über Feedback.vela – respektiert hm.settings.haptics)

/// Semantische Haptik-Ereignisse von Vela (DESIGN.md §2.7):
/// .toggle → impact light · .selection → selection · .scrubTick → selection (gedrosselt 40 ms)
/// .confirm → impact rigid · .phaseChange → 2 × impact medium (120 ms Abstand)
/// .holdProgress → soft (steigend, siehe Feedback.holdRamp) · .milestone → success · .error → error
/// Höchstens ein Ereignis je 300 ms (außer Scrubbing).
enum VelaHaptic {
    case toggle, selection, scrubTick, confirm, phaseChange, holdProgress, milestone, error
}

// MARK: - Skala-Geometrie (Signatur)

enum VelaDialSpec {
    static let sweepDegrees: Double = 270          // Start 135°, Ende 405° (Öffnung unten)
    static let dashRatio: Double = 0.24            // Strichbreite / Strichabstand
    /// Anzahl Teilstriche je Größe
    static func ticks(diameter: CGFloat, isStrain: Bool) -> Int {
        if isStrain { return diameter >= 120 ? 43 : 22 }     // 0–21 in 0,5 bzw. 1er-Schritten
        return diameter >= 200 ? 60 : (diameter >= 120 ? 44 : 28)
    }
    /// Strichlänge (radial) je Größe
    static func tickLength(diameter: CGFloat) -> CGFloat {
        diameter >= 200 ? 16 : (diameter >= 120 ? 12 : 7)
    }
}
