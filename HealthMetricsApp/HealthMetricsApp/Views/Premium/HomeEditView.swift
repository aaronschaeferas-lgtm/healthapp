import SwiftUI

// Teil 15 · Startseite anpassen: Bearbeiten-Modus wie auf dem iOS-Homescreen (sortieren, ausblenden,
// wieder hinzufügen) und das lange Drücken auf der Startseite, das ihn öffnet.

/// Bearbeiten-Modus (`2_bearbeiten.png`): Kacheln wackeln, lassen sich am Griff (bzw. nach langem Druck an
/// der ganzen Kachel) ziehen, "−" blendet aus, "Weitere Karten" fügt unten an. "Fertig", ein Tipp ins Leere
/// oder Wischen nach unten speichert.
struct HomeEditView: View {
    let initialOrder: [HomeSectionID]
    /// AyriAge-Wert für die Mini-Vorschau (z.B. "21.8").
    let ageText: String?
    let onDone: ([HomeSectionID]) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var order: [HomeSectionID] = []
    @State private var loaded = false
    @State private var dragID: HomeSectionID?
    @State private var dragOffset: CGFloat = 0
    @State private var dragTarget = 0
    @State private var appeared = false
    @State private var wiggling = false
    @State private var confirmingReset = false
    @State private var finished = false

    private static let tileHeight: CGFloat = 88
    private static let rowHeight: CGFloat = 100
    private static let shift = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 18)
                .offset(y: appeared || reduceMotion ? 0 : -30)
                .opacity(appeared ? 1 : 0)

            GeometryReader { viewport in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        tiles
                        gallery
                        footer
                    }
                    .padding(.horizontal, 16)
                    // Platz für die "−"-Plakette der obersten Kachel.
                    .padding(.top, 12)
                    .padding(.bottom, 40)
                    .frame(minHeight: viewport.size.height, alignment: .top)
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(key: HomeEditScrollKey.self, value: proxy.frame(in: .named("homeEdit")).minY)
                        }
                    )
                    .background(
                        // Tipp ins Leere → fertig.
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { finish() }
                    )
                }
                .coordinateSpace(name: "homeEdit")
                .scrollIndicators(.hidden)
                .scrollDisabled(dragID != nil)
                .onPreferenceChange(HomeEditScrollKey.self) { top in
                    // Ganz oben weiter nach unten gezogen (Gummiband) → fertig.
                    if top > 90 { finish() }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear(perform: start)
        .confirmationDialog("Standard wiederherstellen?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Wiederherstellen", role: .destructive) {
                withAnimation(Self.shift) { order = HomeSectionID.defaultOrder }
                Feedback.play(.tick)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Tagesform, Ziele, Vitalzeichen und Training – in dieser Reihenfolge.")
        }
    }

    private func start() {
        guard !loaded else { return }
        loaded = true
        order = HomeLayoutStore.cleaned(initialOrder)
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) { appeared = true }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { appeared = true }
        // Erst nach dem Einfallen wackeln.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12 + 0.08 * Double(order.count) + 0.5) { wiggling = true }
    }

    private func finish() {
        guard dragID == nil, loaded, !finished else { return }
        finished = true
        onDone(order)
    }

    // MARK: Kopf

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                PremiumLabel(text: "Bearbeiten", color: AppPalette.fillSuccess, size: 10.5)
                Text("Deine Startseite")
                    .font(AppPalette.font(26, .bold))
                    .tracking(-0.65)
                    .foregroundStyle(AppPalette.textPrimary)
                (Text("Ziehen zum Sortieren · ") + Text("−").foregroundColor(AppPalette.textPrimary).bold() + Text(" zum Ausblenden"))
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            Button("Fertig", action: finish)
                .font(AppPalette.font(14.5, .heavy))
                .foregroundStyle(AppPalette.bgApp)
                .padding(.horizontal, 18)
                .frame(height: 40)
                .background(AppPalette.textPrimary, in: Capsule())
                .frame(minHeight: 44)
                .buttonStyle(PlayfulPressStyle())
        }
    }

    // MARK: Kacheln

    /// Reihenfolge, wie sie gerade zu sehen ist (die gezogene Kachel an ihrem Zielplatz).
    private var shown: [HomeSectionID] {
        guard let dragID, let from = order.firstIndex(of: dragID) else { return order }
        var list = order
        list.remove(at: from)
        list.insert(dragID, at: min(max(dragTarget, 0), list.count))
        return list
    }

    private var tiles: some View {
        let shown = self.shown
        return ZStack(alignment: .top) {
            ForEach(Array(order.enumerated()), id: \.element) { index, id in
                let isDragged = dragID == id
                let top = isDragged
                    ? CGFloat(index) * Self.rowHeight + dragOffset
                    : CGFloat(shown.firstIndex(of: id) ?? index) * Self.rowHeight
                tile(id, index: index, isDragged: isDragged)
                    .offset(y: top)
                    .zIndex(isDragged ? 10 : 0)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
        }
        .frame(height: CGFloat(order.count) * Self.rowHeight, alignment: .top)
    }

    private func tile(_ id: HomeSectionID, index: Int, isDragged: Bool) -> some View {
        let canRemove = order.count > 1
        return WiggleView(active: wiggling && !reduceMotion && !isDragged, phase: index) {
            HStack(spacing: 12) {
                // Griff: Ziehen sofort.
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(width: 34, height: 60)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("homeEdit"))
                            .onChanged { value in dragChanged(id, translation: value.translation.height) }
                            .onEnded { _ in dragEnded() }
                    )
                    .accessibilityHidden(true)
                Image(systemName: id.icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(id.color)
                    .frame(width: 42, height: 42)
                    .background(id.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(id.title)
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(id.subtitle)
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                HomeTilePreview(id: id, ageText: ageText)
                    .frame(width: 64, height: 44)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(height: Self.tileHeight)
            .background(
                LinearGradient(colors: [Color.white.opacity(0.075), Color.white.opacity(0.03)], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .background(AppPalette.bgApp.opacity(0.6), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(isDragged ? id.color.opacity(0.55) : Color.white.opacity(0.09), lineWidth: 1)
            )
            .shadow(color: .black.opacity(isDragged ? 0.7 : 0.45), radius: isDragged ? 26 : 14, y: isDragged ? 16 : 8)
            .overlay(alignment: .topLeading) {
                if canRemove {
                    Button { remove(id) } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(AppPalette.textPrimary)
                            .frame(width: 26, height: 26)
                            .background(Color(hex: "#3A3A42"), in: Circle())
                            .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 2))
                            .shadow(color: .black.opacity(0.6), radius: 5, y: 4)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .offset(x: -16, y: -16)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("\(id.title) ausblenden")
                }
            }
        }
        .scaleEffect(isDragged ? 1.04 : 1)
        .offset(y: appeared || reduceMotion ? 0 : -60)
        .opacity(appeared ? 1 : 0)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.55, dampingFraction: 0.68).delay(0.08 * Double(index + 1)), value: appeared)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        // Langer Druck auf der ganzen Kachel → ziehen.
        .gesture(
            LongPressGesture(minimumDuration: 0.3)
                .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("homeEdit")))
                .onChanged { value in
                    switch value {
                    case .first: break
                    case .second(true, let drag):
                        dragChanged(id, translation: drag?.translation.height ?? 0)
                    default: break
                    }
                }
                .onEnded { _ in dragEnded() }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(id.title)
        .accessibilityHint(id.subtitle)
        .accessibilityAction(named: "Nach oben") { move(id, by: -1) }
        .accessibilityAction(named: "Nach unten") { move(id, by: 1) }
        .accessibilityAction(named: "Ausblenden") { remove(id) }
    }

    // MARK: Ziehen

    private func dragChanged(_ id: HomeSectionID, translation: CGFloat) {
        if dragID == nil {
            guard let from = order.firstIndex(of: id) else { return }
            dragTarget = from
            dragOffset = 0
            withAnimation(.easeOut(duration: 0.2)) { dragID = id }
            Feedback.play(.tick)
        }
        guard dragID == id, let from = order.firstIndex(of: id) else { return }
        dragOffset = translation
        let target = min(order.count - 1, max(0, Int(((CGFloat(from) * Self.rowHeight + translation) / Self.rowHeight).rounded())))
        if target != dragTarget {
            // Die anderen Kacheln weichen aus.
            withAnimation(Self.shift) { dragTarget = target }
            Feedback.play(.select)
        }
    }

    private func dragEnded() {
        guard dragID != nil else { return }
        let final = shown
        withAnimation(Self.shift) {
            order = final
            dragID = nil
            dragOffset = 0
        }
    }

    private func move(_ id: HomeSectionID, by delta: Int) {
        guard let from = order.firstIndex(of: id) else { return }
        let to = from + delta
        guard order.indices.contains(to) else { return }
        withAnimation(Self.shift) { order.swapAt(from, to) }
        Feedback.play(.select)
    }

    private func remove(_ id: HomeSectionID) {
        guard order.count > 1 else { return }
        withAnimation(Self.shift) { order.removeAll { $0 == id } }
        Feedback.play(.tick)
    }

    private func add(_ id: HomeSectionID) {
        guard !order.contains(id) else { return }
        withAnimation(Self.shift) { order.append(id) }
        Feedback.play(.tick)
    }

    // MARK: Weitere Karten

    @ViewBuilder
    private var gallery: some View {
        let hidden = HomeSectionID.allCases.filter { !order.contains($0) }
        if !hidden.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    PremiumLabel(text: "Weitere Karten", color: AppPalette.textSecondary, size: 10.5)
                    Text("Tippen zum Hinzufügen")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .padding(.leading, 4)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 12) {
                    ForEach(hidden) { id in
                        Button { add(id) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: id.icon)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(id.color)
                                    .frame(width: 34, height: 34)
                                    .background(id.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                Text(id.title)
                                    .font(AppPalette.font(14, .bold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Spacer(minLength: 0)
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(AppPalette.bgApp)
                                    .frame(width: 24, height: 24)
                                    .background(AppPalette.fillSuccess, in: Circle())
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 64)
                            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PlayfulPressStyle())
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                        .accessibilityLabel("\(id.title) hinzufügen")
                    }
                }
            }
            .padding(.top, 26)
            .opacity(appeared ? 1 : 0)
            .animation(.easeOut(duration: 0.4).delay(reduceMotion ? 0 : 0.5), value: appeared)
            .transition(.opacity)
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Text("\(order.count) von \(HomeSectionID.allCases.count) sichtbar")
                .font(AppPalette.font(13))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textMuted)
            Button("Standard wiederherstellen") { confirmingReset = true }
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
                .disabled(order == HomeSectionID.defaultOrder)
                .opacity(order == HomeSectionID.defaultOrder ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .opacity(appeared ? 1 : 0)
        .animation(.easeOut(duration: 0.4).delay(reduceMotion ? 0 : 0.6), value: appeared)
    }
}

private struct HomeEditScrollKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Wackeln wie auf dem Homescreen: ±0,5°, ~0,3 s, benachbarte Kacheln gegenläufig.
private struct WiggleView<Content: View>: View {
    let active: Bool
    let phase: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !active)) { context in
            let period = phase.isMultiple(of: 2) ? 0.32 : 0.30
            let t = context.date.timeIntervalSinceReferenceDate
            let angle = active ? 0.5 * sin(2 * .pi * t / period) * (phase.isMultiple(of: 2) ? 1 : -1) : 0
            content()
                .rotationEffect(.degrees(angle))
        }
    }
}

/// Mini-Vorschau rechts auf der Kachel: drei Bögen, Fortschrittsbalken, Pulslinie, Wochenbalken,
/// AyriAge-Zahl, Zeitleiste.
private struct HomeTilePreview: View {
    let id: HomeSectionID
    let ageText: String?

    var body: some View {
        switch id {
        case .tagesform:
            HStack(spacing: 6) {
                arc(AppPalette.fillSuccess, 0.65)
                arc(AppPalette.accentBlue, 0.7)
                arc(AppPalette.accentCoral, 0.47)
            }
        case .ziele:
            VStack(alignment: .leading, spacing: 7) {
                bar(0.72)
                bar(0.5)
                bar(0.86)
            }
            .padding(.horizontal, 4)
        case .vital:
            PulsePreviewShape()
                .stroke(AppPalette.accentBlue, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(AppPalette.accentBlue).frame(width: 6, height: 6).offset(x: 3, y: 7)
                }
                .padding(.vertical, 6)
        case .training:
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array([18, 4, 26, 4, 22, 30, 4].enumerated()), id: \.offset) { _, height in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(height > 4 ? AppPalette.age : Color.white.opacity(0.12))
                        .frame(width: 6, height: CGFloat(height))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 6)
        case .ayriage:
            Text(ageText ?? "–")
                .font(AppPalette.font(22, .light))
                .tracking(-0.6)
                .monospacedDigit()
                .foregroundStyle(AppPalette.gold)
        case .deintag:
            VStack(alignment: .leading, spacing: 4) {
                Capsule().fill(AppPalette.lilac.opacity(0.5)).frame(width: 30, height: 7)
                Capsule().fill(AppPalette.lilac).frame(width: 40, height: 7).padding(.leading, 10)
                Capsule().fill(AppPalette.lilac.opacity(0.35)).frame(width: 22, height: 7).padding(.leading, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func arc(_ color: Color, _ fraction: CGFloat) -> some View {
        ZStack {
            Circle().trim(from: 0, to: 0.75).stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Circle().trim(from: 0, to: 0.75 * fraction).stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .rotationEffect(.degrees(135))
        .frame(width: 16, height: 16)
    }

    private func bar(_ fraction: CGFloat) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(AppPalette.accentCoral).frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: 5)
    }
}

private struct PulsePreviewShape: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [(CGFloat, CGFloat)] = [(0, 0.8), (0.13, 0.65), (0.27, 0.77), (0.4, 0.4), (0.53, 0.55), (0.67, 0.15), (0.8, 0.3), (0.95, 0)]
        var path = Path()
        for (index, point) in points.enumerated() {
            let p = CGPoint(x: rect.minX + point.0 * rect.width, y: rect.minY + point.1 * rect.height)
            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}

// MARK: - Langes Drücken auf der Startseite

/// 0,5 s lang auf eine Karte drücken: ein Ring um den Finger füllt sich, die Karten geben leicht nach
/// (`scale .97`), dann Haptik und `onTrigger`. Bewegt sich der Finger (Wischen, Scrubben), bricht es ab.
/// Die Leiste rechts ist ausgenommen.
struct HomeEditPress: ViewModifier {
    let enabled: Bool
    let onTrigger: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var touching = false
    @State private var location: CGPoint?
    @State private var showsRing = false
    @State private var progress: CGFloat = 0
    @State private var generation = 0

    private static let duration: Double = 0.5
    private static let ringDelay: Double = 0.12

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            content
                .scaleEffect(showsRing && !reduceMotion ? 0.97 : 1)
                .animation(.easeOut(duration: 0.3), value: showsRing)
                .overlay(alignment: .topLeading) {
                    if showsRing, let location {
                        ZStack {
                            Circle().stroke(Color.white.opacity(0.18), lineWidth: 3)
                            Circle()
                                .trim(from: 0, to: progress)
                                .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 54, height: 54)
                        .background(Color.black.opacity(0.25), in: Circle())
                        .position(location)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .updating($touching) { _, state, _ in state = true }
                        .onChanged { value in
                            if location == nil {
                                // Leiste rechts (Springen/Scrubben) nicht.
                                guard value.startLocation.x < proxy.size.width - 44 else { return }
                                begin(at: value.startLocation)
                            } else if hypot(value.translation.width, value.translation.height) > 10 {
                                cancel()
                            }
                        }
                        .onEnded { _ in cancel() },
                    including: enabled ? .all : .subviews
                )
                .onChange(of: touching) { _, active in
                    // Vom System abgebrochen (z.B. ein Scrollbereich übernimmt) → kein Auslösen.
                    if !active { cancel() }
                }
        }
    }

    private func begin(at point: CGPoint) {
        generation += 1
        let token = generation
        location = point
        progress = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.ringDelay) {
            guard token == generation, touching else { return }
            withAnimation(.easeOut(duration: 0.15)) { showsRing = true }
            withAnimation(.linear(duration: Self.duration - Self.ringDelay)) { progress = 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.duration) {
            guard token == generation, touching, enabled else { return }
            Feedback.play(.press)
            reset()
            onTrigger()
        }
    }

    private func cancel() {
        guard location != nil else { return }
        reset()
    }

    private func reset() {
        generation += 1
        location = nil
        withAnimation(.easeOut(duration: 0.2)) {
            showsRing = false
            progress = 0
        }
    }
}
