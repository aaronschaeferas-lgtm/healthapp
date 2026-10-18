import SwiftUI

/// Vela · Zielplan: Event mit Datum und Titel, Noch · Ziel · Prognose mit Maßstab Ziel ↔ jetzt, Plan als Balken je
/// Woche (vergangen, diese Woche, Peak, Tapering), die Einheiten dieser Woche (erledigt durchgestrichen, heute,
/// verpasst, Schlüssel), Meilensteine, der AyriAI-Satz und "Plan übernehmen" mit der Hinzufügen-Animation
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

    /// Plan-Woche von heute (vor dem Start: Woche 1).
    private var currentWeek: Int {
        min(max(1, goal.planWeek(for: Date()) ?? 1), max(1, plan.weeks.count))
    }

    private var hasStarted: Bool { goal.planWeek(for: Date()) != nil }

    private var remainingWeeks: Int { max(1, plan.weeks.count - currentWeek + 1) }

    var body: some View {
        ZStack {
            VelaColor.bgBase.ignoresSafeArea()
            if adoptPhase >= .stage {
                VStack(spacing: 0) {
                    topBar
                    GoalAdoptStage(goal: goal, plan: plan, strengthDays: strengthDays, onFinished: finishAdopt)
                }
                .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    topBar
                    planScroll
                }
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
            VStack(alignment: .leading, spacing: VelaSpace.s6) {
                titleBlock.appear(0, appeared, reduceMotion)
                if goal.kind == .strength && onAdopt == nil {
                    // Kraft-Ziel: 1RM-Verlauf, Kacheln, nächste Einheit.
                    strengthCard.appear(1, appeared, reduceMotion)
                    strengthTiles.appear(2, appeared, reduceMotion)
                    nextStrengthCard.appear(2, appeared, reduceMotion)
                } else {
                    statsRow.appear(1, appeared, reduceMotion)
                    if let scale = scaleValues {
                        GoalTargetScale(lower: scale.lower, upper: scale.upper, target: scale.target, current: scale.current,
                                        format: goal.formatted)
                            .appear(1, appeared, reduceMotion)
                    }
                }
                if onAdopt == nil {
                    if goal.kind != .strength { progressCard.appear(2, appeared, reduceMotion) }
                    if goal.kind == .custom { customEntryCard.appear(2, appeared, reduceMotion) }
                    if GoalSchedule.needsAdjustment(goal) {
                        adjustCard.appear(2, appeared, reduceMotion)
                    }
                }
                volumeSection.appear(2, appeared, reduceMotion)
                if let week = plan.weeks.first(where: { $0.n == currentWeek }) {
                    weekSection(week).appear(3, appeared, reduceMotion)
                }
                if !plan.milestones.isEmpty {
                    milestonesSection.appear(4, appeared, reduceMotion)
                }
                noteBox.appear(5, appeared, reduceMotion)
                if onDelete != nil {
                    deleteButton.appear(6, appeared, reduceMotion)
                }
            }
            .padding(.horizontal, VelaLayout.margin)
            .padding(.bottom, VelaSpace.s10)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Kopf

    private var topBar: some View {
        VelaCompactHeader(
            title: goal.title, showsTitle: false,
            backTitle: onAdopt == nil && closeSymbol == "xmark" ? "Schließen" : (onAdopt == nil ? "Training" : "Zurück"),
            onBack: adoptPhase == .idle ? onBack : nil,
            showsDivider: false
        )
        .opacity(adoptPhase == .idle ? 1 : 0)
    }

    /// „Ziel-Event · So., 22. November“, Titel, darunter die Eckdaten des Plans.
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text((onAdopt != nil ? "Dein Plan · " : "") + goal.eventName + " · " + Self.longDate(goal.date))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            Text(goal.title)
                .font(VelaFont.titleL)
                .tracking(VelaFont.tracking(forSize: 30))
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(heroSubtitle)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, VelaSpace.s1)
        }
    }

    private var heroSubtitle: String {
        let weeksText = "\(remainingWeeks) Woche\(remainingWeeks == 1 ? "" : "n")"
        switch goal.kind {
        case .run:
            let runs = goal.runDays.isEmpty ? 3 : goal.runDays.count
            return "\(weeksText) · \(runs) Läufe pro Woche" + (strengthDays.isEmpty ? "" : " · Kraft läuft weiter")
        case .strength:
            return "\(weeksText) · ein Topsatz pro Woche · Testtag am Ende"
        case .custom:
            let sessions = plan.weeks.first?.sessions.count ?? 3
            return "\(weeksText) · \(sessions) Einheit\(sessions == 1 ? "" : "en") pro Woche"
        }
    }

    /// Noch · Ziel · Prognose (Prognose in Tide).
    private var statsRow: some View {
        let days = Self.daysUntil(goal.date)
        return HStack(alignment: .top, spacing: VelaSpace.s3) {
            statColumn("Noch", value: days > 0 ? "\(days)" : (days == 0 ? "Heute" : "–"), unit: days > 0 ? (days == 1 ? "Tag" : "Tage") : nil,
                       color: VelaColor.textPrimary)
            statColumn("Ziel", value: goal.targetValue.map(goal.formatted) ?? "– –", unit: nil, color: VelaColor.textPrimary)
            statColumn(GoalText.forecastLabel(goal.kind), value: goal.prediction.map(goal.formatted) ?? "– –", unit: nil,
                       color: goal.prediction == nil ? VelaColor.textTertiary : VelaColor.accentRecovery)
        }
    }

    private func statColumn(_ label: String, value: String, unit: String?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s1) {
                Text(value)
                    .font(VelaFont.displayS)
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Maßstab Ziel ↔ jetzt (mit etwas Rand), nur wenn beide Werte da sind.
    private var scaleValues: (lower: Double, upper: Double, target: Double, current: Double)? {
        guard let target = goal.targetValue, let current = goal.prediction else { return nil }
        let low = min(target, current)
        let high = max(target, current)
        let pad = max((high - low) * 0.5, abs(target) * 0.03, 1)
        return (lower: low - pad, upper: high + pad, target: target, current: current)
    }

    // MARK: Fortschritt (Ziel-Detail)

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            HStack {
                Text("Verlauf der Prognose")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                statusLabel
            }
            VelaCard {
                GoalProgressSection(goal: goal, chartHeight: 110)
            }
        }
    }

    /// Status gegen die Ideallinie: Farbe + Zeichen + Wort.
    private var statusLabel: some View {
        let status = GoalText.paused ? nil : goal.status()
        let title = GoalText.paused ? "Pausiert" : (status?.title ?? (goal.kind == .run ? "Testlauf zuerst" : "Startwert folgt"))
        let color: Color
        let glyph: String
        switch status {
        case .ahead?:
            color = VelaColor.stateHighText
            glyph = "↑ "
        case .onTrack?:
            color = VelaColor.stateHighText
            glyph = "✓ "
        case .close?:
            color = VelaColor.stateMid
            glyph = "→ "
        case .behind?:
            color = VelaColor.stateLowText
            glyph = "↓ "
        case nil:
            color = VelaColor.textSecondary
            glyph = ""
        }
        return Text(glyph + title)
            .font(VelaFont.label)
            .foregroundStyle(color)
    }

    // MARK: Kraft-Ziel

    private var strengthCard: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Geschätztes 1RM")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                if let prediction = goal.prediction {
                    Text("jetzt")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(goal.formatted(prediction))
                        .font(VelaFont.titleS)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.accentRecovery)
                }
            }
            statusLabel
            VelaCard {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    GoalProgressChart(goal: goal)
                        .frame(height: 190)
                    HStack(spacing: VelaSpace.s4) {
                        legendItem(Capsule().fill(VelaColor.accentRecovery).frame(width: 14, height: 3), "du")
                        legendItem(Capsule().fill(VelaColor.textTertiary).frame(width: 14, height: 2), "Plan")
                        legendItem(RoundedRectangle(cornerRadius: 3).fill(VelaColor.bgPressed).frame(width: 10, height: 10), "Entlastungswoche")
                    }
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                }
            }
        }
    }

    private func legendItem<Mark: View>(_ mark: Mark, _ title: String) -> some View {
        HStack(spacing: VelaSpace.s1) {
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
        return HStack(spacing: VelaSpace.s2) {
            strengthTile("Status", status?.title ?? "–",
                         toPlan.map { ($0 >= 0 ? "+" : "−") + GoalFormat.kg((abs($0) * 2).rounded() / 2) + " zum Plan" } ?? "noch kein Satz")
            strengthTile("Woche", "\(current) / \(plan.weeks.count)",
                         nextDeload.map { $0 == current ? "Entlastung jetzt" : "Entlastung in W\($0)" } ?? "Testtag in W\(plan.weeks.count)")
            strengthTile("Noch", GoalFormat.kg((remaining * 2).rounded() / 2),
                         "≈ \(GoalFormat.number((remaining / Double(weeksLeft) * 10).rounded() / 10)) kg/Woche")
        }
    }

    private func strengthTile(_ label: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            Text(value)
                .font(VelaFont.titleM)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.textTertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .padding(14)
        .velaSurface()
        .accessibilityElement(children: .combine)
    }

    /// "Nächste Bankdrück-Einheit · Mo": Topsatz (+1,25 kg, wenn letzte Woche alle Wdh. saßen) und Back-off.
    @ViewBuilder
    private var nextStrengthCard: some View {
        if let session = GoalSchedule.upcoming(for: goal), let link = session.goal {
            let exercises = GoalProgress.strengthExercises(for: session, goal: goal, history: history)
            let sets = exercises.first?.sets ?? []
            let lastTop = GoalProgress.lastTopSet(exercise: goal.exercise ?? "", history: history)
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                VelaSectionTitle(title: "Nächste \(goal.exercise ?? "Kraft")-Einheit · \(GoalText.dayLabel(session.date))")
                VStack(spacing: 0) {
                    ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                        if index > 0 { VelaListDivider() }
                        HStack(spacing: VelaSpace.s3) {
                            Text("\(index + 1)")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 18, alignment: .leading)
                            Text("\(set.kgText) kg × \(set.repsText)")
                                .font(VelaFont.bodyL)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                            Spacer()
                            Text(setRole(index: index, link: link, lastTop: lastTop))
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(index == 0 && link.kind != "test" ? VelaColor.stateHighText : VelaColor.textSecondary)
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .frame(minHeight: 52)
                    }
                }
                .velaSurface()
                Text("Wird in Kraft-Live als „Jetzt“-Vorschlag vorausgefüllt.")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
            }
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
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Stand eintragen")
            VelaCard {
                VStack(spacing: VelaSpace.s4) {
                    HStack(spacing: VelaSpace.s3) {
                        stepButton(.minus, label: "Weniger") { customValue = max(0, value - 1) }
                        Text(GoalFormat.number(value))
                            .font(VelaFont.displayS)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .contentTransition(.numericText())
                        stepButton(.add, label: "Mehr") { customValue = value + 1 }
                    }
                    Button("Eintragen") {
                        GoalLifecycle.recordCustom(goal, value: value)
                        Feedback.play(.success)
                        onBack()
                    }
                    .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                }
            }
        }
    }

    private func stepButton(_ icon: VelaIconName, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.tick)
            withAnimation(VelaMotion.standard) { action() }
        } label: {
            VelaIcon(name: icon, size: 18)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 48, height: 48)
                .background(VelaColor.bgRaised, in: Circle())
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel(label)
    }

    /// Zwei Wochen "Hinter Plan": späteres Datum, leichteres Ziel oder (bei guter Erholung) mehr Umfang.
    private var adjustCard: some View {
        let ideal = goal.ideal(at: Date())
        let recoveryGood = (ActiveWorkoutController.shared.recoveryScore ?? 0) >= 60
        return VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .top, spacing: VelaSpace.s3) {
                    VelaIcon(name: .orbit, size: 18)
                        .foregroundStyle(VelaColor.accentRecovery)
                        .padding(.top, 1)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: VelaSpace.s1) {
                        Text("AyriAI schlägt vor")
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(adjustText(ideal: ideal))
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if adjusting { VelaSpinner(size: 18) }
                }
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
        }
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
        Button(title) {
            Feedback.play(.press)
            action()
        }
        .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
    }

    // MARK: Plan (Wochenumfang)

    private var volumeUnit: String {
        switch goal.kind {
        case .run: return "km"
        case .strength: return "kg"
        case .custom: return ""
        }
    }

    /// Je Woche ein Balken (Breite nach Umfang): vergangene Chalk, diese Woche umrandet und anteilig gefüllt,
    /// Peak-Woche Ember, Tapering Tide, übrige neutral. Testwochen und Ziel-Woche sind benannt.
    private var volumeSection: some View {
        let weeks = plan.weeks
        let maximum = max(weeks.map(\.volume).max() ?? 1, 0.001)
        let peak = goal.kind == .run ? plan.peakWeek?.n : nil
        let tests = plan.testWeeks
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Plan · \(weeks.count) Woche\(weeks.count == 1 ? "" : "n")")
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: VelaSpace.s2) {
                ForEach(weeks) { week in
                    GoalWeekVolumeRow(
                        title: "Woche \(week.n)",
                        mark: week.n == weeks.count ? "Ziel" : (tests.contains(week.n) ? "Test" : (week.lighter ? "leichter" : nil)),
                        valueText: GoalFormat.number(week.volume) + (volumeUnit.isEmpty ? "" : " " + volumeUnit),
                        share: week.volume / maximum,
                        style: rowStyle(week, peak: peak),
                        progress: week.n == currentWeek && hasStarted ? weekProgress : nil,
                        accessibility: "Woche \(week.n), \(week.phase.title), \(GoalFormat.number(week.volume)) \(volumeUnit)"
                    )
                }
            }
            if goal.kind != .run {
                Text(goal.kind == .strength ? "Geschätztes 1RM je Woche" : "Zielwert je Woche")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
    }

    private func rowStyle(_ week: GoalPlanWeek, peak: Int?) -> GoalWeekVolumeRow.Style {
        if hasStarted && week.n < currentWeek { return .past }
        if week.n == currentWeek { return .current }
        if week.n == peak { return .peak }
        if week.phase == .taper { return .taper }
        return .future
    }

    /// Anteil der laufenden Woche (Mo = 1/7 … So = 7/7).
    private var weekProgress: Double {
        let weekday = Calendar.current.component(.weekday, from: Date())
        let index = (weekday + 5) % 7 + 1
        return Double(index) / 7
    }

    // MARK: Diese Woche

    private func weekSection(_ week: GoalPlanWeek) -> some View {
        let heading = hasStarted
            ? "Diese Woche · \(week.phase.title)"
            : "Ab \(GoalFormat.dayShort(goal.weekStart(week.n))) · \(week.phase.title)"
        let statuses = onAdopt == nil ? GoalSchedule.statuses(for: goal, week: week.n) : [:]
        let _ = weekPlans.revision
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: heading, trailing: weekVolumeText(week))
            VStack(spacing: 0) {
                ForEach(Array(week.sessions.enumerated()), id: \.element.id) { index, session in
                    if index > 0 { VelaListDivider() }
                    sessionRow(session, week: week.n, status: statuses[session.id])
                }
            }
            .velaSurface()
        }
    }

    private func weekVolumeText(_ week: GoalPlanWeek) -> String {
        let lighter = week.lighter && week.n != plan.weeks.count ? " · leichter" : ""
        switch goal.kind {
        case .run: return "\(GoalFormat.number(week.volume)) km\(lighter)"
        case .strength: return "1RM ca. \(GoalFormat.kg(week.volume))\(lighter)"
        case .custom: return "Ziel \(GoalFormat.number(week.volume))\(lighter)"
        }
    }

    private func sessionRow(_ session: GoalPlanSession, week: Int, status: WeekPlan.Session.Status? = nil) -> some View {
        let done = status == .done
        let isToday = hasStarted && Calendar.current.isDateInToday(goal.day(of: session, week: week))
        let trailing: String?
        let trailingColor: Color
        if done {
            trailing = nil
            trailingColor = VelaColor.textSecondary
        } else if status == .missed {
            trailing = "verpasst"
            trailingColor = VelaColor.stateLowText
        } else if isToday {
            trailing = "heute"
            trailingColor = VelaColor.textPrimary
        } else if session.key {
            trailing = session.kind == "race" ? "Ziel" : "Schlüssel"
            trailingColor = VelaColor.stateHighText
        } else {
            trailing = nil
            trailingColor = VelaColor.textSecondary
        }
        return HStack(alignment: .center, spacing: VelaSpace.s3) {
            Text(session.dayName)
                .font(isToday ? VelaFont.label : VelaFont.labelRegular)
                .foregroundStyle(isToday ? VelaColor.textPrimary : VelaColor.textSecondary)
                .frame(width: 28, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .font(VelaFont.bodyL)
                    .strikethrough(done, color: VelaColor.textTertiary)
                    .foregroundStyle(done ? VelaColor.textTertiary : VelaColor.textPrimary)
                    .lineLimit(2)
                if !session.detail.isEmpty {
                    Text(session.detail)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .lineLimit(2)
                }
            }
            PlanTermInfoButton(text: "\(session.title) · \(session.detail)", size: 14)
            Spacer(minLength: VelaSpace.s2)
            if done {
                VelaIcon(name: .check, size: 16)
                    .foregroundStyle(VelaColor.textSecondary)
                    .accessibilityLabel("erledigt")
            } else if let trailing {
                Text(trailing)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(trailingColor)
            }
        }
        .padding(.horizontal, VelaSpace.s4)
        .padding(.vertical, VelaSpace.s3)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }

    // MARK: Meilensteine

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Meilensteine")
            VStack(spacing: 0) {
                ForEach(Array(plan.milestones.enumerated()), id: \.element.id) { index, milestone in
                    if index > 0 { VelaListDivider() }
                    milestoneRow(milestone)
                }
            }
            .velaSurface()
        }
    }

    private func milestoneRow(_ milestone: GoalMilestone) -> some View {
        let isEvent = milestone.kind == "event"
        let title = isEvent ? "\(GoalFormat.dayShort(goal.date)) · \(milestone.title)" : "Woche \(milestone.week) · \(milestone.title)"
        return HStack(spacing: VelaSpace.s3) {
            VelaIcon(name: isEvent ? .goal : .timer, size: 18)
                .foregroundStyle(isEvent ? VelaColor.accentStrain : VelaColor.textSecondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(2)
            Spacer(minLength: VelaSpace.s2)
            Text(milestone.target)
                .font(VelaFont.label)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    // MARK: AyriAI-Satz

    private var noteBox: some View {
        HStack(alignment: .top, spacing: VelaSpace.s3) {
            VelaIcon(name: .orbit, size: 18)
                .foregroundStyle(VelaColor.accentRecovery)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: VelaSpace.s1) {
                Text(plan.note)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if plan.fromRules {
                    Text("Nach festen Regeln erstellt – AyriAI war gerade nicht erreichbar.")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Texte

    private static func daysUntil(_ date: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// "So., 22. November"
    private static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).locale(Locale(identifier: "de_DE")))
    }

    // MARK: Aktionen

    private var adoptButton: some View {
        let morphed = adoptPhase >= .saving
        return ZStack {
            Button(action: startAdopt) {
                ZStack {
                    HStack(spacing: VelaSpace.s2) {
                        VelaIcon(name: .check, size: 16)
                        Text("Plan übernehmen").font(VelaFont.titleS)
                    }
                    .lineLimit(1)
                    .opacity(morphed ? 0 : 1)
                    if adoptPhase == .saving {
                        VelaSpinner(size: 22, color: VelaColor.textInverse)
                            .transition(.opacity)
                    }
                    if adoptPhase >= .saved {
                        VelaIcon(name: .check, size: 22)
                            .transition(.scale(scale: 0.3).combined(with: .opacity))
                    }
                }
                .foregroundStyle(VelaColor.textInverse)
                .frame(maxWidth: morphed ? 56 : .infinity)
                .frame(height: 56)
                .background(VelaColor.actionPrimary, in: RoundedRectangle(cornerRadius: morphed ? 28 : VelaRadius.lg, style: .continuous))
                .scaleEffect(pressing ? 0.96 : 1)
            }
            .buttonStyle(.plain)
            .disabled(adoptPhase != .idle)
            .accessibilityLabel(adoptPhase >= .saved ? "Plan übernommen" : "Plan übernehmen")
            if adoptPhase >= .saved && !reduceMotion {
                GoalConfetti(colors: [VelaColor.accentRecovery, VelaColor.accentStrain, VelaColor.textPrimary, VelaColor.stateMid])
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, VelaSpace.s3)
        .padding(.bottom, VelaSpace.s2)
        .background(
            VelaColor.bgBase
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
        Button("Ziel entfernen") { confirmingDelete = true }
            .buttonStyle(VelaButtonStyle(.destructive, fullWidth: true))
            .padding(.top, VelaSpace.s2)
    }
}

// MARK: - Bausteine

/// Maßstab mit Strichen von `lower` bis `upper`: Ziel als Chalk-Strich, „jetzt“ als Tide-Strich, dazwischen Tide-Striche.
private struct GoalTargetScale: View {
    let lower: Double
    let upper: Double
    let target: Double
    let current: Double
    let format: (Double) -> String

    private let ticks = 17

    private func fraction(_ value: Double) -> CGFloat {
        guard upper > lower else { return 0.5 }
        return CGFloat(min(max((value - lower) / (upper - lower), 0), 1))
    }

    var body: some View {
        let low = min(target, current)
        let high = max(target, current)
        VStack(spacing: VelaSpace.s2) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    ForEach(0..<ticks, id: \.self) { index in
                        let share = Double(index) / Double(ticks - 1)
                        let value = lower + (upper - lower) * share
                        let between = value >= low && value <= high
                        Rectangle()
                            .fill(between ? VelaColor.accentRecovery : VelaColor.dataNeutral)
                            .frame(width: 1.5, height: index % 4 == 0 ? 16 : 10)
                            .position(x: width * CGFloat(share), y: 20)
                    }
                    Rectangle()
                        .fill(VelaColor.textPrimary)
                        .frame(width: 3, height: 26)
                        .position(x: width * fraction(target), y: 20)
                    Rectangle()
                        .fill(VelaColor.accentRecovery)
                        .frame(width: 3, height: 32)
                        .position(x: width * fraction(current), y: 20)
                }
            }
            .frame(height: 36)
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .topLeading) {
                    Text(format(lower))
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(format(upper))
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text("Ziel")
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize()
                        .position(x: min(max(width * fraction(target), 24), width - 24), y: 8)
                    Text("jetzt")
                        .foregroundStyle(VelaColor.accentRecovery)
                        .fixedSize()
                        .position(x: min(max(width * fraction(current), 24), width - 24), y: 8)
                }
            }
            .frame(height: 16)
            .font(VelaFont.labelRegular)
            .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ziel \(format(target)), jetzt \(format(current))")
    }
}

/// Zeile im Plan: „Woche n“, Balken nach Umfang, Wert rechts.
private struct GoalWeekVolumeRow: View {
    enum Style { case past, current, peak, taper, future }

    let title: String
    let mark: String?
    let valueText: String
    /// 0…1 (Anteil am größten Umfang).
    let share: Double
    let style: Style
    /// Diese Woche: bereits vergangener Anteil.
    let progress: Double?
    let accessibility: String

    private var barColor: Color {
        switch style {
        case .past: return VelaColor.textPrimary
        case .current: return VelaColor.dataNeutral
        case .peak: return VelaColor.accentStrain
        case .taper: return VelaColor.accentRecovery
        case .future: return VelaColor.dataNeutral
        }
    }

    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(style == .current ? VelaFont.label : VelaFont.labelRegular)
                    .foregroundStyle(style == .current ? VelaColor.textPrimary : VelaColor.textSecondary)
                if let mark {
                    Text(mark)
                        .font(VelaFont.micro)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .frame(width: 76, alignment: .leading)
            GeometryReader { proxy in
                let width = max(proxy.size.width * CGFloat(min(max(share, 0.06), 1)), 8)
                ZStack(alignment: .leading) {
                    Capsule().fill(barColor)
                    if let progress {
                        Capsule()
                            .fill(VelaColor.textPrimary)
                            .frame(width: width * CGFloat(min(max(progress, 0), 1)))
                    }
                }
                .frame(width: width, height: 10)
                .padding(style == .current ? 3 : 0)
                .overlay {
                    if style == .current {
                        Capsule().strokeBorder(VelaColor.textSecondary, lineWidth: 1)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 18)
            Text(valueText)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(style == .current ? VelaColor.textPrimary : VelaColor.textSecondary)
                .frame(minWidth: 52, alignment: .trailing)
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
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
