import SwiftUI

// Teil 12 · Öffnungsanimationen für Unterseiten.
//
// 1. "Karte wird Seite" wie der App-Start auf dem Home-Bildschirm: Die Unterseite liegt verkleinert in der
//    angetippten Karte und wächst mit ihrem Rahmen zur ganzen Seite, Heute zoomt dahinter auf die Karte zu
//    (nur Transformation, Clip und Deckkraft, keine Layout-Animation). Zurück schrumpft sie in die Karte. Für die Premium-Unterseiten der Startseite und
//    des Planers (`DashboardView.screen`) per `CardRevealModifier`, für die Vollbild-Seiten
//    (`fullScreenCover`) ab iOS 18 über den systemeigenen Zoom-Übergang (`cardSource`/`cardDestination`).
// 2. Vom linken Rand wischen schließt interaktiv (`EdgeSwipeDismiss`).

enum CardMotion {
    /// "Karte wird Seite" wie der App-Start auf dem Home-Bildschirm (DESIGN.md §2.6).
    static let open = VelaMotion.launch
    static let close = VelaMotion.launchClose
}

// MARK: - Rahmen der Ausgangselemente

/// Merkt sich die Bildschirm-Rahmen der antippbaren Ausgangselemente (Karten, Zeilen, Kacheln). Bewusst
/// kein `ObservableObject`: Änderungen sollen nichts neu zeichnen. Wird nur vom Main Thread aus benutzt
/// (Geometrie-Rückmeldungen und Tipp-Aktionen).
final class CardFrames {
    static let shared = CardFrames()
    private(set) var frames: [String: CGRect] = [:]
    /// Sichtbarer Bereich der App in Bildschirm-Koordinaten (Ausgangselemente außerhalb zählen nicht).
    private(set) var screen: CGRect = .zero

    func setScreen(_ frame: CGRect) { screen = frame }

    func set(_ frame: CGRect?, for id: String) { frames[id] = frame }

    /// Quellen, aus denen die Seite als Kreis wächst (Zifferblätter, Nachtgold „Aus dem Zifferblatt“).
    private(set) var circles: Set<String> = []

    func setCircle(_ isCircle: Bool, for id: String) {
        if isCircle { circles.insert(id) } else { circles.remove(id) }
    }

    /// Rahmen nur, wenn das Element gerade (zumindest teilweise) auf dem Bildschirm liegt.
    func visibleFrame(_ id: String, in screen: CGRect) -> CGRect? {
        guard let frame = frames[id], frame.width > 1, frame.height > 1, frame.intersects(screen) else { return nil }
        return frame
    }
}

extension View {
    /// Meldet den Bildschirm-Rahmen dieses Elements unter `id` (z.B. "today/screen-recovery").
    func cardFrame(_ id: String, circle: Bool = false) -> some View {
        background(
            GeometryReader { proxy in
                let _ = CardFrames.shared.setCircle(circle, for: id)
                // Direkt beim Messen eintragen statt per `onChange`: Während der Spur-Animation ändert sich der
                // Rahmen jedes Bild (teils mehrfach) – `onChange` meldete dann "tried to update multiple times
                // per frame". `CardFrames` zeichnet nichts neu, der Eintrag ist also frei von Nebenwirkungen.
                let _ = CardFrames.shared.set(proxy.frame(in: .global), for: id)
                Color.clear
                    .onDisappear { CardFrames.shared.set(nil, for: id) }
            }
        )
    }

    /// Ausgangselement für den Zoom-Übergang einer Vollbild-Seite (ab iOS 18, sonst ohne Wirkung).
    @ViewBuilder
    func cardSource<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// Zielseite des Zoom-Übergangs (Inhalt des `fullScreenCover`). Zurück und Wischen vom linken Rand
    /// schrumpfen die Seite in die Ausgangskarte. Das systemeigene Herunterziehen ist abgeschaltet, weil es
    /// sich sonst mit dem senkrechten Wischen im Fokus-Modus der Seiten überschneidet.
    @ViewBuilder
    func cardDestination<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            navigationTransition(.zoom(sourceID: id, in: namespace))
                .interactiveDismissDisabled()
        } else {
            self
        }
    }
}

// MARK: - Karte wird Seite

/// Rechteck mit runden Ecken an beliebiger Stelle (der sichtbare Ausschnitt der Seite).
private struct CardClipShape: Shape {
    var rect: CGRect
    var radius: CGFloat

    func path(in _: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: max(0, radius), style: .continuous)
    }
}

/// `progress` 0 = Ausgangskarte, 1 = ganze Seite – wie der App-Start auf dem Home-Bildschirm: Die Seite liegt
/// verkleinert in der Karte (oben bündig, volle Kartenbreite) und wächst mit ihrem Rahmen auf den ganzen Bildschirm;
/// die Ecken gehen vom Kartenradius in den Displayradius über. Zurück schrumpft sie genauso in die Karte.
/// Nur Transformation, Clip und Deckkraft – keine Layout-Animation. Die echte Karte scheint zu Beginn durch.
struct CardRevealModifier: ViewModifier, Animatable {
    var progress: Double
    let source: CGRect

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let global = geo.frame(in: .global)
            let insets = geo.safeAreaInsets
            let start = source.offsetBy(dx: -global.minX, dy: -global.minY)
            // Ganzer Bildschirm samt sicherer Ränder (lokale Koordinaten beginnen am sicheren Bereich).
            let full = CGRect(x: -insets.leading, y: -insets.top,
                              width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            // Feder darf leicht überschwingen; Rahmen folgt ihr, Deckkräfte nicht.
            let p = CGFloat(progress)
            let clamped = min(1, max(0, progress))
            let rect = CGRect(
                x: start.minX + (full.minX - start.minX) * p,
                y: start.minY + (full.minY - start.minY) * p,
                width: max(1, start.width + (full.width - start.width) * p),
                height: max(1, start.height + (full.height - start.height) * p)
            )
            // Seite füllt den Rahmen (volle Breite, oben bündig) – wie das App-Bild im Symbol.
            let scale = max(rect.width / max(full.width, 1), rect.height / max(full.height, 1))
            let anchor = UnitPoint(x: (full.midX) / max(geo.size.width, 1), y: full.minY / max(geo.size.height, 1))
            // Displayecken: Geräte mit Home-Indikator haben runde Ecken, dort endet der Übergang unsichtbar.
            let screenRadius: CGFloat = insets.bottom > 0 ? 50 : 0
            let radius = clamped >= 0.995 ? 0 : VelaRadius.xl + (screenRadius - VelaRadius.xl) * CGFloat(clamped)
            let contentOpacity = min(1, max(0, (clamped - 0.06) / 0.24))
            let surfaceOpacity = min(1, max(0, clamped / 0.2))

            ZStack(alignment: .topLeading) {
                VelaColor.bgSurface
                    .opacity(surfaceOpacity)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                content
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(scale, anchor: anchor)
                    .offset(x: rect.midX - full.midX, y: rect.minY - full.minY)
                    .opacity(contentOpacity)
            }
            .clipShape(CardClipShape(rect: rect, radius: radius))
        }
    }
}

extension AnyTransition {
    /// "Karte wird Seite" aus dem Bildschirm-Rahmen `source`.
    static func cardReveal(from source: CGRect) -> AnyTransition {
        .modifier(
            active: CardRevealModifier(progress: 0, source: source),
            identity: CardRevealModifier(progress: 1, source: source)
        )
    }
}

// MARK: - Wischen vom linken Rand

private struct EdgeSwipeHandledKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Die umgebende Ebene schließt per Wischgeste selbst (`EdgeSwipeDismiss`) – die Gerüste der
    /// Unterseiten schalten dann ihre eigene, einfache Wischgeste ab.
    var edgeSwipeHandled: Bool {
        get { self[EdgeSwipeHandledKey.self] }
        set { self[EdgeSwipeHandledKey.self] = newValue }
    }
}

/// Vom linken Rand nach rechts wischen: Die Seite folgt dem Finger, schrumpft bis auf 90 % und rundet die
/// Ecken. Loslassen ab 35 % der Breite (oder mit Schwung) schließt, sonst federt sie zurück.
/// `progress` (0…1) teilt die Ebene nach außen, damit die Startseite dahinter mit hervortreten kann.
struct EdgeSwipeDismiss: ViewModifier {
    @Binding var progress: CGFloat
    let onDismiss: () -> Void

    @State private var tracking = false
    @State private var size: CGSize = .zero
    @State private var insets = EdgeInsets()

    func body(content: Content) -> some View {
        let width = max(size.width, 1)
        let p = min(1, max(0, progress))
        // Clip nur während des Wischens wirksam (sonst großzügig über alle Ränder hinaus).
        let clip = p > 0
            ? CGRect(x: 0, y: -insets.top, width: width, height: size.height + insets.top + insets.bottom)
            : CGRect(x: -400, y: -400, width: width + 800, height: size.height + 800)

        content
            .environment(\.edgeSwipeHandled, true)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear {
                            size = proxy.size
                            insets = proxy.safeAreaInsets
                        }
                        .onChange(of: proxy.size) { _, newSize in size = newSize }
                }
            )
            .clipShape(CardClipShape(rect: clip, radius: 36 * p))
            .scaleEffect(1 - 0.1 * p)
            .offset(x: p * width)
            .simultaneousGesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .global)
                    .onChanged { value in
                        if !tracking {
                            guard value.startLocation.x < 30, value.translation.width > abs(value.translation.height) else { return }
                            tracking = true
                        }
                        progress = max(0, value.translation.width) / width
                    }
                    .onEnded { value in
                        guard tracking else { return }
                        tracking = false
                        if progress >= 0.35 || value.predictedEndTranslation.width > width * 0.6 {
                            onDismiss()
                        } else {
                            withAnimation(VelaMotion.sheet) { progress = 0 }
                        }
                    }
            )
    }
}
