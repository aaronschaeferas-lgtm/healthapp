import SwiftUI

// Eingaben aus `design/nachtgold/components` (TrainingEingaben, SlideToConfirm, HoldButton): Segmente, Chips,
// Stepper, Schalter, Optionszeile, Schieber zum Bestätigen, Halten zum Beenden, Sensor-Kapsel.

// MARK: - Segmente

/// Eine Wahl aus zwei bis vier Optionen; die Linse gleitet wie in der Tab-Leiste.
struct NGSegmented<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var small = false
    var accessibilityLabel: String?

    var body: some View {
        let count = max(1, options.count)
        let index = options.firstIndex { $0.value == selection } ?? 0
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { item in
                let isOn = item.offset == index
                Button {
                    guard selection != item.element.value else { return }
                    selection = item.element.value
                    Feedback.vela(.selection)
                } label: {
                    Text(item.element.label)
                        .font(Font(NGFont.uiFont(size: small ? 13 : 14, weight: 600, tabular: false)))
                        .foregroundStyle(isOn ? NGColor.ink : NGColor.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: small ? 30 : 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .background(alignment: .leading) {
            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(NGColor.fillActive)
                    .shadow(color: Color(ngRed: 0, 0, 0, 0.35), radius: 1.5, y: 1)
                    .frame(width: proxy.size.width / CGFloat(count))
                    .offset(x: proxy.size.width / CGFloat(count) * CGFloat(index))
            }
        }
        .ngAnimation(NGMotion.luxe(0.38), value: index)
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(NGColor.fillSoft))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel ?? "")
    }
}

// MARK: - Chips

/// Ein Chip (36 pt hoch). `on` = gewählt (ink auf hell), Töne für Hinweise.
struct NGChip: View {
    enum Style: Equatable {
        case plain, on, muted
        case tone(NGTone)
    }

    let text: String
    var icon: NGIconName?
    var style: Style = .plain

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                NGIcon(name: icon, size: 16)
            }
            Text(text)
                .ngFont(.callout)
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 14)
        .frame(minHeight: 36)
        .background(Capsule(style: .continuous).fill(background))
    }

    private var foreground: Color {
        switch style {
        case .plain: return NGColor.ink
        case .on: return NGColor.ground
        case .muted: return NGColor.inkSoft
        case .tone(let tone): return tone.light
        }
    }

    private var background: Color {
        switch style {
        case .plain, .muted: return NGColor.fillSoft
        case .on: return NGColor.ink
        case .tone(let tone): return tone.color.opacity(0.18)
        }
    }
}

/// Auswahl aus vielen: Chips in einer Zeile (scrollt) oder umbrechend (`wrap`).
struct NGChipRow<Value: Hashable>: View {
    let options: [(value: Value, label: String, icon: NGIconName?)]
    let isOn: (Value) -> Bool
    var wrap = false
    var isDisabled: (Value) -> Bool = { _ in false }
    let onTap: (Value) -> Void

    var body: some View {
        if wrap {
            NGFlowLayout(spacing: NGSpace.xs) { chips }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NGSpace.xs) { chips }
                    .padding(2)
            }
            .padding(.horizontal, -2)
        }
    }

    private var chips: some View {
        ForEach(Array(options.enumerated()), id: \.offset) { item in
            let option = item.element
            let on = isOn(option.value)
            let disabled = isDisabled(option.value)
            Button {
                Feedback.vela(.selection)
                onTap(option.value)
            } label: {
                NGChip(text: option.label, icon: option.icon, style: on ? .on : .plain)
            }
            .buttonStyle(NGPressStyle(kind: .play))
            .disabled(disabled)
            .opacity(disabled ? 0.4 : 1)
            .animation(.easeOut(duration: 0.2), value: on)
            .accessibilityAddTraits(on ? [.isSelected] : [])
        }
    }
}

/// Umbrechendes Raster für Chips.
struct NGFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

// MARK: - Stepper

/// − Wert +. Halten wiederholt (nach 420 ms alle 90 ms); wandert der Finger mehr als 36 pt, hört es auf.
struct NGStepper<Label: View>: View {
    let accessibilityName: String
    var canDecrement = true
    var canIncrement = true
    var compact = false
    let onStep: (Int) -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        HStack(spacing: compact ? 4 : 12) {
            NGRepeatButton(icon: .minus, enabled: canDecrement, compact: compact,
                           accessibilityLabel: accessibilityName + " verringern") { onStep(-1) }
            label()
                .frame(minWidth: compact ? 48 : 96)
                .frame(maxWidth: compact ? nil : .infinity)
            NGRepeatButton(icon: .plus, enabled: canIncrement, compact: compact,
                           accessibilityLabel: accessibilityName + " erhöhen") { onStep(1) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canIncrement { onStep(1) }
            case .decrement: if canDecrement { onStep(-1) }
            @unknown default: break
            }
        }
    }
}

/// Runder Knopf, der beim Halten wiederholt.
private struct NGRepeatButton: View {
    let icon: NGIconName
    let enabled: Bool
    let compact: Bool
    let accessibilityLabel: String
    let action: () -> Void

    @State private var pressed = false
    @State private var repeatTask: Task<Void, Never>?

    var body: some View {
        let size: CGFloat = compact ? 32 : 40
        NGIcon(name: icon, size: compact ? 16 : 18, strokeWidth: 2.2)
            .foregroundStyle(NGColor.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(NGColor.fill))
            .scaleEffect(pressed ? NGMotion.glassPressedScale : 1)
            .animation(pressed ? NGMotion.pressDown : NGMotion.spring(), value: pressed)
            .frame(width: max(size, NGLayout.hitTarget), height: max(size, NGLayout.hitTarget))
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.35)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled else { return }
                        if !pressed {
                            pressed = true
                            step()
                            startRepeating()
                        } else if hypot(value.translation.width, value.translation.height) > 36 {
                            stopRepeating()
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        stopRepeating()
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { action() } }
            .onChange(of: enabled) { _, isEnabled in
                if !isEnabled { stopRepeating() }
            }
    }

    private func step() {
        Feedback.ng(.veryLight)
        action()
    }

    private func startRepeating() {
        repeatTask?.cancel()
        repeatTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            while !Task.isCancelled {
                guard enabled else { return }
                step()
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }

    private func stopRepeating() {
        repeatTask?.cancel()
        repeatTask = nil
    }
}

// MARK: - Schalter und Optionszeile

/// Schalter 51 × 31: aus `fill-strong`, an Gold; der Knopf federt.
struct NGToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: NGSpace.s) {
            configuration.label
            Spacer(minLength: 0)
            Button {
                configuration.isOn.toggle()
                Feedback.vela(.toggle)
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule(style: .continuous)
                        .fill(configuration.isOn ? NGColor.gold : NGColor.fillStrong)
                    Circle()
                        .fill(NGColor.ink)
                        .shadow(color: Color(ngRed: 0, 0, 0, 0.35), radius: 3, y: 2)
                        .padding(2)
                }
                .frame(width: 51, height: 31)
                .ngAnimation(NGMotion.spring(0.32), value: configuration.isOn)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "an" : "aus")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

extension ToggleStyle where Self == NGToggleStyle {
    static var ng: NGToggleStyle { NGToggleStyle() }
}

/// Zeile mit Text links und Steuerung rechts (mindestens 48 pt).
struct NGOptionRow<Trailing: View>: View {
    let label: String
    var sub: String?
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: NGSpace.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .ngFont(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(NGColor.ink)
                if let sub {
                    Text(sub)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
            }
            Spacer(minLength: 0)
            trailing()
        }
        .frame(minHeight: 48)
    }
}

// MARK: - Schieber zum Bestätigen

/// „Zum Starten schieben“: goldener Knopf in einer Rille. Startet nur, wenn er bis 86 % (oder mit schnellem Wurf
/// über die Hälfte) gezogen wird; Antippen stupst ihn nur an. Der Knopf ist die eine goldene Fläche der Ansicht.
struct NGSlideToConfirm: View {
    enum Side { case start, end }

    var side: Side = .start
    var label = "Zum Starten schieben"
    var accessibilityLabel = "Training starten"
    var icon: NGIconName = .play
    var endIcon: NGIconName = .stop
    var threshold: CGFloat = 0.86
    var disabled = false
    /// 0–1 während des Ziehens (z. B. um das Plasma mitzuführen).
    var onProgress: ((CGFloat) -> Void)?
    let onConfirm: () -> Void

    private let knob: CGFloat = 52
    private let inset: CGFloat = 4

    @State private var dragX: CGFloat?
    @State private var dragging = false
    @State private var done = false
    @State private var nudge = false
    @State private var resetTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let maxX = max(0, width - knob - inset * 2)
            let rest: CGFloat = side == .start ? 0 : maxX
            let x = currentX(rest: rest, maxX: maxX)
            let progress = progressOf(x, maxX: maxX)
            let reach = inset + knob / 2

            ZStack(alignment: .leading) {
                // Rille
                Capsule(style: .continuous)
                    .fill(NGColor.rangeGroove)
                    .overlay(Capsule(style: .continuous).strokeBorder(NGColor.hairline, lineWidth: 0.5))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color(ngRed: 231, 201, 143, done ? 0.4 : 0), lineWidth: 1)
                    )
                    .shadow(color: Color(ngRed: 201, 164, 90, done ? 0.32 : 0), radius: 15)

                // Goldene Spur hinter dem Knopf
                trail(width: width, x: x, reach: reach)

                // Text mit Lichtlauf
                NGShineText(text: label, reversed: side == .end, animated: !reduceMotion && !dragging)
                    .frame(maxWidth: .infinity)
                    .padding(.leading, side == .start ? inset + knob : 0)
                    .padding(.trailing, side == .start ? 0 : inset + knob)
                    .opacity(max(0, 1 - progress * 1.9))
                    .offset(x: (side == .start ? 1 : -1) * progress * 26)
                    .allowsHitTesting(false)

                knobView
                    .offset(x: inset + x)
                    .gesture(dragGesture(maxX: maxX))
                    .simultaneousGesture(TapGesture().onEnded { tapNudge(maxX: maxX) })
            }
            .frame(height: 60)
        }
        .frame(height: 60)
        .opacity(disabled ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { confirm() }
        .onChange(of: side) { _, _ in
            dragX = nil
            done = false
        }
        .onDisappear { resetTask?.cancel() }
    }

    private var knobView: some View {
        ZStack {
            Circle().fill(NGColor.gold).ngShadow(NGShadow.gold)
            NGIcon(name: icon, size: 22)
                .padding(.leading, 2)
                .opacity(side == .start ? 1 : 0)
                .scaleEffect(side == .start ? 1 : 0.5)
            NGIcon(name: endIcon, size: 18)
                .opacity(side == .end ? 1 : 0)
                .scaleEffect(side == .end ? 1 : 0.5)
        }
        .foregroundStyle(NGColor.onGold)
        .frame(width: knob, height: knob)
        .scaleEffect(dragging ? NGMotion.glassPressedScale : 1)
        .animation(NGMotion.spring(), value: dragging)
        .animation(NGMotion.spring(0.46), value: side)
        .contentShape(Circle())
    }

    @ViewBuilder
    private func trail(width: CGFloat, x: CGFloat, reach: CGFloat) -> some View {
        let gradient = LinearGradient(colors: [Color(ngRed: 201, 164, 90, 0.04), Color(ngRed: 201, 164, 90, 0.34)],
                                      startPoint: side == .start ? .leading : .trailing,
                                      endPoint: side == .start ? .trailing : .leading)
        let trailWidth = side == .start ? x + reach : width - x - reach
        Capsule(style: .continuous)
            .fill(gradient)
            .frame(width: max(0, trailWidth))
            .frame(maxWidth: .infinity, alignment: side == .start ? .leading : .trailing)
            .allowsHitTesting(false)
    }

    private func currentX(rest: CGFloat, maxX: CGFloat) -> CGFloat {
        if let dragX { return dragX }
        if nudge { return side == .start ? min(maxX, 26) : max(0, maxX - 26) }
        if done { return side == .start ? maxX : 0 }
        return rest
    }

    private func progressOf(_ x: CGFloat, maxX: CGFloat) -> CGFloat {
        guard maxX > 0 else { return 0 }
        let raw = side == .start ? x / maxX : (maxX - x) / maxX
        return min(1, max(0, raw))
    }

    private func dragGesture(maxX: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                guard !disabled, !done else { return }
                let base: CGFloat = side == .start ? 0 : maxX
                let next = min(maxX, max(0, base + value.translation.width))
                if !dragging { dragging = true }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragX = next }
                onProgress?(progressOf(next, maxX: maxX))
            }
            .onEnded { value in
                guard !disabled, !done else { return }
                dragging = false
                let progress = progressOf(dragX ?? (side == .start ? 0 : maxX), maxX: maxX)
                let velocity = (side == .start ? 1 : -1) * value.velocity.width
                if progress >= threshold || (progress > 0.5 && velocity > 600) {
                    confirm()
                } else {
                    withAnimation(reduceMotion ? nil : NGMotion.spring(0.56)) { dragX = nil }
                    onProgress?(0)
                }
            }
    }

    private func tapNudge(maxX: CGFloat) {
        guard !disabled, !dragging, !done else { return }
        withAnimation(reduceMotion ? nil : .timingCurve(0.3, 0.7, 0.4, 1, duration: 0.17)) { nudge = true }
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(170))
            withAnimation(reduceMotion ? nil : NGMotion.spring()) { nudge = false }
        }
    }

    private func confirm() {
        guard !disabled else { return }
        Feedback.ng(.latch)
        withAnimation(reduceMotion ? nil : NGMotion.spring(0.3)) {
            dragX = nil
            dragging = false
            done = true
        }
        onProgress?(1)
        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            onProgress?(0)
            Feedback.ng(.success)
            onConfirm()
            try? await Task.sleep(for: .milliseconds(840))
            withAnimation(reduceMotion ? nil : NGMotion.luxe(0.6)) { done = false }
        }
    }
}

/// Text mit einem Lichtlauf in Schieberichtung (2,8 s) – die einzige erlaubte Glanz-Animation.
private struct NGShineText: View {
    let text: String
    var reversed = false
    var animated = true

    var body: some View {
        let base = Text(text)
            .font(Font(NGFont.uiFont(size: 15, weight: 600, tabular: false)))
            .tracking(0.15)
            .lineLimit(1)
        if animated {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.8) / 2.8
                let phase = reversed ? 1 - t : t
                base
                    .foregroundStyle(NGColor.inkMuted)
                    .overlay {
                        base
                            .foregroundStyle(NGColor.ink)
                            .mask(
                                LinearGradient(stops: [
                                    .init(color: .clear, location: 0),
                                    .init(color: .clear, location: 0.38),
                                    .init(color: .white, location: 0.5),
                                    .init(color: .clear, location: 0.62),
                                    .init(color: .clear, location: 1)
                                ], startPoint: UnitPoint(x: -1.6 + 2.6 * phase, y: 0.5),
                                   endPoint: UnitPoint(x: 1.0 + 2.6 * phase, y: 0.5))
                            )
                    }
            }
        } else {
            base.foregroundStyle(NGColor.inkMuted)
        }
    }
}

// MARK: - Halten zum Beenden

/// Glas-Knopf, der gehalten werden muss: der Ring füllt sich in 0,8 s in Gold, die Haptik steigt an und endet
/// rigid. Der Finger darf etwas wandern; erst 36 pt vom Start bricht das Halten ab.
struct NGHoldButton: View {
    var label: String?
    var accessibilityLabel: String?
    var icon: NGIconName = .stop
    var duration: Double = 0.8
    var size: CGFloat = 64
    let onHold: () -> Void

    @State private var holding = false
    @State private var progress: CGFloat = 0
    @State private var holdTask: Task<Void, Never>?
    /// Dieser Fingerdruck ist verbraucht (abgebrochen oder fertig) – erst nach dem Loslassen geht es neu los.
    @State private var gestureSpent = false

    var body: some View {
        let ring = size + 10
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(NGColor.fillStrong, lineWidth: 3)
                    .frame(width: ring, height: ring)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(NGColor.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: ring, height: ring)
                NGIcon(name: icon, size: (size * 0.36).rounded())
                    .foregroundStyle(NGColor.ink)
                    .frame(width: size, height: size)
                    .ngGlass(in: Circle())
                    .scaleEffect(holding ? 0.93 : 1)
                    .animation(NGMotion.luxe(0.3), value: holding)
            }
            .frame(width: ring + 6, height: ring + 6)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !gestureSpent else { return }
                        if !holding && holdTask == nil {
                            start()
                        } else if holding && hypot(value.translation.width, value.translation.height) > 36 {
                            gestureSpent = true
                            cancel()
                        }
                    }
                    .onEnded { _ in
                        cancel()
                        gestureSpent = false
                    }
            )

            if let label {
                Text(holding ? "Halten …" : label)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel ?? ((label ?? "Halten") + ", zum Beenden gedrückt halten"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onHold() }
    }

    private func start() {
        holding = true
        Feedback.ng(.light)
        withAnimation(.timingCurve(0.5, 0, 0.9, 0.6, duration: duration)) { progress = 1 }
        Feedback.holdRamp { holding }
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, holding else { return }
            Feedback.vela(.confirm)
            gestureSpent = true
            holding = false
            progress = 0
            holdTask = nil
            onHold()
        }
    }

    private func cancel() {
        holdTask?.cancel()
        holdTask = nil
        guard holding || progress > 0 else { return }
        holding = false
        withAnimation(NGMotion.luxe(0.26)) { progress = 0 }
    }
}

// MARK: - Sensor-Kapsel

/// Puls und GPS in je vier Zuständen.
struct NGSensorPill: View {
    enum Kind { case heartRate, gps }
    enum Status { case good, waiting, lost, off }

    let kind: Kind
    let status: Status
    /// bpm bzw. Genauigkeit in m.
    var value: Int?
    var action: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beat = false

    var body: some View {
        let content = HStack(spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 8, height: 8)
                .scaleEffect(beats && beat ? 1.45 : 1)
            Text(text)
                .ngFont(.callout)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 34)
        .background(Capsule(style: .continuous).fill(NGColor.fillSoft))
        .onAppear {
            guard beats, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.43).repeatForever(autoreverses: true)) { beat = true }
        }

        if let action {
            Button(action: action) { content }
                .buttonStyle(NGPressStyle(kind: .play))
        } else {
            content
        }
    }

    private var beats: Bool { kind == .heartRate && status == .good }

    private var dotColor: Color {
        switch status {
        case .good: return NGColor.jade
        case .waiting, .lost: return NGColor.copperLight
        case .off: return NGColor.inkMuted
        }
    }

    private var text: String {
        switch (kind, status) {
        case (.heartRate, .good): return "Puls verbunden" + (value.map { " · \($0)" } ?? "")
        case (.heartRate, .waiting): return "Puls verbindet …"
        case (.heartRate, .lost): return "Puls getrennt – verbinde neu …"
        case (.heartRate, .off): return "Puls nicht verbunden"
        case (.gps, .good): return "GPS bereit" + (value.map { " · ±\($0) m" } ?? "")
        case (.gps, .waiting): return "GPS sucht …"
        case (.gps, .lost): return "GPS schwach"
        case (.gps, .off): return "Standort aus"
        }
    }
}
