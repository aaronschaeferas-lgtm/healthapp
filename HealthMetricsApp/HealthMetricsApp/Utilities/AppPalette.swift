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

/// Zentrale Design-Token-Sammlung – EIN einziges, festes dunkles Glas-Design (kein Theme-Umschalter
/// mehr: das frühere helle "Verspielt"-Design wurde komplett entfernt). 1:1 nach der vom Nutzer
/// bereitgestellten Referenzvorlage für die "Ziele"-Karte umgesetzt (fast schwarzer Grund, blurrige
/// Glas-Karten, dünne helle Konturen, weiche Schatten, SF Pro Rounded, sattere Akzentfarben mit
/// hell/dunkel-Verlaufspaaren für Ringe/Balken/Buttons).
///
/// Lebt bewusst hier (statt z.B. in `Models/`), weil diese Datei als einzige der Design-Tokens in BEIDE
/// Xcode-Targets eingebunden ist (App + `HealthWidgets`, siehe project.yml) – die Pausentimer-
/// Live-Aktivität (`RestTimerLiveActivity`, läuft im `HealthWidgets`-Prozess) zeichnet sich ebenfalls mit
/// diesen Farben. Da es nur noch EIN Design gibt, sind alle Werte feste Konstanten statt eines
/// theme-abhängigen `switch` – keine Synchronisierung zwischen App und Widget-Extension mehr nötig
/// (früher über eine App-Group-UserDefaults, siehe Git-Historie).
enum AppPalette {
    // MARK: - Flächen

    static let bgApp = Color(hex: "#0A0A0D")
    static let surface = Color(hex: "#14141C")
    static let surfaceAlt = Color(hex: "#1C1C26")
    static let surfaceAltHover = Color(hex: "#24242F")
    static let tabTrackBg = Color(hex: "#16161F")

    // MARK: - Tinte & Text

    /// Nur noch die Rolle "Umrandung/Flächen-Tönung" (ein dünner, halbtransparenter weißer Überzug) –
    /// Text hat mit `textPrimary` eine eigene, unabhängige Farbe.
    static let ink = Color.white.opacity(0.14)
    static let textPrimary = Color(hex: "#F2F2F5")
    static let textSecondary = Color(hex: "#A7A7B4")
    static let textMuted = Color(hex: "#7A7A88")

    /// Weiche Umrandung für sekundäre/inaktive Elemente (Inputs, inaktive Chips).
    static let border = Color.white.opacity(0.10)
    static let borderAccent = border
    /// Farbe für gestrichelte Trennlinien innerhalb von Listen.
    static let dashedDivider = Color.white.opacity(0.08)

    // MARK: - Funktional & Akzent
    // Die drei Haupt-Akzentfarben (Grün/Blau/Orange) jeweils als hell/dunkel-Paar für Verlaufsfüllungen
    // (Ringe, Balken, primäre Buttons, siehe `.gradient`/`.buttonGradient` unten) – exakt dieselben Töne,
    // mit denen die Referenzvorlage auch Recovery/Sleep/Strain sowie Gewicht/Schritte/Kalorien einfärbt.

    static let fillControl = Color.white.opacity(0.08)

    static let fillSuccess = Color(hex: "#5CF0C0")
    static let fillSuccessDark = Color(hex: "#1F9C74")

    static let accentBlue = Color(hex: "#8FD4FF")
    static let accentBlueDark = Color(hex: "#4A87C4")

    static let accentCoral = Color(hex: "#FDB27E")
    static let accentCoralDark = Color(hex: "#D9702E")

    /// Eigenständig von `accentCoral`/`danger` (das bleibt für Budget/Warn-Kontexte unverändert) – ein
    /// echtes Rot speziell für die Vitalzeichen-Statusanzeige (`VitalStatusState`): rot, wenn ein Wert in
    /// die für diese Metrik schlechtere Richtung vom persönlichen Normalbereich abweicht.
    static let accentRed = Color(hex: "#FF6B6B")
    static let accentRedDark = Color(hex: "#D64545")

    static let gold = Color(hex: "#E8B84B")
    static let yellow = Color(hex: "#F5C84C")
    static let purple = Color(hex: "#A778E8")

    static var danger: Color { accentCoral }
    static var blue: Color { accentBlue }
    static var teal: Color { fillSuccess }
    static var coral: Color { accentCoral }
    static var success: Color { fillSuccess }
    static var warning: Color { gold }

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

    // MARK: - Pastell-Tints (Badges, Blobs, Gruppen-Hintergründe)
    // Statt heller Pastelltöne (die auf fast schwarzem Grund grell wirken würden) dieselben
    // Akzentfarben stark abgedunkelt/transparent – liest sich als "getönte Glasfläche".

    static var tintBlue: Color { accentBlue.opacity(0.16) }
    static var tintGreen: Color { fillSuccess.opacity(0.16) }
    static var tintCoral: Color { accentCoral.opacity(0.16) }
    static var tintPeach: Color { gold.opacity(0.14) }
    static var tintPurple: Color { purple.opacity(0.16) }
    static let tintCream = Color.white.opacity(0.06)

    // Nested "Detail aufgeklappt"-Panels (Schlaf/Erholung/Belastung).
    static var detailSleepBg: Color { accentBlue.opacity(0.08) }
    static var detailRecoveryBg: Color { fillSuccess.opacity(0.08) }
    static var detailStrainBg: Color { accentCoral.opacity(0.08) }

    // MARK: - Form
    // Radius/Schatten 1:1 aus der Referenzvorlage (siehe `PlayfulCardStyle` unten) – gilt jetzt für
    // jede Karte in der App, nicht mehr nur für die Ziele-Karte.

    static let radiusCard: CGFloat = 30
    static let radiusInner: CGFloat = 20
    static let radiusItem: CGFloat = 16
    static let radiusPill: CGFloat = 999

    static let borderWidthCard: CGFloat = 1
    static let borderWidthItem: CGFloat = 1
    static let borderWidthThin: CGFloat = 0.75

    // MARK: - Typografie
    // SF Pro Rounded (System-Font, `design: .rounded`) – keine zusätzlichen Font-Dateien nötig.

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// Der zentrale Karten-Baustein des Designs: `.ultraThinMaterial` (echter System-Blur) unter einer
/// dunklen Tönung, oben ein heller angelaufener Rand (wirkt wie ein Lichtreflex an der oberen Kante,
/// asymmetrisch: oben heller als an den Seiten/unten – 1:1 aus der Referenzvorlage), weicher schwarzer
/// Schatten für schwebende Tiefe.
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 22
    var cornerRadius: CGFloat = AppPalette.radiusCard
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(AppPalette.surface.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.1), Color.white.opacity(0.02)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                    )
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.32), Color.white.opacity(0.14)],
                            startPoint: .top, endPoint: .bottom
                        ),
                        lineWidth: AppPalette.borderWidthCard
                    )
            )
            .compositingGroup()
            .shadow(color: .black.opacity(0.45), radius: 17, x: 0, y: 12)
    }
}

extension View {
    func playfulCard(padding: CGFloat = 22, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    /// Kleiner, weicher Schwebe-Schatten für Buttons/Chips außerhalb von `playfulCard` (z.B. die drei
    /// Metrik-Ringe). `compositingGroup()` aus demselben Grund wie in `PlayfulCardStyle`.
    func playfulShadow(offset: CGFloat = 3) -> some View {
        compositingGroup().shadow(color: .black.opacity(0.4), radius: offset * 3, x: 0, y: offset)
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
}

/// Button-Stil mit spürbarem Druckgefühl: beim Antippen minimal schrumpfen, dann sanft zurückgleiten –
/// ersetzt `.buttonStyle(.plain)` praktisch überall in der App.
struct PlayfulPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.3), value: configuration.isPressed)
    }
}

extension View {
    func playfulPress(scale: CGFloat = 0.94) -> some View {
        buttonStyle(PlayfulPressStyle(scale: scale))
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
