import SwiftUI

// Übergänge: Blöcke eines Bereichs steigen nacheinander auf – seit Nachtgold Teil des Bereichswechsels
// (`NGTabPane`, Bewegung.md „Bereich wechseln“) und des Aufbaus einer Seite nach dem Zoom.
// Die Kaskade lässt die ersten Blöcke eines Bereichs nacheinander aufsteigen – ausgelöst nur durch einen Tab-Wechsel
// bzw. das Öffnen einer Seite aus einer Karte, nie beim Scrollen.

/// Abstimmung der Kaskade.
enum VelaCascadeStyle {
    /// Nachtgold „Bereich wechseln“ (`TabStage`): 16 pt, Kopf nach 60 ms, je Block 55 ms später (höchstens 330 ms),
    /// 640 ms ease-luxe.
    case tab
    /// Seite aus Karte (Nachtgold: Inhalt nach der Ankunft): 14 pt, Start nach 170 ms, je 45 ms, 500 ms.
    case page

    var distance: CGFloat { self == .tab ? 16 : 14 }
    var start: Double { self == .tab ? 0.06 : 0.17 }
    var step: Double { self == .tab ? 0.055 : 0.045 }
    var duration: Double { self == .tab ? 0.64 : 0.5 }
    var maxBlocks: Int { self == .tab ? 12 : 8 }
    /// Spätester Start eines Blocks.
    var maxDelay: Double { self == .tab ? 0.33 : 0.5 }
}

private struct VelaCascadeActiveKey: EnvironmentKey {
    static let defaultValue = true
}

private struct VelaCascadeAtKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

private struct VelaCascadeStyleKey: EnvironmentKey {
    static let defaultValue = VelaCascadeStyle.tab
}

extension EnvironmentValues {
    /// Ist der umgebende Bereich gerade sichtbar? Wechsel auf `true` startet die Kaskade.
    var velaCascadeActive: Bool {
        get { self[VelaCascadeActiveKey.self] }
        set { self[VelaCascadeActiveKey.self] = newValue }
    }

    /// Zeitpunkt des letzten Tab-Wechsels bzw. der Öffnung; Blöcke, die kurz danach erscheinen, steigen mit auf.
    var velaCascadeAt: Date? {
        get { self[VelaCascadeAtKey.self] }
        set { self[VelaCascadeAtKey.self] = newValue }
    }

    var velaCascadeStyle: VelaCascadeStyle {
        get { self[VelaCascadeStyleKey.self] }
        set { self[VelaCascadeStyleKey.self] = newValue }
    }
}

private struct VelaCascade: ViewModifier {
    let index: Int

    @Environment(\.velaCascadeActive) private var active
    @Environment(\.velaCascadeAt) private var cascadeAt
    @Environment(\.velaCascadeStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hidden = false

    func body(content: Content) -> some View {
        content
            .opacity(hidden ? 0 : 1)
            .offset(y: hidden ? style.distance : 0)
            .onChange(of: active) { _, isActive in
                if isActive { run() }
            }
            .onAppear {
                // Bereich wird gerade erst aufgebaut (erster Besuch eines Tabs, frisch geöffnete Seite).
                if active, let cascadeAt, Date().timeIntervalSince(cascadeAt) < 0.5 { run() }
            }
    }

    private func run() {
        guard !reduceMotion, index < style.maxBlocks else { return }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { hidden = true }
        let delay = min(style.maxDelay, style.start + style.step * Double(index))
        let duration = style.duration
        // Erst im nächsten Durchlauf animieren, damit der versteckte Zustand wirklich gezeichnet wurde.
        DispatchQueue.main.async {
            withAnimation(NGMotion.luxe(duration).delay(delay)) { hidden = false }
        }
    }
}

extension View {
    /// Block `index` (0 = oben) der Kaskade; Blöcke ab `maxBlocks` stehen sofort.
    func velaCascade(_ index: Int) -> some View {
        modifier(VelaCascade(index: index))
    }
}
