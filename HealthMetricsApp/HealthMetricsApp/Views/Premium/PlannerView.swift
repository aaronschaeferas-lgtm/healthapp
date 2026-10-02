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
            header
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .fadeUp(0)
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
                resetToken: scrollToTopToken, mode: info.phase == .day ? .day : .morning, phaseInfo: info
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
                info: info, onToast: onToast, onOpen: onOpen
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

    /// Kopf: Datum · Uhrzeit mit Einstellungen-Knopf (Zahnrad → Listen & Routinen), darunter Titel der Phase
    /// und rechts die Phasen-Pille (nicht umschaltbar, Tippen zeigt einen Hinweis).
    private var header: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text(Self.caption(context.date))
                        .font(AppPalette.font(13, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                    Spacer()
                    Button { onOpen(.routines) } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.06), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .accessibilityLabel("Planer-Einstellungen")
                    .cardFrame("plan/screen-routines")
                }
                // Titel und Pille wechseln mit dem ersten Element (übereinander, damit nichts springt).
                ZStack {
                HStack(alignment: .center, spacing: 12) {
                    Text(shown.phase.title)
                        .font(AppPalette.font(30, .bold))
                        .tracking(-0.75)
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    phasePill
                }
                .id(shown.phase)
                .transition(phaseTransition)
                }
            }
            .padding(.top, 4)
        }
    }

    private var phasePill: some View {
        let phase = shown.phase
        return Button { showingPhaseHint = true } label: {
            HStack(spacing: 7) {
                Image(systemName: phase.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(phase.color)
                Text(phase.label)
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("bis \(PremiumFormat.time(shown.until))")
                    .font(AppPalette.font(12, .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(phase.color.opacity(0.09), in: Capsule())
            .overlay(Capsule().strokeBorder(phase.color.opacity(0.22), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("\(phase.label) bis \(PremiumFormat.time(shown.until))")
        .popover(isPresented: $showingPhaseHint, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Der Planer passt sich deinem Tag an. Abend ab \(PremiumFormat.time(shown.eveningStart)) · Bett \(PremiumFormat.time(shown.bedtime)).")
                    .font(AppPalette.font(14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    showingPhaseHint = false
                    onOpenSleepSettings()
                } label: {
                    HStack(spacing: 4) {
                        Text("Zeiten ändern").font(AppPalette.font(14, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(phase.color)
                    .frame(minHeight: 36)
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .frame(width: 280)
            .presentationCompactAdaptation(.popover)
            .presentationBackground(.ultraThinMaterial)
        }
    }

    private static func caption(_ date: Date) -> String {
        "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date)) · \(PremiumFormat.time(date))"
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

    @State private var showingLosCheck = false
    @State private var showingMorningSummary = false
    @State private var confirmingGo = false
    @State private var addingTask = false
    @State private var newTaskTitle = ""
    @State private var editingTask: PlannerTask?
    @State private var editText = ""
    @FocusState private var taskFieldFocused: Bool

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
        let color = AppPalette.accentCoral
        FocusStackView(
            sections: mode == .day ? daySections(context: context) : morningSections(context: context, openCount: openCount, color: color),
            resetToken: resetToken
        )
        .sheet(isPresented: $showingLosCheck) { losCheckSheet }
        .sheet(isPresented: $showingMorningSummary) { morningSummarySheet }
        // Offenes Blatt → Phasenwechsel wartet (Teil 13).
        .preference(key: PlannerBusyKey.self, value: showingLosCheck || showingMorningSummary)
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
        // Los-Check, "Heute" (Zeitleiste) und Top 3 bilden einen gemeinsamen Bereich; die Packliste folgt.
        var list: [FocusSection] = [
            FocusSection("Heute", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    if let departedAt = state.departedAt {
                        doneRow(departedAt).fadeUp(1)
                    } else {
                        losCheckCard(context).fadeUp(1)
                    }
                    timelineCard(context).fadeUp(2)
                    top3Section.fadeUp(3)
                }
            },
        ]
        if state.departedAt == nil {
            list.append(FocusSection("Packliste", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    packSection(context).fadeUp(4)
                    goButton(openCount: openCount).fadeUp(5)
                }
            })
        }
        list.append(FocusSection("Körper", color: color) { bodyCard.fadeUp(6) })
        list.append(FocusSection("Notiz", color: color) { noteCard.fadeUp(7) })
        return list
    }

    // MARK: Los-Check

    private func losCheckCard(_ context: PlannerDayContext) -> some View {
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 18) {
                ProgressRing(done: done, total: entries.count, color: AppPalette.accentCoral, caption: "dabei")
                VStack(alignment: .leading, spacing: 4) {
                    PremiumLabel(text: "Los-Check", color: AppPalette.accentCoral, size: 11)
                    Text("Abfahrt \(PremiumFormat.time(context.departure))")
                        .font(AppPalette.font(22, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    TimelineView(.everyMinute) { timeline in
                        Text(Self.countdown(to: context.departure, now: timeline.date))
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.accentCoral)
                    }
                }
                Spacer(minLength: 0)
            }
            .overlay(alignment: .topTrailing) {
                InfoButton(info: .departure, size: 28)
                    .offset(x: 8, y: -8)
            }
            FlowLayout(spacing: 8, lineSpacing: 8) {
                if let today = weather.today {
                    chip(icon: today.symbol, color: AppPalette.accentBlue, text: weatherText(today))
                }
                if let training = context.training {
                    chip(icon: "dumbbell", color: AppPalette.fillSuccess, text: "\(PlannerDayContext.shortTitle(training.title)) · \(PremiumFormat.time(training.start))")
                }
                if !context.timedEvents.isEmpty {
                    chip(icon: "calendar", color: AppPalette.age, text: "\(context.timedEvents.count) Termin\(context.timedEvents.count == 1 ? "" : "e")")
                }
            }
        }
        .padding(22)
        .background(
            LinearGradient(colors: [AppPalette.accentCoral.opacity(0.12), AppPalette.age.opacity(0.04), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.accentCoral.opacity(0.18), lineWidth: 1))
    }

    static func countdown(to date: Date, now: Date) -> String {
        let remaining = date.timeIntervalSince(now)
        if remaining > 60 { return "in \(PremiumFormat.longDuration(remaining))" }
        if remaining > -60 { return "jetzt" }
        return "vor \(PremiumFormat.longDuration(-remaining))"
    }

    private func weatherText(_ weather: DayWeather) -> String {
        if let rain = weather.rainFrom {
            return "\(weather.temperature)° · Regen ab \(Calendar.current.component(.hour, from: rain)) Uhr"
        }
        return "\(weather.temperature)° · \(weather.summary)"
    }

    private func chip(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
            Text(text)
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(AppPalette.textPrimary)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .background(Color.white.opacity(0.06), in: Capsule())
    }

    private func doneRow(_ date: Date) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(AppPalette.accentCoral)
            Text("Los-Check erledigt · \(PremiumFormat.time(date))")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            Button("Öffnen") {
                withAnimation(.premium(0.4)) { planner.update { $0.departedAt = nil } }
            }
            .font(AppPalette.font(14, .bold))
            .foregroundStyle(AppPalette.accentCoral)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 60)
        .background(AppPalette.accentCoral.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(AppPalette.accentCoral.opacity(0.18), lineWidth: 1))
    }

    @ViewBuilder
    private func packSection(_ context: PlannerDayContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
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
            accent: AppPalette.fillSuccess,
            icon: entry.item.icon,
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
            HStack(spacing: 10) {
                Image(systemName: "checkmark").font(.system(size: 15, weight: .bold))
                Text("Alles dabei – los geht's").font(AppPalette.font(17, .bold))
            }
            .foregroundStyle(AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private func depart() {
        withAnimation(.premium(0.45)) { planner.update { $0.departedAt = Date() } }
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
    }

    private func timelineEntries(_ context: PlannerDayContext) -> [TimelineEntry] {
        var entries = context.timedEvents.map { event -> TimelineEntry in
            var subtitle = event.location
            if event.kind == .training, let recovery = dataStore.recoveryHistory.last?.recoveryScore,
               Calendar.current.isDateInToday(dataStore.recoveryHistory.last?.date ?? .distantPast) {
                subtitle = "Erholung heute \(Int(recovery.rounded())) %"
            }
            return TimelineEntry(id: event.id, start: event.start, end: event.end, title: event.title, subtitle: subtitle, color: PlannerDayContext.color(for: event))
        }
        let plan = sleepPlan
        if Calendar.current.isDateInToday(plan.bedtime) || plan.bedtime > Date() {
            entries.append(TimelineEntry(
                id: "sleep", start: plan.bedtime, end: nil, title: "Schlafenszeit",
                subtitle: "Bedarf \(PremiumFormat.duration(plan.need)) h · Wecker \(PremiumFormat.time(plan.wake))",
                color: AppPalette.accentBlue
            ))
        }
        return entries.sorted { $0.start < $1.start }
    }

    private func timelineCard(_ context: PlannerDayContext) -> some View {
        let entries = timelineEntries(context)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Heute")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button {
                    if let url = URL(string: "calshow://") { UIApplication.shared.open(url) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar").font(.system(size: 13))
                        Text("Kalender").font(AppPalette.font(13.5, .medium))
                    }
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            if calendar.access == .denied {
                calendarAccessRow
            }
            TimelineView(.everyMinute) { timeline in
                timelineList(entries, now: timeline.date)
            }
        }
        .playfulCard()
    }

    private var calendarAccessRow: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar.badge.exclamationmark").foregroundStyle(AppPalette.age)
                Text("Kalenderzugriff erlauben, um Termine zu sehen")
                    .font(AppPalette.font(13.5, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(AppPalette.textMuted)
            }
            .subTile(padding: 12)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func timelineList(_ entries: [TimelineEntry], now: Date) -> some View {
        let nowIndex = entries.firstIndex { $0.start > now } ?? entries.count
        VStack(spacing: 10) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                if index == nowIndex { nowLine(now) }
                timelineRow(entry, isPast: (entry.end ?? entry.start) < now, compactPast: mode == .day)
            }
            if nowIndex == entries.count { nowLine(now) }
        }
    }

    private func nowLine(_ now: Date) -> some View {
        HStack(spacing: 10) {
            Text(PremiumFormat.time(now))
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.accentRed)
                .frame(width: 48, alignment: .leading)
            Circle().fill(AppPalette.accentRed).frame(width: 8, height: 8)
            Rectangle().fill(AppPalette.accentRed.opacity(0.6)).frame(height: 1)
        }
    }

    /// `compactPast` (Tag-Phase): Vergangenes mit 42 % Deckkraft, ohne Untertitel und mit Häkchen statt Endzeit.
    private func timelineRow(_ entry: TimelineEntry, isPast: Bool, compactPast: Bool = false) -> some View {
        let compact = isPast && compactPast
        return HStack(alignment: .top, spacing: 10) {
            Text(PremiumFormat.time(entry.start))
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(width: 48, alignment: .leading)
                .padding(.top, 14)
            HStack(alignment: .top, spacing: 12) {
                Capsule().fill(entry.color).frame(width: 3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle = entry.subtitle, !compact {
                        Text(subtitle)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                if compact {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                } else if let end = entry.end {
                    Text(PremiumFormat.time(end))
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(entry.color.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .opacity(isPast ? (compactPast ? 0.42 : 0.55) : 1)
    }

    // MARK: Top 3

    private var top3Section: some View {
        let tasks = state.top3
        return VStack(alignment: .leading, spacing: 10) {
            if let focus = preferences.weekFocus {
                HStack(spacing: 6) {
                    Image(systemName: "scope").font(.system(size: 11, weight: .bold))
                    Text("Wochenfokus: \(focus)")
                        .font(AppPalette.font(12.5, .bold))
                        .lineLimit(1)
                }
                .foregroundStyle(AppPalette.accentBlue)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(AppPalette.accentBlue.opacity(0.1), in: Capsule())
            }
            SectionCaption(title: "Top 3 für heute", trailing: "+ Aufgabe") {
                withAnimation(.premium(0.3)) { addingTask = true }
                taskFieldFocused = true
            }
            GroupList {
                if tasks.isEmpty && !addingTask {
                    Text("Was sind heute deine drei wichtigsten Dinge?")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .padding(16)
                }
                ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 { GroupDivider() }
                    taskRow(task)
                }
                if addingTask {
                    if !tasks.isEmpty { GroupDivider() }
                    HStack(spacing: 10) {
                        TextField("Neue Aufgabe", text: $newTaskTitle)
                            .font(AppPalette.font(15.5, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .focused($taskFieldFocused)
                            .submitLabel(.done)
                            .onSubmit(addTask)
                        Button("Hinzufügen", action: addTask)
                            .font(AppPalette.font(14, .bold))
                            .foregroundStyle(AppPalette.age)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 58)
                }
            }
            if tasks.count > 3 {
                HStack(spacing: 10) {
                    Text("Fokus auf drei – der Rest wandert nach morgen?")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                    Spacer()
                    Button("Verschieben") {
                        for task in tasks.dropFirst(3) where !task.done { planner.moveTaskToTomorrow(task) }
                        onToast("Für morgen gemerkt")
                    }
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(AppPalette.age)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func taskRow(_ task: PlannerTask) -> some View {
        CheckRow(
            isDone: task.done,
            accent: AppPalette.age,
            icon: "pencil",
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

    /// Tag-Phase: Als Nächstes, Zeitleiste mit Jetzt-Linie, Top 3, Körper, Heute Morgen + Notiz, Ausblick.
    private func daySections(context: PlannerDayContext) -> [FocusSection] {
        let color = AppPalette.fillSuccess
        return [
            FocusSection("Jetzt", color: color) { dayHeroCard(context).fadeUp(1) },
            FocusSection("Heute", color: color) { timelineCard(context).fadeUp(2) },
            FocusSection("Top 3", color: color) { top3Section.fadeUp(3) },
            FocusSection("Körper", color: color) { bodyCard.fadeUp(4) },
            FocusSection("Notiz", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    morningSummaryRow.fadeUp(5)
                    noteCard.fadeUp(6)
                }
            },
            FocusSection("Ausblick", color: color) { outlookCard.fadeUp(7) },
        ]
    }

    /// Nächster Termin oder nächstes Training, das noch nicht vorbei ist.
    private func nextEvent(_ context: PlannerDayContext, now: Date) -> PlannerEvent? {
        context.timedEvents.filter { $0.end > now }.min { $0.start < $1.start }
    }

    private func dayHeroCard(_ context: PlannerDayContext) -> some View {
        let tasks = state.top3
        let goalLiters = Double(planner.routines.waterGoalMl) / 1000
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ProgressRing(done: tasks.filter(\.done).count, total: tasks.count, color: AppPalette.fillSuccess, caption: "Top 3")
                TimelineView(.everyMinute) { timeline in
                    VStack(alignment: .leading, spacing: 4) {
                        PremiumLabel(text: "Als Nächstes", color: AppPalette.fillSuccess, size: 11)
                        if let next = nextEvent(context, now: timeline.date) {
                            Text("\(PlannerDayContext.shortTitle(next.title)) \(PremiumFormat.time(next.start))")
                                .font(AppPalette.font(20, .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(next.start <= timeline.date ? "läuft gerade" : Self.countdown(to: next.start, now: timeline.date))
                                .font(AppPalette.font(14.5, .bold))
                                .foregroundStyle(AppPalette.fillSuccess)
                        } else {
                            Text("Nichts mehr geplant")
                                .font(AppPalette.font(20, .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("Bett um \(PremiumFormat.time(sleepPlan.bedtime))")
                                .font(AppPalette.font(14.5, .bold))
                                .foregroundStyle(AppPalette.fillSuccess)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            FlowLayout(spacing: 8, lineSpacing: 8) {
                if let departedAt = state.departedAt {
                    chip(icon: "checkmark", color: AppPalette.fillSuccess, text: "Los-Check \(PremiumFormat.time(departedAt))")
                }
                chip(icon: "drop", color: AppPalette.accentBlue,
                     text: "\(PremiumFormat.fix(Double(state.waterGlasses) * 0.25, 1)) / \(PremiumFormat.fix(goalLiters, 1)) l")
                if let today = weather.today {
                    chip(icon: today.symbol, color: AppPalette.accentBlue, text: today.rainFrom.map { "Regen ab \(Calendar.current.component(.hour, from: $0)) Uhr" } ?? "\(today.temperature)° · \(today.summary)")
                }
            }
        }
        .padding(22)
        .background(
            LinearGradient(colors: [AppPalette.fillSuccess.opacity(0.12), AppPalette.accentBlue.opacity(0.04), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.18), lineWidth: 1))
    }

    /// "Heute Morgen": Zusammenfassung des Los-Checks (öffnet die Antworten), sonst "Los-Check nachholen".
    private var morningSummaryRow: some View {
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        let departed = state.departedAt
        let accent = departed == nil ? AppPalette.accentCoral : AppPalette.age
        return Button {
            if departed == nil { showingLosCheck = true } else { showingMorningSummary = true }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: departed == nil ? "bag" : "sun.max")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(departed == nil ? "Los-Check nachholen" : "Heute Morgen")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(departed == nil ? accent : AppPalette.textPrimary)
                    Text(departed.map { "Los-Check \(PremiumFormat.time($0)) · \(done == entries.count ? "alles dabei" : "\(entries.count - done) offen") · \(done) von \(entries.count)" }
                         ?? "\(done) von \(entries.count) dabei")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 64)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    /// Ausblick auf den Abend (nicht tippbar).
    private var outlookCard: some View {
        let plan = sleepPlan
        let start = phaseInfo?.eveningStart ?? plan.bedtime.addingTimeInterval(-3 * 3600)
        let steps = planner.routines.evening.count
        return HStack(spacing: 14) {
            Image(systemName: "moon")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppPalette.accentBlue)
                .frame(width: 44, height: 44)
                .background(AppPalette.accentBlue.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                PremiumLabel(text: "Ab \(PremiumFormat.time(start))", color: AppPalette.accentBlue, size: 10.5)
                Text("Abendroutine & Rückblick")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("\(steps) Punkt\(steps == 1 ? "" : "e") · Bett um \(PremiumFormat.time(plan.bedtime)) · Wecker \(PremiumFormat.time(plan.wake))")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(
            LinearGradient(colors: [AppPalette.accentBlue.opacity(0.12), AppPalette.lilac.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.18), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    /// Los-Check als Blatt (in der Tag-Phase nachholen).
    private var losCheckSheet: some View {
        let context = self.context
        let openCount = context.allEntries.filter { state.checks[$0.id.uuidString] != true }.count
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                losCheckCard(context)
                packSection(context)
                goButton(openCount: openCount)
            }
            .padding(16)
            .padding(.top, 12)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(AppPalette.bgApp)
    }

    /// Die Antworten des Los-Checks, schreibgeschützt.
    private var morningSummarySheet: some View {
        let context = self.context
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Heute Morgen")
                    .font(AppPalette.font(22, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                if let departedAt = state.departedAt {
                    Text("Los-Check erledigt um \(PremiumFormat.time(departedAt))")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                GroupList {
                    ForEach(Array(context.allEntries.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { GroupDivider() }
                        let isDone = state.checks[entry.item.id.uuidString] == true
                        HStack(spacing: 12) {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isDone ? AppPalette.fillSuccess : AppPalette.textMuted)
                            Image(systemName: entry.item.icon)
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(width: 22)
                            Text(entry.item.label)
                                .font(AppPalette.font(15, .semibold))
                                .foregroundStyle(isDone ? AppPalette.textPrimary : AppPalette.textSecondary)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                    }
                }
            }
            .padding(16)
            .padding(.top, 16)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(AppPalette.bgApp)
    }

    private func taskSubtitle(_ task: PlannerTask) -> String? {
        if mode == .day {
            if task.done { return task.doneAt.map { "erledigt \(PremiumFormat.time($0))" } ?? "erledigt" }
            return "noch offen"
        }
        return task.fromYesterday ? "aus gestern Abend übernommen" : nil
    }

    private func addTask() {
        let title = newTaskTitle.trimmed
        guard !title.isEmpty else {
            withAnimation(.premium(0.3)) { addingTask = false }
            return
        }
        withAnimation(.premium(0.3)) {
            planner.update { $0.top3.append(PlannerTask(title: title)) }
            newTaskTitle = ""
            addingTask = false
        }
    }

    // MARK: Körper & Notiz

    private var bodyCard: some View {
        let goalGlasses = max(1, planner.routines.waterGoalMl / 250)
        let glasses = state.waterGlasses
        return VStack(alignment: .leading, spacing: 14) {
            Text("Für deinen Körper")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                Image(systemName: "drop").font(.system(size: 14, weight: .semibold)).foregroundStyle(AppPalette.accentBlue)
                Text("Wasser").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text(PremiumFormat.fix(Double(glasses) * 0.25, 2))
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                + Text(" / \(PremiumFormat.fix(Double(planner.routines.waterGoalMl) / 1000)) l")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 6) {
                ForEach(0..<goalGlasses, id: \.self) { index in
                    Button {
                        withAnimation(.premium(0.3)) {
                            planner.update { $0.waterGlasses = glasses == index + 1 ? index : index + 1 }
                        }
                    } label: {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(index < glasses ? AppPalette.accentBlue : Color.white.opacity(0.06))
                            .frame(height: 30)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("+ 250 ml") {
                withAnimation(.premium(0.3)) { planner.update { $0.waterGlasses = min($0.waterGlasses + 1, 40) } }
            }
            .font(AppPalette.font(14.5, .bold))
            .foregroundStyle(AppPalette.accentBlue)
            .frame(minHeight: 44)
            .appHaptic(.increase, trigger: glasses)

            if !planner.routines.supplements.isEmpty {
                Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach(planner.routines.supplements) { supplement in
                        supplementButton(supplement)
                    }
                }
            }
        }
        .playfulCard()
    }

    private func supplementButton(_ supplement: Supplement) -> some View {
        let key = supplement.id.uuidString
        let done = state.supplements[key] == true
        return Button {
            withAnimation(.premium(0.3)) { planner.update { $0.supplements[key] = !done } }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: done ? "checkmark" : "pills")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(done ? AppPalette.fillSuccess : AppPalette.textMuted)
                Text(supplement.morning ? supplement.label : "\(supplement.label) · abends")
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(done ? AppPalette.textPrimary : (supplement.morning ? AppPalette.textPrimary : AppPalette.textSecondary))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(done ? AppPalette.fillSuccess.opacity(0.1) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(done ? AppPalette.fillSuccess.opacity(0.4) : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notiz für heute")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(placeholder: "Was willst du heute nicht vergessen?", initial: state.note, minHeight: 96) { text in
                planner.update { $0.note = text }
            }
            .id("note-" + CheckInDay.key(Date()))
        }
        .playfulCard()
    }
}
