import SwiftUI

// Zusätzliche Karten der Startseite aus dem Premium-Update: Abendroutine-Kasten (Teil 8), Check-in-Banner
// (Abschnitt 4, Punkt 2), der Hinweis auf den Wochenrückblick (5.3) und die Tour-Zeile (Teil 7).

/// Routine-Kasten über der Tagesform – abends die Abendroutine (Teil 8): Fortschrittsring mit Symbol,
/// "Abendroutine 0/6", Bettzeit mit Countdown und die Pille "Starten ›"/"Weiter ›". Tippen öffnet den Planer
/// im passenden Modus. Morgens steht der Los-Check seit Teil 22 nur noch in der Leiste "Als Nächstes" (die Art
/// `.morning` nutzt weiter die Routine-Karte der Morgen-Tour). Abends meldet das Mond-Symbol seine Position (`EveningMoonAnchorKey`) – dorthin
/// gleitet der Mond des Abend-Intros bei "Zum Dashboard".
struct RoutineBox: View {
    enum Kind {
        case morning, evening

        var title: String { self == .morning ? "Morgenroutine" : "Abendroutine" }
        var timeLabel: String { self == .morning ? "Abfahrt" : "Bett" }
        var icon: String { self == .morning ? "sun.max" : "moon" }
        var accent: Color { self == .morning ? VelaColor.accentStrain : VelaColor.accentRecovery }
        var secondary: Color { self == .morning ? VelaColor.mood : VelaColor.accentStrain }
    }

    let kind: Kind
    let done: Int
    let total: Int
    /// Bettzeit (abends) bzw. Abfahrt (morgens).
    let time: Date
    let now: Date
    let action: () -> Void

    private var fraction: Double { total > 0 ? Double(done) / Double(total) : 0 }

    private var countdown: String {
        let minutes = Int(time.timeIntervalSince(now) / 60)
        if minutes <= 0 { return "jetzt" }
        return String(format: "noch %d:%02d h", minutes / 60, minutes % 60)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(VelaColor.borderDefault, lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: max(0.001, fraction))
                        .stroke(kind.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(PremiumMotion.ease(0.8), value: fraction)
                    Image(systemName: kind.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(kind.accent)
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(key: EveningMoonAnchorKey.self,
                                                       value: kind == .evening ? proxy.frame(in: .global) : .zero)
                            }
                        )
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    (Text("\(kind.title) ") + Text("\(done)/\(total)").foregroundColor(kind.accent))
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .contentTransition(.numericText())
                    (Text("\(kind.timeLabel) ") + Text(PremiumFormat.time(time)).bold().foregroundColor(VelaColor.textPrimary) + Text(" · \(countdown)"))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 6)
                HStack(spacing: 4) {
                    Text(done == 0 ? "Starten" : "Weiter").font(VelaFont.label)
                    Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                }
                .foregroundStyle(VelaColor.bgBase)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(kind.accent, in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 72)
            .background {
                // Pulse: flache Surface statt Verlauf mit Leuchtkreis.
                VelaColor.bgSurface
                    .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            }
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(kind.accent.opacity(0.22), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel("\(kind.title) \(done) von \(total), \(kind.timeLabel) \(PremiumFormat.time(time))")
    }
}

/// Bildschirmposition des Mond-Symbols im Abendroutine-Kasten (Ziel der Mond-Animation im Abend-Intro).
struct EveningMoonAnchorKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// Teil 17: schmale Zeile "Check-in nachholen · 30 Sek." – bis 12:00, wenn die Morgen-Tour (samt Fragen)
/// übersprungen wurde.
struct CheckInBanner: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "sparkle")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(VelaColor.actionPrimary)
                    .frame(width: 28, height: 28)
                    .background(VelaColor.actionPrimary.opacity(0.14), in: Circle())
                (Text("Check-in nachholen").foregroundColor(VelaColor.textPrimary) + Text(" · 30 Sek.").foregroundColor(VelaColor.textSecondary))
                    .font(VelaFont.bodyM)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(VelaColor.actionPrimary.opacity(0.07), in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.actionPrimary.opacity(0.2), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel("Check-in nachholen")
    }
}

/// "Dein Wochenrückblick ist da" – sonntags ab 18:00 bis Montag, bis der Rückblick geöffnet wurde.
struct WeeklyReviewHintCard: View {
    let weekNumber: Int
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach([10, 16, 12, 22, 18], id: \.self) { height in
                        Capsule().fill(VelaColor.actionPrimary).frame(width: 4, height: CGFloat(height))
                    }
                }
                .frame(width: 44, height: 44)
                .background(VelaColor.actionPrimary.opacity(0.1), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    PremiumLabel(text: "Neu · KW \(weekNumber)", color: VelaColor.actionPrimary, size: 10)
                    Text("Dein Wochenrückblick ist da")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(16)
            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        }
        .buttonStyle(VelaPlainPressStyle())
    }
}

/// "Deine Tagesübersicht ansehen ›" – startet die Morgen-Tour manuell, wenn sie heute noch nicht lief.
struct TourHintRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Statisch: Eine dauerhaft drehende Kugel in einer Zeile kostet nur Akku.
                VelaOrb(state: .breathing, size: .compact, paused: true, tint: VelaColor.accentRecovery, scale: 0.875)
                Text("Deine Tagesübersicht ansehen")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
    }
}
