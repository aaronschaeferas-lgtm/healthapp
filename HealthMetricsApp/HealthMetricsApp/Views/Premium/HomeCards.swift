import SwiftUI

// Zusätzliche Karten der Startseite aus dem Premium-Update: Abendroutine-Kasten (Teil 8), Check-in-Banner
// (Abschnitt 4, Punkt 2), der Hinweis auf den Wochenrückblick (5.3) und die Tour-Zeile (Teil 7).

/// Abendroutine-Kasten (Teil 8) direkt unter der Kopfzeile ab 20 Uhr: Fortschrittsring mit Mond,
/// "Abendroutine 0/6", Bettzeit mit Countdown und die Pille "Starten ›" bzw. "Weiter ›". Tippen öffnet den
/// Planer im Abendmodus. Das Mond-Symbol meldet seine Position (`EveningMoonAnchorKey`) – dorthin gleitet
/// der Mond des Abend-Intros bei "Zum Dashboard".
struct EveningRoutineBox: View {
    let done: Int
    let total: Int
    let bedtime: Date
    let now: Date
    let action: () -> Void

    private var fraction: Double { total > 0 ? Double(done) / Double(total) : 0 }

    private var countdown: String {
        let minutes = max(0, Int(bedtime.timeIntervalSince(now) / 60))
        if minutes == 0 { return "jetzt" }
        return String(format: "noch %d:%02d h", minutes / 60, minutes % 60)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: max(0.001, fraction))
                        .stroke(AppPalette.accentBlue, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(PremiumMotion.ease(0.8), value: fraction)
                    Image(systemName: "moon")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(key: EveningMoonAnchorKey.self, value: proxy.frame(in: .global))
                            }
                        )
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    (Text("Abendroutine ") + Text("\(done)/\(total)").foregroundColor(AppPalette.accentBlue))
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .contentTransition(.numericText())
                    (Text("Bett ") + Text(PremiumFormat.time(bedtime)).bold().foregroundColor(AppPalette.textPrimary) + Text(" · \(countdown)"))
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
                .background(AppPalette.accentBlue, in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 72)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [AppPalette.accentBlue.opacity(0.14), AppPalette.lilac.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                    Circle()
                        .fill(AppPalette.lilac.opacity(0.28))
                        .frame(width: 120, height: 120)
                        .blur(radius: 36)
                        .offset(x: 40, y: -50)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.22), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .accessibilityLabel("Abendroutine \(done) von \(total), Bett um \(PremiumFormat.time(bedtime))")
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
                AuroraOrb(size: 28, showsHalo: false)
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
