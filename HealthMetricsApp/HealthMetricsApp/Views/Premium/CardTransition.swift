import SwiftUI

// Teil 12 · Öffnungsanimationen für Unterseiten.
//
// 1. "Karte wird Seite": Die Unterseite liegt sofort in voller Größe darüber, sichtbar ist aber nur ein
//    Ausschnitt in Form der angetippten Karte, der zur ganzen Seite aufwächst (nur Clip + Deckkraft, keine
//    Layout-Animation). Zurück schrumpft sie in die Karte. Für die Premium-Unterseiten der Startseite und
//    des Planers (`DashboardView.screen`) per `CardRevealModifier`, für die Vollbild-Seiten
//    (`fullScreenCover`) ab iOS 18 über den systemeigenen Zoom-Übergang (`cardSource`/`cardDestination`).
// 2. Vom linken Rand wischen schließt interaktiv (`EdgeSwipeDismiss`).

enum CardMotion {
    /// `cubic-bezier(.32,.72,0,1)`, 700 ms.
    static let open = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.7)
    static let close = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.55)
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

    /// Rahmen nur, wenn das Element gerade (zumindest teilweise) auf dem Bildschirm liegt.
    func visibleFrame(_ id: String, in screen: CGRect) -> CGRect? {
        guard let frame = frames[id], frame.width > 1, frame.height > 1, frame.intersects(screen) else { return nil }
        return frame
    }
}

extension View {
    /// Meldet den Bildschirm-Rahmen dieses Elements unter `id` (z.B. "today/screen-recovery").
    func cardFrame(_ id: String) -> some View {
        background(
            GeometryReader { proxy in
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

/// `progress` 0 = Form der Ausgangskarte, 1 = ganze Seite. Der Seiteninhalt blendet ab etwa 20 % ein,
/// darunter liegt eine Kartenfläche. Diese ist nahe der Kartenform durchsichtig, damit dort die echte Karte
/// der Startseite mit ihrem Inhalt durchscheint – beim Öffnen wie beim Zurückschrumpfen.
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
            let start = source.offsetBy(dx: -global.minX, dy: -global.minY)
            // Ziel großzügig über die sicheren Ränder hinaus, damit der Hintergrund der Seite nicht abgeschnitten wird.
            let end = CGRect(origin: .zero, size: geo.size).insetBy(dx: -80, dy: -160)
            let p = CGFloat(min(1, max(0, progress)))
            let rect = CGRect(
                x: start.minX + (end.minX - start.minX) * p,
                y: start.minY + (end.minY - start.minY) * p,
                width: start.width + (end.width - start.width) * p,
                height: start.height + (end.height - start.height) * p
            )
            let radius = AppPalette.radiusCard * (1 - p)
            let contentOpacity = min(1, max(0, (progress - 0.18) / 0.3))
            let surfaceOpacity = min(1, max(0, progress / 0.3))

            ZStack(alignment: .topLeading) {
                AppPalette.surface
                    .opacity(surfaceOpacity)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                content
                    .frame(width: geo.size.width, height: geo.size.height)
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
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { progress = 0 }
                        }
                    }
            )
    }
}
