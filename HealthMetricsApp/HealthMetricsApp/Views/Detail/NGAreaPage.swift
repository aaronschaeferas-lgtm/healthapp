import SwiftUI

// Gerüst einer Nachtgold-Bereichsseite (bundle.css `ng-page`, README „So entsteht jede Unterseite“):
// • Glas-Zurück-Knopf oben links; beim Scrollen blendet der Titel in die Leiste ein (Scroll-Kante).
// • Erster Bildschirm allein: Datum, Titel und das Bild der Seite füllen den Bildschirm (der Inhalt bekommt die
//   verbleibende Höhe), der nächste Abschnitt ragt nicht herein.
// • Danach die Abschnitte, ganz unten eine Fußzeile mit Quelle, Basis und Zeitpunkt.
// Die Seite liegt ohne eigenen Grund auf dem Plasma (die Zoom-Ebene legt `zoom-page` darunter).

struct NGAreaPage<First: View, Rest: View>: View {
    var kicker: String?
    let title: String
    var foot: String?
    let onClose: () -> Void
    /// Gemeinsame Elemente beim Zoom (z. B. "sleep": der Titel fliegt aus dem Label der Karte).
    var zoomKey: String?
    /// Erster Bildschirm; bekommt die Höhe, die unter dem Kopf bis zum unteren Rand bleibt.
    @ViewBuilder var first: (CGFloat) -> First
    @ViewBuilder var rest: () -> Rest

    @State private var scrolled = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { proxy in
            let viewport = proxy.size.height
            ZStack(alignment: .topLeading) {
                ScrollView {
                    VStack(alignment: .leading, spacing: NGSpace.m) {
                        VStack(alignment: .leading, spacing: NGSpace.m) {
                            header
                            first(max(420, viewport - 160))
                        }
                        rest()
                            .ngZoomRest(4)
                        if let foot {
                            Text(foot)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 4)
                                .padding(.top, 18)
                                .ngZoomRest(5)
                        }
                    }
                    .padding(.horizontal, NGLayout.margin)
                    .padding(.top, 58)
                    .padding(.bottom, 56)
                    .background(
                        GeometryReader { inner in
                            Color.clear.preference(key: NGPageOffsetKey.self, value: -inner.frame(in: .named("ngAreaPage")).minY)
                        }
                    )
                }
                .coordinateSpace(name: "ngAreaPage")
                .scrollIndicators(.hidden)
                .onPreferenceChange(NGPageOffsetKey.self) { offset in
                    let now = offset > 46
                    if now != scrolled { scrolled = now }
                }

                topBar
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let kicker {
                Text(kicker)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .ngZoomRest(1)
            }
            Text(title)
                .ngFont(.titleLarge)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
                .ngZoomTarget(zoomKey.map { $0 + ".title" })
        }
        .padding(.horizontal, 4)
    }

    /// Scroll-Kante mit eingeklapptem Titel und der Zurück-Knopf.
    private var topBar: some View {
        ZStack(alignment: .top) {
            Group {
                if reduceTransparency {
                    NGColor.ground.opacity(0.92)
                } else {
                    ZStack {
                        Rectangle().fill(.ultraThinMaterial)
                        NGColor.ground.opacity(0.3)
                    }
                }
            }
            .frame(height: 64)
            .mask(LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.55),
                .init(color: .black.opacity(0), location: 1)
            ], startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea(edges: .top)
            .opacity(scrolled ? 1 : 0)
            .allowsHitTesting(false)

            Text(title)
                .ngFont(.headline)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
                .padding(.top, 14)
                .opacity(scrolled ? 1 : 0)
                .offset(y: scrolled ? 0 : 6)
                .accessibilityHidden(true)

            HStack {
                NGGlassButton(label: "Zurück", icon: .back, size: 44, action: onClose)
                Spacer()
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, 2)
            .ngZoomRest(0)
        }
        .animation(.easeOut(duration: NGMotion.fade), value: scrolled)
    }
}

private struct NGPageOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Der Satz unter dem Bild der Seite (17 pt, mittig, höchstens ~32 Zeichen breit).
struct NGPageLead: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: false)))
            .lineSpacing(4)
            .foregroundStyle(NGColor.inkBody)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 300)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// „So wird … berechnet“: ein Satz, das Bild der Rechnung und die Regeln als Liste.
struct NGExplainRules: View {
    let rules: [String]
    var bullet: Color = NGColor.jade

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rules.enumerated()), id: \.offset) { _, rule in
                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(bullet).frame(width: 5, height: 5).padding(.top, 8)
                    Text(rule)
                        .font(Font(NGFont.uiFont(size: 14, weight: 400, tabular: false)))
                        .lineSpacing(3)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, 14)
        .overlay(alignment: .top) { Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5) }
    }
}
