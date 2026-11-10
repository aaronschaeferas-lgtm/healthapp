import SwiftUI

// Nachtgold-Shell (Phase 2): Bühne hinter und zwischen den Tabs.
// • Plasma ganz hinten, Ton je Bereich bzw. Seite (`NGPlasmaMood`), dimmt beim Scrollen bis 50 % und neigt sich.
// • Dunkler Verlauf oben (`scrim`), damit Kopf und Text direkt auf dem Plasma lesbar bleiben.
// • Bereichswechsel `TabStage` (Bewegung.md „Bereich wechseln“): Der alte Bereich gleitet 22 pt gegen die
//   Richtung, sinkt auf 0,985 und blendet aus (300 ms); der neue kommt 34 pt aus der Richtung (560 ms, ease-luxe),
//   seine Blöcke steigen nacheinander auf (`velaCascade`, Werte in `VelaCascadeStyle.tab`).

// MARK: - Scroll-Lage je Bereich

/// Scroll-Lage je Bereich bzw. Seite. Bewusst ein eigenes Objekt: Nur Plasma, Scroll-Kante und eingeklappter
/// Titel beobachten es – die ganze Oberfläche zeichnet beim Scrollen nicht neu.
final class NGChrome: ObservableObject {
    static let shared = NGChrome()

    @Published private(set) var offsets: [String: CGFloat] = [:]

    func offset(_ key: String) -> CGFloat { offsets[key] ?? 0 }

    /// Meldet die Scroll-Lage (pt ab oben). Kleinste Schritte werden verworfen.
    func report(_ value: CGFloat, for key: String) {
        let clamped = min(max(0, value), 900).rounded()
        guard abs((offsets[key] ?? 0) - clamped) >= 1 else { return }
        offsets[key] = clamped
    }

    func reset(_ key: String) {
        guard offsets[key] != nil else { return }
        offsets[key] = nil
    }
}

private struct NGScrollKeyKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// Unter diesem Schlüssel meldet die Scroll-Fläche des Bereichs ihre Lage (`nil` = nicht melden).
    var ngScrollKey: String? {
        get { self[NGScrollKeyKey.self] }
        set { self[NGScrollKeyKey.self] = newValue }
    }
}

// MARK: - Plasma-Stimmung

/// Wie das Plasma gerade aussieht (README „Ebenen“, Bewegung.md „Kontext“).
struct NGPlasmaMood: Equatable {
    var tone: NGTone = .gold
    var speed: Double = 1
    var intensity: Double = 1
    /// Zusätzliche Deckkraft (Blatt offen: gedimmt).
    var dim: Double = 1
    var pulse = false
    var bpm: Double?
    /// Scroll-Lage, die dimmt und neigt (`nil` = steht).
    var scrollKey: String?
}

/// Plasma der Shell: liest nur die Scroll-Lage des aktiven Bereichs und zeichnet sich bei Änderungen allein neu.
struct NGShellPlasma: View {
    let mood: NGPlasmaMood
    @ObservedObject private var chrome = NGChrome.shared

    var body: some View {
        let y = mood.scrollKey.map { min(chrome.offset($0), 700) } ?? 0
        NGPlasma(
            tone: mood.tone,
            speed: mood.speed,
            intensity: mood.intensity,
            opacity: (1 - Double(min(y / 460, 1)) * 0.5) * mood.dim,
            pulse: mood.pulse,
            bpm: mood.bpm,
            tilt: Double(y) * 0.00045
        )
    }
}

/// Dunkler Verlauf oben (Kopf auf dem Plasma): `scrim` → transparent über 220 pt.
struct NGTopScrim: View {
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [NGColor.scrim, NGColor.scrim.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
            Spacer(minLength: 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Bereichswechsel

/// Eine Ebene der Tab-Bühne. Bleibt aufgebaut (Scroll-Lage und Zustand je Bereich), ausgeblendet nimmt sie keine
/// Berührung an. `direction` = Reihenfolge der Tabs (nach rechts +1, nach links −1).
struct NGTabPane: ViewModifier {
    let isActive: Bool
    let direction: CGFloat
    /// Schlüssel für die Scroll-Lage (Plasma dimmt und neigt sich mit).
    let scrollKey: String

    @Environment(\.decorativeMotion) private var parentMotion
    @Environment(\.velaCascadeAt) private var switchedAt
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var opacity: Double = 1
    @State private var offsetX: CGFloat = 0
    @State private var scale: CGFloat = 1
    /// Gleitet gerade hinaus (bleibt dafür noch sichtbar).
    @State private var leaving = false

    func body(content: Content) -> some View {
        content
            // Ausgeblendete Bereiche bleiben aufgebaut, ihre Dauer-Animationen stehen aber still.
            .environment(\.decorativeMotion, parentMotion && isActive)
            // Blöcke steigen beim Hereinkommen nacheinander auf (`velaCascade`).
            .environment(\.velaCascadeActive, isActive)
            .environment(\.ngScrollKey, isActive ? scrollKey : nil)
            .scaleEffect(scale)
            .offset(x: offsetX)
            .opacity(isActive || leaving ? opacity : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            // Ausgeblendete Bereiche melden keine Ziele der App-Tour.
            .transformAnchorPreference(key: TourTargetKey.self, value: .bounds) { value, _ in
                if !isActive { value = [:] }
            }
            .zIndex(isActive ? 1 : (leaving ? 0.5 : 0))
            .onChange(of: isActive) { _, active in
                if active { enter() } else { leave() }
            }
            .onAppear {
                // Erster Besuch eines Bereichs: Er wird gerade erst aufgebaut und kommt wie bei jedem Wechsel herein.
                if isActive, let switchedAt, Date().timeIntervalSince(switchedAt) < 0.4 { enter() }
            }
    }

    private func enter() {
        leaving = false
        var instant = Transaction()
        instant.disablesAnimations = true
        guard !reduceMotion else {
            withTransaction(instant) {
                opacity = 1
                offsetX = 0
                scale = 1
            }
            return
        }
        withTransaction(instant) {
            opacity = 0
            offsetX = 34 * direction
            scale = 1
        }
        // Erst im nächsten Durchlauf animieren, damit der Ausgangszustand wirklich gezeichnet wurde.
        DispatchQueue.main.async {
            withAnimation(NGMotion.luxe(0.56)) {
                opacity = 1
                offsetX = 0
            }
        }
    }

    private func leave() {
        guard !reduceMotion else {
            leaving = false
            return
        }
        leaving = true
        withAnimation(.timingCurve(0.4, 0, 1, 1, duration: 0.3)) {
            opacity = 0
            offsetX = -22 * direction
            scale = 0.985
        }
        // Danach unsichtbar; die Ebene nimmt schon jetzt keine Berührung mehr an.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            if !isActive { leaving = false }
        }
    }
}

extension View {
    /// Ebene `scrollKey` der Tab-Bühne (siehe `NGTabPane`).
    func ngTabPane(isActive: Bool, direction: CGFloat, scrollKey: String) -> some View {
        modifier(NGTabPane(isActive: isActive, direction: direction, scrollKey: scrollKey))
    }
}

// MARK: - Scroll-Lage melden

private struct NGScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension View {
    /// Oben in einer Scroll-Fläche: meldet, wie weit gescrollt ist (Koordinatenraum `space`).
    func ngReportScroll(in space: String) -> some View {
        modifier(NGScrollReporter(space: space))
    }
}

private struct NGScrollReporter: ViewModifier {
    let space: String
    @Environment(\.ngScrollKey) private var scrollKey

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: NGScrollOffsetKey.self, value: -proxy.frame(in: .named(space)).minY)
                }
            )
            .onPreferenceChange(NGScrollOffsetKey.self) { [scrollKey] value in
                guard let key = scrollKey else { return }
                NGChrome.shared.report(value, for: key)
            }
    }
}
