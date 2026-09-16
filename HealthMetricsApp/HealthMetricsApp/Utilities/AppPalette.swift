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

/// "Verspielt"-Designsprache – 1:1 aus dem Design-Mockup (`App-Verspielt.html`) übernommen: warmes
/// Creme-Papier, dicke Tinten-Umrandungen, harte Versatz-Schatten (kein Blur), Bricolage Grotesque für
/// Überschriften + Inter für Fließtext. Bewusst weiterhin nicht Light/Dark-adaptiv (wie zuvor) – das
/// Mockup definiert nur ein einziges, warmes Erscheinungsbild.
enum AppPalette {
    // MARK: - Flächen

    static let bgApp = Color(hex: "#FFF6EC")              // Bildschirmhintergrund, warmes Creme
    static let surface = Color(hex: "#FFFFFF")             // Kartenfläche
    static let surfaceAlt = Color(hex: "#F5F0E8")          // Verschachtelte Fläche (z.B. Zeilen, Pending-Listen)
    static let surfaceAltHover = Color(hex: "#F0E6D8")     // Etwas dunklere verschachtelte Fläche
    static let tabTrackBg = Color(hex: "#FFEBD6")          // Hintergrund des Tab-/Segment-Switchers

    // MARK: - Tinte & Text

    /// Die durchgehende "Tinten"-Farbe für Text UND Umrandungen – das zentrale Signaturelement dieses
    /// Designs (dicke, dunkle Outlines statt Schatten/Trennlinien wie zuvor).
    static let ink = Color(hex: "#241E1A")
    static let textPrimary = ink
    static let textSecondary = Color(hex: "#5A5048")
    static let textMuted = Color(hex: "#9C9186")

    /// Weiche Beige-Umrandung für sekundäre/inaktive Elemente (Inputs, inaktive Chips).
    static let border = Color(hex: "#DCD3C4")
    static let borderAccent = border
    /// Farbe für gestrichelte Trennlinien innerhalb von Listen (ersetzt die frühere durchgezogene Linie).
    static let dashedDivider = Color(hex: "#EFE6D8")

    // MARK: - Funktional & Akzent

    static let fillControl = Color(hex: "#F0E6D8")         // Ring-/Balken-Hintergrund (unbefüllt)
    static let fillSuccess = Color(hex: "#17874B")         // Erledigt/trainiert/positiv – kräftiges Grün

    static let accentBlue = Color(hex: "#2F5FD1")
    static let accentCoral = Color(hex: "#D9531F")
    static let gold = Color(hex: "#A66C00")                // "Achtung"/verschlechtert, "Wenig"-Status
    static let yellow = Color(hex: "#FFD84D")               // Verspielter Akzent: "+"-Buttons, Balkendiagramme
    static let purple = Color(hex: "#7C5CBF")
    static let danger = accentCoral

    static let blue = accentBlue
    static let teal = fillSuccess
    static let coral = accentCoral
    static let success = fillSuccess
    static let warning = gold

    // MARK: - Pastell-Tints (Badges, Blobs, Gruppen-Hintergründe)

    static let tintBlue = Color(hex: "#DCEFFF")
    static let tintGreen = Color(hex: "#D9F5E4")
    static let tintCoral = Color(hex: "#FFE3D3")
    static let tintPeach = Color(hex: "#FFEBD6")
    static let tintPurple = Color(hex: "#EDE4FA")
    static let tintCream = Color(hex: "#FFF9F0")

    // Sehr helle Panel-Hintergründe für die aufgeklappten Schlaf-/Erholungs-/Belastungs-Details.
    static let detailSleepBg = Color(hex: "#F5FAFF")
    static let detailRecoveryBg = Color(hex: "#F2FBF6")
    static let detailStrainBg = Color(hex: "#FFF3EC")

    // MARK: - Form

    static let radiusCard: CGFloat = 26
    /// Verschachtelte "Detail aufgeklappt"-Panels (Schlaf/Erholung/Belastung, Monatsgruppen).
    static let radiusInner: CGFloat = 18
    static let radiusItem: CGFloat = 16
    static let radiusPill: CGFloat = 999

    static let borderWidthCard: CGFloat = 2.5
    static let borderWidthItem: CGFloat = 2
    static let borderWidthThin: CGFloat = 1.5

    // MARK: - Typografie

    /// Bricolage Grotesque für Überschriften/Kennzahlen – rundet auf die nächstliegende gebündelte
    /// Schriftstärke (Medium/SemiBold/Bold/ExtraBold), da nicht jede Zwischenstärke eingebettet ist.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let name: String
        switch weight {
        case .black, .heavy: name = "BricolageGrotesque-ExtraBold"
        case .bold: name = "BricolageGrotesque-Bold"
        case .semibold: name = "BricolageGrotesque-SemiBold"
        default: name = "BricolageGrotesque-Medium"
        }
        return .custom(name, size: size)
    }

    /// Inter für Fließtext/UI-Beschriftungen.
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Inter-Bold"
        case .semibold: name = "Inter-SemiBold"
        case .medium: name = "Inter-Medium"
        default: name = "Inter-Regular"
        }
        return .custom(name, size: size)
    }
}

/// Der zentrale Karten-Baustein des Designs: weiße Fläche, dicke Tinten-Umrandung, harter
/// Versatz-Schatten ohne Weichzeichnung (SwiftUI zeichnet bei `radius: 0` einen scharfkantigen
/// Silhouetten-Versatz statt eines weichen Schattens – genau der "Sticker"-Effekt aus dem Mockup).
struct PlayfulCardStyle: ViewModifier {
    var padding: CGFloat = 22
    var cornerRadius: CGFloat = AppPalette.radiusCard
    var shadowOffset: CGFloat = 6

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthCard)
            )
            // Ohne compositingGroup() rendert SwiftUI den Schatten nicht für die fertig zusammengesetzte
            // Karte als eine Fläche, sondern für JEDES Kind-Element einzeln (Text, Ring, Hintergrund
            // getrennt) – dadurch bekam z.B. jeder Buchstabe seinen eigenen kleinen Schatten-Klon, was
            // wie doppelte/verwaschene Schrift aussah. compositingGroup() zwingt SwiftUI, erst alles zu
            // einer Ebene zusammenzufassen, bevor der Schatten berechnet wird.
            .compositingGroup()
            .shadow(color: AppPalette.ink, radius: 0, x: shadowOffset, y: shadowOffset)
    }
}

extension View {
    func playfulCard(padding: CGFloat = 22, cornerRadius: CGFloat = AppPalette.radiusCard, shadowOffset: CGFloat = 6) -> some View {
        modifier(PlayfulCardStyle(padding: padding, cornerRadius: cornerRadius, shadowOffset: shadowOffset))
    }

    /// Kleiner, scharfkantiger Versatz-Schatten für Buttons/Chips außerhalb von `playfulCard` (z.B. die
    /// drei Metrik-Ringe), standardmäßig im 3pt-Versatz des Mockups statt der 6pt für große Karten.
    /// `compositingGroup()` aus demselben Grund wie in `PlayfulCardStyle` (siehe dort).
    func playfulShadow(offset: CGFloat = 3) -> some View {
        compositingGroup().shadow(color: AppPalette.ink, radius: 0, x: offset, y: offset)
    }
}

// MARK: - Animationen

extension Animation {
    /// Der durchgängige "verspielte" Federn-Übergang für Auf-/Zuklappen, Statuswechsel, Banner etc. –
    /// spürbares, kurzes Überschwingen statt einer linearen Systemanimation, passend zum handgemachten
    /// Look (dicke Outlines, Sticker-Schatten, leicht schiefe Rotationen).
    static var playful: Animation { .spring(response: 0.45, dampingFraction: 0.72) }
    /// Für kleinere, schnellere Wechsel (Checkmarks, Chips, Ring-Fortschritt).
    static var playfulQuick: Animation { .spring(response: 0.32, dampingFraction: 0.62) }
}

/// Button-Stil mit spürbarem "Sticker"-Druckgefühl: beim Antippen minimal schrumpfen, dann federnd
/// zurück – ersetzt `.buttonStyle(.plain)` (das keinerlei Press-Feedback gibt) praktisch überall in
/// der App, damit jede Aktion sich "greifbar" statt statisch anfühlt.
struct PlayfulPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: configuration.isPressed)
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
