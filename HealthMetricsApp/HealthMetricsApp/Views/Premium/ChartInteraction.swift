import SwiftUI

// Interaktion für alle Diagramme: Antippen oder mit dem Finger darüberwischen zeigt die Werte des
// Abschnitts unter dem Finger (Tooltip, übrige Abschnitte gedimmt, leichtes Haptik-Ticken bei jedem
// Wechsel). Bewusst als `simultaneousGesture` – wie bei den bestehenden Verlaufsdiagrammen – damit das
// Scrollen der Seite weiter funktioniert. Nach dem Loslassen bleibt der Wert kurz stehen und blendet dann
// weich aus.

/// Liefert die Fingerposition über der View als Anteil 0…1 (horizontal oder vertikal), `nil` = nichts
/// ausgewählt.
private struct ChartScrubModifier: ViewModifier {
    @Binding var position: Double?
    let axis: Axis
    @State private var hideTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                Color.clear
                    .contentShape(Rectangle())
                    .scrubGesture(tapSelects: true) { location in
                        hideTask?.cancel()
                        let length = axis == .horizontal ? proxy.size.width : proxy.size.height
                        let coordinate = axis == .horizontal ? location.x : location.y
                        let fraction = Statistics.clamp(Double(coordinate / max(length, 1)), 0, 0.9999)
                        if position == nil {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { position = fraction }
                        } else {
                            withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.86)) { position = fraction }
                        }
                    } onEnd: {
                        hideTask?.cancel()
                        guard position != nil else { return }
                        hideTask = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 1_600_000_000)
                            guard !Task.isCancelled else { return }
                            withAnimation(.easeOut(duration: 0.3)) { position = nil }
                        }
                    }
            }
        }
    }
}

/// Scrub-Geste für alle Diagramme, die beim Scrollen nicht stört: Die Richtung wird zu Beginn
/// entschieden. Waagerechte Bewegung (oder Finger kurz ruhig halten) zeigt die Werte, eine senkrechte
/// Bewegung gilt als Scrollen und zeigt bis zum Loslassen gar nichts an. Kurzes Antippen wählt nur mit
/// `tapSelects` aus (sonst würde der Wert nur aufblitzen).
private struct ScrubGestureModifier: ViewModifier {
    let tapSelects: Bool
    let onChange: (CGPoint) -> Void
    let onEnd: () -> Void

    private enum Mode { case undecided, scrubbing, scrolling }
    @State private var mode: Mode = .undecided
    /// Startpunkt der aktuellen Berührung – ändert er sich, beginnt eine neue (auch nach einem Abbruch).
    @State private var start: CGPoint?
    @State private var location: CGPoint = .zero

    private static let decisionDistance: CGFloat = 6

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if value.startLocation != start {
                        start = value.startLocation
                        mode = .undecided
                        let begin = value.startLocation
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(250))
                            // Finger ruht auf dem Diagramm → Wert zeigen (Halten zum Ablesen).
                            guard start == begin, mode == .undecided else { return }
                            mode = .scrubbing
                            onChange(location)
                        }
                    }
                    location = value.location
                    switch mode {
                    case .scrolling:
                        break
                    case .scrubbing:
                        onChange(value.location)
                    case .undecided:
                        let dx = abs(value.translation.width)
                        let dy = abs(value.translation.height)
                        if dy > Self.decisionDistance, dy >= dx {
                            mode = .scrolling
                        } else if dx > Self.decisionDistance {
                            mode = .scrubbing
                            onChange(value.location)
                        }
                    }
                }
                .onEnded { value in
                    if mode == .undecided, tapSelects {
                        onChange(value.location)
                    }
                    start = nil
                    mode = .undecided
                    onEnd()
                }
        )
    }
}

extension View {
    /// Tipp-/Wisch-Auswahl für Diagramme, siehe `ChartScrubModifier`.
    func chartScrub(_ position: Binding<Double?>, axis: Axis = .horizontal) -> some View {
        modifier(ChartScrubModifier(position: position, axis: axis))
    }

    /// Scrollfreundliche Scrub-Geste, siehe `ScrubGestureModifier`.
    func scrubGesture(tapSelects: Bool = false, onChange: @escaping (CGPoint) -> Void, onEnd: @escaping () -> Void) -> some View {
        modifier(ScrubGestureModifier(tapSelects: tapSelects, onChange: onChange, onEnd: onEnd))
    }
}

/// Index des Abschnitts unter dem Finger bei `count` gleich breiten Abschnitten.
func scrubIndex(_ position: Double?, count: Int) -> Int? {
    guard let position, count > 0 else { return nil }
    return min(count - 1, max(0, Int(position * Double(count))))
}

/// Eine Zeile im Tooltip (Wert in Kennzahlfarbe).
struct TooltipLine: Hashable {
    let text: String
    var color: Color = AppPalette.textPrimary
}

/// Kleine Wert-Blase über dem ausgewählten Abschnitt.
struct ChartTooltip: View {
    let title: String
    let lines: [TooltipLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(AppPalette.font(10.5, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(1)
            ForEach(lines, id: \.self) { line in
                Text(line.text)
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(line.color)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
        .fixedSize()
    }
}

/// Legt den Tooltip über ein Diagramm: horizontal über `anchor` (0…1), an den Rändern eingeklemmt, und
/// schwebt knapp über der Oberkante (überdeckt kurz die Zeile darüber).
struct TooltipLayer: View {
    let anchor: Double
    let title: String
    let lines: [TooltipLine]
    var yOffset: CGFloat = -20

    @State private var size: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let halfWidth = max(size.width / 2, 30)
            let x = Statistics.clamp(CGFloat(anchor) * proxy.size.width, halfWidth, max(halfWidth, proxy.size.width - halfWidth))
            ChartTooltip(title: title, lines: lines)
                .background(
                    GeometryReader { bubble in
                        Color.clear
                            .onAppear { size = bubble.size }
                            .onChange(of: bubble.size) { _, newValue in size = newValue }
                    }
                )
                .position(x: x, y: yOffset)
        }
        .allowsHitTesting(false)
        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .bottom)))
    }
}

/// Senkrechte Markierungslinie an der Fingerposition.
struct ScrubLine: View {
    let anchor: Double
    var color: Color = Color.white.opacity(0.35)

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(color)
                .frame(width: 1, height: proxy.size.height)
                .position(x: CGFloat(anchor) * proxy.size.width, y: proxy.size.height / 2)
        }
        .allowsHitTesting(false)
    }
}
