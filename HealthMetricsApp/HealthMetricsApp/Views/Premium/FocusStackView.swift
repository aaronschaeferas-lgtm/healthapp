import SwiftUI

/// Ein Bereich im Fokus-Modus: Titel und Farbe für die Leiste rechts, dazu der Inhalt (meist eine Karte).
/// Die `id` vergibt `FocusStackView` selbst (Position in der Liste). Kleine aufeinanderfolgende Bereiche
/// bündelt `FocusStackView` automatisch zu einem gemeinsamen Scrollbereich – außer `standalone` ist gesetzt.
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
    /// Bereich steht immer für sich (z.B. Hero-Karten wie "Tagesform" oder "Jetzt").
    let standalone: Bool
    let content: AnyView

    init<Content: View>(_ title: String, color: Color, placement: Placement = .top, standalone: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.color = color
        self.placement = placement
        self.standalone = standalone
        self.content = AnyView(content())
    }

    /// Teil 15: Schlüssel für die eigene Reihenfolge der Seite (`LayoutStore`); ohne Schlüssel bleibt der
    /// Bereich immer sichtbar und vorne (Kontext-Karten).
    private(set) var key: String?

    func keyed(_ key: String) -> FocusSection {
        var copy = self
        copy.key = key
        return copy
    }
}

/// Sprung zu einem bestimmten Bereich von außen (z.B. "Übung angetippt → zur Übungskarte"). `index` ist die
/// Position des Bereichs in der Liste – liegt er in einer Gruppe, rückt die ganze Gruppe in den Fokus.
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
    @Environment(\.edgeSwipeHandled) private var edgeSwipeHandled

    var body: some View {
        ZStack {
            ScreenGlow(style: glow)
            VStack(spacing: 0) {
                header()
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                // Pulse: durchgehende Scroll-Seite; die Karten bringen ihren eigenen Kopf mit.
                PulseSectionScroll(sections: sections(), resetToken: resetToken, bottomReserve: 32, showsLabels: false)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { value in
                    if value.startLocation.x < 30, value.translation.width > 80, abs(value.translation.height) < 90 {
                        onClose()
                    }
                },
            // Schließt die umgebende Ebene interaktiv (Teil 12), entfällt die einfache Geste hier.
            including: edgeSwipeHandled ? .subviews : .all
        )
    }
}

/// Startseite im Fokus-Modus (Teil 9): Die Bereiche liegen untereinander auf einer "Spur", genau einer ist
/// im Fokus und rastet oben im nutzbaren Bereich ein (direkt unter der Kopfzeile); die übrigen sind abgedunkelt (Deckkraft .34,
/// Skalierung .955). Eine Wischgeste wechselt genau einen Bereich (ab 36 pt oder 300 pt/s),
/// an den Enden federt ein Gummiband zurück. Höhere Karten richten sich oben aus und lassen sich innerhalb
/// verschieben, bevor zum nächsten Bereich gewechselt wird. Rechts eine Leiste zum Springen und Scrubben.
///
/// Gruppen: Aufeinanderfolgende Bereiche, die zusammen höchstens 80 % des nutzbaren Bereichs belegen,
/// bilden einen gemeinsamen Scrollbereich (ein Fokus, ein Eintrag in der Leiste). Die Höhen werden zur
/// Laufzeit gemessen, die Gruppen passen sich also an wechselnde Kartengrößen an (z.B. Planer je nach
/// Status). Die Gruppe im Fokus wird dabei nie aufgeteilt – klappt eine Karte auf, bleibt alles, wie es
/// ist, bis zum nächsten Wechsel. Da Abstände innerhalb und zwischen Gruppen gleich sind, ändert eine
/// Neugruppierung das Layout der Spur nicht, nur Fokus, Abdunkeln und Leiste.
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
    /// Teil 12: Zug nach unten auf dem ersten Bereich aktualisiert (Tropfen-Kugel). `nil` = Gummiband wie bisher.
    var onRefresh: (() async -> Void)?

    init(sections: [FocusSection], resetToken: Int = 0, bottomReserve: CGFloat = 82, jump: FocusJump = FocusJump(), railTourTarget: TourTarget? = nil, onRefresh: (() async -> Void)? = nil) {
        self.sections = sections.enumerated().map { index, section in
            var section = section
            section.id = index
            return section
        }
        self.resetToken = resetToken
        self.bottomReserve = bottomReserve
        self.jump = jump
        self.railTourTarget = railTourTarget
        self.onRefresh = onRefresh
    }

    init(resetToken: Int = 0, bottomReserve: CGFloat = 82, @FocusSectionsBuilder content: () -> [FocusSection]) {
        self.init(sections: content(), resetToken: resetToken, bottomReserve: bottomReserve)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Aktualisieren von außen gesetzt (z.B. Planer mit zwei Stapeln für Morgen/Abend).
    @Environment(\.focusRefresh) private var environmentRefresh
    private var refreshAction: (() async -> Void)? { onRefresh ?? environmentRefresh }

    /// Erster Bereich der Gruppe im Fokus (Index in `sections`, immer ein Gruppenanfang).
    @State private var focus = 0
    @State private var heights: [Int: CGFloat] = [:]
    /// Anfänge der Gruppen (Indizes in `sections`); gilt nur für die Bereiche, für die sie berechnet wurden
    /// (`groupedCount`; bei geänderter Liste wird sofort neu gruppiert) – sonst steht jeder Bereich für sich.
    @State private var groupStarts: [Int] = []
    @State private var groupedCount = 0
    /// Zuletzt gemessene nutzbare Höhe (für die Gruppierung außerhalb des `GeometryReader`).
    @State private var viewport: CGFloat = 0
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

    // Pull-to-Refresh (Teil 12)
    enum RefreshPhase { case idle, pulling, armed, loading, finishing }
    @State private var refreshPhase: RefreshPhase = .idle
    /// Inhalt bleibt während des Ladens 64 pt unten.
    @State private var refreshHold: CGFloat = 0
    /// Schnapp-Federung der Kugel an der Schwelle (1,18 → 0,86 → 1).
    @State private var orbSnap: CGFloat = 1
    private static let refreshThreshold: CGFloat = 72
    private static let refreshHoldDistance: CGFloat = 64

    private static let spacing: CGFloat = 16
    /// Abstand oben bei `.top` (knapp unter dem weichen Ausblenden am oberen Rand).
    private static let topInset: CGFloat = 14
    private static let threshold: CGFloat = 36
    private static let velocityThreshold: CGFloat = 300
    /// Anteil des nutzbaren Bereichs, den eine Gruppe aus mehreren Bereichen höchstens belegen darf.
    private static let groupFill: CGFloat = 0.8

    private var trackAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.75)
    }

    var body: some View {
        GeometryReader { geo in
            let usable = max(1, geo.size.height - bottomReserve)
            let state = dragState(usable: usable)

            ZStack(alignment: .topLeading) {
                let groupOf = groupIndexBySection
                let position = Double(focusGroup) + state.progress
                VStack(alignment: .leading, spacing: Self.spacing) {
                    ForEach(sections) { section in
                        let group = groupOf[section.id] ?? section.id
                        card(section, group: group, emphasis: emphasis(of: group, position: position))
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 30)
                .frame(width: geo.size.width, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: state.offset + refreshHold)

                // Nur ein Bereich bzw. eine Gruppe (z.B. während der AyriAge-Enthüllung) → keine Leiste.
                if groups.count > 1 {
                    // Viele Bereiche (z.B. AyriAge) auf kleinen Geräten: Markierungen rücken zusammen.
                    rail(step: max(24, min(44, (usable - 150) / CGFloat(groups.count))))
                        .tourTarget(railTourTarget)
                        .position(x: geo.size.width - 14, y: usable / 2)
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .mask(edgeFade(height: geo.size.height))
            .overlay(alignment: .topLeading) {
                // Nur während Zug/Laden vorhanden – sonst liefe die Kugel unsichtbar mit 30 Bildern/s weiter.
                if refreshAction != nil, refreshPhase != .idle {
                    refreshOrb(pull: state.pull, centerX: (geo.size.width - 14) / 2)
                        .transition(.opacity.combined(with: .offset(y: -40)))
                }
            }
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
                        updateRefresh(pull: dragState(usable: usable).pull)
                    }
                    .onEnded { value in
                        guard isDragging else { return }
                        let armed = refreshPhase == .armed
                        finishDrag(translation: value.translation.height - dragStart, velocity: value.velocity.height, usable: usable)
                        if armed {
                            startRefresh()
                        } else if refreshPhase == .pulling {
                            withAnimation(trackAnimation) { refreshPhase = .idle }
                        }
                    }
            )
            .onPreferenceChange(FocusHeightKey.self) { newHeights in
                if newHeights != heights {
                    heights = newHeights
                    regroup()
                }
            }
            .onChange(of: usable, initial: true) { _, value in
                viewport = value
                regroup()
            }
        }
        .appHaptic(.selection, trigger: focus)
        .onChange(of: resetToken) { _, _ in go(toSection: 0) }
        .onChange(of: jump) { _, target in go(toSection: target.index) }
        .onChange(of: touching) { _, active in
            if !active {
                horizontalLock = false
                unblockTaps()
            }
        }
        .onChange(of: layoutSignature) { _, _ in
            // Alte Gruppen gelten nicht mehr – erst einzeln, dann neu bündeln (nie Bereiche fremder Gruppen
            // zusammenhalten).
            groupStarts = []
            // Bereich weggefallen (z.B. Daten geändert) → Fokus bleibt im gültigen Bereich.
            if focus >= sections.count { focus = max(0, sections.count - 1) }
            regroup()
        }
    }

    // MARK: Gruppen

    /// Ändert sich die Liste der Bereiche, wird neu gruppiert.
    private var layoutSignature: [String] {
        sections.map { "\($0.title)|\($0.standalone)" }
    }

    /// Gruppen als Bereiche von Indizes in `sections` (lückenlos, aufsteigend). Solange (noch) keine
    /// Gruppierung für genau diese Bereiche vorliegt, steht jeder Bereich für sich – nie alles in einem.
    private var groups: [Range<Int>] {
        let count = sections.count
        guard count > 0 else { return [] }
        // Bewusst billig (läuft während einer Wischgeste mehrmals pro Bild): nur die Anzahl prüfen, die
        // Liste selbst vergleicht `onChange(of: layoutSignature)` einmal je Zeichnen.
        guard !groupStarts.isEmpty, groupedCount == count else {
            return (0..<count).map { $0..<($0 + 1) }
        }
        var starts = groupStarts.filter { $0 > 0 && $0 < count }
        starts.insert(0, at: 0)
        // Der Fokus ist immer ein Gruppenanfang.
        if focus > 0, focus < count, !starts.contains(focus) {
            starts.append(focus)
            starts.sort()
        }
        return starts.indices.map { i in starts[i]..<(i + 1 < starts.count ? starts[i + 1] : count) }
    }

    private var groupIndexBySection: [Int: Int] {
        var map: [Int: Int] = [:]
        for (index, group) in groups.enumerated() {
            for section in group { map[section] = index }
        }
        return map
    }

    /// Index der Gruppe im Fokus.
    private var focusGroup: Int {
        groups.firstIndex { $0.contains(focus) } ?? 0
    }

    private func group(_ index: Int) -> Range<Int> {
        let all = groups
        return all.indices.contains(index) ? all[index] : index..<(index + 1)
    }

    /// Bündelt aufeinanderfolgende Bereiche, solange sie zusammen höchstens `groupFill` des nutzbaren
    /// Bereichs belegen. `keep` (die Gruppe im Fokus) bleibt zusammen und beginnt eine eigene Gruppe,
    /// darf aber weitere Bereiche aufnehmen. Noch nicht gemessene Bereiche stehen für sich.
    private func packedStarts(keeping keep: Range<Int>?) -> [Int] {
        let count = sections.count
        guard count > 0 else { return [] }
        let limit = viewport * Self.groupFill
        var starts: [Int] = []
        var index = 0
        while index < count {
            starts.append(index)
            var end = index + 1
            if let keep, keep.lowerBound == index {
                end = max(end, min(keep.upperBound, count))
            }
            var total = (index..<end).reduce(0) { $0 + height($1) } + CGFloat(end - index - 1) * Self.spacing
            let open = viewport > 0
                && (index..<end).allSatisfy { !sections[$0].standalone && height($0) > 0 }
            while open, end < count {
                let added = total + Self.spacing + height(end)
                guard keep?.lowerBound != end, !sections[end].standalone, height(end) > 0, added <= limit else { break }
                total = added
                end += 1
            }
            index = end
        }
        return starts
    }

    /// Neu gruppieren, ohne die Gruppe im Fokus aufzuteilen (Layout der Spur bleibt gleich).
    private func regroup() {
        let next = packedStarts(keeping: group(focusGroup))
        if next != groupStarts { groupStarts = next }
        if groupedCount != sections.count { groupedCount = sections.count }
    }

    // MARK: Karten

    private func card(_ section: FocusSection, group: Int, emphasis: Double) -> some View {
        let focused = group == focusGroup
        return section.content
            // Verschachtelte Stapel (Unterseiten) erben das Aktualisieren nicht.
            .environment(\.focusRefresh, nil)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GeometryReader { proxy in
                    // Auf ganze Punkte gerundet: Bruchteile, die zwischen zwei Layout-Durchgängen schwanken, lösten
                    // sonst "Bound preference … tried to update multiple times per frame" aus.
                    Color.clear.preference(key: FocusHeightKey.self, value: [section.id: proxy.size.height.rounded()])
                }
            )
            .allowsHitTesting(focused && !tapsBlocked)
            .disabled(tapsBlocked)
            .scaleEffect(0.955 + 0.045 * emphasis)
            .opacity(0.34 + 0.66 * emphasis)
            .overlay {
                if !focused {
                    // Tippen auf eine abgedunkelte Karte holt sie (mit ihrer Gruppe) in den Fokus.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { go(toSection: section.id) }
                        .allowsHitTesting(!tapsBlocked)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(section.title)
            .accessibilityAction(named: "In den Fokus holen") { go(toSection: section.id) }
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

    /// Gemessene Höhe eines Bereichs (Index in `sections`).
    private func height(_ section: Int) -> CGFloat { heights[section] ?? 0 }

    /// Höhe einer Gruppe (Index in `groups`).
    private func groupHeight(_ index: Int) -> CGFloat {
        let range = group(index)
        return range.reduce(0) { $0 + height($1) } + CGFloat(max(0, range.count - 1)) * Self.spacing
    }

    /// Oberkante einer Gruppe auf der Spur.
    private func top(_ index: Int) -> CGFloat {
        (0..<group(index).lowerBound).reduce(0) { $0 + height($1) + Self.spacing }
    }

    private func isTall(_ index: Int, usable: CGFloat) -> Bool { groupHeight(index) > usable }

    private func minInner(_ index: Int, usable: CGFloat) -> CGFloat { min(0, usable - groupHeight(index)) }

    /// Spur-Verschiebung, wenn Gruppe `index` im Fokus ist (oben bzw. mittig je nach `placement`, bei hohen Karten oben + `innerOffset`).
    private func baseOffset(_ index: Int, usable: CGFloat, innerOffset: CGFloat) -> CGFloat {
        let h = groupHeight(index)
        if h <= usable {
            let range = group(index)
            // Gruppen aus mehreren Bereichen richten sich immer oben aus.
            let placement = range.count == 1 && sections.indices.contains(range.lowerBound) ? sections[range.lowerBound].placement : .top
            let inset = placement == .top ? min(Self.topInset, ((usable - h) / 2).rounded()) : ((usable - h) / 2).rounded()
            return -top(index) + inset
        }
        return -top(index) + innerOffset
    }

    /// Abstand zur Nachbargruppe in Zugrichtung (für die anteilige Überblendung).
    private func step(from index: Int, down: Bool) -> CGFloat {
        let neighbor = down ? index + 1 : index - 1
        guard groups.indices.contains(neighbor) else { return 1 }
        return max(1, groupHeight(index) / 2 + Self.spacing + groupHeight(neighbor) / 2)
    }

    private func dragState(usable: CGFloat) -> (offset: CGFloat, progress: Double, pull: CGFloat) {
        let index = focusGroup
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
        let atEdge = (over > 0 && index == 0) || (over < 0 && index == groups.count - 1)
        // Oben am ersten Bereich mit Aktualisieren: weiterer Zug mit Widerstand statt kurzem Gummiband.
        let pulls = refreshAction != nil && over > 0 && index == 0 && refreshPhase != .loading && refreshPhase != .finishing
        let extra: CGFloat
        if pulls {
            extra = min(150, over * 0.55)
        } else {
            extra = atEdge ? (over > 0 ? 1 : -1) * min(60, abs(over) * 0.35) : over * 0.6
        }
        let progress = atEdge || extra == 0 ? 0 : Double(-extra / step(from: index, down: extra < 0))
        return (baseOffset(index, usable: usable, innerOffset: innerNow) + extra, max(-1, min(1, progress)), pulls ? extra : 0)
    }

    private func finishDrag(translation: CGFloat, velocity: CGFloat, usable: CGFloat) {
        let index = focusGroup
        let tall = isTall(index, usable: usable)
        let lower = minInner(index, usable: usable)
        let startInner = min(0, max(lower, inner))
        let target = startInner + translation
        let innerNow = tall ? min(0, max(lower, target)) : 0
        let over = tall ? target - innerNow : translation

        let canNext = index < groups.count - 1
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

    /// Wechsel zur Gruppe `index`. Dabei wird neu gruppiert: Die Zielgruppe bleibt, wie sie gerade zu sehen
    /// ist, die verlassene darf sich wieder aufteilen (z.B. nach dem Aufklappen einer Karte).
    private func go(to index: Int) {
        let all = groups
        guard all.indices.contains(index) else { return }
        let target = all[index]
        let coming = target.lowerBound < focus
        let starts = packedStarts(keeping: target)
        withAnimation(trackAnimation) {
            isDragging = false
            drag = 0
            // Hohe Karte von unten erreicht → unten ausrichten (wird auf die Kartengrenze geklemmt), sonst oben.
            inner = coming ? -10_000 : 0
            focus = target.lowerBound
            groupStarts = starts
            groupedCount = sections.count
        }
    }

    /// Wechsel zu der Gruppe, die den Bereich `section` (Index in `sections`) enthält.
    private func go(toSection section: Int) {
        guard sections.indices.contains(section), let index = groups.firstIndex(where: { $0.contains(section) }) else { return }
        go(to: index)
    }

    // MARK: Pull-to-Refresh (Teil 12)

    private func updateRefresh(pull: CGFloat) {
        guard refreshAction != nil, refreshPhase != .loading, refreshPhase != .finishing else { return }
        if pull >= Self.refreshThreshold {
            guard refreshPhase != .armed else { return }
            // Schwelle: der Hals reißt ab, die Kugel schnappt rund.
            refreshPhase = .armed
            Feedback.play(.tick)
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.12)) { orbSnap = 1.18 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeInOut(duration: 0.12)) { orbSnap = 0.86 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { orbSnap = 1 }
            }
        } else if pull > 0 {
            refreshPhase = .pulling
        } else if refreshPhase == .pulling || refreshPhase == .armed {
            refreshPhase = .idle
        }
    }

    /// Laden (mindestens 800 ms), kurzes Aufblähen, dann steigt die Kugel in den Kopf und der Inhalt federt zurück.
    private func startRefresh() {
        guard let onRefresh = refreshAction else { return }
        withAnimation(trackAnimation) {
            refreshPhase = .loading
            refreshHold = Self.refreshHoldDistance
        }
        Task { @MainActor in
            let start = Date()
            await onRefresh()
            let elapsed = Date().timeIntervalSince(start)
            if elapsed < 0.8 { try? await Task.sleep(for: .milliseconds(Int((0.8 - elapsed) * 1000))) }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { refreshPhase = .finishing }
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.6)) {
                refreshPhase = .idle
                refreshHold = 0
            }
        }
    }

    /// Aurora-Kugel als Tropfen: streckt sich mit dem Zug (bis 1,5-fach, oben verankert) und hängt an einem
    /// feinen blauen Hals zur Kopfzeile; ab der Schwelle rund, beim Laden mit schnellerem Innenleben und
    /// kreisendem Ring, am Ende bläht sie kurz auf und steigt in den Kopf.
    private func refreshOrb(pull: CGFloat, centerX: CGFloat) -> some View {
        let size: CGFloat = 44
        let phase = refreshPhase
        let gap = phase == .loading || phase == .finishing ? Self.refreshHoldDistance : pull
        let stretch = phase == .pulling ? 1 + 0.5 * min(1, pull / Self.refreshThreshold) : 1
        let centerY = phase == .idle ? -size : Self.topInset + max(size / 2, gap / 2)
        let neck = max(0, centerY - size / 2)
        let opacity: Double = switch phase {
        case .idle: 0
        case .pulling: min(1, Double(pull / 40))
        default: 1
        }

        return ZStack(alignment: .topLeading) {
            // Hals zur Kopfzeile, nur solange die Schwelle nicht erreicht ist.
            if phase == .pulling {
                Capsule()
                    .fill(LinearGradient(colors: [AppPalette.accentBlue.opacity(0), AppPalette.accentBlue.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 2, height: neck + 2)
                    .position(x: centerX, y: (neck + 2) / 2)
            }
            ZStack {
                if phase == .loading {
                    RefreshLoadingRing(size: size + 16)
                }
                AuroraOrb(size: size, showsHalo: phase != .pulling, period: phase == .loading ? 1.1 : 7)
                    .scaleEffect(x: 1, y: stretch, anchor: .top)
            }
            .scaleEffect(phase == .finishing ? 1.12 : orbSnap)
            .position(x: centerX, y: centerY)
        }
        .opacity(opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

    /// Titel einer Gruppe für die Leiste: "Puls", "Puls · Zonen" oder "Puls · Zonen +1".
    private func groupTitle(_ range: Range<Int>) -> String {
        let titles = range.filter { sections.indices.contains($0) }.map { sections[$0].title }
        guard titles.count > 2 else { return titles.joined(separator: " · ") }
        return titles.prefix(2).joined(separator: " · ") + " +\(titles.count - 2)"
    }

    private func groupColor(_ range: Range<Int>) -> Color {
        sections.indices.contains(range.lowerBound) ? sections[range.lowerBound].color : AppPalette.accentBlue
    }

    private func rail(step: CGFloat) -> some View {
        let all = groups
        let current = focusGroup
        let active = all.indices.contains(current) ? all[current] : nil
        let activeTitle = active.map(groupTitle) ?? ""
        return VStack(spacing: 10) {
            if let active {
                Text(activeTitle.uppercased())
                    .font(AppPalette.font(10, .black))
                    .tracking(1.6)
                    .foregroundStyle(groupColor(active))
                    .fixedSize()
                    .rotationEffect(.degrees(90))
                    .frame(width: 16, height: 110)
                    .id(activeTitle)
                    .transition(.opacity)
            }
            VStack(spacing: 0) {
                ForEach(all.indices, id: \.self) { index in
                    let isActive = index == current
                    let color = groupColor(all[index])
                    Capsule()
                        .fill(isActive ? color : Color.white.opacity(0.28))
                        .frame(width: 4, height: isActive ? min(30, step - 6) : 10)
                        .shadow(color: isActive ? color.opacity(0.8) : .clear, radius: 6)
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
                        ForEach(all.indices, id: \.self) { index in
                            Text(groupTitle(all[index]))
                                .font(AppPalette.font(12, index == current ? .bold : .medium))
                                .foregroundStyle(index == current ? groupColor(all[index]) : AppPalette.textSecondary)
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
                        let index = min(all.count - 1, max(0, Int(value.location.y / step)))
                        if index != current { go(to: index) }
                    }
                    .onEnded { _ in
                        withAnimation(.easeOut(duration: 0.25)) { railActive = false }
                    }
            )
        }
        .animation(.easeOut(duration: 0.2), value: focus)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bereiche")
        .accessibilityValue(activeTitle)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: go(to: current + 1)
            case .decrement: go(to: current - 1)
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

/// Aurora-Ring, der beim Aktualisieren um die Kugel kreist.
private struct RefreshLoadingRing: View {
    let size: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9
            Circle()
                .trim(from: 0, to: 0.32)
                .stroke(
                    AngularGradient(colors: [AppPalette.fillSuccess, AppPalette.accentBlue, AppPalette.lilac, AppPalette.fillSuccess], center: .center),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )
                .frame(width: size, height: size)
                .rotationEffect(.degrees(turn * 360))
        }
    }
}

private struct FocusRefreshKey: EnvironmentKey {
    static let defaultValue: (() async -> Void)? = nil
}

extension EnvironmentValues {
    /// Teil 12: Pull-to-Refresh für alle `FocusStackView`s darunter.
    var focusRefresh: (() async -> Void)? {
        get { self[FocusRefreshKey.self] }
        set { self[FocusRefreshKey.self] = newValue }
    }
}

// MARK: - Pulse: durchgehende Scroll-Seite

/// Pulse-Umbau: Bereiche untereinander auf einer normal scrollenden Seite (statt Fokus-Spur). Jeder Bereich
/// bekommt ein Versal-Label (außer `standalone`, z. B. der Tagesform-Held); Reihenfolge, Sprünge von außen
/// (`jump`), "zurück nach oben" (`resetToken`) und Zug-nach-unten-Aktualisieren bleiben erhalten.
struct PulseSectionScroll: View {
    let sections: [FocusSection]
    var resetToken: Int = 0
    var jump = FocusJump()
    /// Platz unten für die Navigationsleiste.
    var bottomReserve: CGFloat = 104
    /// Ziel der App-Tour für den ersten Bereich mit Titel.
    var labelTourTarget: TourTarget?
    /// Versal-Label über jedem Bereich (aus, wenn die Karten selbst einen Kopf haben).
    var showsLabels = true
    var onRefresh: (() async -> Void)?

    private static let topID = "pulse-top"
    /// Aktualisieren von außen gesetzt (z. B. Planer).
    @Environment(\.focusRefresh) private var environmentRefresh

    var body: some View {
        let firstLabeled = sections.firstIndex { !$0.standalone }
        let refresh = onRefresh ?? environmentRefresh
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    Color.clear.frame(height: 0).id(Self.topID)
                    ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                        VStack(alignment: .leading, spacing: 14) {
                            if showsLabels, !section.standalone {
                                SectionLabel(text: section.title)
                            }
                            section.content
                        }
                        .tourTarget(index == firstLabeled ? labelTourTarget : nil)
                        .id(index)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, bottomReserve)
            }
            .scrollIndicators(.hidden)
            .modifier(OptionalRefresh(action: refresh))
            .onChange(of: resetToken) { _, _ in
                withAnimation(.premium(0.6)) { proxy.scrollTo(Self.topID, anchor: .top) }
            }
            .onChange(of: jump) { _, target in
                withAnimation(.premium(0.6)) { proxy.scrollTo(target.index, anchor: .top) }
            }
        }
    }
}

extension PulseSectionScroll {
    /// Bereiche wie bei `FocusStackView` aufschreiben (inklusive `if` und Schleifen).
    init(resetToken: Int = 0, bottomReserve: CGFloat = 104, showsLabels: Bool = true,
         @FocusSectionsBuilder content: () -> [FocusSection]) {
        self.init(sections: content(), resetToken: resetToken, bottomReserve: bottomReserve, showsLabels: showsLabels)
    }
}

/// Zug nach unten nur, wenn es etwas zu aktualisieren gibt.
private struct OptionalRefresh: ViewModifier {
    let action: (() async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}
