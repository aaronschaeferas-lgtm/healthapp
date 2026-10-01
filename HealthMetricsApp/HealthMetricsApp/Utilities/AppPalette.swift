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

/// Zentrale Design-Token-Sammlung – EIN einziges, festes dunkles Design. Seit dem Premium-Update
/// (siehe `CLAUDE_CODE_BRIEFING.md` im Handoff-Paket) mit den dort festgelegten Tokens: fast schwarzer
/// Grund (#08080B), leicht aufgehellte Glas-Karten statt Material-Blur, Manrope als Schrift, große
/// Zahlen dünn statt fett und genau EINE Farbe pro Kennzahl (Erholung grün, Schlaf blau, Belastung
/// coral, Stress lila).
///
/// Lebt bewusst hier (statt z.B. in `Models/`), weil diese Datei als einzige der Design-Tokens in BEIDE
/// Xcode-Targets eingebunden ist (App + `HealthWidgets`, siehe project.yml) – die Live-Aktivitäten
/// (laufen im `HealthWidgets`-Prozess) zeichnen sich ebenfalls mit diesen Farben. Die Manrope-Dateien
/// liegen nur im App-Bundle; im Widget-Prozess fällt `Font.custom` automatisch auf die Systemschrift
/// zurück (Widgets/Live Activity sind laut Briefing nicht Teil des Updates).
enum AppPalette {
    // MARK: - Flächen

    static let bgApp = Color(hex: "#08080B")
    static let surface = Color(hex: "#14141C")
    static let surfaceAlt = Color(hex: "#1C1C26")
    static let surfaceAltHover = Color(hex: "#24242F")
    static let tabTrackBg = Color(hex: "#16161F")

    // MARK: - Tinte & Text

    /// Nur noch die Rolle "Umrandung/Flächen-Tönung" (ein dünner, halbtransparenter weißer Überzug) –
    /// Text hat mit `textPrimary` eine eigene, unabhängige Farbe.
    static let ink = Color.white.opacity(0.14)
    static let textPrimary = Color(hex: "#F4F4F6")
    /// Sekundärtext, Labels.
    static let textSecondary = Color(hex: "#A9A9B6")
    /// Achsen, Einheiten – bewusst nicht dunkler (Kontrast ≥ 4.5:1 auf dem App-Hintergrund).
    static let textMuted = Color(hex: "#8A8A98")

    /// Weiche Umrandung für sekundäre/inaktive Elemente (Inputs, inaktive Chips).
    static let border = Color.white.opacity(0.10)
    static let borderAccent = border
    /// Farbe für gestrichelte Trennlinien innerhalb von Listen.
    static let dashedDivider = Color.white.opacity(0.08)
    /// Kartenrand (`--line`) und leichte Flächen-Tönung (`--fill`) aus dem Premium-Briefing.
    static let line = Color.white.opacity(0.075)
    static let fill = Color.white.opacity(0.06)

    // MARK: - Funktional & Akzent
    // Die drei Haupt-Akzentfarben (Grün/Blau/Orange) jeweils als hell/dunkel-Paar. Seit dem Premium-Update
    // sind Balken einfarbig (kein Verlauf mehr) – die dunklen Töne bleiben für bestehende Stellen erhalten.

    static let fillControl = Color.white.opacity(0.08)

    /// Erholung, positiv, Primär-CTA.
    static let fillSuccess = Color(hex: "#5CF0C0")
    static let fillSuccessDark = Color(hex: "#1F9C74")

    /// Schlaf, "über Normal (gut)".
    static let accentBlue = Color(hex: "#8FD4FF")
    static let accentBlueDark = Color(hex: "#4A87C4")

    /// Belastung.
    static let accentCoral = Color(hex: "#FDB27E")
    static let accentCoralDark = Color(hex: "#D9702E")

    /// Warnung, Zone 5, "über Normal (schlecht)" – eigenständig von `accentCoral`/`danger`.
    static let accentRed = Color(hex: "#FF7A7A")
    static let accentRedDark = Color(hex: "#D64545")

    /// Stress (neu mit dem Premium-Update), außerdem REM-Schlaf.
    static let lilac = Color(hex: "#B79CF0")

    /// Körperalter (Champagner, Teil 3).
    static let age = Color(hex: "#F2D492")

    /// Neutral-negativ, mittlere Zone.
    static let gold = Color(hex: "#E8B84B")
    static let yellow = Color(hex: "#F5C84C")
    /// Früher ein eigenes Violett – jetzt identisch mit `lilac`, damit REM/Stress überall gleich aussehen.
    static var purple: Color { lilac }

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

    static let radiusCard: CGFloat = 28
    static let radiusInner: CGFloat = 20
    /// Innere Kacheln/Zeilen (`.subTile()`).
    static let radiusSub: CGFloat = 18
    static let radiusItem: CGFloat = 16
    static let radiusPill: CGFloat = 999

    static let borderWidthCard: CGFloat = 1
    static let borderWidthItem: CGFloat = 1
    static let borderWidthThin: CGFloat = 0.75

    // MARK: - Typografie
    // Manrope (Resources/Fonts, per UIAppFonts registriert) in sieben festen Schnitten. `fixedSize`,
    // damit sich die Größen wie bisher mit `.system(size:)` NICHT mit der dynamischen Schriftgröße
    // verändern (das Layout ist auf feste Größen ausgelegt).

    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(manropeName(for: weight), fixedSize: size)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        font(size, weight)
    }
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        font(size, weight)
    }

    /// `.heavy`/`.black` werden bewusst eine Stufe leichter abgebildet: große Zahlen dünn statt fett.
    private static func manropeName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin: return "Manrope-ExtraLight"
        case .light: return "Manrope-Light"
        case .medium: return "Manrope-Medium"
        case .semibold: return "Manrope-SemiBold"
        case .bold, .heavy: return "Manrope-Bold"
        case .black: return "Manrope-ExtraBold"
        default: return "Manrope-Regular"
        }
    }
}

/// Der zentrale Karten-Baustein (`.card` aus dem Briefing): Radius 28, leicht aufgehellte Fläche
/// (Verlauf weiß 6 % → 2,2 %), 1-pt-Rand mit etwas hellerer Oberkante (statt der früheren harten,
/// hellen Kante) und ein weicher, nach unten versetzter Schatten.
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = AppPalette.radiusCard
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background {
                shape
                    .fill(AppPalette.bgApp.opacity(0.55))
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.06), Color.white.opacity(0.022)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                    )
                    .shadow(color: .black.opacity(0.55), radius: 20, x: 0, y: 18)
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.14), AppPalette.line, AppPalette.line],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: AppPalette.borderWidthCard
                )
            )
    }
}

/// Innere Kachel/Zeile (`.sub` aus dem Briefing): Radius 18, weiß 3,5 %, Rand weiß 6 %.
struct SubTileStyle: ViewModifier {
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = AppPalette.radiusSub

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(Color.white.opacity(0.035), in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }
}

extension View {
    func playfulCard(padding: CGFloat = 20, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    func subTile(padding: CGFloat = 14, cornerRadius: CGFloat = AppPalette.radiusSub) -> some View {
        modifier(SubTileStyle(padding: padding, cornerRadius: cornerRadius))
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

extension View {
    func playfulPress(scale: CGFloat = 0.97) -> some View {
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
