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
                    AngularGradient(colors: [VelaColor.actionPrimary, VelaColor.accentRecovery, VelaColor.accentStrain, VelaColor.actionPrimary], center: .center),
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
                                VelaSectionTitle(title: section.title)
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
