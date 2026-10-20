import SwiftUI

/// Teil 16 · Intervallfasten in der Tagesansicht: ohne Einrichtung eine Hinweis-Zeile, danach eine Karte mit
/// Fasten-Timer (Ring), Start/Stopp und dem Essensfenster.
struct FastingCard: View {
    @ObservedObject var fasting: FastingStore
    let onSetup: () -> Void

    private var settings: FastingSettings { fasting.settings }

    var body: some View {
        if settings.enabled {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                activeCard(now: context.date)
            }
        } else {
            setupRow
        }
    }

    private var setupRow: some View {
        VelaCard(accessibilityHint: "Intervallfasten einrichten", action: onSetup) {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .timer, size: 20)
                    .foregroundStyle(VelaColor.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Intervallfasten")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("optional · z. B. 16:8 mit Timer und Erinnerung")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s2)
                Text("Einrichten")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    /// Titel „Fasten 16:8“ mit Status rechts, Zeitleiste des Tages (Essensfenster hell, jetzt als Strich),
    /// Satz darunter und „Fasten starten/beenden“ · „Anpassen“.
    private func activeCard(now: Date) -> some View {
        let goal = Double(settings.fastHours) * 3600
        let fastingSince = settings.fastStart
        let elapsed = fastingSince.map { now.timeIntervalSince($0) } ?? 0
        let inWindow = settings.isInWindow(now)
        let reached = fastingSince != nil && elapsed >= goal
        let status: String
        if fastingSince != nil {
            status = reached ? "✓ Ziel erreicht" : "Fasten · " + Self.duration(elapsed)
        } else if inWindow {
            status = "Fenster bis " + PremiumFormat.time(settings.windowEnd(after: now))
        } else {
            status = "Fenster ab " + WeekPlan.timeText(settings.windowStartMinutes)
        }
        return VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Fasten " + settings.planTitle)
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer(minLength: VelaSpace.s2)
                    Text(status)
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(reached ? VelaColor.stateHighText : VelaColor.textSecondary)
                }
                FastingDayLine(startMinutes: settings.windowStartMinutes, eatHours: settings.eatHours, now: now)
                Text(subtitle(now: now, elapsed: elapsed, goal: goal, inWindow: inWindow))
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: VelaSpace.s3) {
                    Button(fastingSince != nil ? "Fasten beenden" : "Fasten starten") {
                        if fastingSince != nil { fasting.stop() } else { fasting.start() }
                        Feedback.play(fastingSince != nil && reached ? .success : .press)
                    }
                    .buttonStyle(VelaButtonStyle(.secondary, size: .small))
                    Button("Anpassen", action: onSetup)
                        .buttonStyle(VelaButtonStyle(.tertiary, size: .small))
                }
            }
        }
    }

    private func subtitle(now: Date, elapsed: TimeInterval, goal: TimeInterval, inWindow: Bool) -> String {
        if let start = settings.fastStart {
            if elapsed >= goal { return "Ziel von \(settings.fastHours) h erreicht – du kannst essen." }
            let end = start.addingTimeInterval(goal)
            return "noch \(Self.duration(goal - elapsed)) h · Ziel um \(PremiumFormat.time(end))"
        }
        let end = settings.windowEnd(after: now)
        if inWindow { return "bis \(PremiumFormat.time(end)) · danach \(settings.fastHours) h fasten" }
        let startText = WeekPlan.timeText(settings.windowStartMinutes)
        return "Dein Fenster: \(startText)–\(WeekPlan.timeText(settings.windowEndMinutes))"
    }

    private func windowFraction(_ now: Date) -> Double {
        guard settings.isInWindow(now) else { return 0 }
        let end = settings.windowEnd(after: now)
        let length = Double(settings.eatHours) * 3600
        return 1 - end.timeIntervalSince(now) / length
    }

    /// "12:34" (Stunden:Minuten).
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds / 60))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Zeitleiste 0–24 Uhr: Essensfenster in Chalk (über Mitternacht in zwei Teilen), Rest leer, jetzt als Tide-Strich.
private struct FastingDayLine: View {
    let startMinutes: Int
    let eatHours: Int
    let now: Date

    var body: some View {
        let start = Double(startMinutes) / 1440
        let length = Double(eatHours * 60) / 1440
        let components = Calendar.current.dateComponents([.hour, .minute], from: now)
        let current = Double((components.hour ?? 0) * 60 + (components.minute ?? 0)) / 1440
        VStack(spacing: VelaSpace.s1) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(VelaColor.bgPressed).frame(height: 6)
                    Capsule()
                        .fill(VelaColor.textPrimary)
                        .frame(width: width * CGFloat(min(length, 1 - start)), height: 6)
                        .offset(x: width * CGFloat(start))
                    if start + length > 1 {
                        Capsule()
                            .fill(VelaColor.textPrimary)
                            .frame(width: width * CGFloat(start + length - 1), height: 6)
                    }
                    Rectangle()
                        .fill(VelaColor.accentRecovery)
                        .frame(width: 2, height: 16)
                        .offset(x: width * CGFloat(current) - 1)
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            HStack {
                Text("0 Uhr")
                Spacer()
                Text("12")
                Spacer()
                Text("24")
            }
            .font(VelaFont.micro)
            .foregroundStyle(VelaColor.textTertiary)
        }
        .accessibilityHidden(true)
    }
}

/// Intervallfasten einrichten bzw. anpassen.
struct FastingSetupView: View {
    @ObservedObject var fasting: FastingStore
    let onClose: () -> Void

    @State private var fastHours = 16
    @State private var windowStart = Date()
    @State private var remind = true
    @State private var loaded = false

    private var eatHours: Int { 24 - fastHours }

    var body: some View {
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button("Abbrechen", action: onClose)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                        Spacer()
                        Text("Intervallfasten")
                            .font(AppPalette.headline(17, .bold))
                            .pulseHeadline(17)
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Button(fasting.settings.enabled ? "Sichern" : "Starten", action: save)
                            .font(AppPalette.font(16, .heavy))
                            .foregroundStyle(NutritionPalette.accent)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    PremiumLabel(text: "Plan")
                    HStack(spacing: 8) {
                        planChip(16, title: "16:8", subtitle: "Klassiker")
                        planChip(18, title: "18:6", subtitle: "fortgeschritten")
                        planChip(nil, title: "Eigener", subtitle: "\(fastHours):\(eatHours)")
                    }
                    if ![16, 18].contains(fastHours) {
                        Stepper("Fasten: \(fastHours) Stunden", value: $fastHours, in: 12...22)
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(14)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }

                    PremiumLabel(text: "Essensfenster").padding(.top, 4)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Beginnt um")
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("endet nach \(eatHours) h um \(PremiumFormat.time(windowStart.addingTimeInterval(Double(eatHours) * 3600)))")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        DatePicker("", selection: $windowStart, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .tint(NutritionPalette.accent)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

                    Toggle(isOn: $remind) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Erinnerung")
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("Zum Ende des Essensfensters")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                    .tint(NutritionPalette.accent)
                    .padding(14)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

                    Text("Intervallfasten ist kein Muss – es hilft manchen, das Essen zu strukturieren. Bei Diabetes, in der Schwangerschaft oder mit Essstörungen bitte vorher ärztlich abklären.")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    if fasting.settings.enabled {
                        Button {
                            fasting.settings.enabled = false
                            fasting.settings.fastStart = nil
                            onClose()
                        } label: {
                            Text("Intervallfasten ausschalten")
                                .font(AppPalette.font(15.5, .bold))
                                .foregroundStyle(AppPalette.accentRed)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let settings = fasting.settings
            fastHours = settings.fastHours
            remind = settings.remind
            windowStart = Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(settings.windowStartMinutes) * 60)
        }
    }

    private func planChip(_ hours: Int?, title: String, subtitle: String) -> some View {
        let selected = hours.map { $0 == fastHours } ?? ![16, 18].contains(fastHours)
        return Button {
            withAnimation(.premium(0.3)) { fastHours = hours ?? 14 }
            Feedback.play(.select)
        } label: {
            VStack(spacing: 2) {
                Text(title)
                    .font(AppPalette.font(17, .heavy))
                    .foregroundStyle(selected ? AppPalette.fillSuccess : AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(selected ? AppPalette.fillSuccess.opacity(0.1) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous)
                .strokeBorder(selected ? AppPalette.fillSuccess.opacity(0.5) : Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private func save() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: windowStart)
        var settings = fasting.settings
        settings.enabled = true
        settings.fastHours = fastHours
        settings.windowStartMinutes = (components.hour ?? 12) * 60 + (components.minute ?? 0)
        settings.remind = remind
        fasting.settings = settings
        Feedback.play(.success)
        onClose()
    }
}
