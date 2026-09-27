import SwiftUI

/// Die verfügbaren App-Designs (siehe `AppPalette`). "Verspielt" ist die bisherige Designsprache
/// (Creme-Papier, dicke Tinten-Outlines, Sticker-Schatten), "Liquid Glass" ein neues dunkles
/// Glass-Design nach der hochgeladenen Vorlage (App-Liquid-Glass-Design.png): schwebende, blurrige
/// Karten auf fast schwarzem Grund, dünne helle Konturlinien statt dicker Outlines, weiche statt
/// harter Schatten.
///
/// Lebt bewusst hier in `AppPalette.swift` (statt z.B. bei `ThemeStore` in `Models/`), weil diese
/// Datei als einzige der Theme-Logik in BEIDE Xcode-Targets eingebunden ist (App + `HealthWidgets`,
/// siehe project.yml) – die Pausentimer-Live-Aktivität (`RestTimerLiveActivity`, läuft im
/// `HealthWidgets`-Prozess) zeichnet sich ebenfalls mit `AppPalette`-Farben und muss daher dasselbe
/// `AppTheme` kennen und lesen können. Persistiert wird deshalb auch nicht in `UserDefaults.standard`
/// (pro Prozess/Sandbox getrennt), sondern in der App-Group, die App und Widget-Extension dafür teilen.
enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case verspielt
    case liquidGlass

    var id: String { rawValue }

    var label: String {
        switch self {
        case .verspielt: return "Verspielt"
        case .liquidGlass: return "Liquid Glass"
        }
    }

    var subtitle: String {
        switch self {
        case .verspielt: return "Warmes Creme-Papier, dicke Outlines, Sticker-Schatten"
        case .liquidGlass: return "Dunkles Glas, weiche Blur-Flächen, ruhige Animationen"
        }
    }

    var icon: String {
        switch self {
        case .verspielt: return "paintpalette.fill"
        case .liquidGlass: return "drop.fill"
        }
    }

    /// Muss exakt mit der App-Group-ID in beiden `.entitlements`-Dateien übereinstimmen (siehe
    /// `HealthWidgets.entitlements`/`HealthMetricsApp.entitlements`).
    private static let appGroupID = "group.com.example.HealthMetricsApp.shared"
    private static let storageKey = "appTheme"
    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func persisted() -> AppTheme {
        AppTheme(rawValue: sharedDefaults.string(forKey: storageKey) ?? "") ?? .verspielt
    }

    func persist() {
        Self.sharedDefaults.set(rawValue, forKey: Self.storageKey)
    }
}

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

/// Zentrale Design-Token-Sammlung – trägt zwei komplette Designsprachen (siehe `AppTheme`):
/// "Verspielt" (1:1 aus `App-Verspielt.html`: warmes Creme-Papier, dicke Tinten-Umrandungen, harte
/// Versatz-Schatten, Bricolage Grotesque + Inter) und "Liquid Glass" (aus der hochgeladenen Vorlage
/// `App-Liquid-Glass-Design.png`/`App Liquid Glass.dc.html`: fast schwarzer Grund, blurrige
/// Glas-Karten, dünne helle Konturen, weiche Schatten, SF Pro Rounded).
///
/// Bewusst weiterhin als statische Werte statt `@Environment`/`@ObservedObject`: praktisch jede View
/// in der App liest `AppPalette.xxx` direkt (kein Instanz-Objekt wird durchgereicht). `theme` ist ein
/// simpler `static var`, den `ThemeStore` beim Wechsel setzt; `DashboardView` erzwingt danach über
/// `.id(themeStore.current)` einen kompletten Neuaufbau der View-Hierarchie, damit jede
/// `AppPalette.xxx`-Abfrage (Farbe, Radius, Font, …) beim Neu-Rendern den aktuellen Wert sieht – ohne
/// dass jede einzelne View umgeschrieben werden müsste.
enum AppPalette {
    /// Das aktuell aktive Design. Der Default liest direkt aus der App-Group (über `AppTheme.persisted()`),
    /// damit schon der allererste Zugriff – noch vor `ThemeStore.init()` in der App bzw. vor dem ersten
    /// Widget-Rendering in der Extension – den zuletzt gewählten Wert hat.
    static var theme: AppTheme = AppTheme.persisted()

    // MARK: - Flächen

    static var bgApp: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFF6EC")   // Bildschirmhintergrund, warmes Creme
        case .liquidGlass: return Color(hex: "#0A0A0D")  // Fast schwarz, wie in der Vorlage
        }
    }
    static var surface: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFFFFF")
        case .liquidGlass: return Color(hex: "#14141C")
        }
    }
    static var surfaceAlt: Color {
        switch theme {
        case .verspielt: return Color(hex: "#F5F0E8")
        case .liquidGlass: return Color(hex: "#1C1C26")
        }
    }
    static var surfaceAltHover: Color {
        switch theme {
        case .verspielt: return Color(hex: "#F0E6D8")
        case .liquidGlass: return Color(hex: "#24242F")
        }
    }
    static var tabTrackBg: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFEBD6")
        case .liquidGlass: return Color(hex: "#16161F")
        }
    }

    // MARK: - Tinte & Text

    /// Bei "Verspielt" die durchgehende dunkle "Tinten"-Farbe für Text UND Umrandungen. Bei
    /// "Liquid Glass" nur noch die Rolle "Umrandung/Flächen-Tönung" (ein dünner, halbtransparenter
    /// weißer Überzug) – Text bekommt dort mit `textPrimary` bewusst eine eigene, unabhängige Farbe,
    /// da auf dunklem Grund "hell genug zum Lesen" und "dezent genug als Rahmen" nicht mehr dieselbe
    /// Farbe sein können wie im hellen Verspielt-Design.
    static var ink: Color {
        switch theme {
        case .verspielt: return Color(hex: "#241E1A")
        case .liquidGlass: return Color.white.opacity(0.14)
        }
    }
    static var textPrimary: Color {
        switch theme {
        case .verspielt: return ink
        case .liquidGlass: return Color(hex: "#F2F2F5")
        }
    }
    static var textSecondary: Color {
        switch theme {
        case .verspielt: return Color(hex: "#5A5048")
        case .liquidGlass: return Color(hex: "#A7A7B4")
        }
    }
    static var textMuted: Color {
        switch theme {
        case .verspielt: return Color(hex: "#9C9186")
        case .liquidGlass: return Color(hex: "#7A7A88")
        }
    }

    /// Weiche Umrandung für sekundäre/inaktive Elemente (Inputs, inaktive Chips).
    static var border: Color {
        switch theme {
        case .verspielt: return Color(hex: "#DCD3C4")
        case .liquidGlass: return Color.white.opacity(0.10)
        }
    }
    static var borderAccent: Color { border }
    /// Farbe für gestrichelte Trennlinien innerhalb von Listen.
    static var dashedDivider: Color {
        switch theme {
        case .verspielt: return Color(hex: "#EFE6D8")
        case .liquidGlass: return Color.white.opacity(0.08)
        }
    }

    // MARK: - Funktional & Akzent

    static var fillControl: Color {
        switch theme {
        case .verspielt: return Color(hex: "#F0E6D8")
        case .liquidGlass: return Color.white.opacity(0.08)
        }
    }
    static var fillSuccess: Color {
        switch theme {
        case .verspielt: return Color(hex: "#17874B")
        case .liquidGlass: return Color(hex: "#3AD6A8")
        }
    }

    static var accentBlue: Color {
        switch theme {
        case .verspielt: return Color(hex: "#2F5FD1")
        case .liquidGlass: return Color(hex: "#5AA9E6")
        }
    }
    static var accentCoral: Color {
        switch theme {
        case .verspielt: return Color(hex: "#D9531F")
        case .liquidGlass: return Color(hex: "#F0965B")
        }
    }
    static var gold: Color {
        switch theme {
        case .verspielt: return Color(hex: "#A66C00")
        case .liquidGlass: return Color(hex: "#E8B84B")
        }
    }
    static var yellow: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFD84D")
        case .liquidGlass: return Color(hex: "#F5C84C")
        }
    }
    static var purple: Color {
        switch theme {
        case .verspielt: return Color(hex: "#7C5CBF")
        case .liquidGlass: return Color(hex: "#A778E8")
        }
    }
    static var danger: Color { accentCoral }

    static var blue: Color { accentBlue }
    static var teal: Color { fillSuccess }
    static var coral: Color { accentCoral }
    static var success: Color { fillSuccess }
    static var warning: Color { gold }

    // MARK: - Pastell-Tints (Badges, Blobs, Gruppen-Hintergründe)
    // Bei "Liquid Glass" statt heller Pastelltöne (die auf fast schwarzem Grund grell wirken würden)
    // dieselben Akzentfarben stark abgedunkelt/transparent – liest sich als "getönte Glasfläche".

    static var tintBlue: Color {
        switch theme {
        case .verspielt: return Color(hex: "#DCEFFF")
        case .liquidGlass: return accentBlue.opacity(0.16)
        }
    }
    static var tintGreen: Color {
        switch theme {
        case .verspielt: return Color(hex: "#D9F5E4")
        case .liquidGlass: return fillSuccess.opacity(0.16)
        }
    }
    static var tintCoral: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFE3D3")
        case .liquidGlass: return accentCoral.opacity(0.16)
        }
    }
    static var tintPeach: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFEBD6")
        case .liquidGlass: return gold.opacity(0.14)
        }
    }
    static var tintPurple: Color {
        switch theme {
        case .verspielt: return Color(hex: "#EDE4FA")
        case .liquidGlass: return purple.opacity(0.16)
        }
    }
    static var tintCream: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFF9F0")
        case .liquidGlass: return Color.white.opacity(0.06)
        }
    }

    // Nested "Detail aufgeklappt"-Panels (Schlaf/Erholung/Belastung).
    static var detailSleepBg: Color {
        switch theme {
        case .verspielt: return Color(hex: "#F5FAFF")
        case .liquidGlass: return accentBlue.opacity(0.08)
        }
    }
    static var detailRecoveryBg: Color {
        switch theme {
        case .verspielt: return Color(hex: "#F2FBF6")
        case .liquidGlass: return fillSuccess.opacity(0.08)
        }
    }
    static var detailStrainBg: Color {
        switch theme {
        case .verspielt: return Color(hex: "#FFF3EC")
        case .liquidGlass: return accentCoral.opacity(0.08)
        }
    }

    // MARK: - Form

    static var radiusCard: CGFloat {
        switch theme {
        case .verspielt: return 26
        case .liquidGlass: return 28
        }
    }
    static var radiusInner: CGFloat {
        switch theme {
        case .verspielt: return 18
        case .liquidGlass: return 20
        }
    }
    static let radiusItem: CGFloat = 16
    static let radiusPill: CGFloat = 999

    /// Bei "Liquid Glass" bewusst dünner: dicke, voll deckende Konturen passen nicht zum
    /// Glas-Look – dort übernimmt die Transparenz von `ink`/`border` den optischen Rest.
    static var borderWidthCard: CGFloat {
        switch theme {
        case .verspielt: return 2.5
        case .liquidGlass: return 1.25
        }
    }
    static var borderWidthItem: CGFloat {
        switch theme {
        case .verspielt: return 2
        case .liquidGlass: return 1
        }
    }
    static var borderWidthThin: CGFloat {
        switch theme {
        case .verspielt: return 1.5
        case .liquidGlass: return 0.75
        }
    }

    // MARK: - Typografie

    /// "Verspielt": Bricolage Grotesque (gebündelte Schriftstärken). "Liquid Glass": SF Pro Rounded
    /// (System-Font, `design: .rounded`) – keine zusätzlichen Font-Dateien nötig, und exakt die
    /// Schriftfamilie, die Apples eigenes Liquid-Glass-Design verwendet.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        switch theme {
        case .verspielt:
            let name: String
            switch weight {
            case .black, .heavy: name = "BricolageGrotesque-ExtraBold"
            case .bold: name = "BricolageGrotesque-Bold"
            case .semibold: name = "BricolageGrotesque-SemiBold"
            default: name = "BricolageGrotesque-Medium"
            }
            return .custom(name, size: size)
        case .liquidGlass:
            return .system(size: size, weight: weight, design: .rounded)
        }
    }

    /// "Verspielt": Inter. "Liquid Glass": SF Pro Rounded, wie `display`, nur mit typischerweise
    /// geringerem Gewicht für Fließtext.
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        switch theme {
        case .verspielt:
            let name: String
            switch weight {
            case .bold, .heavy, .black: name = "Inter-Bold"
            case .semibold: name = "Inter-SemiBold"
            case .medium: name = "Inter-Medium"
            default: name = "Inter-Regular"
            }
            return .custom(name, size: size)
        case .liquidGlass:
            return .system(size: size, weight: weight, design: .rounded)
        }
    }
}

/// Der zentrale Karten-Baustein des Designs. "Verspielt": weiße Fläche, dicke Tinten-Umrandung,
/// harter Versatz-Schatten ohne Weichzeichnung (SwiftUI zeichnet bei `radius: 0` einen scharfkantigen
/// Silhouetten-Versatz statt eines weichen Schattens – genau der "Sticker"-Effekt aus dem Mockup).
/// "Liquid Glass": `.ultraThinMaterial` (echter System-Blur) unter einer dunklen Tönung, dünne
/// helle Verlaufs-Kontur (simuliert einen Lichtreflex an der oberen Kante) statt fester Umrandung,
/// weicher schwarzer Schatten für schwebende Tiefe statt hartem Versatz.
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 22
    var cornerRadius: CGFloat = AppPalette.radiusCard
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        switch AppPalette.theme {
        case .verspielt:
            content
                .padding(padding)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthCard)
                )
                // Ohne compositingGroup() rendert SwiftUI den Schatten nicht für die fertig
                // zusammengesetzte Karte als eine Fläche, sondern für JEDES Kind-Element einzeln
                // (Text, Ring, Hintergrund getrennt) – dadurch bekam z.B. jeder Buchstabe seinen
                // eigenen kleinen Schatten-Klon, was wie doppelte/verwaschene Schrift aussah.
                // compositingGroup() zwingt SwiftUI, erst alles zu einer Ebene zusammenzufassen,
                // bevor der Schatten berechnet wird.
                .compositingGroup()
                .shadow(color: AppPalette.ink, radius: 0, x: shadowOffset, y: shadowOffset)
        case .liquidGlass:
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
                }
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.24), Color.white.opacity(0.04)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: AppPalette.borderWidthCard
                        )
                )
                .compositingGroup()
                .shadow(color: .black.opacity(0.5), radius: 20, x: 0, y: 10)
        }
    }
}

extension View {
    func playfulCard(padding: CGFloat = 22, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    /// Kleiner Schatten für Buttons/Chips außerhalb von `playfulCard` (z.B. die drei Metrik-Ringe).
    /// "Verspielt": scharfkantiger Versatz im 3pt-Mockup-Maß. "Liquid Glass": weicher, dezenter
    /// Schwebe-Schatten. `compositingGroup()` aus demselben Grund wie in `PlayfulCardStyle`.
    @ViewBuilder
    func playfulShadow(offset: CGFloat = 3) -> some View {
        switch AppPalette.theme {
        case .verspielt:
            compositingGroup().shadow(color: AppPalette.ink, radius: 0, x: offset, y: offset)
        case .liquidGlass:
            compositingGroup().shadow(color: .black.opacity(0.4), radius: offset * 3, x: 0, y: offset)
        }
    }
}

// MARK: - Animationen

extension Animation {
    /// Der durchgängige Auf-/Zuklapp-/Statuswechsel-Übergang. "Verspielt": spürbares, kurzes
    /// Überschwingen (Feder), passend zum handgemachten Sticker-Look. "Liquid Glass": eine ruhige,
    /// nicht-federnde Kurve (`cubic-bezier(.22,1,.36,1)`, 1:1 aus der Vorlage übernommen) – wirkt
    /// "flüssig" statt "hüpfend", wie es zu schwebenden Glasflächen passt.
    static var playful: Animation {
        switch AppPalette.theme {
        case .verspielt: return .spring(response: 0.45, dampingFraction: 0.72)
        case .liquidGlass: return .timingCurve(0.22, 1, 0.36, 1, duration: 0.5)
        }
    }
    /// Für kleinere, schnellere Wechsel (Checkmarks, Chips, Ring-Fortschritt).
    static var playfulQuick: Animation {
        switch AppPalette.theme {
        case .verspielt: return .spring(response: 0.32, dampingFraction: 0.62)
        case .liquidGlass: return .timingCurve(0.22, 1, 0.36, 1, duration: 0.32)
        }
    }
}

/// Button-Stil mit spürbarem Druckgefühl: beim Antippen minimal schrumpfen, dann zurückfedern/
/// -gleiten – ersetzt `.buttonStyle(.plain)` praktisch überall in der App. "Liquid Glass" nutzt
/// dieselbe sanfte Kurve wie `Animation.playful` statt einer Sprungfeder, damit sich Taps zum Rest
/// der ruhigeren Glas-Animationen passend anfühlen.
struct PlayfulPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(
                AppPalette.theme == .liquidGlass
                    ? .timingCurve(0.22, 1, 0.36, 1, duration: 0.3)
                    : .spring(response: 0.28, dampingFraction: 0.55),
                value: configuration.isPressed
            )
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

    /// Für aufklappbare Inhalte (Detail-Panels, Kategorie-/Rezept-Zeilen, …). "Verspielt": von oben
    /// hereinrutschen + einblenden. "Liquid Glass": aus dem Unscharfen "materialisieren" (Weichzeichner
    /// + leichtes Herauswachsen statt Verschieben) – wirkt eher wie Licht, das durch Glas scharf wird,
    /// als wie ein physisches Reinschieben, passend zum ruhigeren Glas-Vibe.
    static var playfulExpand: AnyTransition {
        switch AppPalette.theme {
        case .verspielt:
            return .opacity.combined(with: .move(edge: .top))
        case .liquidGlass:
            return .modifier(
                active: LiquidRevealModifier(blur: 14, opacity: 0, scale: 0.94),
                identity: LiquidRevealModifier(blur: 0, opacity: 1, scale: 1)
            )
        }
    }
}

/// Träger-Modifier für `AnyTransition.playfulExpand` im Liquid-Glass-Fall.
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
