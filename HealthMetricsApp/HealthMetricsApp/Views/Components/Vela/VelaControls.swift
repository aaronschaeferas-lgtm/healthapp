import SwiftUI

// MARK: - Feld

/// Eingabefeld (DESIGN.md §3): Label immer sichtbar darüber, 52 hoch, Radius 12, Raised. Fokus: Rand in
/// focus.ring + 3-pt-Halo; Fehler: Rand Critical + Text mit Warn-Icon darunter; Disabled: transparent.
struct VelaField: View {
    let label: String
    var placeholder: String = ""
    @Binding var text: String
    var error: String?
    var keyboard: UIKeyboardType = .default
    var submitLabel: SubmitLabel = .done

    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focused: Bool

    init(label: String, placeholder: String = "", text: Binding<String>, error: String? = nil,
         keyboard: UIKeyboardType = .default, submitLabel: SubmitLabel = .done) {
        self.label = label
        self.placeholder = placeholder
        self._text = text
        self.error = error
        self.keyboard = keyboard
        self.submitLabel = submitLabel
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous)
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(label)
                .font(VelaFont.label)
                .foregroundStyle(isEnabled ? VelaColor.textSecondary : VelaColor.textDisabled)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(VelaColor.textTertiary))
                .font(VelaFont.bodyL)
                .foregroundStyle(isEnabled ? VelaColor.textPrimary : VelaColor.textDisabled)
                .tint(VelaColor.focusRing)
                .keyboardType(keyboard)
                .submitLabel(submitLabel)
                .focused($focused)
                .padding(.horizontal, VelaSpace.s4)
                .frame(minHeight: 52)
                .background(isEnabled ? VelaColor.bgRaised : .clear, in: shape)
                .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
                .background(
                    shape.stroke(VelaColor.focusRing.opacity(focused && error == nil ? 0.18 : 0), lineWidth: 6)
                )
                .animation(.easeOut(duration: VelaMotion.fast), value: focused)
                .accessibilityLabel(label)
            if let error {
                HStack(spacing: 6) {
                    VelaIcon(name: .warning, size: 16)
                    Text(error).font(VelaFont.label)
                }
                .foregroundStyle(VelaColor.statusCritical)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var borderColor: Color {
        if error != nil { return VelaColor.statusCritical }
        if focused { return VelaColor.focusRing }
        return isEnabled ? VelaColor.borderDefault : VelaColor.borderSubtle
    }
}

// MARK: - Stepper

/// Stepper (DESIGN.md §3): 52 hoch, ± als 44er-Knöpfe, Wert mittig tabellarisch. Langes Drücken beschleunigt.
struct VelaStepper: View {
    var label: String?
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...99
    var step: Int = 1
    var unit: String?

    @Environment(\.isEnabled) private var isEnabled

    init(label: String? = nil, value: Binding<Int>, range: ClosedRange<Int> = 0...99, step: Int = 1, unit: String? = nil) {
        self.label = label
        self._value = value
        self.range = range
        self.step = step
        self.unit = unit
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous)
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            if let label {
                Text(label).font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
            }
            HStack(spacing: 0) {
                VelaRepeatButton(icon: .minus, label: "Weniger", enabled: isEnabled && value - step >= range.lowerBound) {
                    value = max(range.lowerBound, value - step)
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(value)")
                        .font(VelaFont.titleM)
                        .monospacedDigit()
                        .foregroundStyle(isEnabled ? VelaColor.textPrimary : VelaColor.textDisabled)
                        .contentTransition(.numericText())
                    if let unit {
                        Text(unit).font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
                    }
                }
                .animation(.easeInOut(duration: VelaMotion.fast), value: value)
                Spacer(minLength: 0)
                VelaRepeatButton(icon: .add, label: "Mehr", enabled: isEnabled && value + step <= range.upperBound) {
                    value = min(range.upperBound, value + step)
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 52)
            .background(isEnabled ? VelaColor.bgRaised : .clear, in: shape)
            .overlay(shape.strokeBorder(VelaColor.borderDefault, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? "Wert")
            .accessibilityValue("\(value)" + (unit.map { " " + $0 } ?? ""))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = min(range.upperBound, value + step)
                case .decrement: value = max(range.lowerBound, value - step)
                @unknown default: break
                }
            }
        }
    }
}

/// ±-Knopf, der beim Halten wiederholt und dabei schneller wird.
private struct VelaRepeatButton: View {
    let icon: VelaIconName
    let label: String
    let enabled: Bool
    let action: () -> Void

    @State private var pressed = false
    @State private var repeater: Task<Void, Never>?

    var body: some View {
        VelaIcon(name: icon, size: 20)
            .foregroundStyle(enabled ? VelaColor.textPrimary : VelaColor.textDisabled)
            .frame(width: 44, height: 44)
            .background(pressed ? VelaColor.bgPressed : .clear,
                        in: RoundedRectangle(cornerRadius: VelaRadius.inner(outer: VelaRadius.md, padding: 4), style: .continuous))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard enabled, !pressed else { return }
                        pressed = true
                        fire()
                        startRepeating()
                    }
                    .onEnded { _ in stop() }
            )
            .onDisappear { stop() }
            .accessibilityLabel(label)
    }

    private func fire() {
        action()
        VelaHaptic.selection.play()
    }

    private func startRepeating() {
        repeater?.cancel()
        repeater = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            var interval: UInt64 = 140_000_000
            while !Task.isCancelled && pressed && enabled {
                fire()
                try? await Task.sleep(nanoseconds: interval)
                interval = max(50_000_000, interval * 85 / 100)
            }
        }
    }

    private func stop() {
        pressed = false
        repeater?.cancel()
        repeater = nil
    }
}

// MARK: - Toggle

/// Schalter (DESIGN.md §3): 51×31. An: Chalk-Spur, Ink-Knopf. Aus: ink.4, Knopf chalk.70. Pressed: Knopf 33 breit.
/// Disabled: 32 % Deckkraft. „An“ ist nie farbig.
struct VelaToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        VelaToggleBody(configuration: configuration)
    }
}

private struct VelaToggleBody: View {
    let configuration: ToggleStyle.Configuration

    @Environment(\.isEnabled) private var isEnabled
    @GestureState private var pressing = false

    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            configuration.label
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
            Spacer(minLength: 0)
            track
        }
        .contentShape(Rectangle())
        .onTapGesture { toggle() }
        .opacity(isEnabled ? 1 : 0.32)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "An" : "Aus")
        .accessibilityAction { toggle() }
    }

    private var track: some View {
        let on = configuration.isOn
        return ZStack(alignment: on ? .trailing : .leading) {
            Capsule()
                .fill(on ? VelaColor.actionPrimary : VelaColor.bgPressed)
            Capsule()
                .fill(on ? VelaColor.textInverse : VelaColor.toggleKnobOff)
                .frame(width: pressing ? 33 : 27, height: 27)
                .padding(2)
        }
        .frame(width: 51, height: 31)
        .animation(.timingCurve(0.2, 0, 0, 1, duration: VelaMotion.fast), value: on)
        .animation(VelaMotion.press, value: pressing)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($pressing) { _, state, _ in state = true }
                .onEnded { _ in toggle() }
        )
    }

    private func toggle() {
        guard isEnabled else { return }
        configuration.isOn.toggle()
        VelaHaptic.toggle.play()
    }
}

// MARK: - Segmented

/// Segmented Control (DESIGN.md §3): 40 hoch, Radius 12, Padding 3, max. 4 Segmente. Aktiv: Overlay-Fläche mit
/// feiner Innenlinie, gleitet 240 ms. Deaktivierte Segmente (z. B. „Jahr“ bei zu wenig Daten) sind blass.
struct VelaSegmented<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var disabled: Set<Item> = []

    @Namespace private var namespace

    init(items: [Item], selection: Binding<Item>, title: @escaping (Item) -> String, disabled: Set<Item> = []) {
        self.items = items
        self._selection = selection
        self.title = title
        self.disabled = disabled
    }

    var body: some View {
        let outer = VelaRadius.md
        let inner = VelaRadius.inner(outer: outer, padding: 3)
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                let active = item == selection
                let off = disabled.contains(item)
                Button {
                    guard !off, item != selection else { return }
                    VelaHaptic.selection.play()
                    withAnimation(VelaMotion.standard) { selection = item }
                } label: {
                    Text(title(item))
                        .font(Font.custom(VelaFontName.medium, size: 14, relativeTo: .subheadline))
                        .foregroundStyle(off ? VelaColor.textDisabled : (active ? VelaColor.textPrimary : VelaColor.textSecondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: inner, style: .continuous)
                                    .fill(VelaColor.bgOverlay)
                                    .overlay(RoundedRectangle(cornerRadius: inner, style: .continuous)
                                        .strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(off)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(height: 40)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: outer, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: outer, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }
}

// MARK: - Tabs

/// Inhalts-Tabs innerhalb einer Seite (DESIGN.md §3): 44 hoch, 15/500; aktiv Chalk + 2-pt-Unterstrich, inaktiv
/// tertiary. Inhalte wechseln per Crossfade (Aufrufer).
struct VelaTabs<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String

    @Namespace private var namespace

    init(items: [Item], selection: Binding<Item>, title: @escaping (Item) -> String) {
        self.items = items
        self._selection = selection
        self.title = title
    }

    var body: some View {
        HStack(spacing: VelaSpace.s6) {
            ForEach(items, id: \.self) { item in
                let active = item == selection
                Button {
                    guard item != selection else { return }
                    VelaHaptic.selection.play()
                    withAnimation(VelaMotion.standard) { selection = item }
                } label: {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Text(title(item))
                            .font(Font.custom(VelaFontName.medium, size: 15, relativeTo: .subheadline))
                            .foregroundStyle(active ? VelaColor.textPrimary : VelaColor.textTertiary)
                        Spacer(minLength: 0)
                        ZStack {
                            Color.clear.frame(height: 2)
                            if active {
                                Rectangle()
                                    .fill(VelaColor.textPrimary)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "underline", in: namespace)
                            }
                        }
                    }
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
        }
    }
}

#Preview("Steuerung") {
    struct Demo: View {
        @State private var name = "Stadtlauf"
        @State private var date = "12.10.2026"
        @State private var weekly = 4
        @State private var on = true
        @State private var off = false
        @State private var range = "Woche"
        @State private var tab = "Übersicht"

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s6) {
                    VelaField(label: "Name des Ziels", placeholder: "z. B. Stadtlauf 10 km", text: $name)
                    VelaField(label: "Zieldatum", text: $date, error: "Das Datum liegt in der Vergangenheit.")
                    VelaField(label: "Zieldatum", text: $date).disabled(true)
                    VelaStepper(label: "Wochenziel", value: $weekly, range: 1...14, unit: "Einheiten")
                    Toggle("Morgen-Check-in", isOn: $on).toggleStyle(VelaToggleStyle())
                    Toggle("Abend-Karte", isOn: $off).toggleStyle(VelaToggleStyle())
                    Toggle("Hauttemperatur", isOn: $off).toggleStyle(VelaToggleStyle()).disabled(true)
                    VelaSegmented(items: ["Tag", "Woche", "Monat", "Jahr"], selection: $range, title: { $0 }, disabled: ["Jahr"])
                    VelaTabs(items: ["Übersicht", "Splits", "Zonen", "Route"], selection: $tab, title: { $0 })
                }
                .padding(VelaLayout.margin)
            }
            .background(VelaColor.bgBase)
        }
    }
    return Demo()
}
