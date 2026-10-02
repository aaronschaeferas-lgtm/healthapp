import SwiftUI

/// Planer in der Nacht (Teil 13): ruhig und ohne Scrollen – atmende Mond-Kugel, Zeit bis zum Wecker,
/// Wecker / Schlaf möglich / Bedarf, offene Abendpunkte (Tagesrückblick lässt sich kurz nachtragen) und
/// der erste Punkt von morgen. Nur ein sanftes Einblenden, keine gestaffelten Animationen.
struct PlannerNightSection: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    @ObservedObject var dataStore: HealthKitDataStore
    let info: PlannerPhaseInfo
    let onToast: (String) -> Void
    let onOpen: (PremiumScreen) -> Void

    @State private var appeared = false
    @State private var showingReview = false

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
                    .font(AppPalette.font(24, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(sleepSentence(plan: plan, now: now))
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.horizontal, 12)

                HStack(spacing: 10) {
                    tile(PremiumFormat.time(plan.wake), "Wecker", color: AppPalette.textPrimary)
                    tile(PremiumFormat.duration(max(0, plan.wake.timeIntervalSince(max(now, plan.bedtime)))) + " h", "Schlaf möglich", color: AppPalette.lilac)
                    tile(PremiumFormat.duration(plan.need) + " h", "Bedarf", color: AppPalette.textSecondary)
                }
                .padding(.top, 22)

                checklist
                    .padding(.top, 16)

                if let footer = tomorrowFooter(now: now) {
                    HStack(spacing: 8) {
                        Image(systemName: "sun.max")
                            .font(.system(size: 13, weight: .semibold))
                        Text(footer)
                            .font(AppPalette.font(13.5, .medium))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 18)
                }
                Spacer(minLength: 96)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
        }
        .background(NightStars().allowsHitTesting(false))
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.6)) { appeared = true } }
        .sheet(isPresented: $showingReview) {
            ScrollView {
                PlannerReviewCard(planner: planner, day: day, onOpen: { screen in
                    showingReview = false
                    onOpen(screen)
                })
                .padding(16)
                .padding(.top, 12)
            }
            .scrollIndicators(.hidden)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(AppPalette.bgApp)
        }
        .preference(key: PlannerBusyKey.self, value: showingReview)
    }

    private func sleepSentence(plan: SleepPlan, now: Date) -> String {
        let bed = PremiumFormat.time(plan.bedtime)
        let remaining = plan.wake.timeIntervalSince(now)
        let first = now >= plan.bedtime ? "Deine Bettzeit war \(bed)." : "Deine Bettzeit ist \(bed)."
        guard remaining > 60 else { return first }
        return first + " Bis zum Wecker bleiben dir noch \(PremiumFormat.longDuration(remaining))."
    }

    private func tile(_ value: String, _ label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(AppPalette.font(22, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(AppPalette.font(12, .semibold))
                .foregroundStyle(AppPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    // MARK: Offene Abendpunkte

    @ViewBuilder
    private var checklist: some View {
        let steps = planner.routines.evening
        let done = steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count
        let routineComplete = steps.isEmpty || done == steps.count
        let reviewDone = state.closed || state.hasJournalContent
        if routineComplete && reviewDone {
            Text("Alles erledigt. Schlaf gut.")
                .font(AppPalette.font(15, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Image(systemName: "checklist")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Abendroutine")
                            .font(AppPalette.font(15.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("\(done) von \(steps.count) erledigt")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                    Spacer(minLength: 0)
                    if routineComplete {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.bgApp)
                            .frame(width: 30, height: 30)
                            .background(AppPalette.accentBlue, in: Circle())
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 64)

                Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 54)

                HStack(spacing: 14) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppPalette.lilac)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tagesrückblick")
                            .font(AppPalette.font(15.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(reviewDone ? "erledigt" : "noch offen · 1 Min.")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                    Spacer(minLength: 0)
                    if reviewDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.bgApp)
                            .frame(width: 30, height: 30)
                            .background(AppPalette.lilac, in: Circle())
                    } else {
                        Button("Kurz nachtragen") { showingReview = true }
                            .font(AppPalette.font(14, .bold))
                            .foregroundStyle(AppPalette.lilac)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(AppPalette.lilac.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 64)
            }
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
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

/// Mond-Kugel (132 pt), atmet langsam (6 s, 1 → 1,035).
private struct NightMoon: View {
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [Color(red: 0.92, green: 0.88, blue: 1), AppPalette.lilac, Color(red: 0.32, green: 0.24, blue: 0.55)],
                center: UnitPoint(x: 0.38, y: 0.32), startRadius: 4, endRadius: 96
            ))
            .frame(width: 132, height: 132)
            .shadow(color: AppPalette.lilac.opacity(0.45), radius: 40)
            .scaleEffect(breathe ? 1.035 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { breathe = true }
            }
            .accessibilityHidden(true)
    }
}

/// Vereinzelte, langsam funkelnde Sterne.
private struct NightStars: View {
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, phase: Double)] = [
        (0.10, 0.10, 2, 0.0), (0.56, 0.08, 2.5, 1.2), (0.82, 0.14, 1.5, 2.1), (0.72, 0.30, 2, 0.6),
        (0.16, 0.36, 1.5, 1.7), (0.90, 0.40, 2, 2.6), (0.08, 0.58, 1.5, 0.9), (0.94, 0.62, 1.5, 1.5),
    ]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: 1.0 / 10, paused: reduceMotion || scenePhase != .active)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(Self.stars.indices, id: \.self) { index in
                        let star = Self.stars[index]
                        Circle()
                            .fill(Color.white)
                            .frame(width: star.size, height: star.size)
                            .opacity(0.25 + 0.55 * (0.5 + 0.5 * sin(time * 0.9 + star.phase * 2)))
                            .position(x: proxy.size.width * star.x, y: proxy.size.height * star.y)
                    }
                }
            }
        }
    }
}
