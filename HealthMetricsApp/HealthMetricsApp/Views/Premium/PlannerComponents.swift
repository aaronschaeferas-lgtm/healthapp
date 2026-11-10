import SwiftUI

// Gemeinsame Bausteine aus Teil 3: Bereiche (Tabs), Abhak-Zeile (`checkRow`), gruppierte Liste,
// Begründungs-Pille, Fortschrittsring und Pillen-Umschalter.

// MARK: - Bereiche

/// Nachtgold: vier Tabs – Heute · Training · Ernährung · Tag. Gespeicherte Werte aus früheren Ständen werden beim
/// Lesen übersetzt (`hm.tab`, Mitteilungen): "today" → Heute, "nutrition" → Ernährung, "plan" → Tag; der frühere Tab
/// „Körper“ ("body", "age") ist in Heute aufgegangen.
enum RootTab: CaseIterable, Identifiable, Hashable, RawRepresentable {
    case home, training, food, day

    init?(rawValue: String) {
        switch rawValue {
        case "home", "today", "body", "age": self = .home
        case "training": self = .training
        case "food", "nutrition": self = .food
        case "day", "plan": self = .day
        default: return nil
        }
    }

    var rawValue: String {
        switch self {
        case .home: return "home"
        case .training: return "training"
        case .food: return "food"
        case .day: return "day"
        }
    }

    var id: String { rawValue }

    /// Stelle in der Tab-Leiste (Richtung des Bereichswechsels).
    var order: Int {
        switch self {
        case .home: return 0
        case .training: return 1
        case .food: return 2
        case .day: return 3
        }
    }

    var title: String {
        switch self {
        case .home: return "Heute"
        case .training: return "Training"
        case .food: return "Ernährung"
        case .day: return "Tag"
        }
    }

    var icon: VelaIconName {
        switch self {
        case .home: return .today
        case .training: return .strength
        case .food: return .bowl
        case .day: return .calendar
        }
    }

    /// Nachtgold-Icon in der Tab-Leiste.
    var ngIcon: NGIconName {
        switch self {
        case .home: return .heute
        case .training: return .training
        case .food: return .ernaehrung
        case .day: return .tag
        }
    }

    /// Präfix, unter dem sich Ausgangskarten für „Karte wird Seite“ melden (`cardFrame("today/…")`).
    var cardPrefix: String {
        switch self {
        case .home: return "today"
        case .training: return "training"
        case .food: return "nutrition"
        case .day: return "plan"
        }
    }

    var tourTarget: TourTarget? {
        switch self {
        case .home: return nil
        case .training: return .tabTraining
        case .food: return .tabFood
        case .day: return .tabDay
        }
    }
}

// MARK: - Abhak-Zeile

/// Ganze Zeile ist ein Button (≥ 56 pt): Kreis 28 pt (offen: Linie, erledigt: Chalk mit Haken), optional Icon,
/// Titel (erledigt durchgestrichen), Untertitel und Begründung rechts.
struct CheckRow: View {
    let isDone: Bool
    var accent: Color = VelaColor.actionPrimary
    var icon: String? = nil
    let title: String
    var subtitle: String? = nil
    var pill: (text: String, color: Color)? = nil
    let action: () -> Void

    @State private var bounce = false

    var body: some View {
        Button {
            withAnimation(VelaMotion.press) { bounce = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(VelaMotion.press) { bounce = false }
            }
            Feedback.play(.tick)
            withAnimation(VelaMotion.standard) { action() }
        } label: {
            HStack(spacing: VelaSpace.s3) {
                circle
                if let icon {
                    Image(systemName: icon)
                        .font(.subheadline)
                        .foregroundStyle(isDone ? VelaColor.textTertiary : VelaColor.textSecondary)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(VelaFont.bodyL)
                        .strikethrough(isDone, color: VelaColor.textTertiary)
                        .foregroundStyle(isDone ? VelaColor.textTertiary : VelaColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: VelaSpace.s2)
                if let pill {
                    ReasonPill(text: pill.text, color: pill.color)
                }
            }
            .padding(.horizontal, VelaSpace.s4)
            .padding(.vertical, VelaSpace.s2)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .accessibilityLabel(title)
        .accessibilityValue(isDone ? "erledigt" : "offen")
    }

    private var circle: some View {
        ZStack {
            Circle()
                .strokeBorder(VelaColor.borderStrong, lineWidth: 1.5)
                .opacity(isDone ? 0 : 1)
            Circle()
                .fill(accent)
                .opacity(isDone ? 1 : 0)
            VelaIcon(name: .check, size: 14)
                .foregroundStyle(VelaColor.textInverse)
                .opacity(isDone ? 1 : 0)
        }
        .frame(width: 28, height: 28)
        .scaleEffect(bounce ? (isDone ? 1.08 : 0.9) : 1)
    }
}

/// Begründung rechts in einer Zeile ("Training 18:00", "Regen ab 17 Uhr") – leise, ohne Fläche.
struct ReasonPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(VelaFont.labelRegular)
            .foregroundStyle(VelaColor.textSecondary)
            .lineLimit(1)
            .fixedSize()
    }
}

/// Gruppierte Liste (Ebene 1): Karte ohne Innenabstand, Zeilen mit eingerückten Trennlinien.
struct GroupList<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .velaSurface()
    }
}

/// Trennlinie zwischen Zeilen einer `GroupList`.
struct GroupDivider: View {
    var inset: CGFloat = 56

    var body: some View {
        Rectangle()
            .fill(VelaColor.borderSubtle)
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

/// Abschnitts-Kopf über einer Liste: Titel links, optional Link/Text rechts.
struct SectionCaption: View {
    let title: String
    var trailing: String? = nil
    var trailingColor: Color = VelaColor.textSecondary
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing {
                if let trailingAction {
                    Button(trailing, action: trailingAction)
                        .font(VelaFont.label)
                        .foregroundStyle(trailingColor)
                        .frame(minHeight: VelaLayout.hitTarget)
                        .buttonStyle(.plain)
                } else {
                    Text(trailing)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
        }
        .frame(minHeight: 28)
    }
}

/// Fortschrittsring (84 pt) mit "3/6" und kleiner Beschriftung darunter.
struct ProgressRing: View {
    let done: Int
    let total: Int
    let color: Color
    let caption: String
    var size: CGFloat = 84

    var body: some View {
        let fraction = total > 0 ? Double(done) / Double(total) : 0
        ZStack {
            Circle().stroke(VelaColor.bgPressed, lineWidth: 6)
            Circle()
                .trim(from: 0, to: CGFloat(fraction))
                .stroke(VelaColor.textPrimary, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(VelaMotion.standard(VelaMotion.slow), value: fraction)
            VStack(spacing: 0) {
                Text("\(done)/\(total)")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(caption)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Umschalter (z.B. ☀ Morgen | ☾ Abend, 3 M | 6 M | 1 J) im Vela-Segment-Stil.
struct PillSegmented<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let label: String
        var icon: String? = nil
        var id: String { label }
    }

    let options: [Option]
    @Binding var selection: Value
    var height: CGFloat = 36

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isActive = option.value == selection
                Button {
                    withAnimation(VelaMotion.standard) { selection = option.value }
                } label: {
                    HStack(spacing: VelaSpace.s1) {
                        if let icon = option.icon {
                            Image(systemName: icon).font(.footnote)
                        }
                        Text(option.label).font(VelaFont.label)
                    }
                    .foregroundStyle(isActive ? VelaColor.textPrimary : VelaColor.textSecondary)
                    .padding(.horizontal, VelaSpace.s3)
                    .frame(height: height - 8)
                    .background {
                        if isActive { RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous).fill(VelaColor.bgOverlay) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
    }
}

/// Kopf im Tab-Stil: kleine Zeile, großer Titel, rechts Inhalt.
struct RootHeader<Trailing: View>: View {
    let caption: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(caption)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                Text(title)
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: VelaSpace.s2)
            trailing()
        }
        .padding(.top, VelaSpace.s3)
    }
}
