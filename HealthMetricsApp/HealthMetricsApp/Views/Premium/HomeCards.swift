import SwiftUI

// Zusätzliche Karten der Startseite aus dem Premium-Update: Abendroutine-Kasten (Teil 8), Check-in-Banner
// (Abschnitt 4, Punkt 2), der Hinweis auf den Wochenrückblick (5.3) und die Tour-Zeile (Teil 7).

/// Routine-Kasten über der Tagesform – abends die Abendroutine (Teil 8), morgens die Morgenroutine
/// (Los-Check des Planers): Fortschrittsring mit Symbol, "Abendroutine 0/6" bzw. "Morgenroutine 2/8",
/// Bett- bzw. Abfahrtszeit mit Countdown und die Pille "Starten ›"/"Weiter ›". Tippen öffnet den Planer
/// im passenden Modus. Abends meldet das Mond-Symbol seine Position (`EveningMoonAnchorKey`) – dorthin
/// gleitet der Mond des Abend-Intros bei "Zum Dashboard".
struct RoutineBox: View {
    enum Kind {
        case morning, evening

        var title: String { self == .morning ? "Morgenroutine" : "Abendroutine" }
        var timeLabel: String { self == .morning ? "Abfahrt" : "Bett" }
        var icon: String { self == .morning ? "sun.max" : "moon" }
        var accent: Color { self == .morning ? AppPalette.accentCoral : AppPalette.accentBlue }
        var secondary: Color { self == .morning ? AppPalette.age : AppPalette.lilac }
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
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: max(0.001, fraction))
                        .stroke(kind.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(PremiumMotion.ease(0.8), value: fraction)
                    Image(systemName: kind.icon)
                        .font(.system(size: 15, weight: .semibold))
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
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .contentTransition(.numericText())
                    (Text("\(kind.timeLabel) ") + Text(PremiumFormat.time(time)).bold().foregroundColor(AppPalette.textPrimary) + Text(" · \(countdown)"))
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 6)
                HStack(spacing: 4) {
                    Text(done == 0 ? "Starten" : "Weiter").font(AppPalette.font(14, .bold))
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(kind.accent, in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 72)
            .background {
                // Leuchtkreis als Overlay: so bestimmt allein der Verlauf die Größe und die Füllung deckt
                // sich exakt mit dem Rahmen (vorher blähte der 120-pt-Kreis den Hintergrund auf).
                LinearGradient(colors: [kind.accent.opacity(0.14), kind.secondary.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(kind.secondary.opacity(0.28))
                            .frame(width: 120, height: 120)
                            .blur(radius: 36)
                            .offset(x: 40, y: -50)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(kind.accent.opacity(0.22), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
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

/// "Morgen-Check-in offen" – bis 12:00, solange der heutige Check-in fehlt.
struct CheckInBanner: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(width: 34, height: 34)
                    .background(AppPalette.fillSuccess.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Morgen-Check-in offen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("4 Fragen · ca. 30 Sek.")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 8)
                Text("Starten")
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(AppPalette.fillSuccess, in: Capsule())
            }
            .padding(.horizontal, 14)
            .frame(height: 64)
            .background(
                LinearGradient(colors: [AppPalette.fillSuccess.opacity(0.12), AppPalette.fillSuccess.opacity(0.03)], startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.22), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("Morgen-Check-in starten")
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
                        Capsule().fill(AppPalette.fillSuccess).frame(width: 4, height: CGFloat(height))
                    }
                }
                .frame(width: 44, height: 44)
                .background(AppPalette.fillSuccess.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    PremiumLabel(text: "Neu · KW \(weekNumber)", color: AppPalette.fillSuccess, size: 10)
                    Text("Dein Wochenrückblick ist da")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(16)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }
}

/// "Deine Tagesübersicht ansehen ›" – startet die Morgen-Tour manuell, wenn sie heute noch nicht lief.
struct TourHintRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Statisch: Eine dauerhaft drehende Kugel in einer Zeile kostet nur Akku.
                AuroraOrb(size: 28, showsHalo: false, paused: true)
                Text("Deine Tagesübersicht ansehen")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }
}
