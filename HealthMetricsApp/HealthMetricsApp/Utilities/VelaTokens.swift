//
//  VelaTokens.swift
//  Vela Design System 1.0 – Farben, Schrift, Abstände, Radien, Tiefe, Bewegung, Haptik.
//
//  Nachtgold (Phase 1): Farben und Schrift sind auf Nachtgold umgelenkt (`NachtgoldTokens.swift`): warmes
//  Fast-Schwarz statt Ink, Gold statt Chalk als Primäraktion, Jade statt Tide, Kupfer statt Ember, SF Pro statt
//  Geist. So sehen noch nicht umgebaute Screens schon nach Nachtgold aus. Neue Views nutzen direkt NG*-Tokens;
//  diese Datei entfällt am Ende des Umbaus.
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
    // Ink – Flächen (Nachtgold: ground, surface und warme Stufen darüber)
    static let ink0 = Color(velaHex: 0x0C0A08)
    static let ink1 = Color(velaHex: 0x181512)
    static let ink2 = Color(velaHex: 0x211D19)
    static let ink3 = Color(velaHex: 0x2A2520)
    static let ink4 = Color(velaHex: 0x36302A)
    static let ink5 = Color(velaHex: 0x443D36)
    // Chalk – Text (Nachtgold: ink, ink-muted und warme Abstufungen)
    static let chalk100 = Color(velaHex: 0xF7F3EC)
    static let chalk70  = Color(velaHex: 0xA39D95)
    static let chalk55  = Color(velaHex: 0x8D8A85)
    static let chalk40  = Color(velaHex: 0x6B6661)
    static let chalk30  = Color(velaHex: 0x514C47)
    // Tide → Jade (Erholung, erledigt)
    static let tide300 = Color(velaHex: 0xA6E3C6)
    static let tide400 = Color(velaHex: 0x7FCFAB)
    static let tide600 = Color(velaHex: 0x51806A)
    static let tide800 = Color(velaHex: 0x293B31)
    static let tide900 = Color(velaHex: 0x1D2820)
    // Ember → Kupfer (Belastung, Training)
    static let ember300 = Color(velaHex: 0xF0A57C)
    static let ember400 = Color(velaHex: 0xE08A5A)
    static let ember600 = Color(velaHex: 0x8B5739)
    static let ember800 = Color(velaHex: 0x412A1C)
    static let ember900 = Color(velaHex: 0x2C1D14)
    // Stone – Mitte · Critical → alert (nur auffällige Werte und Fehler)
    static let stone400 = Color(velaHex: 0xBDB6A6)
    static let stone800 = Color(velaHex: 0x37342D)
    static let critical400 = Color(velaHex: 0xEE6F6A)
    static let critical900 = Color(velaHex: 0x2E1917)
}

// MARK: - Semantische Farben

enum VelaColor {
    private typealias P = VelaPrimitive

    // Hintergrund / Ebenen (elevation 0–3)
    static let bgBase    = P.ink0          // App-Hintergrund (ground)
    static let bgSurface = P.ink1          // Karten, Listen
    static let bgRaised  = P.ink2          // Inputs, Elemente auf Karten
    static let bgOverlay = P.ink3          // Sheets, Toasts, aktives Segment
    static let bgPressed = P.ink4          // Pressed, leere Teilstriche
    static let bgLive    = Color.black     // nur Live-Workout (OLED)

    // Linien
    static let borderSubtle  = NGColor.hairline
    static let borderDefault = Color(ngRed: 255, 240, 215, 0.12)
    static let borderStrong  = NGColor.hairlineStrong

    // Text (alle ≥ 4,5:1 auf base/surface/raised; tertiary nicht auf overlay < 4,7)
    static let textPrimary   = P.chalk100
    static let textSecondary = P.chalk70
    static let textTertiary  = P.chalk55
    static let textDisabled  = P.chalk30
    static let textInverse   = NGColor.onGold // auf der Primärfläche (Gold)

    // Interaktion
    static let actionPrimary        = NGColor.gold        // Primary Button, Toggle an (Nachtgold: Gold)
    static let actionPrimaryPressed = NGColor.goldPressed
    static let focusRing            = NGColor.focus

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
    static let dataGrid     = Color(ngRed: 247, 243, 236, 0.05) // Rasterlinien
    static let dataBaseline = Color(ngRed: 247, 243, 236, 0.14) // Nulllinie
    static let dataTickEmpty = P.ink4                   // leere Skala-Striche
    static let normalBand   = Color(ngRed: 247, 243, 236, 0.07)   // persönlicher Normalbereich (neutral)
    static let normalBandEdge = NGColor.rangeNormal
    static let targetBand   = P.ember400.opacity(0.08)  // Zielbereich Belastung

    // Herzfrequenzzonen (Nachtgold: Kupfer wird von Zone 1 bis 5 kräftiger; Zonennummer immer mit anzeigen)
    static let zone1 = NGColor.pulseZones[0]
    static let zone2 = NGColor.pulseZones[1]
    static let zone3 = NGColor.pulseZones[2]
    static let zone4 = NGColor.pulseZones[3]
    static let zone5 = NGColor.pulseZones[4]
    static let zones: [Color] = [zone1, zone2, zone3, zone4, zone5]

    // Schlafphasen
    static let sleepDeep  = NGColor.stageDeep
    static let sleepCore  = NGColor.stageCore
    static let sleepREM   = NGColor.stageRem
    static let sleepAwake = NGColor.stageAwake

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

// MARK: - Typografie (Nachtgold: SF Pro, Dynamic Type über UIFontMetrics, siehe `NGFont`)

enum VelaFont {
    // Kennzahlen – immer .monospacedDigit() (tabellarische Ziffern) anwenden. Große Zahlen dünn wie auf einem
    // Zifferblatt; sie folgen Dynamic Type wie bisher (relativ zu largeTitle bzw. title).
    static var displayLive: Font { scaled(112, 200, .largeTitle) } // Live-Workout
    static var displayXL: Font { scaled(88, 200, .largeTitle) }    // Hero-Score
    static var displayL: Font { scaled(64, 200, .largeTitle) }     // Readout Detail
    static var displayM: Font { scaled(48, 300, .title1) }         // Begleitwert live
    static var displayS: Font { scaled(36, 300, .title1) }         // Metrik-Karte
    // Struktur (Nachtgold: Titel kräftig, Hierarchie über Größe und Gewicht)
    static var titleL: Font { scaled(30, 700, .largeTitle) }  // Screen-Titel
    static var titleM: Font { scaled(20, 650, .title3) }      // Abschnitt, Sheet
    static var titleS: Font { scaled(17, 600, .headline) }    // Karten-Titel, Button L
    static var bodyL: Font { scaled(17, 400, .body) }
    static var bodyM: Font { scaled(15, 400, .subheadline) }
    static var label: Font { scaled(13, 600, .footnote) }
    static var caption: Font { scaled(12, 400, .caption1) }
    static var micro: Font { scaled(11, 600, .caption2) }     // Achsen
    static var tab: Font { scaled(10, 600, .caption2) }

    /// Systemschrift in der zur aktuellen Schriftgröße skalierten Größe.
    private static func scaled(_ size: CGFloat, _ weight: CGFloat, _ style: UIFont.TextStyle) -> Font {
        let scaledSize = UIFontMetrics(forTextStyle: style).scaledValue(for: size)
        return Font(NGFont.uiFont(size: scaledSize, weight: weight, tabular: size >= 34))
    }

    /// Eigene Größe mit Dynamic Type (früher `Font.custom(Geist…, size:relativeTo:)`); `weight` als CSS-Gewicht.
    static func scaled(_ size: CGFloat, weight: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        scaled(size, weight, uiTextStyle(style))
    }

    private static func uiTextStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }

    /// Laufweite in pt für die Display-Stufen (SwiftUI .tracking)
    static func tracking(forSize size: CGFloat) -> CGFloat {
        switch size {
        case 100...: return -0.055 * size
        case 70..<100: return -0.05 * size
        case 40..<70: return -0.045 * size
        case 30..<40: return -0.025 * size
        case 20..<30: return -0.02 * size
        default: return 0
        }
    }

    // Größen, die sich aus dem Layout ergeben (Ringe, Live Activity, Avatare): fest, ohne Dynamic Type.
    // Für alles mit fester Stufe gelten die Text-Stile oben.

    /// Wörter in der Systemschrift; ab 34 pt als Kennzahl (`number`).
    static func sized(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 34 { return number(size, weight) }
        return .system(size: size, weight: weight)
    }

    /// Zahlen: groß dünn (200–300), klein in der gewünschten Stärke.
    static func number(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if size >= 60 { return NGFont.fixed(size, weight: 200) }
        if size >= 28 { return NGFont.fixed(size, weight: 300) }
        return .system(size: size, weight: weight)
    }

    /// SF Symbol in einer aus dem Layout abgeleiteten Größe.
    static func symbol(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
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
