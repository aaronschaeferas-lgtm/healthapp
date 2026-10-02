import SwiftUI

/// Bereich "Planer" (Teil 3, Abschnitt 3): Morgen (Los-Check, Packliste, Zeitleiste, Top 3, Körper,
/// Notiz) und Abend (Abendroutine, Tagesrückblick, Kopf leeren, Vorschau auf morgen, Tagesbilanz).
/// Automatisch nach Uhrzeit, manuell umschaltbar (gilt bis Mitternacht).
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
    /// Teil 12: Pull-to-Refresh am oberen Ende (Morgen- und Abend-Stapel).
    var onRefresh: (() async -> Void)? = nil

    private var isMorning: Bool { planner.isMorningMode() }

    private var modeBinding: Binding<Bool> {
        Binding(get: { planner.isMorningMode() }, set: { planner.setMode(morning: $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                .fadeUp(0)
            // Morgen und Abend sind eigene Fokus-Stapel – beim Umschalten beginnt der neue oben.
            ZStack {
                if isMorning {
                    PlannerMorningSection(
                        planner: planner, calendar: calendar, weather: weather, dataStore: dataStore,
                        preferences: preferences, onToast: onToast, onOpen: onOpen,
                        resetToken: scrollToTopToken
                    )
                    .transition(.opacity)
                } else {
                    PlannerEveningSection(
                        planner: planner, calendar: calendar, weather: weather, dataStore: dataStore,
                        reminderOn: preferences.windDownReminder,
                        onToggleReminder: onToggleReminder,
                        onToast: onToast, onOpen: onOpen,
                        resetToken: scrollToTopToken
                    )
                    .transition(.opacity)
                }
            }
            .animation(.premium(0.35), value: isMorning)
            .environment(\.focusRefresh, onRefresh)
        }
        .task {
            planner.carryOverIfNeeded()
            await calendar.refresh(trainingNames: trainingNames)
            await weather.refresh()
        }
    }

    /// Kopf: Datumszeile mit Einstellungen-Knopf (Zahnrad → Listen & Routinen bearbeiten), darunter
    /// Titel und Morgen/Abend-Umschalter.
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
                HStack(alignment: .center, spacing: 12) {
                    Text(isMorning ? "Dein Tag" : "Dein Abend")
                        .font(AppPalette.font(30, .bold))
                        .tracking(-0.75)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    PillSegmented(
                        options: [
                            PillSegmented<Bool>.Option(value: true, label: "Morgen", icon: "sun.max"),
                            PillSegmented<Bool>.Option(value: false, label: "Abend", icon: "moon"),
                        ],
                        selection: modeBinding
                    )
                }
            }
            .padding(.top, 4)
        }
    }

    private static func caption(_ date: Date) -> String {
        "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date)) · \(PremiumFormat.time(date))"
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
        FocusStackView(sections: morningSections(context: context, openCount: openCount, color: color), resetToken: resetToken)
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
                timelineRow(entry, isPast: (entry.end ?? entry.start) < now)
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

    private func timelineRow(_ entry: TimelineEntry, isPast: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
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
                    if let subtitle = entry.subtitle {
                        Text(subtitle)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                if let end = entry.end {
                    Text(PremiumFormat.time(end))
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(entry.color.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .opacity(isPast ? 0.55 : 1)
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
            subtitle: task.fromYesterday ? "aus gestern Abend übernommen" : nil
        ) {
            planner.update { state in
                if let index = state.top3.firstIndex(where: { $0.id == task.id }) { state.top3[index].done.toggle() }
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
