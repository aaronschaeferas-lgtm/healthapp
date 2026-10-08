import SwiftUI

/// Teil 20 · Der Plan (`3_plan.png`, `Ziel-Plan.dc.html`): Kopf mit Flagge, Wochenumfang je Woche in
/// Phasenfarben (wachsen gestaffelt, Testläufe und Event darüber), die Einheiten dieser Woche mit
/// "Schlüssel"-Etikett, Meilensteine, der AyriAI-Satz und "Plan übernehmen". Ohne `onAdopt` zeigt die Seite
/// den gespeicherten Plan eines aktiven Ziels (mit "Ziel entfernen").
struct GoalPlanView: View {
    let goal: TrainingGoal
    let plan: GoalPlan
    let strengthDays: [Int]
    let onBack: () -> Void
    var onAdopt: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var confirmingDelete = false

    private static let peach = AppPalette.accentCoral

    /// Plan-Woche von heute (vor dem Start: Woche 1).
    private var currentWeek: Int {
        min(max(1, goal.planWeek(for: Date()) ?? 1), max(1, plan.weeks.count))
    }

    private var hasStarted: Bool { goal.planWeek(for: Date()) != nil }

    private var remainingWeeks: Int { max(1, plan.weeks.count - currentWeek + 1) }

    var body: some View {
        ZStack {
            ScreenGlow(colors: (Self.peach.opacity(0.16), AppPalette.fillSuccess.opacity(0.06)))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    hero.appear(1, appeared, reduceMotion)
                    volumeCard.appear(2, appeared, reduceMotion)
                    if let week = plan.weeks.first(where: { $0.n == currentWeek }) {
                        weekCard(week).appear(3, appeared, reduceMotion)
                    }
                    milestonesCard.appear(4, appeared, reduceMotion)
                    noteBox.appear(5, appeared, reduceMotion)
                    if onDelete != nil {
                        deleteButton.appear(6, appeared, reduceMotion)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                if onAdopt != nil { adoptButton }
            }
        }
        .onAppear { appeared = true }
        .confirmationDialog("Ziel „\(goal.title)“ entfernen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) { onDelete?() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Der Plan wird gelöscht. Bisherige Workouts bleiben erhalten.")
        }
    }

    // MARK: Kopf

    private var topBar: some View {
        ZStack {
            VStack(spacing: 3) {
                PremiumLabel(text: onAdopt == nil ? "Mein Ziel" : "Dein Plan", size: 10)
                Text(goal.title)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 52)
            HStack {
                IconCircleButton(systemImage: onAdopt == nil ? "xmark" : "chevron.left",
                                 accessibilityLabel: onAdopt == nil ? "Schließen" : "Zurück", action: onBack)
                Spacer()
            }
        }
        .frame(minHeight: 44)
        .padding(.top, 8)
    }

    private var hero: some View {
        VStack(spacing: 6) {
            Image(systemName: "flag")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Self.peach)
                .frame(width: 64, height: 64)
                .background(Self.peach.opacity(0.16), in: Circle())
                .shadow(color: Self.peach.opacity(0.35), radius: 20)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.55).delay(0.1), value: appeared)
            Text("\(remainingWeeks) Woche\(remainingWeeks == 1 ? "" : "n") bis zum \(goal.eventName)")
                .font(AppPalette.font(26, .bold))
                .tracking(-0.65)
                .foregroundStyle(AppPalette.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Text(heroSubtitle)
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    private var heroSubtitle: String {
        let day = GoalFormat.day(goal.date)
        switch goal.kind {
        case .run:
            let runs = goal.runDays.isEmpty ? 3 : goal.runDays.count
            return "\(day) · \(runs) Läufe pro Woche" + (strengthDays.isEmpty ? "" : " · Kraft läuft weiter")
        case .strength:
            return "\(day) · ein Topsatz pro Woche · Testtag am Ende"
        case .custom:
            let sessions = plan.weeks.first?.sessions.count ?? 3
            return "\(day) · \(sessions) Einheit\(sessions == 1 ? "" : "en") pro Woche"
        }
    }

    // MARK: Wochenumfang

    private var volumeTitle: String {
        switch goal.kind {
        case .run: return "Kilometer pro Woche"
        case .strength: return "Geschätztes 1RM pro Woche"
        case .custom: return "Zielwert pro Woche"
        }
    }

    private var volumeCard: some View {
        let weeks = plan.weeks
        let volumes = weeks.map(\.volume)
        let maximum = max(volumes.max() ?? 1, 0.001)
        let minimum = volumes.min() ?? 0
        let base = goal.kind == .run || minimum <= 0 ? 0 : minimum * 0.85
        let compact = weeks.count > 12
        let labelStep = compact ? Int((Double(weeks.count) / 8).rounded(.up)) : 1
        let tests = plan.testWeeks
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(volumeTitle)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer(minLength: 8)
                if goal.kind == .run, let peak = plan.peakWeek {
                    Text("Peak W\(peak.n)")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            VStack(spacing: 6) {
                HStack(alignment: .bottom, spacing: compact ? 3 : 6) {
                    ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                        bar(week, index: index, height: barHeight(week.volume, base: base, maximum: maximum),
                            showsValue: !compact, isTest: tests.contains(week.n), isLast: index == weeks.count - 1)
                    }
                }
                .frame(height: 164, alignment: .bottom)
                HStack(spacing: compact ? 3 : 6) {
                    ForEach(weeks) { week in
                        Text(week.n == 1 || week.n % labelStep == 0 || week.n == weeks.count ? "W\(week.n)" : "")
                            .font(AppPalette.font(10.5, .bold))
                            .foregroundStyle(week.n == currentWeek ? AppPalette.textPrimary : AppPalette.textMuted)
                            .lineLimit(1)
                            .fixedSize()
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            legend(tests: !tests.isEmpty)
        }
        .playfulCard(padding: 18)
    }

    private func barHeight(_ volume: Double, base: Double, maximum: Double) -> CGFloat {
        guard maximum > base else { return 60 }
        let share = (volume - base) / (maximum - base)
        return CGFloat(max(0.08, min(1, share))) * 110
    }

    private func bar(_ week: GoalPlanWeek, index: Int, height: CGFloat, showsValue: Bool, isTest: Bool, isLast: Bool) -> some View {
        let isCurrent = week.n == currentWeek
        return VStack(spacing: 4) {
            Group {
                if isLast {
                    Image(systemName: "flag").foregroundStyle(Self.peach)
                } else if isTest {
                    Image(systemName: "scope").foregroundStyle(AppPalette.age)
                } else {
                    Color.clear
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .frame(height: 16)
            Spacer(minLength: 0)
            if showsValue {
                Text(GoalFormat.number(week.volume))
                    .font(AppPalette.font(10.5, .bold))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? AppPalette.textPrimary : AppPalette.textMuted)
                    .lineLimit(1)
                    .fixedSize()
            }
            RoundedRectangle(cornerRadius: showsValue ? 7 : 4, style: .continuous)
                .fill(week.phase.color.opacity(isCurrent ? 1 : 0.72))
                .frame(height: height)
                .scaleEffect(x: 1, y: appeared || reduceMotion ? 1 : 0.02, anchor: .bottom)
                .animation(reduceMotion ? nil : .premium(0.9).delay(0.2 + Double(index) * 0.05), value: appeared)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Woche \(week.n), \(week.phase.title), \(GoalFormat.number(week.volume))\(goal.kind == .run ? " Kilometer" : "")")
    }

    private func legend(tests: Bool) -> some View {
        var phases: [GoalPhase] = []
        for week in plan.weeks where !phases.contains(week.phase) { phases.append(week.phase) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                ForEach(phases, id: \.self) { phase in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(phase.color)
                            .frame(width: 8, height: 8)
                        Text(phase.title)
                    }
                }
            }
            if tests {
                HStack(spacing: 6) {
                    Image(systemName: "scope")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppPalette.age)
                    Text("Testlauf")
                }
            }
        }
        .font(AppPalette.font(11.5))
        .foregroundStyle(AppPalette.textSecondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    // MARK: Diese Woche

    private func weekCard(_ week: GoalPlanWeek) -> some View {
        let heading = hasStarted
            ? "Diese Woche · \(week.phase.title)"
            : "Ab \(GoalFormat.dayShort(goal.weekStart(week.n))) · \(week.phase.title)"
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(heading)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Text(weekVolumeText(week))
                    .font(AppPalette.font(12))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textMuted)
            }
            ForEach(week.sessions) { session in
                sessionRow(session)
            }
        }
        .playfulCard(padding: 18)
    }

    private func weekVolumeText(_ week: GoalPlanWeek) -> String {
        let lighter = week.lighter && week.n != plan.weeks.count ? " · leichter" : ""
        switch goal.kind {
        case .run: return "\(GoalFormat.number(week.volume)) km\(lighter)"
        case .strength: return "1RM ca. \(GoalFormat.kg(week.volume))\(lighter)"
        case .custom: return "Ziel \(GoalFormat.number(week.volume))\(lighter)"
        }
    }

    private func sessionRow(_ session: GoalPlanSession) -> some View {
        HStack(spacing: 12) {
            Image(systemName: session.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(session.color)
                .frame(width: 36, height: 36)
                .background(session.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(session.color.opacity(0.2), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(session.dayName) · \(session.title)")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(2)
                if !session.detail.isEmpty {
                    Text(session.detail)
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 6)
            if session.key {
                let race = session.kind == "race"
                let color = race ? AppPalette.gold : AppPalette.fillSuccess
                Text(race ? "Ziel" : "Schlüssel")
                    .font(AppPalette.font(11, .bold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(color.opacity(0.1), in: Capsule())
            }
        }
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }

    // MARK: Meilensteine

    private var milestonesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Meilensteine")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            ForEach(plan.milestones) { milestone in
                milestoneRow(milestone)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard(padding: 18)
    }

    private func milestoneRow(_ milestone: GoalMilestone) -> some View {
        let isEvent = milestone.kind == "event"
        let color = isEvent ? Self.peach : AppPalette.age
        let title = isEvent ? "\(GoalFormat.dayShort(goal.date)) · \(milestone.title)" : "Woche \(milestone.week) · \(milestone.title)"
        return HStack(spacing: 12) {
            Image(systemName: isEvent ? "flag" : "scope")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 22)
            Text(title)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(2)
            Spacer(minLength: 8)
            Text(milestone.target)
                .font(AppPalette.font(12.5, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    // MARK: AyriAI-Satz

    private var noteBox: some View {
        let lilac = AppPalette.lilac
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "sparkle")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(lilac)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(plan.note)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                if plan.fromRules {
                    Text("Nach festen Regeln erstellt – AyriAI war gerade nicht erreichbar.")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(lilac.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(lilac.opacity(0.18), lineWidth: 1))
    }

    // MARK: Aktionen

    private var adoptButton: some View {
        Button {
            Feedback.play(.press)
            onAdopt?()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy))
                Text("Plan übernehmen").font(AppPalette.font(16.5, .heavy))
            }
            .foregroundStyle(AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Self.peach, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.96))
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [AppPalette.bgApp.opacity(0), AppPalette.bgApp.opacity(0.92), AppPalette.bgApp],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    private var deleteButton: some View {
        Button { confirmingDelete = true } label: {
            Text("Ziel entfernen")
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.accentRed)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(AppPalette.accentRed.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(AppPalette.accentRed.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .padding(.top, 4)
    }
}

private extension View {
    /// Gestaffeltes Einblenden (`.fade .d1…d6` aus der Vorlage).
    func appear(_ index: Int, _ appeared: Bool, _ reduceMotion: Bool) -> some View {
        opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 14)
            .animation(reduceMotion ? nil : .premium(0.8).delay(Double(index) * 0.08), value: appeared)
    }
}
