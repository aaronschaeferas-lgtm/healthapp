import SwiftUI

// MARK: - Tab Bar

/// Ein Eintrag der Tab Bar.
struct VelaTabItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    let icon: VelaIconName
    /// Punkt (7 pt, Tide) = hier ist etwas offen.
    var hasDot = false
    /// VoiceOver-Zusatz zum Punkt, z. B. „Los-Check offen“.
    var dotHint: String?
}

/// Tab Bar (DESIGN.md §3): 5 Tabs, 50 + Safe Area, ink.0 bei 94 %, Haarlinie oben, kein Blur. Aktiv Chalk,
/// inaktiv tertiary. Erneutes Tippen auf den aktiven Tab ruft `onReselect` (nach oben scrollen / Stapel leeren).
struct VelaTabBar<ID: Hashable>: View {
    let items: [VelaTabItem<ID>]
    @Binding var selection: ID
    var onReselect: ((ID) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Linie über dem aktiven Tab (DESIGN.md §2.6 „Kaskade“): linke und rechte Kante in Tab-Einheiten. Beim Wechsel
    /// läuft die vordere Kante voraus (260 ms), die hintere zieht nach (380 ms) – die Linie dehnt sich zum Ziel.
    @State private var lineStart: CGFloat = 0
    @State private var lineEnd: CGFloat = 0

    init(items: [VelaTabItem<ID>], selection: Binding<ID>, onReselect: ((ID) -> Void)? = nil) {
        self.items = items
        self._selection = selection
        self.onReselect = onReselect
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button {
                    if item.id == selection {
                        onReselect?(item.id)
                    } else {
                        VelaHaptic.selection.play()
                        selection = item.id
                    }
                } label: {
                    VStack(spacing: 3) {
                        VelaIcon(name: item.icon)
                            .overlay(alignment: .topTrailing) {
                                if item.hasDot {
                                    Circle()
                                        .fill(VelaColor.accentRecovery)
                                        .frame(width: 7, height: 7)
                                        .offset(x: 3, y: -1)
                                }
                            }
                        Text(item.title)
                            .font(VelaFont.tab)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(item.id == selection ? VelaColor.textPrimary : VelaColor.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(VelaTabPressStyle())
                .accessibilityLabel(item.title + (item.hasDot ? ", " + (item.dotHint ?? "offen") : ""))
                .accessibilityAddTraits(item.id == selection ? .isSelected : [])
            }
        }
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                let slot = proxy.size.width / CGFloat(max(items.count, 1))
                let half: CGFloat = 12
                let left = slot * (min(lineStart, lineEnd) + 0.5) - half
                let right = slot * (max(lineStart, lineEnd) + 0.5) + half
                Capsule()
                    .fill(VelaColor.textPrimary)
                    .frame(width: right - left, height: 2)
                    .offset(x: left, y: -2)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onAppear {
            lineStart = selectedIndex
            lineEnd = selectedIndex
        }
        .onChange(of: selection) { _, _ in moveLine(to: selectedIndex) }
        .padding(.horizontal, VelaSpace.s2)
        .padding(.top, 2)
        .frame(height: VelaLayout.tabBarHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            VelaColor.bgBase.opacity(0.94)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
                }
        }
    }
}

extension VelaTabBar {
    private var selectedIndex: CGFloat {
        CGFloat(items.firstIndex { $0.id == selection } ?? 0)
    }

    private func moveLine(to target: CGFloat) {
        guard !reduceMotion else {
            lineStart = target
            lineEnd = target
            return
        }
        let movingRight = target > max(lineStart, lineEnd)
        withAnimation(VelaMotion.glide(0.26)) {
            if movingRight { lineEnd = target } else { lineStart = target }
        }
        withAnimation(VelaMotion.glide(0.38)) {
            if movingRight { lineStart = target } else { lineEnd = target }
        }
    }
}

private struct VelaTabPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(VelaMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Header-Knöpfe

/// Globaler AyriAI-Knopf (44, Orbit auf Tide-Tint) – in jedem Tab-Header.
struct VelaAyriButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VelaAvatar(content: .ayri, size: 44)
        }
        .buttonStyle(VelaTabPressStyle())
        .accessibilityLabel("AyriAI fragen")
    }
}

/// Globaler Profil-Knopf (44, Initialen) → Einstellungen.
struct VelaProfileButton: View {
    let initials: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VelaAvatar(content: .initials(initials), size: 44)
        }
        .buttonStyle(VelaTabPressStyle())
        .accessibilityLabel("Profil und Einstellungen")
    }
}

// MARK: - Header

/// Großer Header am Seitenanfang (DESIGN.md §3): Untertitel (13, secondary) + title.l; rechts AyriAI und Profil.
struct VelaLargeHeader<Leading: View>: View {
    var subtitle: String?
    let title: String
    var onAyri: (() -> Void)?
    var profileInitials: String?
    var onProfile: (() -> Void)?
    /// Ersetzt den Untertitel (z. B. Datum mit ‹ › in Ernährung).
    let subtitleView: () -> Leading

    init(subtitle: String? = nil, title: String, onAyri: (() -> Void)? = nil, profileInitials: String? = nil,
         onProfile: (() -> Void)? = nil, @ViewBuilder subtitleView: @escaping () -> Leading) {
        self.subtitle = subtitle
        self.title = title
        self.onAyri = onAyri
        self.profileInitials = profileInitials
        self.onProfile = onProfile
        self.subtitleView = subtitleView
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle)
                        .font(VelaFont.scaled(13, weight: 400, relativeTo: .footnote))
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
                subtitleView()
                Text(title)
                    .font(VelaFont.titleL)
                    .tracking(VelaFont.tracking(forSize: 30))
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            HStack(spacing: VelaSpace.s3) {
                if let onAyri { VelaAyriButton(action: onAyri) }
                if let onProfile { VelaProfileButton(initials: profileInitials ?? "–", action: onProfile) }
            }
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, VelaSpace.s3)
        .padding(.bottom, VelaSpace.s4)
    }
}

extension VelaLargeHeader where Leading == EmptyView {
    init(subtitle: String? = nil, title: String, onAyri: (() -> Void)? = nil, profileInitials: String? = nil,
         onProfile: (() -> Void)? = nil) {
        self.init(subtitle: subtitle, title: title, onAyri: onAyri, profileInitials: profileInitials, onProfile: onProfile,
                  subtitleView: { EmptyView() })
    }
}

/// Kompakter Header (DESIGN.md §3): 44 hoch, Titel 17/500 mittig, Haarlinie unten; links optional Zurück mit
/// Elterntitel, rechts optional AyriAI und ⓘ (Detailseiten).
struct VelaCompactHeader: View {
    let title: String
    /// Sichtbar erst nach dem Scrollen (auf Detailseiten bleibt die Zurück-Zeile immer da).
    var showsTitle = true
    var backTitle: String?
    var onBack: (() -> Void)?
    var onAyri: (() -> Void)?
    var onInfo: (() -> Void)?
    var showsDivider = true
    /// Eigene Aktion rechts (z. B. „+“ für Gewicht eintragen oder „Ziel“): Symbol oder kurzer Text.
    var trailingIcon: VelaIconName?
    var trailingTitle: String?
    var trailingLabel: String = ""
    var onTrailing: (() -> Void)?

    var body: some View {
        ZStack {
            Text(title)
                .font(VelaFont.scaled(17, weight: 500, relativeTo: .headline))
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(1)
                .opacity(showsTitle ? 1 : 0)
                .padding(.horizontal, 96)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                if let onBack {
                    Button(action: onBack) {
                        HStack(spacing: 2) {
                            VelaIcon(name: .chevronLeft, size: 24)
                            if let backTitle {
                                Text(backTitle).font(VelaFont.bodyL).lineLimit(1)
                            }
                        }
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zurück" + (backTitle.map { " zu " + $0 } ?? ""))
                }
                Spacer(minLength: 0)
                if let onAyri {
                    VelaHeaderIconButton(icon: .orbit, label: "AyriAI zu " + title, tint: VelaColor.accentRecovery, action: onAyri)
                }
                if let onInfo {
                    VelaHeaderIconButton(icon: .info, label: "Erklärung zu " + title, tint: VelaColor.textSecondary, action: onInfo)
                }
                if let onTrailing {
                    if let trailingIcon {
                        VelaHeaderIconButton(icon: trailingIcon, label: trailingLabel, tint: VelaColor.textPrimary, action: onTrailing)
                    } else if let trailingTitle {
                        Button(trailingTitle, action: onTrailing)
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .padding(.horizontal, VelaSpace.s1)
                            .accessibilityLabel(trailingLabel.isEmpty ? trailingTitle : trailingLabel)
                    }
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, VelaSpace.s2)
        }
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(VelaColor.bgBase.opacity(0.94).ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle().fill(VelaColor.borderDefault).frame(height: 1).opacity(showsDivider && showsTitle ? 1 : 0)
        }
        .animation(.easeInOut(duration: VelaMotion.fast), value: showsTitle)
    }
}

private struct VelaHeaderIconButton: View {
    let icon: VelaIconName
    let label: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VelaIcon(name: icon, size: 22)
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(VelaTabPressStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Bildschirm mit Header, der beim Scrollen kompakt wird

/// Scroll-Fläche eines Tabs: großer Header oben im Inhalt; sobald er hinausgescrollt ist, erscheint oben der
/// kompakte Titel mit Haarlinie. Grund ist bg.base, unten bleibt Platz für Tab Bar bzw. Live-Leiste.
struct VelaScreen<Header: View, Content: View>: View {
    let compactTitle: String
    var bottomInset: CGFloat = VelaLayout.tabBarHeight + VelaSpace.s6
    var onRefresh: (() async -> Void)?
    /// Erhöhen → nach oben scrollen (erneutes Tippen auf den Tab).
    var scrollToTopToken = 0
    let header: () -> Header
    let content: () -> Content

    @State private var collapsed = false

    init(compactTitle: String, bottomInset: CGFloat = VelaLayout.tabBarHeight + VelaSpace.s6,
         onRefresh: (() async -> Void)? = nil, scrollToTopToken: Int = 0,
         @ViewBuilder header: @escaping () -> Header, @ViewBuilder content: @escaping () -> Content) {
        self.compactTitle = compactTitle
        self.bottomInset = bottomInset
        self.onRefresh = onRefresh
        self.scrollToTopToken = scrollToTopToken
        self.header = header
        self.content = content
    }

    var body: some View {
        ScrollViewReader { proxy in
            scroll
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(VelaMotion.standard(VelaMotion.slow)) { proxy.scrollTo(Self.topID, anchor: .top) }
                }
        }
    }

    private static var topID: String { "vela-screen-top" }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header()
                    .velaCascade(0)
                    .id(Self.topID)
                    .ngReportScroll(in: "velaScreen")
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(key: VelaHeaderOffsetKey.self,
                                                   value: proxy.frame(in: .named("velaScreen")).maxY)
                        }
                    )
                content()
                    .padding(.bottom, bottomInset)
            }
        }
        .coordinateSpace(name: "velaScreen")
        .scrollIndicators(.hidden)
        .modifier(VelaOptionalRefresh(action: onRefresh))
        .onPreferenceChange(VelaHeaderOffsetKey.self) { maxY in
            let shouldCollapse = maxY < 24
            if shouldCollapse != collapsed { collapsed = shouldCollapse }
        }
        .overlay(alignment: .top) {
            if collapsed {
                VelaCompactHeader(title: compactTitle)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: VelaMotion.fast), value: collapsed)
        // Nachtgold: Tabs liegen auf dem Plasma der Shell.
    }
}

/// Pull-to-Refresh nur, wenn es eine Aktion gibt.
private struct VelaOptionalRefresh: ViewModifier {
    let action: (() async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

private struct VelaHeaderOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 100
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

// MARK: - Live-Leiste

/// Live-Puls-Punkt: schlägt im echten Takt (einzige erlaubte Wiederholungs-Animation, DESIGN.md §2.6).
/// Ohne Puls oder bei „Bewegung reduzieren“ steht er still.
struct VelaPulseDot: View {
    let bpm: Int?
    var size: CGFloat = 8
    var color: Color = VelaColor.accentStrain

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(bpm: Int?, size: CGFloat = 8, color: Color = VelaColor.accentStrain) {
        self.bpm = bpm
        self.size = size
        self.color = color
    }

    var body: some View {
        if let bpm, bpm > 20, !reduceMotion {
            TimelineView(.animation) { context in
                let period = 60 / Double(bpm)
                let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
                let beat = exp(-phase * 7)
                Circle()
                    .fill(color)
                    .frame(width: size, height: size)
                    .scaleEffect(1 + 0.35 * beat)
            }
            .frame(width: size * 1.4, height: size * 1.4)
            .accessibilityHidden(true)
        } else {
            Circle().fill(color).frame(width: size, height: size)
                .frame(width: size * 1.4, height: size * 1.4)
                .accessibilityHidden(true)
        }
    }
}

/// Live-Leiste (NEU, ersetzt die Studio-Insel): über der Tab Bar, solange ein Training läuft – Typ, Zeit, Puls.
/// Tippen öffnet das Live-Training; nach unten wischen blendet sie aus (dann übernimmt der Jetzt-Slot).
struct VelaLiveBar: View {
    let title: String
    let elapsed: String
    var bpm: Int?
    var icon: VelaIconName = .strength
    var isPaused = false
    let onOpen: () -> Void
    var onDismiss: (() -> Void)?

    @State private var drag: CGFloat = 0

    init(title: String, elapsed: String, bpm: Int? = nil, icon: VelaIconName = .strength, isPaused: Bool = false,
         onOpen: @escaping () -> Void, onDismiss: (() -> Void)? = nil) {
        self.title = title
        self.elapsed = elapsed
        self.bpm = bpm
        self.icon = icon
        self.isPaused = isPaused
        self.onOpen = onOpen
        self.onDismiss = onDismiss
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: icon, size: 20)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(VelaColor.bgRaised, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(1)
                    Text(isPaused ? "Pausiert" : "Läuft")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s2)
                Text(elapsed)
                    .font(VelaFont.scaled(22, weight: 300, relativeTo: .title3))
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                if let bpm {
                    HStack(spacing: 4) {
                        VelaPulseDot(bpm: isPaused ? nil : bpm)
                        Text("\(bpm)")
                            .font(VelaFont.bodyM)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }
                VelaIcon(name: .chevronRight, size: 20).foregroundStyle(VelaColor.textTertiary)
            }
            .padding(.horizontal, VelaSpace.s3)
            .frame(height: 60)
            .velaSurface(.overlay, radius: VelaRadius.xl)
        }
        .buttonStyle(VelaTabPressStyle())
        .padding(.horizontal, VelaSpace.s3)
        .offset(y: max(drag, 0))
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { drag = $0.translation.height }
                .onEnded { value in
                    if value.translation.height > 40, let onDismiss {
                        onDismiss()
                    }
                    withAnimation(VelaMotion.sheet) { drag = 0 }
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(isPaused ? "pausiert" : "läuft"), \(elapsed)" + (bpm.map { ", Puls \($0)" } ?? ""))
        .accessibilityHint("Öffnet das laufende Training")
        .accessibilityAction(named: "Ausblenden") { onDismiss?() }
    }
}

#Preview("Navigation") {
    struct Demo: View {
        @State private var tab = "home"

        var body: some View {
            ZStack(alignment: .bottom) {
                VelaScreen(compactTitle: "Heute") {
                    VelaLargeHeader(subtitle: "Sonntag, 18. Oktober", title: "Heute", onAyri: {}, profileInitials: "AS", onProfile: {})
                } content: {
                    VStack(spacing: VelaLayout.gutter) {
                        VelaCompactHeader(title: "Erholung", backTitle: "Heute", onBack: {}, onAyri: {}, onInfo: {})
                        ForEach(0..<8, id: \.self) { _ in
                            VelaSkeletonBlock(height: 120, radius: VelaRadius.xl)
                        }
                    }
                    .padding(.horizontal, VelaLayout.margin)
                }
                VStack(spacing: VelaSpace.s2) {
                    VelaLiveBar(title: "Oberkörper · Drücken", elapsed: "24:13", bpm: 132, onOpen: {}, onDismiss: {})
                    VelaTabBar(items: [
                        VelaTabItem(id: "home", title: "Heute", icon: .today),
                        VelaTabItem(id: "body", title: "Körper", icon: .pulse),
                        VelaTabItem(id: "training", title: "Training", icon: .strength),
                        VelaTabItem(id: "food", title: "Ernährung", icon: .bowl),
                        VelaTabItem(id: "day", title: "Tag", icon: .calendar, hasDot: true, dotHint: "Los-Check offen")
                    ], selection: $tab)
                }
            }
            .background(VelaColor.bgBase)
        }
    }
    return Demo()
}
