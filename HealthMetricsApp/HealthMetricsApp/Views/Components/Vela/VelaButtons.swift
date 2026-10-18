import SwiftUI

// MARK: - Haptik

extension VelaHaptic {
    /// Spielt das Vela-Ereignis über das bestehende `Feedback` (respektiert `hm.settings.haptics`).
    /// Feinabstimmung (Drosselung, Halten, Meilenstein) folgt in Phase 5.
    @MainActor
    func play() {
        switch self {
        case .toggle: Feedback.play(.tick)
        case .selection, .scrubTick: Feedback.play(.select)
        case .confirm: Feedback.play(.press)
        case .phaseChange:
            Feedback.play(.press)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { Feedback.play(.press) }
        case .holdProgress: Feedback.play(.soft)
        case .milestone: Feedback.play(.pr)
        case .error: Feedback.play(.error)
        }
    }
}

// MARK: - Spinner

/// Tick-Spinner (DESIGN.md §3): Kreis aus 12 Teilstrichen, ein Bogen von 3 Strichen hell, dreht sich linear.
struct VelaSpinner: View {
    var size: CGFloat = 22
    var color: Color = VelaColor.textPrimary

    @State private var turning = false

    init(size: CGFloat = 22, color: Color = VelaColor.textPrimary) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                Capsule()
                    .fill(color.opacity(index < 3 ? 1 : 0.25))
                    .frame(width: max(size * 0.09, 1.5), height: size * 0.26)
                    .offset(y: -size * 0.33)
                    .rotationEffect(.degrees(Double(index) * 30))
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(turning ? 360 : 0))
        .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: turning)
        .onAppear { turning = true }
        .accessibilityElement()
        .accessibilityLabel("Wird geladen")
    }
}

// MARK: - Buttons

enum VelaButtonKind {
    case primary, secondary, tertiary, destructive
}

enum VelaButtonSize {
    /// 52 hoch, Radius 14, title.s
    case large
    /// 44 hoch, Radius 12
    case medium
    /// 32 hohe Pille, Trefferfläche 44
    case small
    /// 44 rund (nur Icon)
    case icon
    /// 80 rund (Play, Pause)
    case hero

    var height: CGFloat {
        switch self {
        case .large: return 52
        case .medium, .icon: return 44
        case .small: return 32
        case .hero: return 80
        }
    }
}

/// Vela-Knopf (DESIGN.md §3): Primary = Chalk-Fläche mit Ink-Text (max. einer pro Screen), Secondary = Raised mit
/// Linie, Tertiary = transparent, Destructive = Critical-Tint (immer mit Bestätigung). Pressed: eine Stufe
/// heller bzw. dunkler und 0,98. Primäre Knöpfe haben keine eigene Haptik.
struct VelaButtonStyle: ButtonStyle {
    var kind: VelaButtonKind = .primary
    var size: VelaButtonSize = .large
    var isLoading = false
    var fullWidth = false

    init(_ kind: VelaButtonKind = .primary, size: VelaButtonSize = .large, isLoading: Bool = false, fullWidth: Bool = false) {
        self.kind = kind
        self.size = size
        self.isLoading = isLoading
        self.fullWidth = fullWidth
    }

    func makeBody(configuration: Configuration) -> some View {
        VelaButtonBody(configuration: configuration, kind: kind, size: size, isLoading: isLoading, fullWidth: fullWidth)
    }
}

private struct VelaButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let kind: VelaButtonKind
    let size: VelaButtonSize
    let isLoading: Bool
    let fullWidth: Bool

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused

    private var pressed: Bool { configuration.isPressed && isEnabled && !isLoading }

    private var radius: CGFloat {
        switch size {
        case .large: return VelaRadius.lg
        case .medium: return VelaRadius.md
        case .small, .icon, .hero: return size.height / 2
        }
    }

    private var font: Font {
        switch size {
        case .large: return VelaFont.titleS
        case .medium: return Font.custom(VelaFontName.medium, size: 15, relativeTo: .subheadline)
        case .small: return VelaFont.label
        case .icon, .hero: return VelaFont.titleS
        }
    }

    private var fill: Color {
        guard isEnabled else {
            return kind == .primary ? VelaColor.bgOverlay : .clear
        }
        switch kind {
        case .primary: return pressed ? VelaColor.actionPrimaryPressed : VelaColor.actionPrimary
        case .secondary: return pressed ? VelaColor.bgPressed : VelaColor.bgRaised
        case .tertiary: return pressed ? VelaColor.borderSubtle : .clear
        case .destructive: return VelaColor.statusCriticalTint
        }
    }

    private var foreground: Color {
        guard isEnabled else { return VelaColor.textDisabled }
        switch kind {
        case .primary: return VelaColor.textInverse
        case .secondary: return VelaColor.textPrimary
        case .tertiary: return pressed ? VelaColor.textPrimary : VelaColor.textSecondary
        case .destructive: return VelaColor.statusCritical
        }
    }

    private var stroke: Color {
        switch kind {
        case .primary, .tertiary: return .clear
        case .secondary, .destructive: return isEnabled ? VelaColor.borderDefault : VelaColor.borderSubtle
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            configuration.label
                .font(font)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .opacity(isLoading ? 0 : 1)
            if isLoading {
                VelaSpinner(size: size == .hero ? 28 : 22, color: foreground)
            }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, horizontalPadding)
        .frame(height: size.height)
        .frame(width: isRound ? size.height : nil)
        .frame(maxWidth: fullWidth && !isRound ? .infinity : nil)
        .background(fill, in: shape)
        .overlay(shape.strokeBorder(stroke, lineWidth: 1))
        .overlay {
            if kind == .destructive && pressed {
                shape.fill(VelaColor.borderSubtle)
            }
        }
        .velaFocusRing(isFocused, radius: radius)
        .scaleEffect(pressed ? VelaMotion.pressedScale : 1)
        .animation(VelaMotion.press, value: pressed)
        // Kleine Pille: Trefferfläche bis 44 pt.
        .padding(.vertical, size == .small ? 6 : 0)
        .contentShape(Rectangle())
        .allowsHitTesting(!isLoading)
    }

    private var isRound: Bool { size == .icon || size == .hero }

    private var horizontalPadding: CGFloat {
        switch size {
        case .large: return VelaSpace.s6
        case .medium: return VelaSpace.s5
        case .small: return VelaSpace.s3 + 2
        case .icon, .hero: return 0
        }
    }
}

/// Bequemer Icon-Knopf (44 rund, Secondary) mit Pflicht-Label für VoiceOver.
struct VelaIconButton: View {
    let icon: VelaIconName
    let label: String
    var kind: VelaButtonKind = .secondary
    var size: VelaButtonSize = .icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VelaIcon(name: icon, size: size == .hero ? 32 : 20)
        }
        .buttonStyle(VelaButtonStyle(kind, size: size))
        .accessibilityLabel(label)
    }
}

#Preview("Buttons") {
    ScrollView {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            Button("Starten") {}.buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            Button("Starten") {}.buttonStyle(VelaButtonStyle(.primary, isLoading: true, fullWidth: true))
            Button("Starten") {}.buttonStyle(VelaButtonStyle(.primary, fullWidth: true)).disabled(true)
            Button("Planen") {}.buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
            Button("Planen") {}.buttonStyle(VelaButtonStyle(.secondary, fullWidth: true)).disabled(true)
            Button("Später") {}.buttonStyle(VelaButtonStyle(.tertiary, size: .medium, fullWidth: true))
            Button("Löschen") {}.buttonStyle(VelaButtonStyle(.destructive, fullWidth: true))
            HStack(spacing: VelaSpace.s3) {
                Button("Mittel · 44") {}.buttonStyle(VelaButtonStyle(.primary, size: .medium))
                Button("Klein · 32") {}.buttonStyle(VelaButtonStyle(.secondary, size: .small))
                VelaIconButton(icon: .add, label: "Hinzufügen") {}
                VelaIconButton(icon: .play, label: "Starten", kind: .primary, size: .hero) {}
            }
            HStack(spacing: VelaSpace.s5) {
                VelaSpinner()
                VelaSpinner(size: 32, color: VelaColor.textSecondary)
            }
        }
        .padding(VelaLayout.margin)
    }
    .background(VelaColor.bgBase)
}
