import Combine
import SwiftUI

// Nachtgold · Zoom zur Detailseite (Bewegung.md „Zoom zur Detailseite“) und Routen-Stapel.
// • Öffnen (620 ms, ease-zoom): An der Stelle der Zeile liegt die Seite im Zeilenrechteck (Radius 20, aus dem
//   Zifferblatt als Kreis) und wächst auf den Bildschirm. Der Inhalt erscheint erst, wenn der Ausschnitt fast steht –
//   nie verkleinert. Die Ansicht dahinter sinkt auf 0,95, rundet sich und vereist (Unschärfe + `zoom-page`); das
//   Plasma glüht durch und nimmt den Ton des Werts an.
// • Schließen (540 ms): zurück in das Rechteck, aus dem die Seite kam.
// • Wischen vom linken Rand oder (im Kopf) nach unten: Die Seite hängt am Finger, schrumpft bis 0,7 und rundet sich
//   auf 42; die Ansicht dahinter kommt näher (0,95 → 0,97). Ab 20 % Weg oder mit Schwung schließt sie, sonst federt
//   sie in 440 ms zurück.
// • Seiten stapeln sich: Aus einer Seite heraus kommt die nächste seitlich; Zurück schließt immer nur die oberste.
// • Gemeinsame Elemente (Bewegung.md „Zoom zur Detailseite“): Was auf Karte und Seite steht (Titel, Zahl, Einheit,
//   Kapsel, Zifferblatt), fliegt von seinem Platz in der Karte an seinen Platz auf der Seite. Die Karte meldet ihre
//   Teile mit `.ngZoomSource("today/zoom/sleep.value")`, die Seite markiert die Ziele mit `.ngZoomTarget("sleep.value")`.
//   Beim Öffnen werden die Rahmen der Quellen festgehalten (`ScreenRoute.shared`) und die Quellen ausgeblendet; die
//   Ziele starten genau dort (Lage und Größe) und gleiten mit dem Ausschnitt an ihren Platz. Der übrige Inhalt
//   (`.ngZoomRest(i)`) gleitet ab 170 ms + 45 ms je Block 14 pt hoch und blendet ein; beim Schließen blendet er
//   zuerst aus.

/// Eine offene Seite im Stapel.
struct ScreenRoute: Identifiable, Equatable {
    enum Origin: Equatable {
        /// Wächst aus einem Rechteck (Karte, Zeile) bzw. als Kreis aus einem Zifferblatt.
        case zoom(CGRect, circle: Bool)
        /// Schiebt sich von rechts herein (aus einer anderen Seite, Ernährungs-Unterseiten).
        case trailing
        /// Ohne Ausgangselement von unten.
        case bottom
    }

    let id = UUID()
    let screen: PremiumScreen
    let origin: Origin
    /// Rahmen der gemeinsamen Elemente in der Karte (Schlüssel ohne Bereichs-Präfix, z. B. "sleep.value").
    var shared: [String: CGRect] = [:]
    /// Volle Kennungen der Quellen, die ausgeblendet sind, solange die Seite offen ist.
    var sourceIDs: Set<String> = []

    var source: CGRect? {
        if case .zoom(let rect, _) = origin { return rect }
        return nil
    }

    static func == (lhs: ScreenRoute, rhs: ScreenRoute) -> Bool { lhs.id == rhs.id }
}

enum NGZoomMotion {
    static let open = NGMotion.zoomCurve(NGMotion.zoom)
    static let close = NGMotion.zoomCurve(NGMotion.unzoom)
    /// Zurückfedern nach abgebrochenem Wischen.
    static let springBack = NGMotion.spring(0.44)
    /// Seitlich (Stapel) bzw. von unten.
    static let slide = NGMotion.luxe(0.52)
}

// MARK: - Ausschnitt, der aus der Zeile wächst

/// Rechteck mit runden Ecken an beliebiger Stelle (der sichtbare Ausschnitt der Seite).
private struct NGZoomClip: Shape {
    var rect: CGRect
    var radius: CGFloat

    func path(in _: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: max(0, min(radius, min(rect.width, rect.height) / 2)), style: .continuous)
    }
}

/// `progress` 0 = Zeilenrechteck, 1 = ganzer Bildschirm. Nur Ausschnitt und Deckkraft ändern sich – die Seite selbst
/// wird nicht verkleinert.
struct NGZoomReveal: ViewModifier, Animatable {
    var progress: Double
    let source: CGRect
    let circle: Bool
    var shared: [String: CGRect] = [:]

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
            let p = CGFloat(progress)
            let clamped = min(1, max(0, p))
            let rect = CGRect(
                x: start.minX + (full.minX - start.minX) * p,
                y: start.minY + (full.minY - start.minY) * p,
                width: max(1, start.width + (full.width - start.width) * p),
                height: max(1, start.height + (full.height - start.height) * p)
            )
            let startRadius: CGFloat = circle ? min(start.width, start.height) / 2 : 20
            // Displayecken: Geräte mit Home-Indikator haben runde Ecken, dort endet der Übergang unsichtbar.
            let screenRadius: CGFloat = insets.bottom > 0 ? 50 : 0
            let radius = clamped >= 0.995 ? 0 : startRadius + (screenRadius - startRadius) * clamped
            // Grund der Seite sofort, Inhalt erst, wenn der Ausschnitt fast steht (nie verkleinert sichtbar).
            let groundOpacity = min(1, Double(clamped) / 0.18)
            // Mit gemeinsamen Elementen steht die Seite sofort; ihre Teile steuern sich selbst (Ziel/Rest).
            let morph = !shared.isEmpty
            let contentOpacity = morph ? 1 : min(1, max(0, (Double(clamped) - 0.55) / 0.35))

            ZStack(alignment: .topLeading) {
                NGColor.zoomPage
                    .opacity(groundOpacity)
                    .frame(width: full.width, height: full.height)
                    .offset(x: full.minX, y: full.minY)
                content
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(contentOpacity)
                    .environment(\.ngZoomFlight, morph ? NGZoomFlight(progress: Double(clamped), sources: shared) : nil)
            }
            .clipShape(NGZoomClip(rect: rect, radius: radius))
        }
    }
}

extension AnyTransition {
    /// Nachtgold-Zoom aus dem Bildschirm-Rahmen `source` (als Kreis, wenn `circle`).
    static func ngZoom(from source: CGRect, circle: Bool, shared: [String: CGRect] = [:]) -> AnyTransition {
        .modifier(
            active: NGZoomReveal(progress: 0, source: source, circle: circle, shared: shared),
            identity: NGZoomReveal(progress: 1, source: source, circle: circle, shared: shared)
        )
    }

    /// Übergang einer Seite je nach Herkunft; bei „Bewegung reduzieren“ nur Überblenden.
    static func ngRoute(_ route: ScreenRoute, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        switch route.origin {
        case .zoom(let rect, let circle): return .ngZoom(from: rect, circle: circle, shared: route.shared)
        case .trailing: return .move(edge: .trailing)
        case .bottom: return .move(edge: .bottom)
        }
    }
}

// MARK: - Runde Ecken ohne Beschneiden im Ruhezustand

/// Rundet eine Ebene samt ihrer sicheren Ränder – aber nur, solange `radius` > 0 ist. Ohne Rundung schneidet sie
/// nichts ab (Hintergründe und Inhalte, die unter Statusleiste und Home-Indikator reichen, bleiben sichtbar).
private struct NGRoundedLayerClip: Shape {
    var radius: CGFloat
    var insets: EdgeInsets

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard radius > 0.5 else { return Path(rect.insetBy(dx: -3000, dy: -3000)) }
        let full = CGRect(x: rect.minX - insets.leading, y: rect.minY - insets.top,
                          width: rect.width + insets.leading + insets.trailing,
                          height: rect.height + insets.top + insets.bottom)
        return Path(roundedRect: full, cornerRadius: radius, style: .continuous)
    }
}

/// Merkt sich die sicheren Ränder einer Ebene.
private struct NGInsetsReader: View {
    @Binding var insets: EdgeInsets
    var size: Binding<CGSize>?

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear {
                    insets = proxy.safeAreaInsets
                    if let size { size.wrappedValue = proxy.size }
                }
                .onChange(of: proxy.size) { _, newSize in
                    insets = proxy.safeAreaInsets
                    if let size { size.wrappedValue = newSize }
                }
        }
    }
}

// MARK: - Ansicht dahinter

/// Die Ansicht hinter einer offenen Seite weicht zurück (0,95, gerundet) und vereist; beim Wischen kommt sie näher.
struct NGRecede: ViewModifier {
    let active: Bool
    /// Wischfortschritt der Seite davor (0…1).
    var progress: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var insets = EdgeInsets()

    func body(content: Content) -> some View {
        let p = min(1, max(0, progress))
        content
            .background(NGInsetsReader(insets: $insets))
            .clipShape(NGRoundedLayerClip(radius: active ? 42 * (1 - p) : 0, insets: insets))
            .scaleEffect(active && !reduceMotion ? 0.95 + 0.02 * p : 1)
            .blur(radius: active && !reduceTransparency ? NGBlur.zoom / 2 * (1 - p) : 0)
            .overlay {
                NGColor.zoomPage
                    .opacity(active ? Double(1 - p) * 0.7 : 0)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func ngRecede(_ active: Bool, progress: CGFloat = 0) -> some View {
        modifier(NGRecede(active: active, progress: progress))
    }
}

// MARK: - Wischen zum Schließen

/// Vom linken Rand nach rechts oder im oberen Bereich nach unten wischen: Die Seite hängt am Finger, schrumpft bis
/// 0,7 und rundet sich auf 42. `progress` (0…1) teilt die Ebene nach außen, damit die Ansicht dahinter näher kommt.
struct NGZoomSwipe: ViewModifier {
    @Binding var progress: CGFloat
    let onDismiss: () -> Void

    @State private var tracking: Axis?
    @State private var translation: CGSize = .zero
    @State private var size: CGSize = .zero
    @State private var insets = EdgeInsets()

    /// Nach unten wischen beginnt nur in der Kopfleiste der Seite (unter der Statusleiste), damit es nicht mit dem
    /// Scrollen der Seite kollidiert.
    private let downZone: CGFloat = 56

    func body(content: Content) -> some View {
        let p = min(1, max(0, progress))
        content
            .environment(\.edgeSwipeHandled, true)
            .background(NGInsetsReader(insets: $insets, size: $size))
            .clipShape(NGRoundedLayerClip(radius: 42 * p, insets: insets))
            .scaleEffect(1 - 0.3 * p)
            .offset(x: translation.width * 0.6, y: translation.height * 0.6)
            .simultaneousGesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .global)
                    .onChanged(changed)
                    .onEnded(ended)
            )
    }

    private func changed(_ value: DragGesture.Value) {
        if tracking == nil {
            let dx = value.translation.width
            let dy = value.translation.height
            if value.startLocation.x < 30, dx > abs(dy) {
                tracking = .horizontal
            } else if value.startLocation.y < insets.top + downZone, dy > abs(dx) * 1.4 {
                tracking = .vertical
            } else {
                return
            }
        }
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        if tracking == .horizontal {
            translation = CGSize(width: max(0, value.translation.width), height: 0)
            progress = translation.width / width
        } else {
            translation = CGSize(width: 0, height: max(0, value.translation.height))
            progress = translation.height / (height * 0.6)
        }
    }

    private func ended(_ value: DragGesture.Value) {
        guard let axis = tracking else { return }
        tracking = nil
        let fast = axis == .horizontal
            ? value.predictedEndTranslation.width > max(size.width, 1) * 0.6
            : value.predictedEndTranslation.height > max(size.height, 1) * 0.45
        if progress >= 0.2 || fast {
            Feedback.ng(.light)
            onDismiss()
        } else {
            withAnimation(NGZoomMotion.springBack) {
                progress = 0
                translation = .zero
            }
        }
    }
}

// MARK: - Gemeinsame Elemente

/// Laufender Zoom einer Seite mit gemeinsamen Elementen: Fortschritt (0 = Karte, 1 = Seite) und die festgehaltenen
/// Rahmen der Quellen.
struct NGZoomFlight {
    var progress: Double
    var sources: [String: CGRect]

    /// Deckkraft beim Schließen: Inhalt ohne Gegenstück blendet zuerst aus (beim Öffnen ist sie früh bei 1).
    var leaving: Double { Swift.min(1, Swift.max(0, (progress - 0.6) / 0.3)) }
}

private struct NGZoomFlightKey: EnvironmentKey {
    static let defaultValue: NGZoomFlight? = nil
}

extension EnvironmentValues {
    var ngZoomFlight: NGZoomFlight? {
        get { self[NGZoomFlightKey.self] }
        set { self[NGZoomFlightKey.self] = newValue }
    }
}

/// Welche Quellen gerade ausgeblendet sind (ihr Gegenstück steht auf der offenen Seite).
@MainActor
final class NGZoomShared: ObservableObject {
    static let shared = NGZoomShared()

    @Published var hidden: Set<String> = []

    /// Rahmen aller sichtbaren Quellen einer Seite: Kennungen "<bereich>/zoom/<seite>.<teil>".
    static func capture(prefix: String, screenID: String) -> (shared: [String: CGRect], ids: Set<String>) {
        let frames = CardFrames.shared
        let head = prefix + "/zoom/"
        var shared: [String: CGRect] = [:]
        var ids: Set<String> = []
        for (id, frame) in frames.frames where id.hasPrefix(head + screenID + ".") {
            guard frame.width > 1, frame.height > 1, frame.intersects(frames.screen) else { continue }
            shared[String(id.dropFirst(head.count))] = frame
            ids.insert(id)
        }
        return (shared: shared, ids: ids)
    }
}

/// Wie ein Ziel in die Form der Quelle gebracht wird: Text gleichmäßig nach der Höhe, Flächen je Achse.
enum NGZoomMode {
    case text, box
}

/// Quelle in einer Karte: meldet ihren Rahmen und ist unsichtbar, solange ihr Gegenstück auf der Seite steht.
private struct NGZoomSourceModifier: ViewModifier {
    let id: String?
    @ObservedObject private var zoom = NGZoomShared.shared

    func body(content: Content) -> some View {
        let hidden = id.map { zoom.hidden.contains($0) } ?? false
        content
            .background(
                GeometryReader { proxy in
                    let _ = id.map { CardFrames.shared.set(proxy.frame(in: .global), for: $0) }
                    Color.clear
                        .onDisappear { if let id { CardFrames.shared.set(nil, for: id) } }
                }
            )
            .opacity(hidden ? 0 : 1)
    }
}

/// Ziel auf der Seite: startet an Lage und Größe der Quelle und gleitet mit dem Ausschnitt an seinen Platz. Ohne
/// Quelle blendet es wie der übrige Inhalt ein.
private struct NGZoomTargetModifier: ViewModifier {
    let key: String?
    let mode: NGZoomMode
    @Environment(\.ngZoomFlight) private var flight

    func body(content: Content) -> some View {
        let source = key.flatMap { flight?.sources[$0] }
        let q = CGFloat(flight?.progress ?? 1)
        let uniform = mode == .text
        let fade: Double = (flight != nil && source == nil) ? (flight?.leaving ?? 1) : 1
        content
            .visualEffect { effect, proxy in
                let target = proxy.frame(in: .global)
                var scale = CGSize(width: 1, height: 1)
                var shift = CGSize.zero
                if let source, q < 1, target.width > 0.5, target.height > 0.5 {
                    let width = source.width + (target.width - source.width) * q
                    let height = source.height + (target.height - source.height) * q
                    let sy = height / target.height
                    scale = CGSize(width: uniform ? sy : width / target.width, height: sy)
                    shift = CGSize(width: source.minX + (target.minX - source.minX) * q - target.minX,
                                   height: source.minY + (target.minY - source.minY) * q - target.minY)
                }
                return effect
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(shift)
            }
            .opacity(fade)
    }
}

/// Inhalt ohne Gegenstück: gleitet nach dem Öffnen gestaffelt 14 pt hoch und blendet ein (ab 170 ms, je Block 45 ms
/// später, 500 ms); beim Schließen blendet er zuerst aus.
private struct NGZoomRestModifier: ViewModifier {
    let index: Int
    @Environment(\.ngZoomFlight) private var flight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let timed: Double = (flight == nil || shown || reduceMotion) ? 1 : 0
        let leaving = flight?.leaving ?? 1
        content
            .opacity(timed * leaving)
            .offset(y: CGFloat(1 - timed) * 14)
            .onAppear {
                guard !shown else { return }
                guard flight != nil, !reduceMotion else {
                    shown = true
                    return
                }
                withAnimation(.timingCurve(0.215, 0.61, 0.355, 1, duration: 0.5).delay(0.17 + 0.045 * Double(index))) {
                    shown = true
                }
            }
    }
}

extension View {
    /// Teil einer Karte, der beim Öffnen der Seite an seinen Platz fliegt (`id` = "today/zoom/sleep.value").
    func ngZoomSource(_ id: String?) -> some View {
        modifier(NGZoomSourceModifier(id: id))
    }

    /// Gegenstück auf der Seite (`key` = "sleep.value").
    func ngZoomTarget(_ key: String?, mode: NGZoomMode = .text) -> some View {
        modifier(NGZoomTargetModifier(key: key, mode: mode))
    }

    /// Übriger Inhalt der Seite, `index` = Reihenfolge des Einblendens.
    func ngZoomRest(_ index: Int) -> some View {
        modifier(NGZoomRestModifier(index: index))
    }
}
