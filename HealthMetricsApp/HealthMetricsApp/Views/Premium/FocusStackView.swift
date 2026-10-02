import SwiftUI

/// Ein Bereich im Fokus-Modus: Titel und Farbe für die Leiste rechts, dazu der Inhalt (meist eine Karte).
/// Die `id` vergibt `FocusStackView` selbst (Position in der Liste).
struct FocusSection: Identifiable {
    /// Wo ein Bereich, der in den nutzbaren Bereich passt, im Fokus einrastet.
    enum Placement {
        /// Mittig im nutzbaren Bereich (lässt bei kleinen Karten oben viel Platz frei).
        case center
        /// Oben, direkt unter der Kopfzeile (Standard) – kein ungenutzter Raum über dem Inhalt.
        case top
    }

    var id = 0
    let title: String
    let color: Color
    let placement: Placement
    let content: AnyView

    init<Content: View>(_ title: String, color: Color, placement: Placement = .top, @ViewBuilder content: () -> Content) {
        self.title = title
        self.color = color
        self.placement = placement
        self.content = AnyView(content())
    }
}

/// Sprung zu einem bestimmten Bereich von außen (z.B. "Übung angetippt → zur Übungskarte").
struct FocusJump: Equatable {
    private(set) var index = 0
    private(set) var token = 0

    mutating func go(to index: Int) {
        self.index = index
        token += 1
    }
}

/// Erlaubt Bereiche wie Views aufzuschreiben – inklusive `if`, `if let` und `ForEach`-artiger Schleifen.
@resultBuilder
enum FocusSectionsBuilder {
    static func buildExpression(_ section: FocusSection) -> [FocusSection] { [section] }
    static func buildExpression(_ sections: [FocusSection]) -> [FocusSection] { sections }
    static func buildBlock(_ parts: [FocusSection]...) -> [FocusSection] { parts.flatMap { $0 } }
    static func buildOptional(_ part: [FocusSection]?) -> [FocusSection] { part ?? [] }
    static func buildEither(first part: [FocusSection]) -> [FocusSection] { part }
    static func buildEither(second part: [FocusSection]) -> [FocusSection] { part }
    static func buildArray(_ parts: [[FocusSection]]) -> [FocusSection] { parts.flatMap { $0 } }
    static func buildLimitedAvailability(_ part: [FocusSection]) -> [FocusSection] { part }
}

/// Einheitliches Gerüst für Unterseiten im Fokus-Modus: Hintergrund-Glow, feste Kopfzeile oben (Zurück,
/// Titel, ⓘ bleiben immer erreichbar), darunter die Bereiche als `FocusStackView`. Vom linken Rand nach
/// rechts wischen schließt die Seite (wie bisher bei `PremiumScreenScaffold`).
struct PremiumFocusScaffold<Header: View>: View {
    let glow: ScreenGlowStyle
    let onClose: () -> Void
    var resetToken: Int = 0
    @ViewBuilder let header: () -> Header
    @FocusSectionsBuilder let sections: () -> [FocusSection]

    var body: some View {
        ZStack {
            ScreenGlow(style: glow)
            VStack(spacing: 0) {
                header()
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                FocusStackView(sections: sections(), resetToken: resetToken, bottomReserve: 20)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { value in
                    if value.startLocation.x < 30, value.translation.width > 80, abs(value.translation.height) < 90 {
                        onClose()
                    }
                }
        )
    }
}

/// Startseite im Fokus-Modus (Teil 9): Die Bereiche liegen untereinander auf einer "Spur", genau einer ist
/// im Fokus und rastet oben im nutzbaren Bereich ein (direkt unter der Kopfzeile); die übrigen sind abgedunkelt (Deckkraft .34,
/// Skalierung .955). Eine Wischgeste wechselt genau einen Bereich (ab 36 pt oder 300 pt/s),
/// an den Enden federt ein Gummiband zurück. Höhere Karten richten sich oben aus und lassen sich innerhalb
/// verschieben, bevor zum nächsten Bereich gewechselt wird. Rechts eine Leiste zum Springen und Scrubben.
///
/// Performance: Der Fokus ist bewusst eigener State – ein Bereichswechsel rendert nur diese Ansicht neu,
/// nicht das ganze Dashboard. Pro Frame ändern sich nur Versatz, Skalierung und Deckkraft (keine Filter
/// oder Schatten, die jedes Frame neu gerechnet werden müssten).
struct FocusStackView: View {
    let sections: [FocusSection]
    /// Erhöhen → zurück zum ersten Bereich (Tab erneut getippt, nach Tour/Abend-Intro).
    var resetToken: Int = 0
    /// Platz unten für die Navigationsleiste (+ 8 pt Luft); auf Unterseiten ohne Leiste deutlich weniger.
    var bottomReserve: CGFloat = 82
    /// Sprung zu einem Bereich von außen.
    var jump = FocusJump()
    /// Ziel der App-Tour (Teil 11) für die Leiste rechts – nur auf der Startseite.
    var railTourTarget: TourTarget?

    init(sections: [FocusSection], resetToken: Int = 0, bottomReserve: CGFloat = 82, jump: FocusJump = FocusJump(), railTourTarget: TourTarget? = nil) {
        self.sections = sections.enumerated().map { index, section in
            var section = section
            section.id = index
            return section
        }
        self.resetToken = resetToken
        self.bottomReserve = bottomReserve
        self.jump = jump
        self.railTourTarget = railTourTarget
    }

    init(resetToken: Int = 0, bottomReserve: CGFloat = 82, @FocusSectionsBuilder content: () -> [FocusSection]) {
        self.init(sections: content(), resetToken: resetToken, bottomReserve: bottomReserve)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var focus = 0
    @State private var heights: [Int: CGFloat] = [:]
    @State private var drag: CGFloat = 0
    /// Weg bis zum Erkennen der Geste (`minimumDistance`) – wird abgezogen, damit die Spur nicht springt.
    @State private var dragStart: CGFloat = 0
    @State private var isDragging = false
    /// Verschiebung innerhalb einer Karte, die höher als der nutzbare Bereich ist (0 = oben ausgerichtet).
    @State private var inner: CGFloat = 0
    @State private var railActive = false
    /// Finger liegt auf und die Wischgeste ist erkannt (setzt sich auch bei Abbruch zuverlässig zurück).
    @GestureState private var touching = false
    /// Während und kurz nach einer Wischgeste reagieren die Karten nicht auf Tippen – sonst öffnet das
    /// Loslassen über einem Button versehentlich eine Unterseite.
    @State private var tapsBlocked = false
    @State private var unblockGeneration = 0
    /// Die Geste begann waagerecht (z.B. Scrubben in einem Diagramm) – dann bewegt sie die Spur nicht.
    @State private var horizontalLock = false

    private static let spacing: CGFloat = 16
    /// Abstand oben bei `.top` (knapp unter dem weichen Ausblenden am oberen Rand).
    private static let topInset: CGFloat = 14
    private static let threshold: CGFloat = 36
    private static let velocityThreshold: CGFloat = 300

    private var trackAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.75)
    }

    var body: some View {
        GeometryReader { geo in
            let usable = max(1, geo.size.height - bottomReserve)
            let state = dragState(usable: usable)

            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: Self.spacing) {
                    ForEach(sections) { section in
                        card(section, emphasis: emphasis(of: section.id, position: Double(focus) + state.progress))
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 30)
                .frame(width: geo.size.width, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: state.offset)

                // Nur ein Bereich (z.B. während der AyriAge-Enthüllung) → keine Leiste.
                if sections.count > 1 {
                    // Viele Bereiche (z.B. AyriAge) auf kleinen Geräten: Markierungen rücken zusammen.
                    rail(step: max(24, min(44, (usable - 150) / CGFloat(sections.count))))
                        .tourTarget(railTourTarget)
                        .position(x: geo.size.width - 14, y: usable / 2)
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .mask(edgeFade(height: geo.size.height))
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .updating($touching) { _, state, _ in state = true }
                    .onChanged { value in
                        guard !railActive, !horizontalLock else { return }
                        if !isDragging {
                            // Richtung wird einmal am Anfang entschieden: waagerecht gehört der Karte
                            // (Diagramme, Karussells), senkrecht der Spur.
                            guard abs(value.translation.height) > abs(value.translation.width) else {
                                horizontalLock = true
                                return
                            }
                            isDragging = true
                            dragStart = value.translation.height
                            // Ab jetzt reagieren die Karten nicht mehr auf Tippen.
                            tapsBlocked = true
                        }
                        drag = value.translation.height - dragStart
                    }
                    .onEnded { value in
                        guard isDragging else { return }
                        finishDrag(translation: value.translation.height - dragStart, velocity: value.velocity.height, usable: usable)
                    }
            )
            .onPreferenceChange(FocusHeightKey.self) { newHeights in
                if newHeights != heights { heights = newHeights }
            }
        }
        .sensoryFeedback(.selection, trigger: focus)
        .onChange(of: resetToken) { _, _ in go(to: 0) }
        .onChange(of: jump) { _, target in go(to: target.index) }
        .onChange(of: touching) { _, active in
            if !active {
                horizontalLock = false
                unblockTaps()
            }
        }
        .onChange(of: sections.count) { _, count in
            // Bereich weggefallen (z.B. Daten geändert) → Fokus bleibt im gültigen Bereich.
            if focus >= count { focus = max(0, count - 1) }
        }
    }

    // MARK: Karten

    private func card(_ section: FocusSection, emphasis: Double) -> some View {
        section.content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: FocusHeightKey.self, value: [section.id: proxy.size.height])
                }
            )
            .allowsHitTesting(section.id == focus && !tapsBlocked)
            .disabled(tapsBlocked)
            .scaleEffect(0.955 + 0.045 * emphasis)
            .opacity(0.34 + 0.66 * emphasis)
            .overlay {
                if section.id != focus {
                    // Tippen auf eine abgedunkelte Karte holt sie in den Fokus.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { go(to: section.id) }
                        .allowsHitTesting(!tapsBlocked)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(section.title)
            .accessibilityAction(named: "In den Fokus holen") { go(to: section.id) }
    }

    /// Tippen erst 0,3 s nach dem Loslassen wieder freigeben (der Finger hebt über einem Button ab).
    /// Wurde die Geste vom System abgebrochen (kein `onEnded`), federt die Spur hier zurück.
    private func unblockTaps() {
        unblockGeneration += 1
        let generation = unblockGeneration
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard generation == unblockGeneration, !touching else { return }
            tapsBlocked = false
            if isDragging {
                withAnimation(trackAnimation) {
                    isDragging = false
                    drag = 0
                }
            }
        }
    }

    private func emphasis(of index: Int, position: Double) -> Double {
        max(0, 1 - abs(Double(index) - position))
    }

    // MARK: Positionen

    private func height(_ index: Int) -> CGFloat { heights[index] ?? 0 }

    private func top(_ index: Int) -> CGFloat {
        (0..<index).reduce(0) { $0 + height($1) + Self.spacing }
    }

    private func isTall(_ index: Int, usable: CGFloat) -> Bool { height(index) > usable }

    private func minInner(_ index: Int, usable: CGFloat) -> CGFloat { min(0, usable - height(index)) }

    /// Spur-Verschiebung, wenn `index` im Fokus ist (oben bzw. mittig je nach `placement`, bei hohen Karten oben + `innerOffset`).
    private func baseOffset(_ index: Int, usable: CGFloat, innerOffset: CGFloat) -> CGFloat {
        let h = height(index)
        if h <= usable {
            let placement = sections.indices.contains(index) ? sections[index].placement : .top
            let inset = placement == .top ? min(Self.topInset, ((usable - h) / 2).rounded()) : ((usable - h) / 2).rounded()
            return -top(index) + inset
        }
        return -top(index) + innerOffset
    }

    /// Abstand zum Nachbarbereich in Zugrichtung (für die anteilige Überblendung).
    private func step(from index: Int, down: Bool) -> CGFloat {
        let neighbor = down ? index + 1 : index - 1
        guard sections.indices.contains(neighbor) else { return 1 }
        return max(1, height(index) / 2 + Self.spacing + height(neighbor) / 2)
    }

    private func dragState(usable: CGFloat) -> (offset: CGFloat, progress: Double) {
        let index = focus
        let t = isDragging ? drag : 0
        var innerNow = inner
        var over = t
        if isTall(index, usable: usable) {
            let lower = minInner(index, usable: usable)
            // `inner` kann ein Platzhalter sein ("unten ausrichten" = −10.000) – erst begrenzen, dann
            // die Zugstrecke addieren. Sonst zählt der Platzhalter als riesiger Zug und die Spur schießt
            // aus dem Bild (Bereich wirkt leer).
            let target = min(0, max(lower, inner)) + t
            innerNow = min(0, max(lower, target))
            over = target - innerNow
        }
        let atEdge = (over > 0 && index == 0) || (over < 0 && index == sections.count - 1)
        let extra: CGFloat = atEdge ? (over > 0 ? 1 : -1) * min(60, abs(over) * 0.35) : over * 0.6
        let progress = atEdge || extra == 0 ? 0 : Double(-extra / step(from: index, down: extra < 0))
        return (baseOffset(index, usable: usable, innerOffset: innerNow) + extra, max(-1, min(1, progress)))
    }

    private func finishDrag(translation: CGFloat, velocity: CGFloat, usable: CGFloat) {
        let index = focus
        let tall = isTall(index, usable: usable)
        let lower = minInner(index, usable: usable)
        let startInner = min(0, max(lower, inner))
        let target = startInner + translation
        let innerNow = tall ? min(0, max(lower, target)) : 0
        let over = tall ? target - innerNow : translation

        let canNext = index < sections.count - 1
        let canPrev = index > 0
        let atBottom = !tall || startInner <= lower + 0.5
        let atTop = !tall || startInner >= -0.5

        if canNext && (over < -Self.threshold || (atBottom && over <= 0 && velocity < -Self.velocityThreshold)) {
            go(to: index + 1)
        } else if canPrev && (over > Self.threshold || (atTop && over >= 0 && velocity > Self.velocityThreshold)) {
            go(to: index - 1)
        } else {
            withAnimation(trackAnimation) {
                isDragging = false
                drag = 0
                if tall { inner = min(0, max(lower, innerNow + velocity * 0.12)) }
            }
        }
    }

    private func go(to index: Int) {
        guard sections.indices.contains(index) else { return }
        let coming = index < focus
        withAnimation(trackAnimation) {
            isDragging = false
            drag = 0
            // Hohe Karte von unten erreicht → unten ausrichten (wird auf die Kartengrenze geklemmt), sonst oben.
            inner = coming ? -10_000 : 0
            focus = index
        }
    }

    // MARK: Ausblendung oben/unten

    /// Weiche Kanten oben (18 pt) und unten (über der Navigationsleiste). Die Stopps werden geklemmt, damit
    /// sie auch bei sehr kleiner oder noch nicht gemessener Höhe (0 pt beim ersten Layout) aufsteigend bleiben.
    private func edgeFade(height: CGFloat) -> LinearGradient {
        let h = max(height, 1)
        let top = min(18 / h, 0.45)
        let bottom = min(1, max(top + 0.01, (h - bottomReserve + 14) / h))
        return LinearGradient(stops: [
            .init(color: .clear, location: 0),
            .init(color: .black, location: top),
            .init(color: .black, location: bottom),
            .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    // MARK: Leiste

    private func rail(step: CGFloat) -> some View {
        let active = sections.first { $0.id == focus } ?? sections.first
        return VStack(spacing: 10) {
            if let active {
                Text(active.title.uppercased())
                    .font(AppPalette.font(10, .black))
                    .tracking(1.6)
                    .foregroundStyle(active.color)
                    .fixedSize()
                    .rotationEffect(.degrees(90))
                    .frame(width: 16, height: 110)
                    .id(active.id)
                    .transition(.opacity)
            }
            VStack(spacing: 0) {
                ForEach(sections) { section in
                    let isActive = section.id == focus
                    Capsule()
                        .fill(isActive ? section.color : Color.white.opacity(0.28))
                        .frame(width: 4, height: isActive ? min(30, step - 6) : 10)
                        .shadow(color: isActive ? section.color.opacity(0.8) : .clear, radius: 6)
                        .frame(width: 28, height: step)
                        .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.5), value: isActive)
                }
            }
            .background {
                if railActive {
                    Capsule().fill(.ultraThinMaterial).frame(width: 36)
                }
            }
            .overlay(alignment: .trailing) {
                if railActive {
                    VStack(spacing: 0) {
                        ForEach(sections) { section in
                            Text(section.title)
                                .font(AppPalette.font(12, section.id == focus ? .bold : .medium))
                                .foregroundStyle(section.id == focus ? section.color : AppPalette.textSecondary)
                                .fixedSize()
                                .frame(height: step)
                        }
                    }
                    .padding(.horizontal, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .offset(x: -44)
                    .transition(.opacity)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !railActive { withAnimation(.easeOut(duration: 0.2)) { railActive = true } }
                        let index = min(sections.count - 1, max(0, Int(value.location.y / step)))
                        if index != focus { go(to: index) }
                    }
                    .onEnded { _ in
                        withAnimation(.easeOut(duration: 0.25)) { railActive = false }
                    }
            )
        }
        .animation(.easeOut(duration: 0.2), value: focus)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bereiche")
        .accessibilityValue(active?.title ?? "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: go(to: focus + 1)
            case .decrement: go(to: focus - 1)
            @unknown default: break
            }
        }
    }
}

/// Gemessene Höhen der Bereiche (Index → Höhe).
private struct FocusHeightKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}
