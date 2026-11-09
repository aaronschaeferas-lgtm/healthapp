import SwiftUI

// Material und Glas (README „Material und Glas“):
// • Material – alles, was man liest: `material` + Unschärfe + Lichtkante oben + Haarlinie + weicher Schatten.
//   Inhalt ist nie Glas.
// • Glas – nur das, was man bedient (Tab-Leiste, Glas-Knöpfe, Live-Leiste, Mitteilungs-Kapseln). Ab iOS 26
//   echtes Liquid Glass (`glassEffect`), darunter Ersatz aus Unschärfe, Tönung, Lichtfleck und Glanzkante.
//   Glas liegt nie auf Glas.
// • „Transparenz reduzieren“: Material und Glas werden deckend (`material-solid`, `glass-solid`).

extension View {
    /// Material-Karte (Radius Standard 26).
    func ngMaterial(radius: CGFloat = NGRadius.card) -> some View {
        modifier(NGMaterialModifier(shape: RoundedRectangle(cornerRadius: radius, style: .continuous)))
    }

    /// Material in beliebiger Form (Kapsel, Kreis).
    func ngMaterial<S: InsettableShape>(in shape: S) -> some View {
        modifier(NGMaterialModifier(shape: shape))
    }

    /// Glas in beliebiger Form; `interactive` lässt echtes Liquid Glass auf Berührung reagieren (ab iOS 26).
    func ngGlass<S: InsettableShape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(NGGlassModifier(shape: shape, interactive: interactive))
    }

    /// Glas als Kapsel (Tab-Leiste, Live-Leiste, Glas-Gruppe).
    func ngGlassCapsule(interactive: Bool = false) -> some View {
        modifier(NGGlassModifier(shape: Capsule(style: .continuous), interactive: interactive))
    }

    /// Grund eines Blatts (`glass-sheet`, Radius 42 oben).
    func ngSheetBackground(radius: CGFloat = NGRadius.sheet) -> some View {
        modifier(NGSheetModifier(radius: radius))
    }

    /// Fokusring: 2 pt Gold mit 3 pt Abstand.
    func ngFocusRing(_ isFocused: Bool, radius: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: radius + 3, style: .continuous)
                .strokeBorder(isFocused ? NGColor.focus : .clear, lineWidth: 2)
                .padding(-5)
                .allowsHitTesting(false)
        )
    }
}

// MARK: - Material

private struct NGMaterialModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    if reduceTransparency {
                        shape.fill(NGColor.materialSolid)
                    } else {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(NGColor.material)
                    }
                }
                .ngShadow(NGShadow.material)
            }
            .overlay {
                ZStack {
                    shape.strokeBorder(NGColor.hairline, lineWidth: 0.5)
                    // Lichtkante oben (inset 0 0.5px 0 highlight)
                    shape.strokeBorder(
                        LinearGradient(stops: [
                            .init(color: NGColor.highlight, location: 0),
                            .init(color: NGColor.highlight.opacity(0), location: 0.08)
                        ], startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.5
                    )
                }
                .allowsHitTesting(false)
            }
    }
}

// MARK: - Glas

private struct NGGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(shape.fill(NGColor.glassSolid).ngShadow(NGShadow.glass))
                .overlay(shape.strokeBorder(NGColor.hairline, lineWidth: 0.5).allowsHitTesting(false))
        } else {
            liquid(content)
        }
    }

    @ViewBuilder
    private func liquid(_ content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(NGColor.glass).interactive(interactive), in: shape)
        } else {
            content
                .background {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(NGColor.glass)
                        // Lichtfleck oben links
                        shape.fill(RadialGradient(colors: [NGColor.glassSheen, NGColor.glassSheen.opacity(0)],
                                                  center: UnitPoint(x: 0.2, y: 0.1), startRadius: 0, endRadius: 60))
                    }
                    .ngShadow(NGShadow.glass)
                }
                .overlay(NGGlassRim(shape: shape).allowsHitTesting(false))
        }
    }
}

/// Glanzkante: hell oben links und unten rechts, dazwischen auslaufend.
struct NGGlassRim<S: InsettableShape>: View {
    let shape: S
    var lineWidth: CGFloat = 1

    var body: some View {
        shape.strokeBorder(
            LinearGradient(stops: [
                .init(color: NGColor.glassRim, location: 0),
                .init(color: NGColor.glassRimSoft, location: 0.32),
                .init(color: NGColor.glassRimSoft, location: 0.68),
                .init(color: NGColor.glassRim.opacity(0.6), location: 1)
            ], startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: lineWidth
        )
    }
}

// MARK: - Blatt

private struct NGSheetModifier: ViewModifier {
    let radius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    if reduceTransparency {
                        shape.fill(NGColor.glassSolid)
                    } else {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(NGColor.glassSheet)
                    }
                }
                .ngShadow(NGShadow.sheet)
                .ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment: .top) {
                shape.stroke(NGColor.hairlineStrong.opacity(0.6), lineWidth: 0.5)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - Drücken

/// Wie eine Fläche auf Berührung antwortet (Bewegung.md „Berührung“).
enum NGPress {
    /// Karten und Zifferblatt sinken auf 0,975 und gleiten zurück.
    case card
    /// Listenzeilen sinken auf 0,985 und hellen auf.
    case row
    /// Glas wächst auf 1,06 und federt zurück.
    case glass
    /// Play-Knöpfe sinken auf 0,9 und federn zurück.
    case play
}

struct NGPressStyle: ButtonStyle {
    var kind: NGPress = .card
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .contentShape(Rectangle())
            .background {
                if kind == .row && pressed {
                    NGColor.fillFaint
                }
            }
            .scaleEffect(reduceMotion ? 1 : (pressed ? pressedScale : 1))
            .animation(reduceMotion ? nil : (pressed ? NGMotion.pressDown : releaseAnimation), value: pressed)
    }

    private var pressedScale: CGFloat {
        switch kind {
        case .card: return NGMotion.pressedScale
        case .row: return NGMotion.rowPressedScale
        case .glass: return NGMotion.glassPressedScale
        case .play: return NGMotion.playPressedScale
        }
    }

    /// Inhalt gleitet zurück, Glas und Play federn.
    private var releaseAnimation: Animation {
        switch kind {
        case .card, .row: return NGMotion.luxe(NGMotion.springBack)
        case .glass, .play: return NGMotion.spring()
        }
    }
}

extension ButtonStyle where Self == NGPressStyle {
    static var ngCard: NGPressStyle { NGPressStyle(kind: .card) }
    static var ngRow: NGPressStyle { NGPressStyle(kind: .row) }
    static var ngGlass: NGPressStyle { NGPressStyle(kind: .glass) }
    static var ngPlay: NGPressStyle { NGPressStyle(kind: .play) }
}
