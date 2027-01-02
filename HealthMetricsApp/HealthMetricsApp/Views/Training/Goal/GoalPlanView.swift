import SwiftUI

/// Teil 20 · Der Plan (`3_plan.png`, `Ziel-Plan.dc.html`): Kopf mit Flagge, Wochenumfang je Woche in
/// Phasenfarben (wachsen gestaffelt, Testläufe und Event darüber), die Einheiten dieser Woche mit
/// "Schlüssel"-Etikett, Meilensteine, der AyriAI-Satz und "Plan übernehmen" mit der Hinzufügen-Animation
/// (`4a–4d`, `Ziel-Plan-Uebernehmen.dc.html`): Button federt, schrumpft zum Kreis mit Spinner (hier wird
/// gespeichert), Haken mit Konfetti, danach `GoalAdoptStage`. Ein Tipp nach dem Haken springt zum Ende.
/// Ohne `onAdopt` ist die Seite das Ziel-Detail: Prognose-Verlauf, Status, Plan (mit "Ziel entfernen").
struct GoalPlanView: View {
    let goal: TrainingGoal
    let plan: GoalPlan
    let strengthDays: [Int]
    let onBack: () -> Void
    /// "Plan übernehmen": speichern und Wochenplan abgleichen.
    var onAdopt: (() -> Void)? = nil
    /// Hinzufügen-Animation fertig (oder übersprungen).
    var onAdoptFinished: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    /// Ziel-Detail: "xmark" als Vollbild-Blatt, "chevron.left" als Unterseite im Stapel.
    var closeSymbol = "xmark"
    /// Für "Späteres Datum" (Plan neu erstellen).
    var history: [WorkoutSessionEntry] = []

    private enum AdoptPhase: Int, Comparable {
        case idle, saving, saved, stage
        static func < (lhs: AdoptPhase, rhs: AdoptPhase) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    @State private var appeared = false
    @State private var confirmingDelete = false
    @State private var adoptPhase: AdoptPhase = .idle
    @State private var pressing = false
    @State private var adoptDone = false
    @State private var adjusting = false
    @State private var customValue: Double?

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
            if adoptPhase >= .stage {
                VStack(spacing: 0) {
                    topBar.padding(.horizontal, 16)
                    GoalAdoptStage(goal: goal, plan: plan, strengthDays: strengthDays, onFinished: finishAdopt)
                }
                .transition(.opacity)
            } else {
                planScroll
                    .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .offset(y: -24))))
            }
        }
        .safeAreaInset(edge: .bottom) {
            if onAdopt != nil { adoptButton }
        }
        // Nach dem Haken: Tipp irgendwo → Endzustand.
        .simultaneousGesture(TapGesture().onEnded {
            if adoptPhase >= .saved { finishAdopt() }
        })
        .onAppear { appeared = true }
        .confirmationDialog("Ziel „\(goal.title)“ entfernen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) { onDelete?() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Der Plan wird gelöscht. Bisherige Workouts bleiben erhalten.")
        }
    }

    private var planScroll: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    if onAdopt == nil && goal.kind == .strength {
                        // Kraft-Ziel (`7_kraft_ziel.png`): 1RM-Verlauf, Kacheln, nächste Einheit.
                        strengthCard.appear(1, appeared, reduceMotion)
                        strengthTiles.appear(2, appeared, reduceMotion)
                        nextStrengthCard.appear(2, appeared, reduceMotion)
                    } else {
                        hero.appear(1, appeared, reduceMotion)
                    }
                    if onAdopt == nil {
                        if goal.kind != .strength { progressCard.appear(2, appeared, reduceMotion) }
                        if goal.kind == .custom { customEntryCard.appear(2, appeared, reduceMotion) }
                        if GoalSchedule.needsAdjustment(goal) {
                            adjustCard.appear(2, appeared, reduceMotion)
                        }
                    }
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
    }

    // MARK: Kopf

    private var topBar: some View {
        ZStack {
            VStack(spacing: 3) {
                PremiumLabel(text: onAdopt != nil ? "Dein Plan" : (goal.kind == .strength ? "Kraft-Ziel" : "Mein Ziel"), size: 10)
                Text(goal.title)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 52)
            HStack {
                IconCircleButton(systemImage: onAdopt == nil ? closeSymbol : "chevron.left",
                                 accessibilityLabel: onAdopt == nil && closeSymbol == "xmark" ? "Schließen" : "Zurück", action: onBack)
                    .opacity(adoptPhase == .idle ? 1 : 0)
                    .disabled(adoptPhase != .idle)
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
                .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.55).delay(0.1), value: appeared)
            Text("\(remainingWeeks) Woche\(remainingWeeks == 1 ? "" : "n") bis zum \(goal.eventName)")
                .font(AppPalette.font(24, .bold))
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

    // MARK: Fortschritt (Ziel-Detail)

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PremiumLabel(text: GoalText.forecastLabel(goal.kind))
                Spacer()
                GoalStatusPill(goal: goal)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(goal.prediction.map(goal.formatted) ?? "–")
                    .font(AppPalette.font(40, .light))
                    .monospacedDigit()
                    .foregroundStyle(Self.peach)
                Spacer()
                if let target = goal.targetValue {
                    Text("Ziel \(goal.formatted(target))")
                        .font(AppPalette.font(13.5, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.fillSuccess)
                }
            }
            GoalProgressSection(goal: goal, chartHeight: 110)
        }
        .playfulCard(padding: 18)
    }

    // MARK: Kraft-Ziel

    private var strengthCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Geschätztes 1RM")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                if let prediction = goal.prediction {
                    Text("jetzt ")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                    + Text(goal.formatted(prediction))
                        .font(AppPalette.font(15, .heavy))
                        .foregroundStyle(AppPalette.fillSuccess)
                }
            }
            GoalProgressChart(goal: goal)
                .frame(height: 190)
            HStack(spacing: 14) {
                legendItem(Capsule().fill(AppPalette.fillSuccess).frame(width: 14, height: 3), "du")
                legendItem(Capsule().fill(Color.white.opacity(0.4)).frame(width: 14, height: 2), "Plan")
                legendItem(RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.14)).frame(width: 10, height: 10), "Entlastungswoche")
            }
            .font(AppPalette.font(12))
            .foregroundStyle(AppPalette.textSecondary)
        }
        .playfulCard(padding: 18)
    }

    private func legendItem<Mark: View>(_ mark: Mark, _ title: String) -> some View {
        HStack(spacing: 6) {
            mark
            Text(title)
        }
    }

    private var strengthTiles: some View {
        let current = goal.planWeek(for: Date()) ?? 1
        let planned = plan.weeks.first { $0.n == current }?.volume
        let status = GoalText.paused ? nil : goal.status()
        let toPlan: Double? = goal.prediction.flatMap { prediction in planned.map { prediction - $0 } }
        let nextDeload = plan.weeks.first { $0.n >= current && $0.lighter && $0.n != plan.weeks.count }?.n
        let remaining = max(0, (goal.targetValue ?? 0) - (goal.prediction ?? 0))
        let weeksLeft = max(1, plan.weeks.count - current)
        return HStack(spacing: 8) {
            strengthTile("Status", status?.title.lowercased() ?? "–", status?.color ?? AppPalette.textSecondary,
                         toPlan.map { ($0 >= 0 ? "+" : "−") + GoalFormat.kg((abs($0) * 2).rounded() / 2) + " zum Plan" } ?? "noch kein Satz")
            strengthTile("Woche", "\(current) / \(plan.weeks.count)", AppPalette.textPrimary,
                         nextDeload.map { $0 == current ? "Entlastung jetzt" : "Entlastung in W\($0)" } ?? "Testtag in W\(plan.weeks.count)")
            strengthTile("Noch", GoalFormat.kg((remaining * 2).rounded() / 2), AppPalette.age,
                         "≈ \(GoalFormat.number((remaining / Double(weeksLeft) * 10).rounded() / 10)) kg/Woche")
        }
    }

    private func strengthTile(_ label: String, _ value: String, _ color: Color, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
            Text(value)
                .font(AppPalette.font(20, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(AppPalette.font(11.5))
                .foregroundStyle(AppPalette.textMuted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .subTile(padding: 12)
    }

    /// "Nächste Bankdrück-Einheit · Mo": Topsatz (+1,25 kg, wenn letzte Woche alle Wdh. saßen) und Back-off.
    @ViewBuilder
    private var nextStrengthCard: some View {
        if let session = GoalSchedule.upcoming(for: goal), let link = session.goal {
            let exercises = GoalProgress.strengthExercises(for: session, goal: goal, history: history)
            let sets = exercises.first?.sets ?? []
            let lastTop = GoalProgress.lastTopSet(exercise: goal.exercise ?? "", history: history)
            VStack(alignment: .leading, spacing: 6) {
                Text("Nächste \(goal.exercise ?? "Kraft")-Einheit · \(GoalText.dayLabel(session.date))")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                    HStack(spacing: 14) {
                        Text("\(index + 1)")
                            .font(AppPalette.font(13, .bold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 18, alignment: .leading)
                        Text("\(set.kgText) kg × \(set.repsText)")
                            .font(AppPalette.font(16, .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Text(setRole(index: index, link: link, lastTop: lastTop))
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(index == 0 && link.kind != "test" ? AppPalette.fillSuccess : AppPalette.textSecondary)
                    }
                    .frame(minHeight: 40)
                }
                Text("Wird in Kraft-Live als „Jetzt“-Vorschlag vorausgefüllt.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 4)
            }
            .playfulCard(padding: 18)
        }
    }

    private func setRole(index: Int, link: WeekPlan.GoalLink, lastTop: (kg: Double, reps: Int)?) -> String {
        if link.kind == "test" {
            return ["50 %", "70 %", "85 %", "95 %", "Versuch"][min(index, 4)]
        }
        guard index == 0 else { return "Back-off" }
        if let lastTop { return lastTop.reps >= 3 ? "Topsatz · +1,25 kg" : "Topsatz · halten" }
        return "Topsatz"
    }

    // MARK: Eigenes Ziel

    /// Stand eintragen (z. B. Klimmzüge am Stück) – erreicht bzw. am Ziel-Datum wird es zum Ergebnis.
    private var customEntryCard: some View {
        let value = customValue ?? goal.prediction ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            Text("Stand eintragen")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack(spacing: 12) {
                stepButton("minus") { customValue = max(0, value - 1) }
                Text(GoalFormat.number(value))
                    .font(AppPalette.font(34, .light))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                stepButton("plus") { customValue = value + 1 }
            }
            Button {
                GoalLifecycle.recordCustom(goal, value: value)
                Feedback.play(.success)
                onBack()
            } label: {
                Text("Eintragen")
                    .font(AppPalette.font(15.5, .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Self.peach, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .playfulCard(padding: 18)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.tick)
            withAnimation(.premium(0.25)) { action() }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 48, height: 48)
                .background(Color.white.opacity(0.06), in: Circle())
        }
        .buttonStyle(PlayfulPressStyle())
    }

    /// Zwei Wochen "Hinter Plan": späteres Datum, leichteres Ziel oder (bei guter Erholung) mehr Umfang.
    private var adjustCard: some View {
        let lilac = AppPalette.lilac
        let ideal = goal.ideal(at: Date())
        let recoveryGood = (ActiveWorkoutController.shared.recoveryScore ?? 0) >= 60
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "sparkle")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(lilac)
                PremiumLabel(text: "AyriAI schlägt vor", color: lilac)
                Spacer()
                if adjusting { ProgressView().tint(lilac).controlSize(.small) }
            }
            Text(adjustText(ideal: ideal))
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            adjustButton("Späteres Datum · \(GoalFormat.dayShort(Calendar.current.date(byAdding: .day, value: 14, to: goal.date) ?? goal.date))") {
                adjusting = true
                Task { @MainActor in
                    await GoalSchedule.extend(goal, history: history)
                    adjusting = false
                    Feedback.play(.success)
                    onBack()
                }
            }
            adjustButton(easierLabel) {
                GoalSchedule.easeTarget(goal)
                Feedback.play(.success)
                onBack()
            }
            if recoveryGood, goal.kind == .run {
                adjustButton("Eine Woche mehr Umfang") {
                    GoalSchedule.addVolume(goal)
                    Feedback.play(.success)
                    onBack()
                }
            }
        }
        .padding(16)
        .background(lilac.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(lilac.opacity(0.2), lineWidth: 1))
        .disabled(adjusting)
    }

    private func adjustText(ideal: Double?) -> String {
        var text = "Seit zwei Wochen hinter Plan"
        if let ideal, let prediction = goal.prediction {
            text += " – Prognose \(goal.formatted(prediction)) statt \(goal.formatted(ideal)) laut Ideallinie"
        }
        return text + ". Was passt dir besser?"
    }

    private var easierLabel: String {
        guard let prediction = goal.prediction else { return "Leichteres Ziel" }
        switch goal.kind {
        case .run:
            let target = goal.targetSeconds ?? prediction
            return "Leichtere Zielzeit · \(GoalFormat.time(((target + (prediction - target) / 2) / 30).rounded(.up) * 30))"
        case .strength, .custom:
            return "Leichteres Ziel"
        }
    }

    private func adjustButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.press)
            action()
        } label: {
            Text(title)
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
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
            let statuses = onAdopt == nil ? GoalSchedule.statuses(for: goal, week: week.n) : [:]
            let _ = weekPlans.revision
            ForEach(week.sessions) { session in
                sessionRow(session, status: statuses[session.id])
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

    private func sessionRow(_ session: GoalPlanSession, status: WeekPlan.Session.Status? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: session.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(session.color)
                .frame(width: 36, height: 36)
                .background(session.color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(session.color.opacity(0.2), lineWidth: 1))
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
            PlanTermInfoButton(text: "\(session.title) · \(session.detail)", size: 14)
            Spacer(minLength: 6)
            if status == .done {
                Label("erledigt", systemImage: "checkmark")
                    .font(AppPalette.font(11, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(AppPalette.fillSuccess.opacity(0.1), in: Capsule())
            } else if status == .missed {
                Text("verpasst")
                    .font(AppPalette.font(11, .bold))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(Color.white.opacity(0.06), in: Capsule())
            } else if session.key {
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
        .background(lilac.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(lilac.opacity(0.18), lineWidth: 1))
    }

    // MARK: Aktionen

    private var adoptButton: some View {
        let morphed = adoptPhase >= .saving
        return ZStack {
            Button(action: startAdopt) {
                ZStack {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy))
                        Text("Plan übernehmen").font(AppPalette.font(16.5, .heavy))
                    }
                    .lineLimit(1)
                    .opacity(morphed ? 0 : 1)
                    if adoptPhase == .saving {
                        ProgressView()
                            .tint(AppPalette.bgApp)
                            .transition(.opacity)
                    }
                    if adoptPhase >= .saved {
                        Image(systemName: "checkmark")
                            .font(.system(size: 22, weight: .heavy))
                            .transition(.scale(scale: 0.3).combined(with: .opacity))
                    }
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: morphed ? 56 : .infinity)
                .frame(height: 56)
                .background(Self.peach, in: RoundedRectangle(cornerRadius: morphed ? 28 : 18, style: .continuous))
                .scaleEffect(pressing ? 0.96 : 1)
            }
            .buttonStyle(.plain)
            .disabled(adoptPhase != .idle)
            .accessibilityLabel(adoptPhase >= .saved ? "Plan übernommen" : "Plan übernehmen")
            if adoptPhase >= .saved && !reduceMotion {
                GoalConfetti(colors: GoalPhase.allCases.map(\.color))
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [AppPalette.bgApp.opacity(0), AppPalette.bgApp.opacity(0.92), AppPalette.bgApp],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .opacity(adoptPhase >= .stage ? 0 : 1)
        )
    }

    /// 0,00 s federn · 0,70 s Kreis mit Spinner, speichern (mind. 300 ms) · ~1,32 s Haken + Konfetti ·
    /// 1,35 s Wochenstreifen und Flüge (`GoalAdoptStage`).
    private func startAdopt() {
        guard adoptPhase == .idle else { return }
        Feedback.play(.tick)
        let motion = !reduceMotion
        if motion { withAnimation(.spring(response: 0.22, dampingFraction: 0.6)) { pressing = true } }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            if motion { withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { pressing = false } }
            try? await Task.sleep(nanoseconds: 450_000_000)
            withAnimation(motion ? .timingCurve(0.65, 0, 0.35, 1, duration: 0.45) : .easeInOut(duration: 0.2)) {
                adoptPhase = .saving
            }
            let saveStart = Date()
            onAdopt?()
            let remaining = max(0.3, 0.62 - Date().timeIntervalSince(saveStart))
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            withAnimation(motion ? .spring(response: 0.4, dampingFraction: 0.55) : .easeInOut(duration: 0.2)) {
                adoptPhase = .saved
            }
            Feedback.play(.success)
            try? await Task.sleep(nanoseconds: 40_000_000)
            withAnimation(motion ? .premium(0.55) : .easeInOut(duration: 0.25)) { adoptPhase = .stage }
        }
    }

    private func finishAdopt() {
        guard !adoptDone else { return }
        adoptDone = true
        onAdoptFinished?()
    }

    private var deleteButton: some View {
        Button { confirmingDelete = true } label: {
            Text("Ziel entfernen")
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.accentRed)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(AppPalette.accentRed.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.accentRed.opacity(0.18), lineWidth: 1))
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
