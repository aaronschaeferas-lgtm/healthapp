import SwiftUI

/// Planer am Abend: Abendroutine mit Bettzeit aus dem `SleepPlan`, Tagesrückblick (Stimmung + drei
/// Fragen) mit "Tag abschließen", Kopf leeren (solange leer) und Vorschau auf morgen.
struct PlannerEveningSection: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    @ObservedObject var dataStore: HealthKitDataStore
    /// Logischer Tag des Abends (Teil 13: bis Wecker − 90 Min. noch der Vortag).
    let day: Date
    let reminderOn: Bool
    let onToggleReminder: (Bool) -> Void
    let onToast: (String) -> Void
    let onOpen: (PremiumScreen) -> Void
    /// Erhöhen → zurück zum ersten Bereich (Tab erneut getippt).
    var resetToken: Int = 0
    /// Sonntags oben die Karte "Woche planen" (Teil 10), solange noch kein Plan übernommen wurde.
    var onPlanWeek: (() -> Void)? = nil
    var weekPlanSubtitle: String = ""

    @State private var newThought = ""
    @FocusState private var thoughtFocused: Bool
    @State private var confirmingClose = false
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    /// Teil 15: eigene Reihenfolge der Bereiche.
    @ObservedObject private var layouts = LayoutStore.shared

    private var state: PlannerDayState { planner.state(for: day) }
    private var plan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }
    private var tomorrowContext: PlannerDayContext {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        return PlannerDayContext(date: tomorrow, events: calendar.tomorrow, weather: weather.tomorrow, routines: planner.routines)
    }

    var body: some View {
        let plan = self.plan
        let tomorrow = tomorrowContext
        let color = AppPalette.accentBlue
        FocusStackView(sections: sections(plan: plan, tomorrow: tomorrow, color: color).arranged(by: layouts.order(.planEvening)), resetToken: resetToken)
            // Teil 15: Langes Drücken → Bereiche des Abends anpassen.
            .modifier(LayoutEditPress(page: .planEvening))
    }

    /// "Woche planen" (sonntags) bleibt als Kontext-Karte immer vorne, der Rest folgt der eigenen Reihenfolge.
    @FocusSectionsBuilder
    private func sections(plan: SleepPlan, tomorrow: PlannerDayContext, color: Color) -> [FocusSection] {
        if let onPlanWeek, Calendar.current.component(.weekday, from: Date()) == 1,
           let weekStart = weekPlans.needsPlanning() {
            FocusSection("Woche", color: color) {
                WeekPlanCard(
                    weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart),
                    subtitle: weekPlanSubtitle,
                    action: onPlanWeek
                )
                .fadeUp(0)
            }
        }
        FocusSection("Abendroutine", color: color) {
            VStack(alignment: .leading, spacing: 16) {
                routineCard(plan).fadeUp(1)
                routineList(plan, tomorrow: tomorrow).fadeUp(2)
            }
        }.keyed("abendroutine")
        // Nach "Tag abschließen" ist der Rückblick final und nur noch lesbar. "Tag abschließen" sitzt
        // direkt darunter (die Tagesbilanz-Karte ist entfallen).
        FocusSection("Rückblick", color: color) {
            VStack(alignment: .leading, spacing: 16) {
                // Aus dem Abend-Intro abgeschlossen: Antworten bleiben sichtbar und bearbeitbar (Teil 17).
                if state.closed && state.reviewSource == nil {
                    closedRow.fadeUp(3)
                } else {
                    PlannerReviewCard(planner: planner, day: day, onOpen: onOpen).fadeUp(3)
                }
                closeButton(plan).fadeUp(4)
            }
        }.keyed("rueckblick")
        if showsThoughts {
            FocusSection("Kopf leeren", color: color) { thoughtsCard.fadeUp(4) }.keyed("kopf")
        }
        FocusSection("Morgen", color: color) { tomorrowCard(tomorrow).fadeUp(5) }.keyed("morgen")
    }

    // MARK: Abendroutine

    private func stepKey(_ step: EveningStep) -> String { "e:" + step.id.uuidString }

    /// Eigene Werte für das ⓘ: Wecker − Schlafbedarf (aus seinen Bestandteilen) = Bettzeit.
    private func bedtimeInfoValues(_ plan: SleepPlan) -> [InfoValue] {
        [
            InfoValue(label: "Wecker", value: PremiumFormat.time(plan.wake)),
            InfoValue(label: "Grundbedarf", value: PremiumFormat.longDuration(plan.baseNeed)),
            InfoValue(label: "+ Schlafschuld", value: PremiumFormat.longDuration(plan.debtExtra)),
            InfoValue(label: "+ Belastung", value: PremiumFormat.longDuration(plan.strainExtra)),
            InfoValue(label: "= Schlafbedarf", value: PremiumFormat.longDuration(plan.need)),
            InfoValue(label: "Bettzeit", value: PremiumFormat.time(plan.bedtime)),
        ]
    }

    private func routineCard(_ plan: SleepPlan) -> some View {
        let steps = planner.routines.evening
        let done = steps.filter { state.checks[stepKey($0)] == true }.count
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ProgressRing(done: done, total: steps.count, color: AppPalette.accentBlue, caption: "erledigt")
                VStack(alignment: .leading, spacing: 4) {
                    PremiumLabel(text: "Abendroutine", color: AppPalette.accentBlue, size: 11)
                    // Tippen auf die Bettzeit öffnet die Schlaf-Seite.
                    Button { onOpen(.sleep) } label: {
                        HStack(spacing: 6) {
                            Text("Bett um \(PremiumFormat.time(plan.bedtime))")
                                .font(AppPalette.font(22, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppPalette.textMuted)
                        }
                    }
                    .buttonStyle(.plain)
                    TimelineView(.everyMinute) { timeline in
                        Text("\(EveningCountdown.text(to: plan.bedtime, now: timeline.date)) · Wecker \(PremiumFormat.time(plan.wake))")
                            .font(AppPalette.font(14, .bold))
                            .foregroundStyle(AppPalette.accentBlue)
                    }
                }
                Spacer(minLength: 0)
            }
            .overlay(alignment: .topTrailing) {
                InfoButton(info: .bedtime, values: bedtimeInfoValues(plan), size: 28)
                    .offset(x: 8, y: -8)
            }
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            HStack(spacing: 12) {
                Image(systemName: "bell")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.accentBlue)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Erinnerung um \(PremiumFormat.time(plan.windDown))")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Zum Runterfahren, 30 Min. vor der Bettzeit")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { reminderOn }, set: { onToggleReminder($0) }))
                    .labelsHidden()
                    .tint(AppPalette.accentBlue)
            }
        }
        .padding(22)
        .background(
            LinearGradient(colors: [AppPalette.accentBlue.opacity(0.13), AppPalette.lilac.opacity(0.05), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.18), lineWidth: 1))
    }

    private func routineList(_ plan: SleepPlan, tomorrow: PlannerDayContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Schritte", trailing: "Bearbeiten") { onOpen(.routines) }
            GroupList {
                ForEach(Array(planner.routines.evening.enumerated()), id: \.element.id) { index, step in
                    if index > 0 { GroupDivider() }
                    stepRow(step, plan: plan, tomorrow: tomorrow)
                }
                if planner.routines.evening.isEmpty {
                    Text("Noch keine Schritte – leg deine Abendroutine in den Einstellungen an.")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .padding(16)
                }
            }
        }
    }

    private func stepRow(_ step: EveningStep, plan: SleepPlan, tomorrow: PlannerDayContext) -> some View {
        let key = stepKey(step)
        var title = step.label
        var subtitle: String?
        var pill: (text: String, color: Color)?
        switch step.auto {
        case .alarm:
            title = "Wecker \(PremiumFormat.time(plan.wake)) stellen"
            subtitle = "aus deinem Schlafbedarf"
        case .pack:
            let items = tomorrow.extraEntries.map(\.item.label)
            subtitle = items.isEmpty ? "Immer-dabei-Liste reicht morgen" : items.joined(separator: ", ")
            if let training = tomorrow.training {
                pill = ("\(PlannerDayContext.shortTitle(training.title)) \(PremiumFormat.time(training.start))", AppPalette.accentCoral)
            }
        case .windDown:
            pill = ("ab \(PremiumFormat.time(plan.windDown))", AppPalette.lilac)
        case nil:
            break
        }
        return CheckRow(isDone: state.checks[key] == true, accent: AppPalette.accentBlue, icon: step.icon, title: title, subtitle: subtitle, pill: pill) {
            planner.update(day) { $0.checks[key] = !($0.checks[key] ?? false) }
        }
    }

    // MARK: Tagesrückblick

    private var closedRow: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.age)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tagesrückblick abgeschlossen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    if let mood = state.mood {
                        Text("Stimmung: \(PlannerReviewCard.moodWords[mood - 1])")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
                Spacer()
                Button { onOpen(.journal) } label: {
                    HStack(spacing: 4) {
                        Text("Journal").font(AppPalette.font(14, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.age)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .cardFrame("plan/screen-journal")
            }
            ForEach(Array([("Was lief heute gut?", state.good), ("Wofür bist du dankbar?", state.grateful), ("Was nimmst du dir für morgen vor?", state.tomorrow)].enumerated()), id: \.offset) { _, item in
                if !item.1.trimmed.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.0)
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                        Text(item.1)
                            .font(AppPalette.font(14.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(18)
        .background(AppPalette.age.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(AppPalette.age.opacity(0.2), lineWidth: 1))
    }

    // MARK: Kopf leeren

    /// "Kopf leeren" nur, solange für den Tag noch nichts eingetragen ist – beim Eintippen bleibt die Karte
    /// offen (mehrere Gedanken hintereinander), nach dem Schließen der Tastatur verschwindet sie.
    private var showsThoughts: Bool {
        !state.closed && (state.thoughts.isEmpty || thoughtFocused)
    }

    private var thoughtsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kopf leeren")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Text("Alles, was dir noch im Kopf herumgeht – raus damit, morgen kümmerst du dich darum.")
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(state.thoughts) { thought in
                HStack(spacing: 10) {
                    Text(thought.text)
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    if !state.closed {
                    Button("Morgen") {
                        withAnimation(.premium(0.35)) { planner.moveThoughtToTomorrow(thought, from: day) }
                        onToast("Für morgen gemerkt")
                    }
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(AppPalette.fillSuccess.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .frame(minHeight: 56)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
                .contextMenu {
                    if !state.closed {
                        Button(role: .destructive) {
                            planner.update(day) { $0.thoughts.removeAll { $0.id == thought.id } }
                        } label: { Label("Löschen", systemImage: "trash") }
                    }
                }
            }
            if !state.closed {
            TextField("Gedanke hinzufügen …", text: $newThought)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .submitLabel(.done)
                .focused($thoughtFocused)
                .onSubmit(addThought)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            }
        }
        .playfulCard()
    }

    private func addThought() {
        let text = newThought.trimmed
        guard !text.isEmpty, !state.closed else { return }
        withAnimation(.premium(0.3)) {
            planner.update(day) { $0.thoughts.append(PlannerThought(text: text)) }
            newThought = ""
        }
        // Tastatur offen lassen, damit weitere Gedanken folgen können.
        thoughtFocused = true
    }

    // MARK: Morgen

    private func tomorrowCard(_ tomorrow: PlannerDayContext) -> some View {
        let events = tomorrow.timedEvents.filter { $0.kind != .training }
        let losCheck = tomorrow.departure.addingTimeInterval(-20 * 60)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Morgen, \(PremiumFormat.weekdayLong(tomorrow.date))")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                if let weather = tomorrow.weather {
                    HStack(spacing: 6) {
                        Image(systemName: weather.symbol).foregroundStyle(AppPalette.age)
                        Text("\(weather.temperature)° · \(weather.rainFrom == nil ? weather.summary : "Regen")")
                    }
                    .font(AppPalette.font(13.5, .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                }
            }
            if let training = tomorrow.training {
                previewRow(icon: training.workoutType.systemImage, color: AppPalette.accentCoral,
                           title: "\(PlannerDayContext.shortTitle(training.title)) · \(PremiumFormat.time(training.start))",
                           subtitle: trainingHint)
            }
            if let first = events.first {
                previewRow(icon: "calendar", color: AppPalette.age,
                           title: "\(events.count) Termin\(events.count == 1 ? "" : "e")",
                           subtitle: "erster um \(PremiumFormat.time(first.start))" + (tomorrow.firstAway != nil ? " · Abfahrt \(PremiumFormat.time(tomorrow.departure)) eingeplant" : ""))
            } else {
                previewRow(icon: "calendar", color: AppPalette.age, title: "Keine Termine", subtitle: "Ein freier Tag im Kalender")
            }
            previewRow(icon: "bag", color: AppPalette.fillSuccess,
                       title: "Packliste vorbereitet",
                       subtitle: "\(tomorrow.allEntries.count) Dinge · Los-Check um \(PremiumFormat.time(losCheck))")
        }
        .playfulCard()
    }

    private var trainingHint: String {
        guard let strain = dataStore.strainHistory.last?.strainScore else { return "Genug Schlaf heute macht es leichter" }
        if strain >= 14 { return "Heute war intensiv – Schlaf zählt doppelt" }
        return "Erholung voraussichtlich gut"
    }

    private func previewRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Abschluss

    private func closeButton(_ plan: SleepPlan) -> some View {
        Button {
            confirmingClose = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: state.closed ? "lock.fill" : "moon.fill").font(.system(size: 15, weight: .bold))
                Text(state.closed ? "Tag abgeschlossen" : "Tag abschließen").font(AppPalette.font(17, .bold))
            }
            .foregroundStyle(state.closed ? AppPalette.textSecondary : AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(state.closed ? Color.white.opacity(0.07) : AppPalette.accentBlue, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: AppPalette.accentBlue.opacity(state.closed ? 0 : 0.3), radius: 16, y: 8)
        }
        .buttonStyle(PlayfulPressStyle())
        .disabled(state.closed)
        .confirmationDialog("Tag abschließen?", isPresented: $confirmingClose, titleVisibility: .visible) {
            Button("Abschließen") {
                planner.closeDay(day)
                let remaining = plan.bedtime.timeIntervalSinceNow
                onToast(remaining > 60 ? "Gute Nacht – noch \(PremiumFormat.longDuration(remaining)) bis zur Bettzeit" : "Gute Nacht!")
            }
            Button("Noch nicht", role: .cancel) {}
        } message: {
            Text("Danach ist dein Tagesrückblick final und lässt sich nicht mehr ändern.")
        }
    }
}

/// "in 45 Min." bis zu einer Uhrzeit.
enum EveningCountdown {
    static func text(to date: Date, now: Date) -> String {
        let remaining = date.timeIntervalSince(now)
        if remaining > 60 { return "in \(PremiumFormat.longDuration(remaining))" }
        if remaining > -60 { return "jetzt" }
        return "seit \(PremiumFormat.longDuration(-remaining))"
    }
}

/// Tagesrückblick (Stimmung + drei Fragen) – im Abend des Planers und als Blatt "Kurz nachtragen" in der
/// Nacht (Teil 13); speichert immer beim übergebenen logischen Tag.
struct PlannerReviewCard: View {
    @ObservedObject var planner: PlannerStore
    let day: Date
    let onOpen: (PremiumScreen) -> Void

    @Environment(\.dayReviewRequest) private var guidedReview

    private var state: PlannerDayState { planner.state(for: day) }

    /// Teil 17: Herkunft der Antworten als Hinweis ("aus dem Abend-Intro").
    private var sourceHint: String? {
        switch state.reviewSource {
        case "intro": return "aus dem Abend-Intro"
        case "nacht": return "nachgetragen"
        default: return nil
        }
    }

    var body: some View { reviewCard }

    static let moodWords = ["Schwer", "Mäßig", "Okay", "Gut", "Super"]

    private var reviewCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Tagesrückblick")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { onOpen(.journal) } label: {
                    HStack(spacing: 4) {
                        Text("Journal").font(AppPalette.font(14.5, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .cardFrame("plan/screen-journal")
            }
            if let sourceHint {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                    Text(sourceHint).font(AppPalette.font(12.5, .bold))
                }
                .foregroundStyle(AppPalette.lilac)
                .padding(.top, -8)
            } else if !state.hasJournalContent, let guidedReview {
                // Noch nichts beantwortet: den Ablauf aus dem Abend-Intro anbieten.
                Button { guidedReview(day, .planner) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "moon").font(.system(size: 15, weight: .semibold))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Geführt beantworten").font(AppPalette.font(15, .bold))
                            Text("4 kurze Fragen · 1 Min.").font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.accentBlue)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 56)
                    .background(AppPalette.accentBlue.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.25), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle(scale: 0.98))
            }
            Text("Wie war dein Tag?")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { mood in
                    moodButton(mood)
                }
            }
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(DayReviewFlowView.tagOptions, id: \.self) { tag in
                    IntroChip(title: tag, selected: (state.tags ?? []).contains(tag), color: AppPalette.age) {
                        planner.update(day) { state in
                            let next = IntroSelection.toggled(state.tags ?? [], tag)
                            state.tags = next.isEmpty ? nil : next
                        }
                    }
                }
            }
            question("Was lief heute gut?", initial: state.good, id: "good") { text in planner.update(day) { $0.good = text } }
            question("Wofür bist du dankbar?", initial: state.grateful, id: "grateful") { text in planner.update(day) { $0.grateful = text } }
            question("Was nimmst du dir für morgen vor?", initial: state.tomorrow, id: "tomorrow") { text in planner.update(day) { $0.tomorrow = text } }
            HStack(spacing: 6) {
                Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold))
                Text("wird zu deinen Top 3 von morgen").font(AppPalette.font(12.5, .semibold))
            }
            .foregroundStyle(AppPalette.fillSuccess)
        }
        .playfulCard()
    }

    private func moodButton(_ mood: Int) -> some View {
        let isSelected = state.mood == mood
        let dot = CGFloat(8 + mood * 4)
        return Button {
            withAnimation(.premium(0.3)) { planner.update(day) { $0.mood = mood } }
        } label: {
            VStack(spacing: 8) {
                Circle()
                    .fill(isSelected ? AppPalette.age : Color.white.opacity(0.25))
                    .frame(width: dot, height: dot)
                    .shadow(color: AppPalette.age.opacity(isSelected ? 0.6 : 0), radius: 8)
                    .frame(height: 30)
                Text(Self.moodWords[mood - 1])
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(isSelected ? AppPalette.textPrimary : AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(isSelected ? AppPalette.age.opacity(0.14) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(isSelected ? AppPalette.age.opacity(0.55) : Color.white.opacity(0.06), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .appHaptic(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func question(_ title: String, initial: String, id: String, onSave: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(placeholder: "Ein, zwei Sätze …", initial: initial, onSave: onSave)
                .id("\(id)-\(CheckInDay.key(day))")
        }
    }
}
