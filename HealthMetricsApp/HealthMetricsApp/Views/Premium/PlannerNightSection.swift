import SwiftUI

/// Planer in der Nacht (Teil 13): ruhig und ohne Scrollen – ruhiges Schlaf-Zeichen (Vela: keine Deko-Bewegung), Zeit bis zum Wecker,
/// Wecker / Schlaf möglich / Bedarf, offene Abendpunkte (Tagesrückblick lässt sich kurz nachtragen) und
/// der erste Punkt von morgen. Nur ein sanftes Einblenden, keine gestaffelten Animationen.
struct PlannerNightSection: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    @ObservedObject var dataStore: HealthKitDataStore
    let info: PlannerPhaseInfo

    @State private var appeared = false
    @Environment(\.dayReviewRequest) private var guidedReview

    private var day: Date { info.logicalDay }
    private var state: PlannerDayState { planner.state(for: day) }
    private var plan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }

    var body: some View {
        let plan = self.plan
        TimelineView(.everyMinute) { timeline in
            let now = timeline.date
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                NightMoon()
                    .padding(.bottom, 26)
                Text("Zeit zu schlafen.")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(sleepSentence(plan: plan, now: now))
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.horizontal, 12)

                HStack(spacing: VelaSpace.s2) {
                    tile(PremiumFormat.time(plan.wake), "Wecker", color: VelaColor.textPrimary)
                    tile(PremiumFormat.duration(max(0, plan.wake.timeIntervalSince(max(now, plan.bedtime)))) + " h", "Schlaf möglich", color: VelaColor.accentRecovery)
                    tile(PremiumFormat.duration(plan.need) + " h", "Bedarf", color: VelaColor.textSecondary)
                }
                .padding(.top, 22)

                checklist
                    .padding(.top, 16)

                if let footer = tomorrowFooter(now: now) {
                    Text(footer)
                        .font(VelaFont.labelRegular)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(VelaColor.textTertiary)
                    .padding(.top, 18)
                }
                Spacer(minLength: 96)
            }
            .padding(.horizontal, VelaLayout.margin)
            .frame(maxWidth: .infinity)
        }
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.6)) { appeared = true } }
    }

    private func sleepSentence(plan: SleepPlan, now: Date) -> String {
        let bed = PremiumFormat.time(plan.bedtime)
        let remaining = plan.wake.timeIntervalSince(now)
        let first = now >= plan.bedtime ? "Deine Bettzeit war \(bed)." : "Deine Bettzeit ist \(bed)."
        guard remaining > 60 else { return first }
        return first + " Bis zum Wecker bleiben dir noch \(PremiumFormat.longDuration(remaining))."
    }

    private func tile(_ value: String, _ label: String, color: Color) -> some View {
        VStack(spacing: VelaSpace.s1) {
            Text(value)
                .font(VelaFont.titleL)
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, VelaSpace.s4)
        .velaSurface()
        .accessibilityElement(children: .combine)
    }

    // MARK: Offene Abendpunkte

    @ViewBuilder
    private var checklist: some View {
        let steps = planner.routines.evening
        let done = steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count
        let routineComplete = steps.isEmpty || done == steps.count
        // Fertig = Tag abgeschlossen (Ablauf zu Ende oder "Tag abschließen"), nicht schon bei ersten Antworten.
        let reviewDone = state.closed
        if routineComplete && reviewDone {
            Text("✓ Alles erledigt. Schlaf gut.")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, VelaSpace.s4)
                .velaSurface()
        } else {
            VelaListGroup {
                VelaListRow("Abendroutine", subtitle: "\(done) von \(steps.count) erledigt", icon: routineComplete ? .check : .timer,
                            iconColor: routineComplete ? VelaColor.stateHighText : nil)
                // Erledigter Tagesrückblick verschwindet aus dem Planer.
                if !reviewDone {
                    VelaListDivider(inset: 52)
                    HStack(spacing: VelaSpace.s3) {
                        VelaIcon(name: .sleep, size: 20)
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tagesrückblick")
                                .font(VelaFont.bodyL)
                                .foregroundStyle(VelaColor.textPrimary)
                            Text("noch offen · 1 min")
                                .font(VelaFont.caption)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                        // Teil 17: derselbe geführte Ablauf wie im Abend-Intro, gespeichert beim logischen Vortag.
                        Button("Kurz nachtragen") { guidedReview?(day, .night) }
                            .buttonStyle(VelaButtonStyle(.secondary, size: .small))
                    }
                    .padding(.horizontal, VelaSpace.s4)
                    .frame(minHeight: 68)
                }
            }
        }
    }

    // MARK: Morgen

    /// Erster Punkt von morgen: "Morgen: Laufen 07:30 · Abfahrt 07:15".
    private func tomorrowFooter(now: Date) -> String? {
        let cal = Calendar.current
        guard let nextDay = cal.date(byAdding: .day, value: 1, to: day) else { return nil }
        // Nach Mitternacht ist "morgen" schon der heutige Kalendertag.
        let isToday = cal.isDate(nextDay, inSameDayAs: now)
        let context = PlannerDayContext(
            date: nextDay,
            events: isToday ? calendar.today : calendar.tomorrow,
            weather: isToday ? weather.today : weather.tomorrow,
            routines: planner.routines
        )
        var parts: [String] = []
        if let training = context.training {
            parts.append("\(PlannerDayContext.shortTitle(training.title)) \(PremiumFormat.time(training.start))")
        } else if let first = context.timedEvents.first {
            parts.append("\(PlannerDayContext.shortTitle(first.title)) \(PremiumFormat.time(first.start))")
        }
        if context.firstAway != nil {
            parts.append("Abfahrt \(PremiumFormat.time(context.departure))")
        }
        guard !parts.isEmpty else { return "Morgen: keine Termine" }
        return "Morgen: " + parts.joined(separator: " · ")
    }
}

/// Ruhiges Schlaf-Zeichen: Tide-Ring mit Mond-Symbol, ohne Deko-Bewegung (Vela §2.6).
private struct NightMoon: View {
    var body: some View {
        VelaIcon(name: .sleep, size: 40)
            .foregroundStyle(VelaColor.accentRecovery)
            .frame(width: 112, height: 112)
            .background(VelaColor.stateHighTint, in: Circle())
            .overlay(Circle().strokeBorder(VelaColor.normalBandEdge, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
