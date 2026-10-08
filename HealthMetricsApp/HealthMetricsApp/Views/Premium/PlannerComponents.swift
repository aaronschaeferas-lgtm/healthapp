import SwiftUI

// Gemeinsame Bausteine aus Teil 3: Navigationsleiste, Abhak-Zeile (`checkRow`), gruppierte Liste,
// Begründungs-Pille, Fortschrittsring und Pillen-Umschalter.

// MARK: - Bereiche & Navigationsleiste

enum RootTab: String, CaseIterable, Identifiable {
    /// Teil 21: vier Tabs – AyriAge ist jetzt ein Bereich auf "Heute" (gespeichertes "age" → Heute).
    case today, training, nutrition, plan
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Heute"
        case .training: return "Training"
        case .nutrition: return "Ernährung"
        case .plan: return "Planer"
        }
    }

    var icon: String {
        switch self {
        case .today: return "smallcircle.filled.circle"
        case .training: return "dumbbell"
        case .nutrition: return "fork.knife"
        case .plan: return "checklist"
        }
    }

    /// Farbe des aktiven Icons: Heute `ink`, Training `mint`, Ernährung `peach`, Planer `sky`.
    var accent: Color {
        switch self {
        case .today: return AppPalette.textPrimary
        case .training: return AppPalette.fillSuccess
        case .nutrition: return NutritionPalette.accent
        case .plan: return AppPalette.accentBlue
        }
    }

    var tourTarget: TourTarget? {
        switch self {
        case .today: return nil
        case .training: return .tabTraining
        case .nutrition: return .tabFood
        case .plan: return .tabPlan
        }
    }
}

/// Schwebende Leiste unten (350 × 64, Radius 32): die helle Fläche gleitet zum aktiven Tab (350 ms),
/// roter Punkt als Hinweis (Training: erkannte Einheit wartet).
struct RootTabBar: View {
    let selection: RootTab
    var badges: Set<RootTab> = []
    let onSelect: (RootTab) -> Void

    @Namespace private var highlight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(RootTab.allCases) { tab in
                let isActive = tab == selection
                Button {
                    onSelect(tab)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(isActive ? tab.accent : AppPalette.textMuted)
                            .frame(height: 22)
                            .overlay(alignment: .topTrailing) {
                                if badges.contains(tab) {
                                    Circle()
                                        .fill(AppPalette.accentRed)
                                        .frame(width: 8, height: 8)
                                        .offset(x: 7, y: -2)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                        Text(tab.title)
                            .font(AppPalette.font(10.5, isActive ? .bold : .semibold))
                            .foregroundStyle(isActive ? AppPalette.textPrimary : AppPalette.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background {
                        if isActive {
                            Capsule()
                                .fill(Color.white.opacity(0.1))
                                .matchedGeometryEffect(id: "tab", in: highlight)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityLabel(badges.contains(tab) ? "\(tab.title), neu" : tab.title)
                .accessibilityAddTraits(isActive ? .isSelected : [])
                .tourTarget(tab.tourTarget)
            }
        }
        .padding(6)
        .frame(width: 350, height: 64)
        // Feste, fast deckende Fläche statt Milchglas: das Material lag zu 78 % unter dieser Farbe, musste
        // aber bei jedem Scroll-Bild live neu weichgezeichnet werden.
        .background(Capsule().fill(Color(red: 20 / 255, green: 20 / 255, blue: 27 / 255).opacity(0.95)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.7), radius: 24, y: 16)
        // Mit "Bewegung reduzieren" springt die Markierung ohne Gleiten.
        .animation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.35), value: selection)
        .animation(.easeOut(duration: 0.25), value: badges)
    }
}

// MARK: - Abhak-Zeile

/// Ganze Zeile ist ein Button (≥ 58 pt): Kreis 28 pt (offen: Rand, erledigt: gefüllt mit Häkchen und
/// Schein), Icon, Titel, optional Untertitel und Begründungs-Pille rechts.
struct CheckRow: View {
    let isDone: Bool
    var accent: Color = AppPalette.fillSuccess
    var icon: String? = nil
    let title: String
    var subtitle: String? = nil
    var pill: (text: String, color: Color)? = nil
    let action: () -> Void

    @State private var bounce = false

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) { bounce = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) { bounce = false }
            }
            withAnimation(.premium(0.3)) { action() }
        } label: {
            HStack(spacing: 14) {
                circle
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isDone ? AppPalette.textMuted : AppPalette.textSecondary)
                        .frame(width: 20)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(isDone ? AppPalette.textSecondary : AppPalette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textMuted)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                if let pill {
                    ReasonPill(text: pill.text, color: pill.color)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .accessibilityLabel(title)
    }

    private var circle: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(isDone ? 0 : 0.22), lineWidth: 1.5)
            Circle()
                .fill(accent)
                .opacity(isDone ? 1 : 0)
                .shadow(color: accent.opacity(isDone ? 0.5 : 0), radius: 8)
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(AppPalette.bgApp)
                .opacity(isDone ? 1 : 0)
        }
        .frame(width: 28, height: 28)
        .scaleEffect(bounce ? (isDone ? 1.08 : 0.85) : 1)
    }
}

/// Farbige Begründungs-Pille ("Pull 18:00", "Regen 17 Uhr").
struct ReasonPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(AppPalette.font(12, .bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(color.opacity(0.12), in: Capsule())
            .fixedSize()
    }
}

/// Gruppierte Liste (`groupList`): Karte ohne Innenabstand, Zeilen mit eingerückten Trennlinien.
struct GroupList<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }
}

/// Trennlinie zwischen Zeilen einer `GroupList`.
struct GroupDivider: View {
    var inset: CGFloat = 58

    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.06))
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

/// Abschnitts-Kopf über einer Liste: Label links, optional Link/Text rechts.
struct SectionCaption: View {
    let title: String
    var trailing: String? = nil
    var trailingColor: Color = AppPalette.fillSuccess
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack {
            PremiumLabel(text: title)
            Spacer()
            if let trailing {
                if let trailingAction {
                    Button(trailing, action: trailingAction)
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(trailingColor)
                        .frame(minHeight: 44)
                } else {
                    Text(trailing)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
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
            Circle().stroke(Color.white.opacity(0.08), lineWidth: 7)
            Circle()
                .trim(from: 0, to: CGFloat(fraction))
                .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.35), radius: 8)
                .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.6), value: fraction)
            VStack(spacing: 0) {
                Text("\(done)/\(total)")
                    .font(AppPalette.font(24, .light))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(caption)
                    .font(AppPalette.font(11, .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Pillen-Umschalter (z.B. ☀ Morgen | ☾ Abend, 3 M | 6 M | 1 J).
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
                    withAnimation(.premium(0.32)) { selection = option.value }
                } label: {
                    HStack(spacing: 6) {
                        if let icon = option.icon {
                            Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                        }
                        Text(option.label).font(AppPalette.font(13.5, .bold))
                    }
                    .foregroundStyle(isActive ? AppPalette.textPrimary : AppPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: height - 8)
                    .background {
                        if isActive { Capsule().fill(Color.white.opacity(0.12)) }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }
}

/// Kopf der Bereiche AyriAge/Planer im Startseiten-Stil: kleine Zeile, großer Titel, rechts Inhalt.
struct RootHeader<Trailing: View>: View {
    let caption: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(caption)
                    .font(AppPalette.font(13, .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(title)
                    .font(AppPalette.font(30, .bold))
                    .tracking(-0.75)
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.top, 12)
    }
}
