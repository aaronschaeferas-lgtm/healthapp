import SwiftUI

// Bausteine des Pulse Design Systems (`design/PULSE_UMBAU.md`): Jeder Baustein stellt die Zahl in den
// Vordergrund, Farbe kommt nur aus den Datenfarben, Interaktion nur aus Teal. Keine Schatten.

// MARK: - Knöpfe

/// Pill-Knöpfe, 48 pt hoch, Versal-Label mit +10 % Laufweite. Primär: Teal mit schwarzer Schrift – höchstens
/// einer pro Screen. Sekundär: Umriss. Text: nur Teal-Schrift.
struct PulseButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, text }

    var kind: Kind = .primary
    var fullWidth = false
    var height: CGFloat = 48

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppPalette.headline(14, .bold))
            .pulseHeadline(14)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(foreground)
            .padding(.horizontal, kind == .text ? 16 : 28)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background { background }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.25), value: configuration.isPressed)
    }

    private var foreground: Color {
        guard isEnabled else { return AppPalette.textMuted }
        switch kind {
        case .primary: return AppPalette.onAccent
        case .secondary: return AppPalette.textPrimary
        case .text: return AppPalette.fillSuccess
        }
    }

    @ViewBuilder
    private var background: some View {
        if !isEnabled, kind != .text {
            Capsule().fill(Color.white.opacity(0.08))
        } else {
            switch kind {
            case .primary: Capsule().fill(AppPalette.fillSuccess)
            case .secondary: Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
            case .text: Color.clear
            }
        }
    }
}

extension ButtonStyle where Self == PulseButtonStyle {
    static var pulsePrimary: PulseButtonStyle { PulseButtonStyle(kind: .primary) }
    static var pulseSecondary: PulseButtonStyle { PulseButtonStyle(kind: .secondary) }
    static var pulseText: PulseButtonStyle { PulseButtonStyle(kind: .text) }
}

// MARK: - Texte

/// Label (H4): 13 pt Bold, Versalien, +15 %, 64 % Weiß.
struct SectionLabel: View {
    let text: String
    var color: Color = AppPalette.textSecondary
    var size: CGFloat = 13

    var body: some View {
        Text(text)
            .font(AppPalette.headline(size, .bold))
            .pulseHeadline(size, tracking: 0.15)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

/// Seitenkopf: H1 in Versalien (+10 %), darunter z. B. das Datum.
struct PulseHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var size: CGFloat = 32
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(AppPalette.headline(size, .bold))
                    .pulseHeadline(size)
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let subtitle {
                    Text(subtitle)
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Spacer(minLength: 0)
            trailing()
        }
    }
}

extension PulseHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, size: CGFloat = 32) {
        self.init(title: title, subtitle: subtitle, size: size) { EmptyView() }
    }
}

/// Zahl mit Einheit: Barlow Bold, Einheit kleiner in 56 % Weiß ("7:42 h").
struct PulseNumber: View {
    let value: String
    var unit: String? = nil
    var size: CGFloat = 32
    var color: Color = AppPalette.textPrimary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: size * 0.12) {
            Text(value)
                .font(AppPalette.number(size, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
            if let unit {
                Text(unit)
                    .font(AppPalette.number(max(12, size * 0.5), .semibold))
                    .foregroundStyle(Color.white.opacity(0.56))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

// MARK: - Score-Ring

/// Ring mit Score in der Mitte (Barlow) und Versal-Label darunter. Spur weiß 8 %, Bogen in der Datenfarbe.
struct ScoreRing: View {
    /// 0…1.
    let progress: Double
    let value: String
    var label: String? = nil
    var color: Color
    var diameter: CGFloat = 200
    var lineWidth: CGFloat? = nil

    var body: some View {
        let width = lineWidth ?? max(6, diameter * 0.053)
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: width)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.premium(0.9), value: progress)
            VStack(spacing: diameter * 0.02) {
                Text(value)
                    .font(AppPalette.number(diameter * 0.3, .bold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let label {
                    SectionLabel(text: label, size: max(10, diameter * 0.04))
                }
            }
            .padding(width * 2)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Chips & Segment

/// Status-Chip: Punkt + Versal-Text in der Datenfarbe auf 12 %-Fläche.
struct PulseChip: View {
    let text: String
    var color: Color = AppPalette.fillSuccess
    var showsDot = true

    var body: some View {
        HStack(spacing: 8) {
            if showsDot {
                Circle().fill(color).frame(width: 8, height: 8)
            }
            Text(text)
                .font(AppPalette.headline(12, .bold))
                .pulseHeadline(12)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background(color.opacity(0.12), in: Capsule())
    }
}

/// Zeitraum-Umschalter (Tag · Woche · Monat): aktiv weiß mit schwarzer Schrift, sonst 72 % Weiß.
struct PulseSegment<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let active = option.value == selection
                Button {
                    Feedback.play(.select)
                    withAnimation(.premium(0.35)) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(AppPalette.headline(12, .bold))
                        .pulseHeadline(12)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(active ? Color.black : Color.white.opacity(0.72))
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Capsule().fill(active ? Color.white : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.04), in: Capsule())
        .overlay(Capsule().strokeBorder(AppPalette.line, lineWidth: 1))
    }
}

// MARK: - Kacheln & Zeilen

/// Kennzahl-Kachel: Label, Zahl mit Einheit, darunter Vergleich ("Ø 30 Tage: 62 ms").
struct StatTile: View {
    let label: String
    let value: String
    var unit: String? = nil
    var detail: String? = nil
    var color: Color = AppPalette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: label, size: 11)
            PulseNumber(value: value, unit: unit, size: 28, color: color)
            if let detail {
                Text(detail)
                    .font(AppPalette.font(12, .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
    }
}

/// Listenzeile: Icon in Datenfarbe, Titel + Untertitel, Wert rechts (Barlow).
struct PulseListRow: View {
    var icon: String? = nil
    var iconColor: Color = AppPalette.textSecondary
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var valueColor: Color = AppPalette.textPrimary

    var body: some View {
        HStack(spacing: 14) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 40, height: 40)
                    .background(iconColor.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(16, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(AppPalette.font(13, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(AppPalette.number(20, .bold))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
            }
        }
        .frame(minHeight: 56)
    }
}

// MARK: - Erholungsskala

/// Drei Bänder (Niedrig · Mittel · Hoch) mit Markierung des aktuellen Werts.
struct BandBar: View {
    /// 0…100.
    let score: Double?

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    HStack(spacing: 3) {
                        Capsule().fill(AppPalette.recoveryLow).frame(width: (proxy.size.width - 6) * 0.34)
                        Capsule().fill(AppPalette.recoveryMedium).frame(width: (proxy.size.width - 6) * 0.33)
                        Capsule().fill(AppPalette.recoveryHigh)
                    }
                    if let score {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 16, height: 16)
                            .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 3))
                            .offset(x: proxy.size.width * CGFloat(min(max(score, 0), 100) / 100) - 8)
                    }
                }
            }
            .frame(height: 16)
            HStack {
                ForEach(["0", "33", "66", "100 %"], id: \.self) { mark in
                    Text(mark)
                    if mark != "100 %" { Spacer() }
                }
            }
            .font(AppPalette.number(13, .semibold))
            .foregroundStyle(AppPalette.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { "Erholung \(Int($0)) Prozent, \(AppPalette.recoveryBandName($0))" } ?? "Erholung offen")
    }
}

// MARK: - Datenquelle

/// "Daten von Apple Health" – Pulse: Quelle immer sichtbar kennzeichnen.
struct DataSourceLine: View {
    let source: String

    var body: some View {
        Text("Daten von \(source)")
            .font(AppPalette.font(12, .semibold))
            .foregroundStyle(AppPalette.textMuted)
    }
}
