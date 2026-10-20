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
        let color = VelaColor.accentRecovery
        PulseSectionScroll(sections: sections(plan: plan, tomorrow: tomorrow, color: color).arranged(by: layouts.order(.planEvening)),
                           resetToken: resetToken, bottomReserve: 48, showsLabels: false)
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
            VStack(alignment: .leading, spacing: VelaSpace.s5) {
                routineCard(plan).fadeUp(1)
                routineList(plan, tomorrow: tomorrow).fadeUp(2)
            }
        }.keyed("abendroutine")
        // Der Rückblick ist nur da, bis der Tag abgeschlossen ist (im Abend-Intro oder hier) – danach
        // verschwindet er aus dem Planer (nachzulesen im Journal).
        if !state.closed {
            FocusSection("Rückblick", color: color) {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    PlannerReviewCard(planner: planner, day: day, onOpen: onOpen).fadeUp(3)
                    closeButton(plan).fadeUp(4)
                }
            }.keyed("rueckblick")
        }
        if showsThoughts {
            FocusSection("Kopf leeren", color: color) { thoughtsCard.fadeUp(4) }.keyed("kopf")
        }
        FocusSection("Morgen", color: color) { tomorrowCard(tomorrow).fadeUp(5) }.keyed("morgen")
    }

    // MARK: Abendroutine

    private func stepKey(_ step: EveningStep) -> String { "e:" + step.id.uuidString }

    /// Eigene Werte für das ⓘ: Wecker − Schlafbedarf (aus seinen Bestandteilen) = Bettzeit.
    private func bedtimeInfoValues(_ plan: SleepPlan) -> [InfoValue] {
        var values = [
            InfoValue(label: "Wecker", value: PremiumFormat.time(plan.wake)),
            InfoValue(label: "Grundbedarf", value: PremiumFormat.longDuration(plan.baseNeed)),
            InfoValue(label: "+ Schlafschuld", value: PremiumFormat.longDuration(plan.debtExtra)),
            InfoValue(label: "+ Belastung", value: PremiumFormat.longDuration(plan.strainExtra)),
        ]
        if plan.pauseExtra > 0 {
            values.append(InfoValue(label: "+ Krank", value: PremiumFormat.longDuration(plan.pauseExtra)))
        }
        values.append(InfoValue(label: "= Schlafbedarf", value: PremiumFormat.longDuration(plan.need)))
        values.append(InfoValue(label: "Bettzeit", value: PremiumFormat.time(plan.bedtime)))
        return values
    }

    /// „Bett um 22:45 · Wecker 06:30“ groß, Countdown, „3 von 5“ und die Erinnerung als Schalter.
    private func routineCard(_ plan: SleepPlan) -> some View {
        let steps = planner.routines.evening
        let done = steps.filter { state.checks[stepKey($0)] == true }.count
        return VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Abendroutine · \(done) von \(steps.count)")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: VelaSpace.s2)
                    InfoButton(info: .bedtime, values: bedtimeInfoValues(plan), size: 28)
                }
                // Tippen auf die Bettzeit öffnet die Schlaf-Seite.
                Button { onOpen(.sleep) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                        Text("Bett um \(PremiumFormat.time(plan.bedtime))")
                            .font(VelaFont.titleL)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                        VelaIcon(name: .chevronRight, size: 16)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Schlaf öffnen")
                TimelineView(.everyMinute) { timeline in
                    Text("\(EveningCountdown.text(to: plan.bedtime, now: timeline.date)) · Wecker \(PremiumFormat.time(plan.wake))")
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.accentRecovery)
                }
                Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
                HStack(spacing: VelaSpace.s3) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Erinnerung um \(PremiumFormat.time(plan.windDown))")
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("Zum Runterfahren, 30 min vor der Bettzeit")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(get: { reminderOn }, set: { onToggleReminder($0) }))
                        .labelsHidden()
                        .toggleStyle(VelaToggleStyle())
                        .fixedSize()
                }
            }
        }
    }

    private func routineList(_ plan: SleepPlan, tomorrow: PlannerDayContext) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Schritte", trailing: "Bearbeiten") { onOpen(.routines) }
            GroupList {
                ForEach(Array(planner.routines.evening.enumerated()), id: \.element.id) { index, step in
                    if index > 0 { GroupDivider() }
                    stepRow(step, plan: plan, tomorrow: tomorrow)
                }
                if planner.routines.evening.isEmpty {
                    Text("Noch keine Schritte – leg deine Abendroutine in den Einstellungen an.")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(VelaSpace.s4)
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
            // Teil 22: beim Tag abschließen gestellter Wecker.
            if let wake = DayPlanStore.shared.plan(for: day).tomorrow, wake.alarmOn {
                title = "Wecker \(PremiumFormat.time(wake.alarm)) gestellt"
                subtitle = wake.reason ?? "beim Tag abschließen"
            } else {
                title = "Wecker \(PremiumFormat.time(plan.wake)) stellen"
                subtitle = "aus deinem Schlafbedarf"
            }
        case .pack:
            let items = tomorrow.extraEntries.map(\.item.label)
            subtitle = items.isEmpty ? "Immer-dabei-Liste reicht morgen" : items.joined(separator: ", ")
            if let training = tomorrow.training {
                pill = ("\(PlannerDayContext.shortTitle(training.title)) \(PremiumFormat.time(training.start))", VelaColor.textSecondary)
            }
        case .windDown:
            pill = ("ab \(PremiumFormat.time(plan.windDown))", VelaColor.textSecondary)
        case nil:
            break
        }
        return CheckRow(isDone: state.checks[key] == true, icon: step.icon, title: title, subtitle: subtitle, pill: pill) {
            planner.update(day) { $0.checks[key] = !($0.checks[key] ?? false) }
        }
    }

    // MARK: Kopf leeren

    /// "Kopf leeren" nur, solange für den Tag noch nichts eingetragen ist – beim Eintippen bleibt die Karte
    /// offen (mehrere Gedanken hintereinander), nach dem Schließen der Tastatur verschwindet sie.
    private var showsThoughts: Bool {
        !state.closed && (state.thoughts.isEmpty || thoughtFocused)
    }

    private var thoughtsCard: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Kopf leeren")
            Text("Alles, was dir noch im Kopf herumgeht – raus damit, morgen kümmerst du dich darum.")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            GroupList {
                ForEach(Array(state.thoughts.enumerated()), id: \.element.id) { index, thought in
                    if index > 0 { GroupDivider(inset: VelaSpace.s4) }
                    HStack(spacing: VelaSpace.s3) {
                        Text(thought.text)
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: VelaSpace.s2)
                        if !state.closed {
                            Button("Morgen") {
                                withAnimation(VelaMotion.standard) { planner.moveThoughtToTomorrow(thought, from: day) }
                                onToast("Für morgen gemerkt")
                            }
                            .buttonStyle(VelaButtonStyle(.secondary, size: .small))
                        }
                    }
                    .padding(.horizontal, VelaSpace.s4)
                    .frame(minHeight: 56)
                    .contextMenu {
                        if !state.closed {
                            Button(role: .destructive) {
                                planner.update(day) { $0.thoughts.removeAll { $0.id == thought.id } }
                            } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                }
                if !state.closed {
                    if !state.thoughts.isEmpty { GroupDivider(inset: VelaSpace.s4) }
                    TextField("Gedanke hinzufügen …", text: $newThought)
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                        .tint(VelaColor.focusRing)
                        .submitLabel(.done)
                        .focused($thoughtFocused)
                        .onSubmit(addThought)
                        .padding(.horizontal, VelaSpace.s4)
                        .frame(minHeight: 56)
                }
            }
        }
    }

    private func addThought() {
        let text = newThought.trimmed
        guard !text.isEmpty, !state.closed else { return }
        withAnimation(VelaMotion.standard) {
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
        let weatherText = tomorrow.weather.map { "\($0.temperature)° · \($0.rainFrom == nil ? $0.summary : "Regen")" }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Morgen, \(PremiumFormat.weekdayLong(tomorrow.date))", trailing: weatherText)
            GroupList {
                if let training = tomorrow.training {
                    previewRow(title: "\(PlannerDayContext.shortTitle(training.title)) · \(PremiumFormat.time(training.start))",
                               subtitle: trainingHint, dot: VelaColor.accentStrain)
                    GroupDivider(inset: VelaSpace.s4 + 20)
                }
                if let first = events.first {
                    previewRow(title: "\(events.count) Termin\(events.count == 1 ? "" : "e")",
                               subtitle: "erster um \(PremiumFormat.time(first.start))" + (tomorrow.firstAway != nil ? " · Abfahrt \(PremiumFormat.time(tomorrow.departure)) eingeplant" : ""),
                               dot: VelaColor.dataNeutral)
                } else {
                    previewRow(title: "Keine Termine", subtitle: "Ein freier Tag im Kalender", dot: VelaColor.dataNeutral)
                }
                GroupDivider(inset: VelaSpace.s4 + 20)
                previewRow(title: "Packliste vorbereitet",
                           subtitle: "\(tomorrow.allEntries.count) Dinge · Los-Check um \(PremiumFormat.time(losCheck))",
                           dot: VelaColor.textSecondary)
            }
        }
    }

    private var trainingHint: String {
        guard let strain = dataStore.strainHistory.last?.strainScore else { return "Genug Schlaf heute macht es leichter" }
        if strain >= 14 { return "Heute war intensiv – Schlaf zählt doppelt" }
        return "Erholung voraussichtlich gut"
    }

    private func previewRow(title: String, subtitle: String, dot: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
            Circle().fill(dot).frame(width: 8, height: 8)
                .alignmentGuide(.firstTextBaseline) { dimension in dimension.height / 2 + 6 }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(subtitle)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, VelaSpace.s4)
        .padding(.vertical, VelaSpace.s3)
        .accessibilityElement(children: .combine)
    }

    // MARK: Abschluss

    private func closeButton(_ plan: SleepPlan) -> some View {
        Button {
            confirmingClose = true
        } label: {
            Text("Tag abschließen")
        }
        .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
        .confirmationDialog("Tag abschließen?", isPresented: $confirmingClose, titleVisibility: .visible) {
            Button("Abschließen") {
                planner.closeDay(day)
                let remaining = plan.bedtime.timeIntervalSinceNow
                onToast(remaining > 60 ? "Gute Nacht – noch \(PremiumFormat.longDuration(remaining)) bis zur Bettzeit" : "Gute Nacht!")
            }
            Button("Noch nicht", role: .cancel) {}
        } message: {
            Text("Danach ist dein Tagesrückblick final und nur noch im Journal zu sehen.")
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
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            SectionCaption(title: "Tagesrückblick", trailing: "Journal") { onOpen(.journal) }
                .cardFrame("plan/screen-journal")
            if let sourceHint {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .orbit, size: 14)
                    Text(sourceHint)
                }
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.accentRecovery)
                .padding(.top, -VelaSpace.s2)
            } else if !state.hasJournalContent, let guidedReview {
                // Noch nichts beantwortet: den Ablauf aus dem Abend-Intro anbieten.
                VelaListGroup {
                    VelaListRow("Geführt beantworten", subtitle: "5 kurze Schritte · 2 min", icon: .sleep,
                                iconColor: VelaColor.accentRecovery, accessory: .chevron) {
                        guidedReview(day, .planner)
                    }
                }
            }
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                Text("Wie war dein Tag?")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                HStack(spacing: VelaSpace.s1) {
                    ForEach(1...5, id: \.self) { mood in
                        moodButton(mood)
                    }
                }
                FlowLayout(spacing: VelaSpace.s2, lineSpacing: VelaSpace.s2) {
                    ForEach(DayReviewFlowView.tagOptions, id: \.self) { tag in
                        IntroChip(title: tag, selected: (state.tags ?? []).contains(tag), color: VelaColor.mood) {
                            planner.update(day) { state in
                                let next = IntroSelection.toggled(state.tags ?? [], tag)
                                state.tags = next.isEmpty ? nil : next
                            }
                        }
                    }
                }
            }
            question("Was lief heute gut?", initial: state.good, id: "good") { text in planner.update(day) { $0.good = text } }
            question("Wofür bist du dankbar?", initial: state.grateful, id: "grateful") { text in planner.update(day) { $0.grateful = text } }
            question("Was nimmst du dir für morgen vor?", initial: state.tomorrow, id: "tomorrow") { text in planner.update(day) { $0.tomorrow = text } }
            Text("→ wird zu deinen Top 3 von morgen")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
        }
    }

    /// Stimmung 1–5: Punkt wächst mit der Stufe, Auswahl mit Chalk-Rand (Stimmung bleibt im Lila-Ton der Abläufe).
    private func moodButton(_ mood: Int) -> some View {
        let isSelected = state.mood == mood
        let dot = CGFloat(8 + mood * 4)
        return Button {
            withAnimation(VelaMotion.standard) { planner.update(day) { $0.mood = mood } }
        } label: {
            VStack(spacing: VelaSpace.s2) {
                Circle()
                    .fill(isSelected ? VelaColor.mood : VelaColor.dataNeutral)
                    .frame(width: dot, height: dot)
                    .frame(height: 30)
                Text(Self.moodWords[mood - 1])
                    .font(VelaFont.caption)
                    .foregroundStyle(isSelected ? VelaColor.textPrimary : VelaColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(isSelected ? VelaColor.bgRaised : VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous).strokeBorder(isSelected ? VelaColor.textPrimary : VelaColor.borderSubtle, lineWidth: isSelected ? 1.5 : 1))
        }
        .buttonStyle(VelaPlainPressStyle())
        .appHaptic(.selection, trigger: isSelected)
        .accessibilityLabel("Stimmung \(Self.moodWords[mood - 1])")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func question(_ title: String, initial: String, id: String, onSave: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(title)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
            DebouncedTextField(placeholder: "Ein, zwei Sätze …", initial: initial, onSave: onSave)
                .id("\(id)-\(CheckInDay.key(day))")
        }
    }
}
