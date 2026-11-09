//
//  NachtgoldTokens.swift
//  Nachtgold – einzige Quelle für Farben, Töne, Schrift, Abstände, Radien, Schatten, Unschärfen und Bewegung.
//  Werte 1:1 aus `design/nachtgold/tokens.json` (Doku: `design/nachtgold/README.md`, `Bewegung.md`).
//
//  Regeln:
//  • Views verwenden nur diese Namen (NGColor, NGTone, NGFont, NGSpace, NGRadius, NGShadow, NGBlur, NGMotion),
//    nie Color(hex:) oder Color.white.opacity(...).
//  • Ebenen von hinten nach vorn: Plasma → Inhalt auf Material → Liquid Glass (Bedienung) → Blatt → Detailseite.
//  • Gold ist die eine Aktionsfarbe: höchstens eine goldene Fläche je Ansicht.
//  • Auch im Widget-Target eingebunden (nur SwiftUI und UIKit).
//

import SwiftUI
import UIKit

// MARK: - Hex-Helfer

extension Color {
    init(ngHex hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    /// Farbe aus 0–255-Kanälen und Deckkraft (für die rgba-Tokens).
    init(ngRed red: Double, _ green: Double, _ blue: Double, _ alpha: Double) {
        self.init(.sRGB, red: red / 255, green: green / 255, blue: blue / 255, opacity: alpha)
    }
}

// MARK: - Farben

enum NGColor {
    // Grund und Flächen
    /// App-Hintergrund unter dem Plasma.
    static let ground = Color(ngHex: 0x0C0A08)
    /// Deckende Fläche (z. B. bei „Transparenz reduzieren“).
    static let surface = Color(ngHex: 0x181512)
    /// Füllung aller Inhaltskarten über dem Plasma.
    static let material = Color(ngRed: 24, 21, 18, 0.56)
    /// Material bei „Transparenz reduzieren“.
    static let materialSolid = Color(ngRed: 24, 21, 18, 0.96)
    /// Füllung der Glas-Bedienelemente (Tab-Leiste, Glas-Knöpfe, Live-Leiste).
    static let glass = Color(ngRed: 52, 46, 40, 0.22)
    /// Füllung des Blatts (dichter als glass, weil darauf Fließtext steht).
    static let glassSheet = Color(ngRed: 26, 23, 20, 0.76)
    /// Glas und Blatt bei „Transparenz reduzieren“.
    static let glassSolid = Color(ngRed: 30, 27, 24, 0.97)
    /// Helle Glanzkante oben links und unten rechts am Glas.
    static let glassRim = Color(ngRed: 255, 246, 230, 0.8)
    /// Auslaufende Glanzkante zwischen den hellen Ecken.
    static let glassRimSoft = Color(ngRed: 255, 246, 230, 0.1)
    /// Weicher Lichtfleck oben links im Glas.
    static let glassSheen = Color(ngRed: 255, 246, 230, 0.2)
    /// 0,5-pt-Lichtkante oben an Material-Karten.
    static let highlight = Color(ngRed: 255, 240, 215, 0.2)
    /// Feine Kontur um Material, Glas und inaktive Chips.
    static let hairline = Color(ngRed: 255, 240, 215, 0.07)
    /// Kontur des aktiven Chips.
    static let hairlineStrong = Color(ngRed: 255, 240, 215, 0.2)

    // Füllungen
    static let fillFaint = Color(ngRed: 247, 243, 236, 0.025)
    static let fillSoft = Color(ngRed: 247, 243, 236, 0.06)
    static let fillActive = Color(ngRed: 247, 243, 236, 0.08)
    /// Runde Neben-Knöpfe: Schließen, Avatar, Pause in der Live-Leiste.
    static let fill = Color(ngRed: 247, 243, 236, 0.12)
    /// Inaktive Balken, Fortschrittsspuren, Ring-Hintergrund.
    static let fillStrong = Color(ngRed: 247, 243, 236, 0.16)
    /// Rille des Bereichsbalkens.
    static let rangeGroove = Color(ngRed: 0, 0, 0, 0.32)
    /// Normalbereich im Bereichsbalken.
    static let rangeNormal = Color(ngRed: 247, 243, 236, 0.24)
    /// Hintergrund einer aufgeklappten Listenzeile.
    static let rowOpen = Color(ngRed: 247, 243, 236, 0.035)
    /// Unbeleuchtete Nebenstriche der Skala.
    static let tickOff = Color(ngRed: 247, 243, 236, 0.12)
    /// Unbeleuchtete Hauptstriche (jeder fünfte).
    static let tickMajorOff = Color(ngRed: 247, 243, 236, 0.22)
    /// Linse hinter dem gewählten Tab, beim Gleiten heller.
    static let lens = Color(ngRed: 255, 246, 230, 0.13)
    static let lensLit = Color(ngRed: 255, 246, 230, 0.3)
    /// Verlauf oben unter Titel und Glas-Knöpfen.
    static let scrim = Color(ngRed: 12, 10, 8, 0.55)
    /// Hinter Status-Kapseln direkt auf dem Plasma.
    static let scrimPill = Color(ngRed: 12, 10, 8, 0.34)
    /// Abdunkelung hinter Blatt und heranzoomender Detailseite.
    static let dim = Color(ngRed: 0, 0, 0, 0.42)
    /// Grund einer herangezoomten Detailseite.
    static let zoomPage = Color(ngRed: 12, 10, 8, 0.6)
    /// Ersatzverlauf, wenn das Plasma nicht läuft.
    static let fallbackGlow = Color(ngRed: 201, 164, 90, 0.5)
    static let fallbackEmber = Color(ngRed: 200, 104, 58, 0.28)

    // Text
    /// Primärtext und Icons (17,9:1 auf ground).
    static let ink = Color(ngHex: 0xF7F3EC)
    /// Fließtext in Blättern und Hinweisen.
    static let inkBody = Color(ngHex: 0xECE6DB)
    /// Sekundärtext direkt über dem Plasma – immer mit scrim darunter.
    static let inkSoft = Color(ngHex: 0xD9D1C4)
    /// Metadaten und Einheiten auf material und surface (6,8:1 auf surface).
    static let inkMuted = Color(ngHex: 0xA39D95)

    // Gold – die eine Aktionsfarbe
    static let gold = Color(ngHex: 0xC9A45A)
    /// Gold als Text und Linie (12,4:1 auf ground).
    static let goldLight = Color(ngHex: 0xE7C98F)
    /// Lichtpunkt am Chart-Ende, Abspielkopf.
    static let goldGlow = Color(ngHex: 0xFFF3D9)
    /// Text und Icons auf einer Gold-Fläche (8,4:1).
    static let onGold = Color(ngHex: 0x0C0A08)
    /// Gold gedrückt (Fläche sinkt ein).
    static let goldPressed = Color(ngHex: 0xAD8D4E)

    // Töne der Messgrößen
    static let jade = Color(ngHex: 0x7FCFAB)
    static let jadeLight = Color(ngHex: 0xA6E3C6)
    static let copper = Color(ngHex: 0xE08A5A)
    static let copperLight = Color(ngHex: 0xF0A57C)
    static let moon = Color(ngHex: 0x9DB4E8)
    static let moonLight = Color(ngHex: 0xB9CBF2)
    static let dawn = Color(ngHex: 0xF2B48C)
    static let dawnLight = Color(ngHex: 0xF8D2B5)
    static let leaf = Color(ngHex: 0xB8D07E)
    static let leafLight = Color(ngHex: 0xD3E4A6)
    /// Nur für Werte außerhalb des Normalbereichs – nie als Akzent, nie ohne das Wort.
    static let alert = Color(ngHex: 0xEE6F6A)
    static let alertLight = Color(ngHex: 0xF5A19B)

    // Zonen eines Scores (ab 67 hoch, 34–66 mittel, darunter niedrig)
    static let zoneHigh = jade
    static let zoneMid = Color(ngRed: 247, 243, 236, 0.34)
    static let zoneLow = copper

    // Schlafphasen
    static let stageDeep = Color(ngHex: 0x5A7AD6)
    static let stageCore = Color(ngHex: 0x8EA7EA)
    static let stageRem = Color(ngHex: 0xC3D2F5)
    static let stageAwake = Color(ngHex: 0xE8A27C)

    // Makros (drei Stufen von leaf, immer mit Namen und Gramm)
    static let macroProtein = Color(ngHex: 0xDFEAB8)
    static let macroCarbs = Color(ngHex: 0xA9C46A)
    static let macroFat = Color(ngHex: 0x6F8A3F)

    /// Pulszonen 1–5: copper 30 / 50 / 74 %, copper, copper-light (auf surface gemischt, deckend).
    static let pulseZones: [Color] = [
        Color(ngHex: 0x543828), Color(ngHex: 0x7C5036), Color(ngHex: 0xAC6C47), copper, copperLight
    ]

    /// Fokusring: 2 pt, 3 pt Abstand.
    static let focus = gold

    /// Zonenfarbe eines 0–100-Scores.
    static func zone(for score: Double) -> Color {
        score >= 67 ? zoneHigh : (score >= 34 ? zoneMid : zoneLow)
    }
}

// MARK: - Töne (jede Messgröße hat genau einen)

enum NGTone: String, CaseIterable, Identifiable {
    /// HRV, AyriAI-nahe Werte, Ruhe des Plasmas, tagsüber im Tab Tag.
    case gold
    /// Erholung, erledigt.
    case jade
    /// Belastung, Training, Aktivität (Kalorien, Schritte), Pulszonen.
    case copper
    /// Schlaf, Abend.
    case moon
    /// Ernährung.
    case leaf
    /// Morgen im Tab Tag.
    case dawn
    /// Wert außerhalb des Normalbereichs.
    case alert

    var id: String { rawValue }

    /// Punkt, Grafik, Skalenstriche.
    var color: Color {
        switch self {
        case .gold: return NGColor.gold
        case .jade: return NGColor.jade
        case .copper: return NGColor.copper
        case .moon: return NGColor.moon
        case .leaf: return NGColor.leaf
        case .dawn: return NGColor.dawn
        case .alert: return NGColor.alert
        }
    }

    /// Werte als Text.
    var light: Color {
        switch self {
        case .gold: return NGColor.goldLight
        case .jade: return NGColor.jadeLight
        case .copper: return NGColor.copperLight
        case .moon: return NGColor.moonLight
        case .leaf: return NGColor.leafLight
        case .dawn: return NGColor.dawnLight
        case .alert: return NGColor.alertLight
        }
    }

    /// Grundfarbe des Plasmas in diesem Ton (#rrggbb).
    var plasmaHex: UInt32 {
        switch self {
        case .gold: return 0xC9A45A
        case .jade: return 0x3FAE86
        case .copper: return 0xC8683A
        case .moon: return 0x4F74D0
        case .leaf: return 0x7F9A3E
        case .dawn: return 0xD4876A
        case .alert: return 0xB8443C
        }
    }

    var plasma: Color { Color(ngHex: plasmaHex) }
}

// MARK: - Typografie (SF Pro, Dynamic Type über UIFontMetrics)

/// Die Text-Stile aus tokens.json. Ziffern-Stile (numeral/metric) sind layoutabhängig und skalieren nicht mit
/// Dynamic Type; alle anderen folgen der Schriftgröße des Systems relativ zu ihrem Text-Stil.
enum NGTextStyle: CaseIterable {
    case numeralXL, numeralL, metricL, metric
    case titleLarge, title, sectionTitle, vitalValue, headline, body, callout, meta, eyebrow, tabLabel

    struct Spec {
        let size: CGFloat
        /// CSS-Gewicht (200 … 700).
        let weight: CGFloat
        /// Laufweite in em.
        let tracking: CGFloat
        let lineHeight: CGFloat
        let relativeTo: UIFont.TextStyle
        let scales: Bool
        let tabular: Bool
    }

    var spec: Spec {
        switch self {
        case .numeralXL: return Spec(size: 112, weight: 200, tracking: -0.055, lineHeight: 1.02, relativeTo: .largeTitle, scales: false, tabular: true)
        case .numeralL: return Spec(size: 76, weight: 200, tracking: -0.055, lineHeight: 1, relativeTo: .largeTitle, scales: false, tabular: true)
        case .metricL: return Spec(size: 46, weight: 250, tracking: -0.045, lineHeight: 1, relativeTo: .largeTitle, scales: false, tabular: true)
        case .metric: return Spec(size: 40, weight: 300, tracking: -0.045, lineHeight: 1, relativeTo: .largeTitle, scales: false, tabular: true)
        case .titleLarge: return Spec(size: 36, weight: 700, tracking: -0.025, lineHeight: 1.12, relativeTo: .largeTitle, scales: true, tabular: false)
        case .title: return Spec(size: 23, weight: 650, tracking: -0.02, lineHeight: 1.2, relativeTo: .title2, scales: true, tabular: false)
        case .sectionTitle: return Spec(size: 20, weight: 650, tracking: -0.015, lineHeight: 1.25, relativeTo: .title3, scales: true, tabular: false)
        case .vitalValue: return Spec(size: 22, weight: 600, tracking: -0.02, lineHeight: 1.1, relativeTo: .title2, scales: true, tabular: true)
        case .headline: return Spec(size: 17, weight: 600, tracking: 0, lineHeight: 1.3, relativeTo: .headline, scales: true, tabular: false)
        case .body: return Spec(size: 15, weight: 400, tracking: 0, lineHeight: 1.45, relativeTo: .subheadline, scales: true, tabular: false)
        case .callout: return Spec(size: 14, weight: 600, tracking: 0, lineHeight: 1.3, relativeTo: .callout, scales: true, tabular: false)
        case .meta: return Spec(size: 13, weight: 600, tracking: 0, lineHeight: 1.35, relativeTo: .footnote, scales: true, tabular: true)
        case .eyebrow: return Spec(size: 11, weight: 700, tracking: 0.14, lineHeight: 1.2, relativeTo: .caption2, scales: true, tabular: false)
        case .tabLabel: return Spec(size: 10, weight: 600, tracking: 0, lineHeight: 1.2, relativeTo: .caption2, scales: true, tabular: false)
        }
    }
}

enum NGFont {
    /// CSS-Gewicht → SF-Gewicht (die Systemschrift ist variabel, Zwischenwerte wie 250 oder 650 gehen).
    static func uiWeight(_ css: CGFloat) -> UIFont.Weight {
        // Stützstellen: 100 ultraLight, 200 thin, 300 light, 400 regular, 500 medium, 600 semibold, 700 bold, 800 heavy.
        let table: [(css: CGFloat, weight: CGFloat)] = [
            (css: 100, weight: UIFont.Weight.ultraLight.rawValue),
            (css: 200, weight: UIFont.Weight.thin.rawValue),
            (css: 300, weight: UIFont.Weight.light.rawValue),
            (css: 400, weight: UIFont.Weight.regular.rawValue),
            (css: 500, weight: UIFont.Weight.medium.rawValue),
            (css: 600, weight: UIFont.Weight.semibold.rawValue),
            (css: 700, weight: UIFont.Weight.bold.rawValue),
            (css: 800, weight: UIFont.Weight.heavy.rawValue)
        ]
        if css <= table[0].css { return UIFont.Weight(rawValue: table[0].weight) }
        for index in 1..<table.count where css <= table[index].css {
            let lower = table[index - 1]
            let upper = table[index]
            let t = (css - lower.css) / (upper.css - lower.css)
            return UIFont.Weight(rawValue: lower.weight + (upper.weight - lower.weight) * t)
        }
        return UIFont.Weight(rawValue: table[table.count - 1].weight)
    }

    /// Systemschrift in fester Größe; `tabular` setzt tabellarische Ziffern.
    static func uiFont(size: CGFloat, weight: CGFloat, tabular: Bool) -> UIFont {
        let w = uiWeight(weight)
        return tabular ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: w) : UIFont.systemFont(ofSize: size, weight: w)
    }

    /// Größe eines Stils für eine Dynamic-Type-Stufe (ohne Stufe: die aktuelle Systemeinstellung).
    static func size(_ style: NGTextStyle, _ dynamicTypeSize: DynamicTypeSize? = nil) -> CGFloat {
        let spec = style.spec
        guard spec.scales else { return spec.size }
        let metrics = UIFontMetrics(forTextStyle: spec.relativeTo)
        if let dynamicTypeSize {
            let traits = UITraitCollection(preferredContentSizeCategory: contentSizeCategory(dynamicTypeSize))
            return metrics.scaledValue(for: spec.size, compatibleWith: traits)
        }
        return metrics.scaledValue(for: spec.size)
    }

    /// Schrift eines Stils. In Views besser `.ngFont(_:)` – das folgt einer Änderung der Schriftgröße sofort.
    static func font(_ style: NGTextStyle, _ dynamicTypeSize: DynamicTypeSize? = nil) -> Font {
        let spec = style.spec
        return Font(uiFont(size: size(style, dynamicTypeSize), weight: spec.weight, tabular: spec.tabular))
    }

    /// Feste Größe aus dem Layout (Ringe, Live-Zahlen, Live Activity) – ohne Dynamic Type.
    static func fixed(_ size: CGFloat, weight: CGFloat = 400, tabular: Bool = true) -> Font {
        Font(uiFont(size: size, weight: weight, tabular: tabular))
    }

    /// Laufweite in pt.
    static func tracking(_ style: NGTextStyle, _ dynamicTypeSize: DynamicTypeSize? = nil) -> CGFloat {
        style.spec.tracking * size(style, dynamicTypeSize)
    }

    /// Zusätzlicher Zeilenabstand gegenüber der natürlichen Zeilenhöhe der Systemschrift (≈ 1,2).
    static func lineSpacing(_ style: NGTextStyle, _ dynamicTypeSize: DynamicTypeSize? = nil) -> CGFloat {
        max(0, (style.spec.lineHeight - 1.2) * size(style, dynamicTypeSize))
    }

    static func contentSizeCategory(_ size: DynamicTypeSize) -> UIContentSizeCategory {
        UIContentSizeCategory(size)
    }
}

extension View {
    /// Schrift, Laufweite und Zeilenabstand eines Nachtgold-Stils; folgt Dynamic Type.
    func ngFont(_ style: NGTextStyle) -> some View {
        modifier(NGFontModifier(style: style))
    }
}

private struct NGFontModifier: ViewModifier {
    let style: NGTextStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .font(NGFont.font(style, dynamicTypeSize))
            .tracking(NGFont.tracking(style, dynamicTypeSize))
            .lineSpacing(NGFont.lineSpacing(style, dynamicTypeSize))
    }
}

// MARK: - Abstände und Layout

enum NGSpace {
    /// Innenabstand der Tab-Leiste, Einzug der Linse.
    static let xxs: CGFloat = 4
    /// Lücke zwischen Icon und Text, zwischen Chips.
    static let xs: CGFloat = 8
    /// Lücke im Kartenraster und zwischen Glas-Elementen.
    static let s: CGFloat = 12
    /// Abstand zwischen Abschnitten im Feed.
    static let m: CGFloat = 14
    /// Seitenrand, Innenabstand halber Karten.
    static let l: CGFloat = 16
    /// Innenabstand breiter Karten.
    static let xl: CGFloat = 18
    /// Innenabstand im Blatt.
    static let xxl: CGFloat = 22
    /// Abstand der Tab-Leiste zum unteren Rand.
    static let xxxl: CGFloat = 26
}

enum NGLayout {
    static let margin: CGFloat = NGSpace.l
    static let hitTarget: CGFloat = 44
    /// Tab-Leiste: Höhe und Abstand zum unteren Bildschirmrand.
    static let tabBarHeight: CGFloat = 64
    static let tabBarBottom: CGFloat = NGSpace.xxxl
    /// Live-Leiste: Höhe und Abstand zum unteren Bildschirmrand.
    static let liveBarHeight: CGFloat = 62
    static let liveBarBottom: CGFloat = 98
    /// Luft unter dem Inhalt (ohne bzw. mit Live-Leiste).
    static let bottomInset: CGFloat = 128
    static let bottomInsetLive: CGFloat = 200
    /// Glas-Knopf: Standard und neben der Tab-Leiste.
    static let glassButton: CGFloat = 48
    static let glassButtonLarge: CGFloat = 64
}

// MARK: - Radien (continuous)

enum NGRadius {
    /// Balken in Diagrammen.
    static let xs: CGFloat = 4
    /// Chips.
    static let chip: CGFloat = 14
    /// AyriAI-Zeile und kleine Material-Flächen.
    static let insight: CGFloat = 22
    /// Alle Inhaltskarten.
    static let card: CGFloat = 26
    /// Blatt (folgt der Geräteecke).
    static let sheet: CGFloat = 42
    /// Kapseln und Kreise.
    static let full: CGFloat = 999

    /// Konzentrisch: innen = außen − Abstand (Zeile mit 6 pt Abstand in einer Karte mit 26 → 20).
    static func inner(outer: CGFloat, padding: CGFloat) -> CGFloat { max(0, outer - padding) }
}

extension Shape where Self == RoundedRectangle {
    static func ng(_ radius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
}

// MARK: - Schatten (CSS-Unschärfe ÷ 2 = SwiftUI-Radius)

struct NGShadowSpec {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

enum NGShadow {
    /// Material-Karten: weicher Schatten (Lichtkante und Haarlinie zeichnet `ngMaterial`).
    static let material = NGShadowSpec(color: Color(ngRed: 0, 0, 0, 0.3), radius: 24, x: 0, y: 22)
    /// Glas-Bedienelemente.
    static let glass = NGShadowSpec(color: Color(ngRed: 0, 0, 0, 0.36), radius: 18, x: 0, y: 14)
    /// Blatt.
    static let sheet = NGShadowSpec(color: Color(ngRed: 0, 0, 0, 0.45), radius: 30, x: 0, y: -10)
    /// Gold-Knopf: goldener Schein.
    static let gold = NGShadowSpec(color: Color(ngRed: 201, 164, 90, 0.35), radius: 15, x: 0, y: 10)
    /// Leuchtpunkte (Chart-Ende, Abspielkopf).
    static let glowGold = NGShadowSpec(color: Color(ngRed: 231, 201, 143, 0.9), radius: 7, x: 0, y: 0)
    /// Marke am Zifferblatt.
    static let glowJade = NGShadowSpec(color: Color(ngRed: 127, 207, 171, 0.9), radius: 6, x: 0, y: 0)
}

extension View {
    func ngShadow(_ spec: NGShadowSpec) -> some View {
        shadow(color: spec.color, radius: spec.radius, x: spec.x, y: spec.y)
    }
}

// MARK: - Unschärfen (Radien wie in tokens.json)

enum NGBlur {
    /// Glas: wenig Unschärfe, viel Sättigung.
    static let glass: CGFloat = 12
    /// Material-Karten.
    static let material: CGFloat = 28
    /// Blatt.
    static let sheet: CGFloat = 34
    /// Scroll-Kante oben.
    static let edge: CGFloat = 14
    /// Unter einer herangezoomten Detailseite.
    static let zoom: CGFloat = 40
}

// MARK: - Bewegung

/// Zwei Charaktere, nie vermischt: Inhalt gleitet aus (`luxe`, kein Überschwingen), Glas federt (`spring`).
enum NGMotion {
    // Dauern (Sekunden)
    /// Einsinken beim Drücken.
    static let press: Double = 0.14
    /// Text- und Wertwechsel.
    static let fade: Double = 0.26
    /// Rückfedern von Glas.
    static let springBack: Double = 0.52
    /// Zeile klappt auf oder zu.
    static let expand: Double = 0.52
    /// Blatt auf und zu.
    static let sheet: Double = 0.64
    /// Detailseite zoomt auf bzw. zurück.
    static let zoom: Double = 0.62
    static let unzoom: Double = 0.54
    /// Eintritt eines Elements beim Öffnen der Ansicht.
    static let enter: Double = 1.0
    /// Balken, Phasen und Faktoren füllen sich.
    static let fill: Double = 1.1
    /// Chart-Linie zeichnet sich.
    static let draw: Double = 1.7
    /// Zahl zählt hoch (nur Hero-Zahl und Abschluss).
    static let count: Double = 1.4
    /// Versatz zwischen Elementen beim Eintritt bzw. zwischen Skalenstrichen.
    static let stagger: Double = 0.075
    static let staggerTick: Double = 0.017
    /// Eintritt: Weg nach oben.
    static let enterOffset: CGFloat = 22

    // Skalen
    /// Karten und Zifferblatt sinken ein.
    static let pressedScale: CGFloat = 0.975
    /// Zeilen sinken ein.
    static let rowPressedScale: CGFloat = 0.985
    /// Glas wächst beim Drücken.
    static let glassPressedScale: CGFloat = 1.06
    /// Play-Knöpfe sinken ein.
    static let playPressedScale: CGFloat = 0.9

    // Kurven
    /// Alles am Inhalt: Eintritt, Blatt, Füllungen, Aufklappen.
    static func luxe(_ duration: Double = enter) -> Animation { .timingCurve(0.22, 1, 0.36, 1, duration: duration) }
    /// Nur Glas: Drücken, Loslassen, Play-Knöpfe (leichtes Federn).
    static func spring(_ duration: Double = springBack) -> Animation { .timingCurve(0.32, 1.3, 0.5, 1, duration: duration) }
    /// Linse der Tab-Leiste.
    static func lens(_ duration: Double = springBack) -> Animation { .timingCurve(0.32, 1.35, 0.5, 1, duration: duration) }
    /// Linien, die sich selbst zeichnen.
    static func travel(_ duration: Double = draw) -> Animation { .timingCurve(0.65, 0, 0.35, 1, duration: duration) }
    /// Zoom zur Detailseite und zurück.
    static func zoomCurve(_ duration: Double = zoom) -> Animation { .timingCurve(0.32, 0.72, 0, 1, duration: duration) }
    /// Einsinken beim Drücken.
    static let pressDown = Animation.timingCurve(0.22, 1, 0.36, 1, duration: press)
}

extension View {
    /// Animation, die bei „Bewegung reduzieren“ entfällt (alles steht sofort im fertigen Zustand).
    func ngAnimation<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(NGReduceMotionAnimation(animation: animation, value: value))
    }
}

private struct NGReduceMotionAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

// MARK: - Zifferblatt (270°, 60 Striche, jeder fünfte Hauptstrich)

enum NGDialSpec {
    static let sweepDegrees: Double = 270
    /// Start bei 135° (unten links), Öffnung unten.
    static let startDegrees: Double = 135
    static let ticks = 60
    static let majorEvery = 5
}
