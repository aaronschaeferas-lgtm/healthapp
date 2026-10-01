import SwiftUI

// Zusätzliche Karten der Startseite aus dem Premium-Update: Abend-Karte (Briefing 5.2), Check-in-Banner
// (Abschnitt 4, Punkt 2) und der Hinweis auf den Wochenrückblick (5.3).

/// Abend-Karte (20:00–03:59 ganz oben): Bettzeit groß, Countdown, Zeitleiste jetzt → Runterfahren → Bett
/// → Wecker, drei Kacheln, Empfehlungssatz und der Umschalter für die Erinnerung.
struct EveningCard: View {
    let plan: SleepPlan
    let todayStrain: Double?
    let stressAverage: Double?
    let reminderOn: Bool
    let onDetails: () -> Void
    let onToggleReminder: (Bool) -> Void
    /// Fortschritt der Abendroutine aus dem Planer (Zeile "Abendroutine · 3/6").
    var routineDone: Int = 0
    var routineTotal: Int = 0
    var onRoutine: (() -> Void)? = nil

    var body: some View {
        TimelineView(.everyMinute) { context in
            content(now: context.date)
        }
    }

    private func content(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "moon")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                    PremiumLabel(text: "Heute Abend", color: AppPalette.accentBlue, size: 11)
                }
                Spacer()
                Button("Details", action: onDetails)
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.accentBlue)
                    .frame(minHeight: 44)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Ins Bett um")
                    .font(AppPalette.font(14))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(PremiumFormat.time(plan.bedtime))
                    .font(AppPalette.font(64, .ultraLight))
                    .tracking(-3.2)
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                Text(countdown(now: now))
                    .font(AppPalette.font(14, .semibold))
                    .foregroundStyle(AppPalette.accentBlue)
            }

            SleepTimeline(now: now, plan: plan)

            HStack(spacing: 8) {
                smallTile("Bedarf", value: PremiumFormat.duration(plan.need) + " h", color: AppPalette.textPrimary)
                smallTile("Belastung", value: todayStrain.map { PremiumFormat.fix($0) } ?? "–", color: AppPalette.accentCoral)
                smallTile("Stress Ø", value: stressAverage.map { PremiumFormat.fix($0) } ?? "–", color: AppPalette.lilac)
            }

            Text(plan.recommendation)
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("Erinnerung um \(PremiumFormat.time(plan.windDown))")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Toggle("", isOn: Binding(get: { reminderOn }, set: { onToggleReminder($0) }))
                    .labelsHidden()
                    .tint(AppPalette.accentBlue)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))

            if let onRoutine, routineTotal > 0 {
                Button(action: onRoutine) {
                    HStack(spacing: 10) {
                        Image(systemName: "checklist")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppPalette.accentBlue)
                        Text("Abendroutine")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("· \(routineDone)/\(routineTotal)")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.accentBlue)
                            .monospacedDigit()
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 52)
                    .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle(scale: 0.98))
            }
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: AppPalette.accentBlue.opacity(0.13), location: 0),
                            .init(color: AppPalette.lilac.opacity(0.05), location: 0.6),
                            .init(color: Color.white.opacity(0.02), location: 1),
                        ],
                        startPoint: .topLeading, endPoint: .bottom
                    )
                )
                .shadow(color: .black.opacity(0.5), radius: 20, y: 16)
        }
        .overlay(
            RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                .strokeBorder(AppPalette.accentBlue.opacity(0.18), lineWidth: 1)
        )
    }

    private func countdown(now: Date) -> String {
        let remaining = plan.bedtime.timeIntervalSince(now)
        if remaining > 60 { return "in \(PremiumFormat.longDuration(remaining))" }
        if remaining > -60 { return "jetzt Zeit fürs Bett" }
        return "seit \(PremiumFormat.longDuration(-remaining)) Zeit fürs Bett"
    }

    private func smallTile(_ label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subTile(padding: 12)
    }
}

/// Zeitleiste der Abend-Karte: jetzt (weiß) → Runterfahren (lila) → Bett (blau) → Wecker (gold).
private struct SleepTimeline: View {
    let now: Date
    let plan: SleepPlan

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let start = min(now, plan.bedtime)
            let span = max(plan.wake.timeIntervalSince(start), 60)
            let position: (Date) -> CGFloat = { date in
                let fraction = CGFloat(Statistics.clamp(date.timeIntervalSince(start) / span, 0, 1))
                return 6 + (width - 12) * fraction
            }
            let nowX = position(now)
            let windX = position(plan.windDown)
            let bedX = position(plan.bedtime)
            let wakeX = position(plan.wake)

            ZStack(alignment: .topLeading) {
                track(width: width, nowX: nowX, bedX: bedX, wakeX: wakeX)
                Group {
                    if plan.windDown > now {
                        dot(AppPalette.lilac).offset(x: windX - 6)
                    }
                    dot(AppPalette.textPrimary).offset(x: nowX - 6)
                    dot(AppPalette.accentBlue).offset(x: bedX - 6)
                    dot(AppPalette.gold).offset(x: wakeX - 6)
                }
                Group {
                    label(PremiumFormat.time(now), caption: "jetzt", color: AppPalette.textPrimary)
                        .offset(x: max(0, nowX - 6), y: 20)
                    if bedX - nowX > 70 {
                        label(PremiumFormat.time(plan.bedtime), caption: "Bett", color: AppPalette.accentBlue)
                            .offset(x: bedX - 6, y: 20)
                    }
                    label(PremiumFormat.time(plan.wake), caption: "Wecker", color: AppPalette.gold, alignment: .trailing)
                        .frame(width: width, alignment: .trailing)
                        .offset(y: 20)
                }
            }
        }
        .frame(height: 58)
    }

    private func track(width: CGFloat, nowX: CGFloat, bedX: CGFloat, wakeX: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Capsule().fill(Color.white.opacity(0.08))
                .frame(width: width, height: 6)
            Capsule()
                .fill(LinearGradient(colors: [Color.white.opacity(0.35), AppPalette.lilac.opacity(0.6)], startPoint: .leading, endPoint: .trailing))
                .frame(width: max(0, bedX - nowX), height: 6)
                .offset(x: nowX)
            Capsule()
                .fill(AppPalette.accentBlue.opacity(0.45))
                .frame(width: max(0, wakeX - bedX), height: 6)
                .offset(x: bedX)
        }
        .offset(y: 3)
    }

    private func dot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 12, height: 12)
            .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 2))
    }

    private func label(_ time: String, caption: String, color: Color, alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(time)
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
            Text(caption)
                .font(AppPalette.font(12))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .fixedSize()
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
