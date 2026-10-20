import SwiftUI

/// Bereich "Planer": folgt dem Tag in vier Phasen (Teil 13) – Morgen (Los-Check, Packliste, Zeitleiste,
/// Top 3, Körper, Notiz), Tag (Als Nächstes, Zeitleiste mit Jetzt-Linie, Top 3, Ausblick), Abend
/// (Abendroutine, Tagesrückblick, Kopf leeren, Vorschau auf morgen) und Nacht (ruhiger Bildschirm).
/// Kein Umschalter mehr: Die Phase ergibt sich aus Weckzeit und Bettzeit (`PlannerPhaseCalculator`).
struct PlannerView: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var preferences: PremiumPreferences
    let trainingNames: [String]
    let scrollToTopToken: Int
    let onToast: (String) -> Void
    let onOpen: (PremiumScreen) -> Void
    /// Schalter "Erinnerung um …" der Abendroutine (früher in der Abend-Karte der Startseite).
    var onToggleReminder: (Bool) -> Void = { _ in }
    /// Teil 12: Pull-to-Refresh am oberen Ende.
    var onRefresh: (() async -> Void)? = nil
    /// Teil 13: "Zeiten ändern" im Hinweis der Phasen-Pille → Einstellungen → Schlaf.
    var onOpenSleepSettings: () -> Void = {}
    /// Sonntagabend: Karte "Woche planen" (Teil 10), solange noch kein Plan übernommen wurde.
    var onPlanWeek: (() -> Void)? = nil
    var weekPlanSubtitle: String = ""
    /// Teil 22: Im Sheet zeichnet das Sheet den Kopf ("Dein Tag", Phasen-Pille, X).
    var showsHeader = true
    /// Teil 22: Aktion "Abschließen" der Tag-Phase (Abend-Intro bzw. Tagesrückblick).
    var onCloseDay: (() -> Void)? = nil
    /// Vela: "Neu planen" im Kopf, sobald der Tag geplant ist ("Tag planen" ab Schritt 2).
    var onReplan: (() -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppSettings.wakeMinutesKey) private var wakeSetting = -1
    @AppStorage(AppSettings.sleepNeedMinutesKey) private var sleepNeedSetting = AppSettings.defaultSleepNeedMinutes

    /// Angezeigte Phase. Ein Wechsel wartet, solange getippt wird oder ein Blatt offen ist (`pending`).
    @State private var shown = PlannerPhaseCalculator.current()
    @State private var pending: PlannerPhaseInfo?
    @State private var keyboardVisible = false
    @State private var busy = false
    @State private var showingPhaseHint = false

    private var plan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }

    private func currentInfo() -> PlannerPhaseInfo {
        PlannerPhaseCalculator.current(now: Date(), plan: plan)
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsHeader {
                header
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.bottom, VelaSpace.s3)
            }
            // Je Phase ein eigener Stapel – beim Wechsel beginnt der neue oben.
            ZStack {
                phaseContent(shown)
                    .id(shown.phase.rawValue + CheckInDay.key(shown.logicalDay))
                    .transition(phaseTransition)
            }
            .environment(\.focusRefresh, onRefresh)
        }
        .onPreferenceChange(PlannerBusyKey.self) { value in
            busy = value
            applyPendingIfPossible()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardVisible = false
            // Erst nach dem Verlassen des Felds wechseln.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { applyPendingIfPossible() }
        }
        .onAppear { refreshPhase(animated: false) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshPhase() }
        }
        .onChange(of: wakeSetting) { _, _ in refreshPhase() }
        .onChange(of: sleepNeedSetting) { _, _ in refreshPhase() }
        .onChange(of: dataStore.historyRevision) { _, _ in refreshPhase() }
        // Zeitgeber auf die nächste Grenze.
        .task(id: shown.until) {
            let wait = shown.until.timeIntervalSinceNow + 1
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            refreshPhase()
        }
        .task {
            planner.carryOverIfNeeded()
            await calendar.refresh(trainingNames: trainingNames)
            await weather.refresh()
        }
    }

    @ViewBuilder
    private func phaseContent(_ info: PlannerPhaseInfo) -> some View {
        switch info.phase {
        case .morning, .day:
            PlannerMorningSection(
                planner: planner, calendar: calendar, weather: weather, dataStore: dataStore,
                preferences: preferences, onToast: onToast, onOpen: onOpen,
                resetToken: scrollToTopToken, mode: info.phase == .day ? .day : .morning, phaseInfo: info,
                onPlanWeek: onPlanWeek, onCloseDay: onCloseDay
            )
        case .evening:
            PlannerEveningSection(
                planner: planner, calendar: calendar, weather: weather, dataStore: dataStore,
                day: info.logicalDay,
                reminderOn: preferences.windDownReminder,
                onToggleReminder: onToggleReminder,
                onToast: onToast, onOpen: onOpen,
                resetToken: scrollToTopToken,
                onPlanWeek: onPlanWeek, weekPlanSubtitle: weekPlanSubtitle
            )
        case .night:
            PlannerNightSection(
                planner: planner, calendar: calendar, weather: weather, dataStore: dataStore,
                info: info
            )
        }
    }

    // MARK: Phasenwechsel

    /// Alte Inhalte gehen nach oben unscharf raus (320 ms), ab 350 ms kommen die neuen von unten (550 ms).
    private var phaseTransition: AnyTransition {
        if reduceMotion { return .opacity.animation(.easeInOut(duration: 0.2)) }
        return .asymmetric(
            insertion: .modifier(active: PhaseSwap(opacity: 0, offset: 10, blur: 4), identity: PhaseSwap(opacity: 1, offset: 0, blur: 0))
                .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.55).delay(0.35)),
            removal: .modifier(active: PhaseSwap(opacity: 0, offset: -6, blur: 3), identity: PhaseSwap(opacity: 1, offset: 0, blur: 0))
                .animation(.easeIn(duration: 0.32))
        )
    }

    private func refreshPhase(animated: Bool = true) {
        let info = currentInfo()
        guard info != shown else {
            pending = nil
            return
        }
        // Gleiche Phase, nur andere Grenzen (z.B. neue Bettzeit): ohne Animation übernehmen.
        if info.phase == shown.phase, Calendar.current.isDate(info.logicalDay, inSameDayAs: shown.logicalDay) {
            shown = info
            pending = nil
            return
        }
        if !animated {
            shown = info
            pending = nil
            return
        }
        pending = info
        applyPendingIfPossible()
    }

    /// Nicht während der Eingabe wechseln: Hat ein Textfeld den Fokus oder ist ein Blatt offen, wartet der
    /// Wechsel, bis das Feld verlassen bzw. das Blatt geschlossen ist.
    private func applyPendingIfPossible() {
        guard let next = pending, !keyboardVisible, !busy else { return }
        pending = nil
        showingPhaseHint = false
        Feedback.play(.soft)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.9)) {
            shown = next
        }
    }

    // MARK: Kopf

    /// Vela-Kopf des Tabs „Tag“: Phase mit Endzeit als Untertitel (Tippen → Hinweis mit „Zeiten ändern“), Titel,
    /// Knöpfe für Routinen/Listen und – wenn geplant – „Neu planen“, dazu AyriAI und Profil.
    private var header: some View {
        VelaTabHeader(title: "Tag", extras: headerExtras) {
            phaseLine
        }
        .cardFrame("plan/screen-routines")
    }

    private var headerExtras: [VelaHeaderExtra] {
        var extras = [VelaHeaderExtra(icon: .settings, label: "Planer-Einstellungen") { onOpen(.routines) }]
        if let onReplan {
            extras.insert(VelaHeaderExtra(icon: .calendar, label: "Tag neu planen", action: onReplan), at: 0)
        }
        return extras
    }

    private var phaseLine: some View {
        let phase = shown.phase
        return Button { showingPhaseHint = true } label: {
            Text("\(phase.label) · bis \(PremiumFormat.time(shown.until))")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .monospacedDigit()
                .frame(minHeight: 20, alignment: .leading)
                .contentShape(Rectangle())
                .id(phase)
                .transition(phaseTransition)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(phase.label) bis \(PremiumFormat.time(shown.until)), Zeiten ansehen")
        .popover(isPresented: $showingPhaseHint, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                Text("Der Planer passt sich deinem Tag an. Abend ab \(PremiumFormat.time(shown.eveningStart)) · Bett \(PremiumFormat.time(shown.bedtime)).")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    showingPhaseHint = false
                    onOpenSleepSettings()
                } label: {
                    HStack(spacing: 4) {
                        Text("Zeiten ändern").font(VelaFont.titleS)
                        VelaIcon(name: .chevronRight, size: 16)
                    }
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            .padding(VelaSpace.s4)
            .frame(width: 280)
            .presentationCompactAdaptation(.popover)
            .presentationBackground(VelaColor.bgOverlay)
        }
    }
}

/// Unschärfe + Versatz + Deckkraft für den Phasenwechsel.
private struct PhaseSwap: ViewModifier {
    let opacity: Double
    let offset: CGFloat
    let blur: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .offset(y: offset)
            .blur(radius: blur)
    }
}

/// Ein Blatt ist im Planer offen – der Phasenwechsel wartet so lange.
struct PlannerBusyKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

// MARK: - Morgen

private struct PlannerMorningSection: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var preferences: PremiumPreferences
    let onToast: (String) -> Void
    let onOpen: (PremiumScreen) -> Void
    /// Erhöhen → zurück zum ersten Bereich (Tab erneut getippt).
    var resetToken: Int = 0

    /// Morgen (Los-Check zuerst) oder Tag (Teil 13: Als Nächstes, Zeitleiste mit Jetzt-Linie, Ausblick).
    enum Mode { case morning, day }
    var mode: Mode = .morning
    var phaseInfo: PlannerPhaseInfo? = nil
    /// Teil 22: Aktionen der Tag-Phase.
    var onPlanWeek: (() -> Void)? = nil
    var onCloseDay: (() -> Void)? = nil

    @State private var showingLosCheck = false
    @State private var showingBrainDump = false
    @State private var confirmingGo = false
    @State private var addingTask = false
    @State private var newTaskTitle = ""
    @State private var editingTask: PlannerTask?
    @State private var editText = ""
    @FocusState private var taskFieldFocused: Bool
    /// Teil 15: eigene Reihenfolge der Bereiche je Phase.
    @ObservedObject private var layouts = LayoutStore.shared
    /// Teil 22: angenommene Blöcke aus "Tag planen" (Zeitleiste, Uhrzeiten der Top 3).
    @ObservedObject private var dayPlans = DayPlanStore.shared
    private var layoutPage: LayoutPage { mode == .day ? .planDay : .planMorning }

    private var state: PlannerDayState { planner.today }
    private var context: PlannerDayContext {
        PlannerDayContext(date: Date(), events: calendar.today, weather: weather.today, routines: planner.routines)
    }
    private var sleepPlan: SleepPlan {
        SleepPlan.make(profile: dataStore.userProfile, sleepHistory: dataStore.sleepHistory, strainHistory: dataStore.strainHistory)
    }

    var body: some View {
        let context = self.context
        let openCount = context.allEntries.filter { state.checks[$0.id.uuidString] != true }.count
        let color = VelaColor.accentRecovery
        // Pulse: durchgehende Scroll-Seite statt Fokus-Spur.
        PulseSectionScroll(
            sections: (mode == .day ? daySections(context: context) : morningSections(context: context, openCount: openCount, color: color))
                .arranged(by: layouts.order(layoutPage)),
            resetToken: resetToken,
            bottomReserve: 48,
            showsLabels: false
        )
        // Teil 15: Langes Drücken → Bereiche dieser Phase anpassen.
        .modifier(LayoutEditPress(page: layoutPage))
        .sheet(isPresented: $showingLosCheck) { losCheckSheet }
        // Teil 22: "Kopf leeren" aus den Aktionen der Tag-Phase.
        .sheet(isPresented: $showingBrainDump) {
            BrainDumpQuickSheet(planner: planner, onToast: onToast)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
        // Offenes Blatt → Phasenwechsel wartet (Teil 13).
        .preference(key: PlannerBusyKey.self, value: showingLosCheck || showingBrainDump)
        .alert("Noch \(openCount) \(openCount == 1 ? "Ding" : "Dinge") offen – trotzdem los?", isPresented: $confirmingGo) {
            Button("Trotzdem los") { depart() }
            Button("Abbrechen", role: .cancel) {}
        }
        .alert("Aufgabe bearbeiten", isPresented: Binding(get: { editingTask != nil }, set: { if !$0 { editingTask = nil } })) {
            TextField("Aufgabe", text: $editText)
            Button("Speichern") {
                if let task = editingTask, !editText.trimmed.isEmpty {
                    planner.update { state in
                        if let index = state.top3.firstIndex(where: { $0.id == task.id }) { state.top3[index].title = editText.trimmed }
                    }
                }
                editingTask = nil
            }
            Button("Abbrechen", role: .cancel) { editingTask = nil }
        }
    }

    private func morningSections(context: PlannerDayContext, openCount: Int, color: Color) -> [FocusSection] {
        // Los-Check (mit Checkliste), Top 3 und "Heute" (Zeitleiste) bilden einen gemeinsamen Bereich.
        var list: [FocusSection] = [
            FocusSection("Heute", color: color) {
                VStack(alignment: .leading, spacing: VelaSpace.s6) {
                    // Erledigter Los-Check verschwindet aus dem Planer.
                    if state.departedAt == nil {
                        losCheckCard(context, openCount: openCount).fadeUp(1)
                    }
                    top3Section.fadeUp(2)
                    timelineCard(context).fadeUp(3)
                }
            }.keyed("heute"),
        ]
        if state.departedAt == nil {
            // Packliste bearbeiten (die Punkte selbst stehen im Los-Check oben).
            list.append(FocusSection("Packliste", color: color) {
                VelaListGroup {
                    VelaListRow("Listen bearbeiten", subtitle: "Immer dabei · Heute zusätzlich kommt automatisch aus deinem Tag",
                                icon: .settings, accessory: .chevron) { onOpen(.routines) }
                }
                .fadeUp(4)
            }.keyed("packliste"))
        }
        if !planner.routines.supplements.isEmpty {
            list.append(FocusSection("Körper", color: color) { bodyCard.fadeUp(6) }.keyed("koerper"))
        }
        list.append(FocusSection("Notiz", color: color) { noteCard.fadeUp(7) }.keyed("notiz"))
        return list
    }

    // MARK: Los-Check

    /// Fokus-Block: „Los-Check · Abfahrt 10:10 zum Brunch“, Countdown groß, „2 von 4“, Checkliste mit Begründungen
    /// (Training, Regen …) und „Alles dabei – los“. Chalk-Rand, solange die Abfahrt weniger als eine Stunde entfernt ist.
    private func losCheckCard(_ context: PlannerDayContext, openCount: Int) -> some View {
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        return TimelineView(.everyMinute) { timeline in
            let soon = context.departure.timeIntervalSince(timeline.date) < 3600
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Los-Check · Abfahrt \(PremiumFormat.time(context.departure))" + departureTarget(context))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(2)
                    Spacer(minLength: VelaSpace.s2)
                    Text("\(done) von \(entries.count)")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(PlannerCountdown.text(to: context.departure, now: timeline.date))
                        .font(VelaFont.titleL)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer(minLength: 0)
                    InfoButton(info: .departure, size: 28)
                }
                if let today = weather.today, today.rainFrom == nil {
                    Text(weatherText(today))
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                VStack(spacing: 0) {
                    ForEach(entries, id: \.id) { entry in
                        packRow(entry)
                            .padding(.horizontal, -VelaSpace.s4)
                    }
                }
                Button {
                    if openCount > 0 { confirmingGo = true } else { depart() }
                } label: {
                    Text(openCount == 0 ? "Alles dabei – los geht’s" : "Los")
                }
                .buttonStyle(VelaButtonStyle(openCount == 0 ? .primary : .secondary, fullWidth: true))
            }
            .padding(VelaSpace.s5)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                    .strokeBorder(soon ? VelaColor.textPrimary : VelaColor.borderSubtle, lineWidth: soon ? 1.5 : 1)
            )
        }
    }

    /// " zum Brunch": erster Termin mit Ort nach der Abfahrt.
    private func departureTarget(_ context: PlannerDayContext) -> String {
        guard let event = context.timedEvents.first(where: { $0.kind == .meeting && $0.start >= context.departure }) else { return "" }
        return " zum " + PlannerDayContext.shortTitle(event.title)
    }

    private func weatherText(_ weather: DayWeather) -> String {
        if let rain = weather.rainFrom {
            return "\(weather.temperature)° · Regen ab \(Calendar.current.component(.hour, from: rain)) Uhr"
        }
        return "\(weather.temperature)° · \(weather.summary)"
    }

    @ViewBuilder
    private func packSection(_ context: PlannerDayContext) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Immer dabei", trailing: "Listen bearbeiten") { onOpen(.routines) }
            GroupList {
                ForEach(Array(context.alwaysEntries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { GroupDivider() }
                    packRow(entry)
                }
            }
            if !context.extraEntries.isEmpty {
                SectionCaption(title: "Heute zusätzlich", trailing: "automatisch aus deinem Tag")
                GroupList {
                    ForEach(Array(context.extraEntries.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { GroupDivider() }
                        packRow(entry)
                    }
                }
            }
        }
    }

    private func packRow(_ entry: PlannerDayContext.PackEntry) -> some View {
        let key = entry.item.id.uuidString
        let isPhone = entry.item.icon == "iphone" || entry.item.label.lowercased() == "handy"
        let battery = isPhone ? DeviceBattery.percent.map { "Akku \($0) %" } : nil
        return CheckRow(
            isDone: state.checks[key] == true,
            title: entry.item.label,
            subtitle: entry.item.subtitle ?? battery,
            pill: entry.reason
        ) {
            planner.update { $0.checks[key] = !($0.checks[key] ?? false) }
        }
    }

    private func goButton(openCount: Int) -> some View {
        Button {
            if openCount > 0 { confirmingGo = true } else { depart() }
        } label: {
            Text("Alles dabei – los geht’s")
        }
        .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
    }

    private func depart() {
        withAnimation(VelaMotion.standard) { planner.update { $0.departedAt = Date() } }
        showingLosCheck = false
        onToast("Schönen Tag!")
    }

    // MARK: Zeitleiste

    private struct TimelineEntry: Identifiable {
        let id: String
        let start: Date
        let end: Date?
        let title: String
        let subtitle: String?
        let color: Color
        /// Teil 22: Los-Zeit bei Terminen mit Ort (solange sie bevorsteht).
        var leaveAt: Date? = nil
        /// Schlafenszeit: hohler Punkt.
        var hollow = false
    }

    private func timelineEntries(_ context: PlannerDayContext) -> [TimelineEntry] {
        var entries = context.timedEvents.map { event -> TimelineEntry in
            var subtitle = event.location
            if event.kind == .training, let recovery = dataStore.recoveryHistory.last?.recoveryScore,
               Calendar.current.isDateInToday(dataStore.recoveryHistory.last?.date ?? .distantPast) {
                subtitle = "Erholung heute \(Int(recovery.rounded())) %"
            }
            let leaveAt = event.kind == .meeting
                ? event.start.addingTimeInterval(-Double(planner.routines.commuteMinutes) * 60) : nil
            return TimelineEntry(id: event.id, start: event.start, end: event.end, title: event.title, subtitle: subtitle,
                                 color: event.kind == .training ? VelaColor.accentStrain : VelaColor.dataNeutral, leaveAt: leaveAt)
        }
        // Teil 22: angenommene Vorschläge (Fokuszeit, Essen, Routinen) aus "Tag planen".
        for block in dayPlans.plan(for: Date()).blocks ?? [] where block.accepted {
            entries.append(TimelineEntry(
                id: "block-" + block.id.uuidString, start: block.start, end: block.end,
                title: block.title, subtitle: nil, color: VelaColor.accentRecovery
            ))
        }
        let plan = sleepPlan
        if Calendar.current.isDateInToday(plan.bedtime) || plan.bedtime > Date() {
            entries.append(TimelineEntry(
                id: "sleep", start: plan.bedtime, end: nil, title: "Bett",
                subtitle: "Wecker \(PremiumFormat.time(plan.wake)) · Bedarf \(PremiumFormat.duration(plan.need)) h",
                color: VelaColor.textSecondary, hollow: true
            ))
        }
        return entries.sorted { $0.start < $1.start }
    }

    /// „Heute“: Uhrzeit links, senkrechte Linie mit Punkten (Termin neutral, Fokuszeit Tide, Training Ember,
    /// Bett hohl), Jetzt-Linie in Chalk.
    private func timelineCard(_ context: PlannerDayContext) -> some View {
        let entries = timelineEntries(context)
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Heute", trailing: "Kalender") {
                if let url = URL(string: "calshow://") { UIApplication.shared.open(url) }
            }
            if calendar.access == .denied {
                calendarAccessRow
            }
            TimelineView(.everyMinute) { timeline in
                timelineList(entries, now: timeline.date)
            }
        }
    }

    private var calendarAccessRow: some View {
        VelaListGroup {
            VelaListRow("Kalenderzugriff erlauben", subtitle: "um Termine zu sehen", icon: .calendar, accessory: .chevron) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }

    @ViewBuilder
    private func timelineList(_ entries: [TimelineEntry], now: Date) -> some View {
        let nowIndex = entries.firstIndex { $0.start > now } ?? entries.count
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                if index == nowIndex { nowLine(now) }
                timelineRow(entry, isPast: (entry.end ?? entry.start) < now, compactPast: mode == .day, now: now)
            }
            if nowIndex == entries.count { nowLine(now) }
        }
        .background(alignment: .leading) {
            Rectangle()
                .fill(VelaColor.borderDefault)
                .frame(width: 1)
                .padding(.leading, 56 + 7)
        }
    }

    private func nowLine(_ now: Date) -> some View {
        HStack(spacing: 0) {
            Text(PremiumFormat.time(now))
                .font(VelaFont.label)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 56, alignment: .leading)
            Circle().fill(VelaColor.textPrimary).frame(width: 10, height: 10)
                .padding(.leading, 2)
            Rectangle().fill(VelaColor.textPrimary).frame(height: 1.5)
                .padding(.leading, VelaSpace.s3)
        }
        .frame(minHeight: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Jetzt, \(PremiumFormat.time(now))")
    }

    /// `compactPast` (Tag-Phase): Vergangenes blass, ohne Untertitel und mit Haken statt Endzeit.
    private func timelineRow(_ entry: TimelineEntry, isPast: Bool, compactPast: Bool = false, now: Date = Date()) -> some View {
        let compact = isPast && compactPast
        let duration: String? = entry.end.flatMap { Self.durationText($0.timeIntervalSince(entry.start)) }
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(PremiumFormat.time(entry.start))
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textSecondary)
                .frame(width: 56, alignment: .leading)
            Group {
                if entry.hollow {
                    Circle().strokeBorder(VelaColor.textSecondary, lineWidth: 1.5)
                } else {
                    Circle().fill(entry.color)
                }
            }
            .frame(width: 8, height: 8)
            .padding(.leading, 3)
            .alignmentGuide(.firstTextBaseline) { dimension in dimension.height / 2 + 6 }
            VStack(alignment: .leading, spacing: 2) {
                (Text(entry.title).foregroundColor(VelaColor.textPrimary)
                 + Text(duration.map { text in " · " + text } ?? "").foregroundColor(VelaColor.textSecondary))
                    .font(VelaFont.bodyL)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle = entry.subtitle, !compact {
                    Text(subtitle)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, VelaSpace.s4)
            Spacer(minLength: VelaSpace.s2)
            if compact {
                VelaIcon(name: .check, size: 14)
                    .foregroundStyle(VelaColor.textTertiary)
            } else if let leave = entry.leaveAt, leave > now {
                Text("Los \(PremiumFormat.time(leave))")
                    .font(VelaFont.label)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.stateLowText)
            }
        }
        .padding(.vertical, VelaSpace.s3)
        .opacity(isPast ? (compactPast ? 0.42 : 0.55) : 1)
        .accessibilityElement(children: .combine)
    }

    /// "2 h", "45 min", "1:30 h".
    private static func durationText(_ seconds: TimeInterval) -> String? {
        let minutes = Int((seconds / 60).rounded())
        guard minutes > 0 else { return nil }
        if minutes < 60 { return "\(minutes) min" }
        if minutes % 60 == 0 { return "\(minutes / 60) h" }
        return String(format: "%d:%02d h", minutes / 60, minutes % 60)
    }

    // MARK: Top 3

    private var top3Section: some View {
        let tasks = state.top3
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Top 3 heute", trailing: "+ Hinzufügen") {
                withAnimation(VelaMotion.standard) { addingTask = true }
                taskFieldFocused = true
            }
            if let focus = preferences.activeWeekFocus() {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .goal, size: 14)
                    Text("Wochenfokus: \(focus)")
                        .lineLimit(1)
                }
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            }
            GroupList {
                if tasks.isEmpty && !addingTask {
                    Text("Was sind heute deine drei wichtigsten Dinge?")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(VelaSpace.s4)
                }
                ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 { GroupDivider() }
                    taskRow(task)
                }
                if addingTask {
                    if !tasks.isEmpty { GroupDivider() }
                    HStack(spacing: VelaSpace.s3) {
                        TextField("Neue Aufgabe", text: $newTaskTitle)
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textPrimary)
                            .tint(VelaColor.focusRing)
                            .focused($taskFieldFocused)
                            .submitLabel(.done)
                            .onSubmit(addTask)
                        Button("Hinzufügen", action: addTask)
                            .buttonStyle(VelaButtonStyle(.secondary, size: .small))
                    }
                    .padding(.horizontal, VelaSpace.s4)
                    .frame(minHeight: 56)
                }
            }
            if tasks.count > 3 {
                HStack(spacing: VelaSpace.s3) {
                    Text("Fokus auf drei – der Rest wandert nach morgen?")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    Button("Verschieben") {
                        for task in tasks.dropFirst(3) where !task.done { planner.moveTaskToTomorrow(task) }
                        onToast("Für morgen gemerkt")
                    }
                    .buttonStyle(VelaButtonStyle(.tertiary, size: .small))
                }
            }
        }
    }

    private func taskRow(_ task: PlannerTask) -> some View {
        CheckRow(
            isDone: task.done,
            title: task.title,
            subtitle: taskSubtitle(task)
        ) {
            planner.update { state in
                if let index = state.top3.firstIndex(where: { $0.id == task.id }) {
                    state.top3[index].done.toggle()
                    state.top3[index].doneAt = state.top3[index].done ? Date() : nil
                }
            }
        }
        .contextMenu {
            Button { editText = task.title; editingTask = task } label: { Label("Bearbeiten", systemImage: "pencil") }
            Button { planner.moveTaskToTomorrow(task); onToast("Auf morgen verschoben") } label: { Label("Auf morgen", systemImage: "arrow.right") }
            Button(role: .destructive) {
                planner.update { $0.top3.removeAll { $0.id == task.id } }
            } label: { Label("Löschen", systemImage: "trash") }
        }
    }

    // MARK: Tag (Teil 13)

    /// Tag-Phase: Als Nächstes, Top 3, Zeitleiste mit Jetzt-Linie, Aktionen, Körper, Notiz (+ offener Los-Check), Ausblick.
    private func daySections(context: PlannerDayContext) -> [FocusSection] {
        let color = VelaColor.accentRecovery
        var list: [FocusSection] = [
            FocusSection("Als Nächstes", color: color, standalone: true) { dayHeroCard(context).fadeUp(1) }.keyed("jetzt"),
            FocusSection("Top 3", color: color) { top3Section.fadeUp(2) }.keyed("top3"),
            FocusSection("Heute", color: color) { timelineCard(context).fadeUp(3) }.keyed("heute"),
            FocusSection("Aktionen", color: color) {
                PlannerActionsRow(
                    onBrainDump: { showingBrainDump = true },
                    onPlanWeek: onPlanWeek,
                    onRoutines: { onOpen(.routines) },
                    onCloseDay: onCloseDay
                )
                .fadeUp(4)
            }.keyed("aktionen"),
        ]
        if !planner.routines.supplements.isEmpty {
            list.append(FocusSection("Körper", color: color) { bodyCard.fadeUp(4) }.keyed("koerper"))
        }
        list += [
            FocusSection("Notiz", color: color) {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    if state.departedAt == nil {
                        morningSummaryRow.fadeUp(5)
                    }
                    noteCard.fadeUp(6)
                }
            }.keyed("notiz"),
            FocusSection("Ausblick", color: color) { outlookCard.fadeUp(7) }.keyed("ausblick"),
        ]
        return list
    }

    /// Nächster Termin oder nächstes Training, das noch nicht vorbei ist.
    private func nextEvent(_ context: PlannerDayContext, now: Date) -> PlannerEvent? {
        context.timedEvents.filter { $0.end > now }.min { $0.start < $1.start }
    }

    /// Teil 22 · "Als Nächstes": Termin mit Countdown bzw. „Jetzt · bis …“, Los-Zeit (Termine mit Ort) und Wetter.
    private func dayHeroCard(_ context: PlannerDayContext) -> some View {
        TimelineView(.everyMinute) { timeline in
            let now = timeline.date
            let next = nextEvent(context, now: now)
            VelaCard {
                VStack(alignment: .leading, spacing: VelaSpace.s1) {
                    if let next {
                        Text(next.start <= now
                             ? "Jetzt · bis \(PremiumFormat.time(next.end))"
                             : "Als Nächstes · \(PlannerCountdown.text(to: next.start, now: now))")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                        Text("\(PremiumFormat.time(next.start)) \(next.title)")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = heroDetail(next, context: context, now: now) {
                            Text(detail)
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                                .lineLimit(1)
                        }
                    } else {
                        Text("Als Nächstes")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                        Text("Nichts mehr geplant")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("Bett um \(PremiumFormat.time(sleepPlan.bedtime))")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }
            }
        }
    }

    /// "Los 13:50 · 14° trocken" (Los-Zeit nur bei Terminen mit Ort, die noch bevorstehen).
    private func heroDetail(_ event: PlannerEvent, context: PlannerDayContext, now: Date) -> String? {
        var parts: [String] = []
        if event.kind == .meeting {
            let leave = event.start.addingTimeInterval(-Double(planner.routines.commuteMinutes) * 60)
            if leave > now {
                parts.append("Los \(PremiumFormat.time(leave))")
                if let mode = planner.routines.commuteMode { parts.append(mode.label) }
            }
        }
        if let today = weather.today { parts.append(NextUpState.weatherText(today)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "Los-Check nachholen" (Tag-Phase), solange "Los" noch nicht gedrückt wurde – danach verschwindet die Zeile.
    private var morningSummaryRow: some View {
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        return VelaListGroup {
            VelaListRow("Los-Check nachholen", subtitle: "\(done) von \(entries.count) dabei", icon: .check, accessory: .chevron) {
                showingLosCheck = true
            }
        }
    }

    /// Ausblick auf den Abend (nicht tippbar).
    private var outlookCard: some View {
        let plan = sleepPlan
        let start = phaseInfo?.eveningStart ?? plan.bedtime.addingTimeInterval(-3 * 3600)
        let steps = planner.routines.evening.count
        return VelaCard {
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .sleep, size: 22)
                    .foregroundStyle(VelaColor.accentRecovery)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ab \(PremiumFormat.time(start)) · Abendroutine & Rückblick")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("\(steps) Punkt\(steps == 1 ? "" : "e") · Bett um \(PremiumFormat.time(plan.bedtime)) · Wecker \(PremiumFormat.time(plan.wake))")
                        .font(VelaFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Los-Check als Blatt (in der Tag-Phase nachholen).
    private var losCheckSheet: some View {
        let context = self.context
        let openCount = context.allEntries.filter { state.checks[$0.id.uuidString] != true }.count
        return ScrollView {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                losCheckCard(context, openCount: openCount)
                SectionCaption(title: "Listen", trailing: "bearbeiten") { onOpen(.routines) }
            }
            .padding(VelaLayout.margin)
            .padding(.top, VelaSpace.s3)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(VelaColor.bgRaised)
    }

    private func taskSubtitle(_ task: PlannerTask) -> String? {
        // Teil 22: geplante Uhrzeit aus "Tag planen".
        let planned = dayPlans.plan(for: Date()).block(forTask: task.id).map { "geplant \(PremiumFormat.time($0.start))" }
        if mode == .day {
            if task.done { return task.doneAt.map { "erledigt \(PremiumFormat.time($0))" } ?? "erledigt" }
            return planned ?? "noch offen"
        }
        if let planned { return planned }
        return task.fromYesterday ? "aus gestern Abend übernommen" : nil
    }

    private func addTask() {
        let title = newTaskTitle.trimmed
        guard !title.isEmpty else {
            withAnimation(VelaMotion.standard) { addingTask = false }
            return
        }
        withAnimation(VelaMotion.standard) {
            planner.update { $0.top3.append(PlannerTask(title: title)) }
            newTaskTitle = ""
            addingTask = false
        }
    }

    // MARK: Körper & Notiz

    /// Supplements des Tages (nur sichtbar, wenn in den Routinen welche angelegt sind).
    private var bodyCard: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Für deinen Körper")
            GroupList {
                ForEach(Array(planner.routines.supplements.enumerated()), id: \.element.id) { index, supplement in
                    if index > 0 { GroupDivider() }
                    supplementRow(supplement)
                }
            }
        }
    }

    private func supplementRow(_ supplement: Supplement) -> some View {
        let key = supplement.id.uuidString
        return CheckRow(isDone: state.supplements[key] == true, title: supplement.label,
                        subtitle: supplement.morning ? nil : "abends") {
            planner.update { $0.supplements[key] = !($0.supplements[key] ?? false) }
        }
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            SectionCaption(title: "Notiz für heute")
            DebouncedTextField(placeholder: "Was willst du heute nicht vergessen?", initial: state.note, minHeight: 96) { text in
                planner.update { $0.note = text }
            }
            .id("note-" + CheckInDay.key(Date()))
        }
    }
}
