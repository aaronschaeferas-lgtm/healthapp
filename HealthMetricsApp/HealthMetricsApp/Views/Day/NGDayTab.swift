import SwiftUI

/// Nachtgold · Tab „Tag“ (bundle.js `DayTab`): Gruß nach Tageszeit, Tagesring mit der einen Zeit, darunter Anlass und
/// Wetter, eine Karte mit den Schritten der Tageszeit (morgens Erledigen/Einpacken/Losgehen, tagsüber die Termine,
/// abends Abschließen/Richten/Vor dem Schlafen/Wecker), morgens „Heute“, tagsüber Aufgaben, Verweise und Fußzeile.
struct NGDayTab: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    let dayFlow: NGDayFlow
    var bottomInset: CGFloat = 0
    var scrollToTopToken = 0
    var trainingNames: [String] = []
    let onOpenTraining: () -> Void
    let onOpenScreen: (PremiumScreen) -> Void
    let onToast: (String) -> Void

    @ObservedObject private var travel = TravelTimes.shared
    @ObservedObject private var reminders = RemindersService.shared
    @State private var taskItems: [RemindersService.Item] = []
    @State private var confirmLeave = false
    @State private var newTask = ""
    @State private var thought = ""
    @State private var addingTask = false
    @State private var settingAlarm = false
    @State private var creating = false
    @FocusState private var taskFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Rechnung mit den aktuellen Wegen aus Apple Karten.
    private var flow: NGDayFlow {
        var current = dayFlow
        current.travel = travel.minutes
        return current
    }

    private var day: Date { flow.day }
    /// Aufgaben in der Erinnerungen-App (Liste „Vela“, E6); ohne Zugriff bleiben sie in der App.
    private var usesReminders: Bool { reminders.access == .granted }
    private var phase: NGDayPhase { flow.phase }

    var body: some View {
        VelaScreen(compactTitle: phase.greeting, bottomInset: VelaSpace.s6 + bottomInset, scrollToTopToken: scrollToTopToken) {
            VelaTabHeader(subtitle: kicker, title: phase.greeting) { EmptyView() }
                .padding(.horizontal, NGLayout.margin)
                .padding(.bottom, NGSpace.xs)
                .animation(NGMotion.luxe(0.4), value: phase)
        } content: {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                ring
                    .velaCascade(1)
                flowCard
                    .id(phase)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                    .velaCascade(2)
                if phase == .morning {
                    agendaCard
                        .velaCascade(3)
                }
                if phase == .day {
                    tasksCard
                        .velaCascade(3)
                }
                links
                    .velaCascade(3)
                Text("Termine aus deinem Kalender · Wetter von Open-Meteo · Wege " + commutePhrase)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, NGLayout.margin)
            .animation(reduceMotion ? nil : NGMotion.luxe(0.52), value: phase)
        }
        .sheet(isPresented: $creating) {
            NGNewEntryView(calendar: calendar, planner: planner, day: Calendar.current.startOfDay(for: Date())) { creating = false }
                .presentationDragIndicator(.visible)
        }
        .task {
            planner.carryOverIfNeeded()
            await calendar.refresh(trainingNames: trainingNames)
            await weather.refresh()
            let current = flow
            await travel.update(events: current.timed, mode: planner.routines.commuteMode, isAway: current.isAway)
            await loadTasks()
        }
        .confirmationDialog("Noch nicht alles erledigt", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Trotzdem losgehen") { departNow() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            let open = openMorningCount
            Text(open == 1 ? "Eine Sache ist noch offen." : "\(open) Dinge sind noch offen.")
        }
    }

    private var kicker: String {
        PremiumFormat.weekdayShort(flow.now) + ", " + PremiumFormat.dayMonth(flow.now) + " · " + PremiumFormat.time(flow.now)
    }

    private var commutePhrase: String {
        planner.routines.commuteMode?.phrase ?? "mit fester Wegzeit"
    }

    // MARK: Ring

    private var ring: some View {
        let hero = flow.hero
        return VStack(spacing: NGSpace.s) {
            NGDayDial(flow: flow)
                .padding(.top, 12)
                .frame(maxWidth: .infinity)
            if hero.lead != nil || (phase != .evening && phase != .night && weather.today != nil) {
                HStack(spacing: NGSpace.xs) {
                    if let lead = hero.lead {
                        NGDayPill(text: lead)
                            .transition(.opacity)
                    }
                    if phase != .evening, phase != .night, let today = weather.today {
                        NGDayPill(text: "\(today.temperature) °C") {
                            Image(systemName: today.symbol)
                                .font(NGFont.fixed(14, weight: 600))
                        }
                    }
                }
                .padding(.top, -4)
            }
        }
    }

    // MARK: Karte der Tageszeit

    private var flowCard: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Text(phase.stepsTitle)
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if phase == .day {
                    NGGlassButton(label: "Termin anlegen", icon: .plus, size: 36) { creating = true }
                }
            }
            .frame(minHeight: 28)
            switch phase {
            case .morning:
                morningSteps
            case .day:
                daySteps
            case .evening, .night:
                eveningSteps
            }
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
        .overlay(
            RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous)
                .strokeBorder(phase.tone.color.opacity(0.25), lineWidth: 1)
                .allowsHitTesting(false)
        )
    }

    // MARK: Abhaken

    private func toggle(_ id: String, _ value: Bool) {
        planner.update(day) { state in
            if id.hasPrefix("sup:") {
                state.supplements[String(id.dropFirst(4))] = value
            } else {
                state.checks[id] = value
            }
        }
    }

    private func mark(_ key: String) {
        Feedback.ng(.veryLight)
        withAnimation(NGMotion.luxe(0.52)) { planner.update(day) { $0.checks[key] = true } }
    }

    // MARK: Morgens

    private var openMorningCount: Int {
        let todo = flow.count(flow.morningTodo)
        let pack = flow.count(flow.morningPack)
        return (todo.total - todo.done) + (pack.total - pack.done)
    }

    private var morningSteps: some View {
        let todo = flow.morningTodo
        let pack = flow.morningPack
        let todoCount = flow.count(todo)
        let packCount = flow.count(pack)
        let todoState = stepState(done: todoCount.done >= todoCount.total, skipped: flow.marked("m:todo"))
        let packState = stepState(done: packCount.done >= packCount.total, skipped: flow.marked("m:pack"))
        let departed = flow.state.departedAt != nil
        var current = "go"
        if todoState == .open {
            current = "todo"
        } else if packState == .open {
            current = "pack"
        }
        let leave = flow.leave
        var late = false
        if let leave { late = flow.now >= leave.at.addingTimeInterval(-300) }
        let steps = [
            NGDayStep(id: "todo", title: "Erledigen", sub: todoState == .skipped ? "\(todoCount.total - todoCount.done) offen, später" : nil,
                      meta: "\(todoCount.done)/\(todoCount.total)", state: todoState,
                      body: AnyView(NGDayStepList(items: todo, isDone: flow.isDone, onToggle: toggle, onSkip: { mark("m:todo") }))),
            NGDayStep(id: "pack", title: "Einpacken", sub: packState == .skipped ? "\(packCount.total - packCount.done) offen, später" : nil,
                      meta: "\(packCount.done)/\(packCount.total)", state: packState,
                      body: AnyView(NGDayStepList(items: pack, isDone: flow.isDone, onToggle: toggle, onSkip: { mark("m:pack") }))),
            NGDayStep(id: "go", title: leave == nil ? "In den Tag" : "Losgehen", meta: leave.map { PremiumFormat.time($0.at) },
                      metaTone: late ? .copper : nil, icon: leave == nil ? .sun : .route, state: departed ? .done : .open,
                      body: AnyView(goBody))
        ]
        return NGDaySteps(steps: steps, current: current, phaseTone: phase.tone)
    }

    private func stepState(done: Bool, skipped: Bool) -> NGDayStep.State {
        if done { return .done }
        return skipped ? .skipped : .open
    }

    private var goBody: some View {
        let leave = flow.leave
        let open = openMorningCount
        var lead = "Kein Termin außer Haus. Kein Grund zur Eile."
        if let leave {
            var text = "Um \(PremiumFormat.time(leave.event.start)) \(leave.event.title)"
            if let place = leave.event.location { text += " · \(place)" }
            if let minutes = flow.travelMinutes(leave.event) { text += ", \(minutes) min Weg" }
            lead = text + "."
        } else if let first = flow.timed.first(where: { $0.start > flow.now }) {
            lead = "Erster Termin um \(PremiumFormat.time(first.start)): \(first.title). Kein Weg nötig."
        }
        return VStack(alignment: .leading, spacing: 10) {
            Text(lead)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                if open == 0 { NGIcon(name: .check, size: 13, strokeWidth: 2.6) }
                Text(open == 0 ? "Alles erledigt und eingepackt" : (open == 1 ? "Eine Sache ist noch offen." : "\(open) Dinge sind noch offen."))
            }
            .ngFont(.meta)
            .foregroundStyle(open == 0 ? NGColor.jadeLight : NGColor.copperLight)
            if flow.state.departedAt == nil {
                NGGoldButton(title: leave == nil ? "Tag beginnen" : "Losgehen", icon: leave == nil ? .sun : .arrow) {
                    if open > 0 { confirmLeave = true } else { departNow() }
                }
            }
        }
    }

    private func departNow() {
        Feedback.ng(.success)
        withAnimation(NGMotion.luxe(0.6)) { planner.update(day) { $0.departedAt = Date() } }
    }

    // MARK: Heute (morgens)

    private var agendaCard: some View {
        let events = flow.events.sorted { ($0.isAllDay ? Date.distantPast : $0.start) < ($1.isAllDay ? Date.distantPast : $1.start) }
        return NGNutritionCard(title: "Heute", detail: events.count == 1 ? "1 Termin" : "\(events.count) Termine") {
            if events.isEmpty {
                Text(calendar.access == .granted ? "Keine Termine heute." : "Kalender noch nicht verbunden.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                if calendar.access != .granted {
                    NGTextButton("Kalender verbinden") {
                        Task { await calendar.refresh() }
                    }
                }
            }
            VStack(spacing: 0) {
                ForEach(events) { event in
                    Button { onOpenScreen(.event(event)) } label: {
                        HStack(spacing: 12) {
                            Text(event.isAllDay ? "ganzt." : PremiumFormat.time(event.start))
                                .font(NGFont.fixed(14, weight: 600))
                                .foregroundStyle(NGColor.inkSoft)
                                .frame(width: 48, alignment: .leading)
                            Capsule()
                                .fill(event.kind == .training ? NGColor.copper : (flow.isAway(event) ? NGColor.dawn : NGColor.fillStrong))
                                .frame(width: 3, height: 18)
                            Text(event.title)
                                .ngFont(.body)
                                .foregroundStyle(NGColor.ink)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.ngRow)
                    .cardFrame("plan/screen-" + PremiumScreen.event(event).id)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Tagsüber

    private var daySteps: some View {
        let timed = flow.timed
        let current = flow.current
        let next = flow.next
        var steps: [NGDayStep] = timed.map { event in eventStep(event, current: current, next: next) }
        steps.append(NGDayStep(id: "free", title: "Feierabend", sub: "Danach Abendroutine", meta: PremiumFormat.time(flow.eveningFrom),
                               icon: .moon, body: AnyView(
                                Text(next != nil || current != nil ? "Danach ist der Tag frei." : "Keine Termine mehr. Der Rest des Tages gehört dir.")
                                    .ngFont(.body)
                                    .foregroundStyle(NGColor.inkSoft)
                               )))
        let focus = current?.id ?? next?.id ?? "free"
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            if !flow.allDay.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: NGSpace.xs) {
                        ForEach(flow.allDay) { event in
                            Button { onOpenScreen(.event(event)) } label: {
                                NGDayPill(text: event.title) {
                                    NGIcon(name: .star, size: 13)
                                }
                            }
                            .buttonStyle(.ngGlass)
                        }
                    }
                }
            }
            NGDaySteps(steps: steps, current: focus, phaseTone: phase.tone)
        }
    }

    private func eventStep(_ event: PlannerEvent, current: PlannerEvent?, next: PlannerEvent?) -> NGDayStep {
        let past = event.end <= flow.now
        let running = event.id == current?.id
        let leaveAt = flow.leaveAt(event)
        var gone = false
        if let leaveAt, let departed = flow.state.departedAt {
            gone = departed >= leaveAt.addingTimeInterval(-3600) && departed < event.start
        }
        var late = false
        if let leaveAt { late = !gone && !running && !past && flow.now >= leaveAt }
        var meta: String?
        if !running {
            if past {
                meta = PremiumFormat.time(event.start)
            } else if event.id == next?.id {
                let minutes = Int((event.start.timeIntervalSince(flow.now) / 60).rounded(.up))
                meta = minutes <= 0 ? "jetzt" : "in " + NGDayFlow.duration(minutes)
            } else {
                meta = PremiumFormat.time(event.start)
            }
        }
        var sub: String?
        if !past { sub = PremiumFormat.time(event.start) + (event.location.map { " · " + $0 } ?? "") }
        return NGDayStep(id: event.id, title: event.title, sub: sub, meta: meta, metaTone: late ? .copper : nil,
                         tag: running ? "läuft" : nil, state: past ? .done : .open,
                         tone: event.kind == .training ? .copper : nil,
                         body: AnyView(eventBody(event, past: past, running: running, leaveAt: leaveAt, gone: gone, late: late)))
    }

    @ViewBuilder
    private func eventBody(_ event: PlannerEvent, past: Bool, running: Bool, leaveAt: Date?, gone: Bool, late: Bool) -> some View {
        let range = PremiumFormat.time(event.start) + "–" + PremiumFormat.time(event.end)
        if past {
            HStack {
                Text(range + (event.location.map { " · " + $0 } ?? ""))
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                Spacer(minLength: 4)
                NGTextButton("Details", role: .quiet) { onOpenScreen(.event(event)) }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text(range + placeText(event))
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                if running {
                    GeometryReader { proxy in
                        let share = min(1, max(0, flow.now.timeIntervalSince(event.start) / max(60, event.end.timeIntervalSince(event.start))))
                        ZStack(alignment: .leading) {
                            Capsule().fill(NGColor.fillSoft)
                            Capsule().fill(NGColor.jade).frame(width: proxy.size.width * CGFloat(share))
                        }
                    }
                    .frame(height: 4)
                    .accessibilityLabel("Verlauf")
                    Text(afterText(event))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                } else if let leaveAt {
                    HStack(spacing: 6) {
                        NGIcon(name: gone ? .check : .route, size: 15, strokeWidth: 2.1)
                        Text(leaveText(event, leaveAt: leaveAt, gone: gone, late: late))
                    }
                    .ngFont(.callout)
                    .foregroundStyle(gone ? NGColor.jadeLight : (late ? NGColor.copperLight : NGColor.inkSoft))
                }
                let bring = bringItems(event)
                if !bring.isEmpty {
                    NGFlowLayout(spacing: NGSpace.xs) {
                        ForEach(bring, id: \.text) { item in
                            HStack(spacing: 5) {
                                NGIcon(name: item.packed ? .check : .bag, size: 14, strokeWidth: 2.2)
                                Text(item.packed ? item.text + " eingepackt" : item.text)
                                    .ngFont(.callout)
                            }
                            .foregroundStyle(item.packed ? NGColor.jadeLight : NGColor.inkSoft)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(Capsule(style: .continuous).fill(item.packed ? NGColor.jade.opacity(0.16) : NGColor.fillSoft))
                        }
                    }
                }
                HStack(spacing: NGSpace.s) {
                    if !running, let action = eventAction(for: event) {
                        NGGoldButton(title: action.title, icon: action.icon, action: action.run)
                    }
                    NGTextButton("Details", role: .quiet) { onOpenScreen(.event(event)) }
                }
            }
        }
    }

    private func placeText(_ event: PlannerEvent) -> String {
        if NGDayFlow.isOnline(event) { return " · Online, Link im Termin" }
        guard let place = event.location else { return "" }
        return " · " + place + (flow.travelMinutes(event).map { ", \($0) min Weg" } ?? "")
    }

    private func leaveText(_ event: PlannerEvent, leaveAt: Date, gone: Bool, late: Bool) -> String {
        if gone, let departed = flow.state.departedAt { return "Unterwegs seit " + PremiumFormat.time(departed) }
        if late {
            let lastMoment = event.start.addingTimeInterval(-Double(flow.travelMinutes(event) ?? 0) * 60)
            return flow.now > lastMoment ? "Jetzt los, es wird knapp" : "Jetzt losgehen, dann bist du pünktlich"
        }
        return "Losgehen um " + PremiumFormat.time(leaveAt)
    }

    private func afterText(_ event: PlannerEvent) -> String {
        guard let after = flow.timed.first(where: { $0.start >= event.end }) else { return "Danach frei" }
        var text = "Danach \(PremiumFormat.time(after.start)) \(after.title)"
        if let leaveAt = flow.leaveAt(after) { text += " · losgehen \(PremiumFormat.time(leaveAt))" }
        return text
    }

    /// Mitbringen: was die Packliste für diesen Termin ergänzt hat, mit Stand.
    private func bringItems(_ event: PlannerEvent) -> [(text: String, packed: Bool)] {
        flow.morningPack
            .filter { $0.auto && ($0.why?.contains(event.title) ?? false || $0.why?.contains(PlannerDayContext.shortTitle(event.title)) ?? false) }
            .map { (text: $0.text, packed: flow.isDone($0.id)) }
    }

    private func eventAction(for event: PlannerEvent) -> (title: String, icon: NGIconName, run: () -> Void)? {
        if event.kind == .training {
            return (title: "Training öffnen", icon: .run, run: onOpenTraining)
        }
        if let url = NGDayFlow.joinURL(event) {
            return (title: "Beitreten", icon: .video, run: { UIApplication.shared.open(url) })
        }
        guard flow.isAway(event), let place = event.location else { return nil }
        return (title: "Route starten", icon: .route, run: {
            Feedback.ng(.snap)
            if let url = NGDayRoute.url(to: place, event: event, mode: planner.routines.commuteMode) { UIApplication.shared.open(url) }
        })
    }

    // MARK: Aufgaben (tagsüber)

    private func loadTasks() async {
        guard usesReminders else { return }
        let items = await reminders.tasks(on: Date())
        withAnimation(NGMotion.luxe(0.4)) { taskItems = items }
    }

    /// Frist einer Aufgabe: „bis 15:00 · in 40 min“, knapp (45 min) kupfern.
    private func dueText(_ item: RemindersService.Item) -> (text: String, soon: Bool)? {
        guard let due = item.due, item.hasTime else { return nil }
        let minutes = Int(due.timeIntervalSince(flow.now) / 60)
        if item.done { return (text: "bis " + PremiumFormat.time(due), soon: false) }
        if minutes < 0 { return (text: "fällig seit " + PremiumFormat.time(due), soon: true) }
        if minutes <= 45 { return (text: "bis \(PremiumFormat.time(due)) · in \(NGDayFlow.duration(max(1, minutes)))", soon: true) }
        return (text: "bis " + PremiumFormat.time(due), soon: false)
    }

    private var tasksCard: some View {
        let localTasks = flow.state.top3
        let total = usesReminders ? taskItems.count : localTasks.count
        let doneCount = usesReminders ? taskItems.filter(\.done).count : localTasks.filter(\.done).count
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Text("Aufgaben")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(doneCount) / \(total)")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                NGGlassButton(label: addingTask ? "Schließen" : "Aufgabe hinzufügen", icon: addingTask ? .close : .plus, size: 36) {
                    withAnimation(NGMotion.luxe(0.4)) { addingTask.toggle() }
                    if addingTask { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { taskFocused = true } }
                }
            }
            .frame(minHeight: 28)
            if addingTask {
                HStack(spacing: NGSpace.s) {
                    TextField("", text: $newTask, prompt: Text("Was steht an?").foregroundStyle(NGColor.inkMuted))
                        .ngFont(.body)
                        .foregroundStyle(NGColor.ink)
                        .tint(NGColor.gold)
                        .focused($taskFocused)
                        .submitLabel(.done)
                        .onSubmit(addTask)
                        .padding(.horizontal, NGSpace.l)
                        .frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(NGColor.fillSoft))
                    NGTextButton("Hinzufügen", action: addTask)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            VStack(spacing: 0) {
                if usesReminders {
                    let open = taskItems.filter { !$0.done }
                    let done = taskItems.filter(\.done)
                    ForEach(open + done) { item in
                        let due = dueText(item)
                        NGDayCheckRow(item: NGDayCheck(id: item.id, text: item.title, why: due?.text), done: item.done,
                                      soon: due?.soon ?? false) { value in
                            setReminder(item.id, done: value)
                        }
                    }
                } else {
                    let open = localTasks.filter { !$0.done }
                    let done = localTasks.filter(\.done)
                    ForEach(open + done) { task in
                        NGDayCheckRow(item: NGDayCheck(id: task.id.uuidString, text: task.title, why: task.fromYesterday ? "von gestern" : nil),
                                      done: task.done) { value in
                            withAnimation(NGMotion.luxe(0.42)) { setTask(task.id, done: value) }
                        }
                    }
                }
                if total == 0 {
                    Text("Nichts offen.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .padding(.vertical, 4)
                }
            }
            if reminders.access == .unknown {
                NGTextButton("Mit Erinnerungen abgleichen", icon: .list) {
                    Task {
                        if await reminders.requestAccess() { await loadTasks() }
                    }
                }
            }
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    private func addTask() {
        let title = newTask.trimmed
        guard !title.isEmpty else {
            withAnimation(NGMotion.luxe(0.4)) { addingTask = false }
            return
        }
        Feedback.ng(.snap)
        newTask = ""
        if usesReminders {
            Task {
                await reminders.addTask(title: title, due: Date())
                await loadTasks()
            }
        } else {
            withAnimation(NGMotion.luxe(0.4)) { planner.update(day) { $0.top3.append(PlannerTask(title: title)) } }
        }
    }

    private func setReminder(_ id: String, done: Bool) {
        reminders.setDone(id, done: done)
        guard let index = taskItems.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(NGMotion.luxe(0.42)) { taskItems[index].done = done }
    }

    private func postponeReminder(_ id: String) {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        reminders.postpone(id, to: tomorrow)
        withAnimation(NGMotion.luxe(0.42)) { taskItems.removeAll { $0.id == id } }
    }

    private func setTask(_ id: UUID, done: Bool) {
        var reminder: String?
        planner.update(day) { state in
            guard let index = state.top3.firstIndex(where: { $0.id == id }) else { return }
            state.top3[index].done = done
            state.top3[index].doneAt = done ? Date() : nil
            reminder = state.top3[index].reminderID
        }
        if done, let reminder { RemindersService.shared.complete([reminder]) }
    }

    // MARK: Abends

    private var eveningSteps: some View {
        let prep = flow.eveningPrep
        let routine = flow.eveningRoutine
        let prepCount = flow.count(prep)
        let routineCount = flow.count(routine)
        let closed = flow.marked("a:close") || flow.state.closed
        let prepState = stepState(done: prepCount.done >= prepCount.total, skipped: flow.marked("a:prep"))
        let routineState = stepState(done: routineCount.done >= routineCount.total, skipped: flow.marked("a:routine"))
        let alarmSet = flow.alarmSet
        var current = "sleep"
        if !closed {
            current = "close"
        } else if prepState == .open {
            current = "prep"
        } else if routineState == .open {
            current = "routine"
        }
        let tomorrowFirst = flow.tomorrow.timedEvents.first
        let steps = [
            NGDayStep(id: "close", title: "Tag abschließen", sub: closed ? "Heute geschafft" : nil, icon: .star,
                      state: closed ? .done : .open, body: AnyView(closeBody(closed: closed))),
            NGDayStep(id: "prep", title: "Für morgen richten",
                      sub: prepState == .skipped ? "\(prepCount.total - prepCount.done) offen, später"
                          : tomorrowFirst.map { "Morgen \(PremiumFormat.time($0.start)) \($0.title)" },
                      meta: "\(prepCount.done)/\(prepCount.total)", state: prepState,
                      body: AnyView(prepBody(prep))),
            NGDayStep(id: "routine", title: "Vor dem Schlafen",
                      sub: routineState == .skipped ? "\(routineCount.total - routineCount.done) offen, später" : nil,
                      meta: "\(routineCount.done)/\(routineCount.total)", state: routineState,
                      body: AnyView(NGDayStepList(items: routine, isDone: flow.isDone, onToggle: toggle, onSkip: { mark("a:routine") }))),
            NGDayStep(id: "sleep", title: alarmSet ? "Gute Nacht" : "Schlafen gehen", meta: PremiumFormat.time(flow.bed),
                      icon: .bed, state: alarmSet ? .done : .open, body: AnyView(sleepBody(alarmSet: alarmSet)))
        ]
        return NGDaySteps(steps: steps, current: current, phaseTone: phase.tone)
    }

    private func closeBody(closed: Bool) -> some View {
        let pastEvents = flow.timed.filter { $0.end <= flow.now }
        let trainings = pastEvents.filter { $0.kind == .training }
        let tasksDone = usesReminders ? taskItems.filter(\.done).count : flow.state.top3.filter(\.done).count
        let openTasks = flow.state.top3.filter { !$0.done }
        let openReminders = taskItems.filter { !$0.done }
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            NGDayDoneRings(items: [
                (count: pastEvents.count, label: pastEvents.count == 1 ? "Termin" : "Termine"),
                (count: trainings.count, label: trainings.first.map { PlannerDayContext.shortTitle($0.title) } ?? "Training"),
                (count: tasksDone, label: tasksDone == 1 ? "Aufgabe" : "Aufgaben")
            ])
            if usesReminders, !openReminders.isEmpty {
                Text(openReminders.count == 1 ? "Noch offen" : "Noch offen · \(openReminders.count)")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                ForEach(openReminders) { item in
                    HStack(spacing: NGSpace.xs) {
                        Text(item.title)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        NGDaySoftButton(title: "Erledigt") { setReminder(item.id, done: true) }
                        NGDaySoftButton(title: "Morgen") { postponeReminder(item.id) }
                    }
                }
            }
            if !usesReminders, !openTasks.isEmpty {
                Text(openTasks.count == 1 ? "Noch offen" : "Noch offen · \(openTasks.count)")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                ForEach(openTasks) { task in
                    HStack(spacing: NGSpace.xs) {
                        Text(task.title)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        NGDaySoftButton(title: "Erledigt") {
                            withAnimation(NGMotion.luxe(0.42)) { setTask(task.id, done: true) }
                        }
                        NGDaySoftButton(title: "Morgen") {
                            withAnimation(NGMotion.luxe(0.42)) { planner.moveTaskToTomorrow(task, from: day) }
                        }
                    }
                }
            }
            reflection
            if !closed {
                NGDaySoftButton(title: "Tag abschließen", icon: .check, wide: true) {
                    withAnimation(NGMotion.luxe(0.52)) {
                        planner.update(day) { $0.checks["a:close"] = true }
                        planner.closeDay(day)
                    }
                }
            }
        }
    }

    /// E3: Stimmung, ein Satz zum Tag, Dankbarkeit und Kopf leeren – einklappbar, alles freiwillig.
    private var reflection: some View {
        let state = flow.state
        return NGDisclosure("Stimmung und ein Satz", defaultOpen: false) {
            VStack(alignment: .leading, spacing: NGSpace.s) {
                NGChipRow(options: PlannerReviewCard.moodWords.enumerated().map { (value: $0.offset + 1, label: $0.element, icon: NGIconName?.none) },
                          isOn: { $0 == state.mood }, wrap: true) { value in
                    Feedback.ng(.veryLight)
                    planner.update(day) { entry in
                        if entry.mood == value {
                            entry.mood = nil
                        } else {
                            entry.mood = value
                        }
                    }
                }
                DebouncedTextField(placeholder: "Ein Satz zum Tag", initial: state.good, minHeight: 56) { text in
                    planner.update(day) { $0.good = text }
                }
                DebouncedTextField(placeholder: "Wofür bist du heute dankbar? (freiwillig)", initial: state.grateful, minHeight: 56) { text in
                    planner.update(day) { $0.grateful = text }
                }
                Text("Kopf leeren")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .padding(.top, 4)
                HStack(spacing: NGSpace.s) {
                    TextField("", text: $thought, prompt: Text("Was geht dir noch durch den Kopf?").foregroundStyle(NGColor.inkMuted))
                        .ngFont(.body)
                        .foregroundStyle(NGColor.ink)
                        .tint(NGColor.gold)
                        .submitLabel(.done)
                        .onSubmit(addThought)
                        .padding(.horizontal, NGSpace.l)
                        .frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(NGColor.fillSoft))
                    NGTextButton("Ablegen", action: addThought)
                }
                ForEach(state.thoughts) { item in
                    HStack(spacing: NGSpace.xs) {
                        Text(item.text)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(3)
                        Spacer(minLength: 4)
                        NGDaySoftButton(title: "Morgen") {
                            withAnimation(NGMotion.luxe(0.42)) { planner.moveThoughtToTomorrow(item, from: day) }
                        }
                        NGGlassButton(label: "Entfernen", icon: .close, size: 32) {
                            withAnimation(NGMotion.luxe(0.42)) { planner.update(day) { $0.thoughts.removeAll { $0.id == item.id } } }
                        }
                    }
                }
            }
            .padding(.top, 8)
        }
    }

    private func addThought() {
        let text = thought.trimmed
        guard !text.isEmpty else { return }
        Feedback.ng(.snap)
        thought = ""
        withAnimation(NGMotion.luxe(0.42)) { planner.update(day) { $0.thoughts.append(PlannerThought(text: text)) } }
    }

    private func prepBody(_ prep: [NGDayCheck]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let tomorrowWeather = weather.tomorrow {
                HStack(spacing: 6) {
                    Image(systemName: tomorrowWeather.symbol)
                        .font(NGFont.fixed(14, weight: 600))
                    Text("Morgen \(tomorrowWeather.temperature) °C · \(tomorrowWeather.summary)")
                }
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
            }
            NGDayStepList(items: prep, isDone: flow.isDone, onToggle: toggle, onSkip: { mark("a:prep") })
        }
    }

    @ViewBuilder
    private func sleepBody(alarmSet: Bool) -> some View {
        let sleepMinutes = max(0, Int(flow.alarm.timeIntervalSince(flow.bed) / 60))
        if alarmSet {
            HStack(spacing: 12) {
                NGIcon(name: .alarm, size: 20)
                    .foregroundStyle(NGColor.jadeLight)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(NGColor.jade.opacity(0.16)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wecker " + PremiumFormat.time(flow.alarm))
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: true)))
                        .foregroundStyle(NGColor.ink)
                    Text("gestellt für morgen")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.jadeLight)
                }
                Spacer(minLength: 4)
                NGStepper(accessibilityName: "Weckzeit", compact: true, onStep: { direction in
                    setAlarm(flow.alarm.addingTimeInterval(Double(direction) * 15 * 60))
                }) {
                    Text(PremiumFormat.time(flow.alarm))
                        .font(NGFont.fixed(15, weight: 600))
                        .foregroundStyle(NGColor.ink)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("Ins Bett um \(PremiumFormat.time(flow.bed)), Wecker \(PremiumFormat.time(flow.alarm)). Das sind \(NGDayFlow.duration(sleepMinutes)) Schlaf.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                NGGoldButton(title: settingAlarm ? "Wird gestellt …" : "Wecker stellen · " + PremiumFormat.time(flow.alarm), icon: .alarm) {
                    setAlarm(flow.alarm)
                }
            }
        }
    }

    private func setAlarm(_ date: Date) {
        guard !settingAlarm else { return }
        settingAlarm = true
        let reason = flow.tomorrow.timedEvents.first.map { "\($0.title) um \(PremiumFormat.time($0.start))" }
        Task {
            let ok = await WakeAlarm.schedule(at: date, reason: reason)
            settingAlarm = false
            if ok {
                Feedback.ng(.success)
                let alarmSteps = planner.routines.evening.filter { $0.auto == .alarm }
                // Der Eintrag hält auch den Tag neu an (Wecker steht in UserDefaults).
                planner.update(day) { state in
                    state.checks["a:alarm"] = true
                    for step in alarmSteps { state.checks["e:" + step.id.uuidString] = true }
                }
            } else {
                onToast("Wecker konnte nicht gestellt werden – Mitteilungen erlauben?")
            }
        }
    }

    // MARK: Verweise

    private var links: some View {
        VStack(spacing: 0) {
            NGNutritionLinkRow(title: "Kalender · Termine verschieben", icon: .chevron) { onOpenScreen(.calendar(day)) }
                .cardFrame("plan/screen-calendar")
            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
            NGNutritionLinkRow(title: "Routinen", icon: .chevron) { onOpenScreen(.routines) }
                .cardFrame("plan/screen-routines")
            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
            NGNutritionLinkRow(title: "Journal", icon: .chevron) { onOpenScreen(.journal) }
        }
        .padding(.horizontal, NGSpace.l)
        .ngMaterial()
    }
}
