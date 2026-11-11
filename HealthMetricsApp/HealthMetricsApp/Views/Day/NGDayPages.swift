import MapKit
import SwiftUI

// Nachtgold · Seiten und Fenster des Tabs „Tag“ (bundle.js `TgEventPage`, `TgNew`, `TgRoutinesPage`, `TgEditList`):
// Termin-Seite, „Neu“ (Termin oder Aufgabe, „Sag oder schreib es einfach“) und Routinen.

// MARK: - Termin

/// Termin-Seite: Zeit groß, Ort mit Karte und Weg bzw. Online-Link, Mitbringen, Notiz, Dabei, Erinnerung, die eine
/// goldene Aktion, Bearbeiten und Löschen (mit Rückgängig über die Shell).
struct NGEventPage: View {
    let event: PlannerEvent
    @ObservedObject var calendar: CalendarService
    @ObservedObject var planner: PlannerStore
    let flow: NGDayFlow
    let onOpenTraining: () -> Void
    let onDeleted: (CalendarService.EventDraft) -> Void
    let onClose: () -> Void

    @ObservedObject private var travel = TravelTimes.shared
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var alarm: Int?
    @State private var loaded = false

    /// Aktueller Stand aus dem Kalender (nach dem Bearbeiten).
    private var live: PlannerEvent {
        guard let id = event.calendarItemID else { return event }
        let candidates = (calendar.today + calendar.tomorrow).filter { $0.calendarItemID == id }
        return candidates.min { abs($0.start.timeIntervalSince(event.start)) < abs($1.start.timeIntervalSince(event.start)) } ?? event
    }

    private var currentFlow: NGDayFlow {
        var value = flow
        value.travel = travel.minutes
        return value
    }

    var body: some View {
        let item = live
        let now = flow.now
        let past = item.end <= now
        let running = item.start <= now && now < item.end
        return NGAreaPage(kicker: kicker(item), title: item.title, foot: "Aus deinem Kalender · Wege aus Apple Karten",
                          onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                hero(item, past: past, running: running)
                placeCard(item)
                bringCard(item)
                if let note = cleanNote(item) {
                    NGNutritionCard(title: "Notiz") {
                        Text(note)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !item.attendees.isEmpty {
                    NGNutritionCard(title: "Dabei", detail: item.attendees.count == 1 ? "1 Person" : "\(item.attendees.count) Personen") {
                        NGFlowLayout(spacing: NGSpace.xs) {
                            ForEach(item.attendees, id: \.self) { name in
                                NGDayPill(text: name)
                            }
                        }
                    }
                }
                if !past, !item.isAllDay, item.canEdit {
                    NGNutritionCard(title: "Erinnerung") {
                        NGChipRow(options: [(value: 0, label: "Keine", icon: NGIconName?.none), (value: 10, label: "10 min", icon: nil),
                                            (value: 30, label: "30 min", icon: nil), (value: 60, label: "1 h", icon: nil)],
                                  isOn: { $0 == (alarm ?? 0) }, wrap: true) { value in
                            Feedback.ng(.veryLight)
                            var chosen: Int?
                            if value > 0 { chosen = value }
                            alarm = chosen
                            let minutes = chosen
                            Task { await calendar.setAlarm(item, minutes: minutes) }
                        }
                        if let leaveAt = currentFlow.leaveAt(item) {
                            Text("Losgehen um \(PremiumFormat.time(leaveAt)) zeigt der Tab Tag.")
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkSoft)
                        }
                    }
                }
                if !past, !item.isAllDay, let action = eventAction(item) {
                    NGGoldButton(title: action.title, icon: action.icon, action: action.run)
                }
                links(item)
            }
        } rest: {
            EmptyView()
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            alarm = item.alarmMinutes
        }
        .sheet(isPresented: $editing) {
            NGNewEntryView(calendar: calendar, planner: planner, editing: item, day: Calendar.current.startOfDay(for: item.start)) {
                editing = false
            }
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Termin löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            if item.isRecurring {
                Button("Nur diesen Termin", role: .destructive) { delete(item, allFuture: false) }
                Button("Alle folgenden", role: .destructive) { delete(item, allFuture: true) }
            } else {
                Button("Löschen", role: .destructive) { delete(item, allFuture: false) }
            }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    private func kicker(_ item: PlannerEvent) -> String {
        let calendarSystem = Calendar.current
        var day = PremiumFormat.weekdayShort(item.start) + ", " + PremiumFormat.dayMonth(item.start)
        if calendarSystem.isDateInToday(item.start) { day = "Heute" }
        if calendarSystem.isDateInTomorrow(item.start) { day = "Morgen" }
        switch item.kind {
        case .training: return day + " · Training"
        case .meeting: return day + " · Termin"
        case .travel: return day + " · Reise"
        case .other: return day
        }
    }

    @ViewBuilder
    private func hero(_ item: PlannerEvent, past: Bool, running: Bool) -> some View {
        if item.isAllDay {
            NGPageLead(text: "Ganztägig")
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let minutes = Int(item.end.timeIntervalSince(item.start) / 60)
            let untilStart = Int((item.start.timeIntervalSince(flow.now) / 60).rounded(.up))
            let sub: String = running
                ? "läuft, noch " + NGDayFlow.duration(Int(item.end.timeIntervalSince(flow.now) / 60))
                : (past || untilStart > 24 * 60 ? NGDayFlow.duration(minutes) : "in " + NGDayFlow.duration(max(1, untilStart)))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(PremiumFormat.time(item.start))
                    .ngFont(.numeralL)
                    .foregroundStyle(NGColor.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("bis " + PremiumFormat.time(item.end))
                        .font(NGFont.fixed(15, weight: 500))
                        .foregroundStyle(NGColor.inkMuted)
                    Text(sub)
                        .ngFont(.callout)
                        .foregroundStyle(running ? NGColor.jadeLight : NGColor.inkSoft)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 4)
        }
    }

    @ViewBuilder
    private func placeCard(_ item: PlannerEvent) -> some View {
        if let link = NGDayFlow.joinURL(item) {
            NGNutritionCard(title: "Online") {
                HStack(spacing: 12) {
                    NGRowIconTile(icon: .video)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.location ?? link.host ?? "Online")
                            .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                        Text("Link im Termin")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    Spacer(minLength: 4)
                    NGTextButton("Link kopieren") {
                        UIPasteboard.general.string = link.absoluteString
                        Feedback.ng(.veryLight)
                    }
                }
            }
        } else if let place = item.location {
            NGNutritionCard(title: "Ort") {
                if let latitude = item.latitude, let longitude = item.longitude {
                    let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                    Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 900, longitudinalMeters: 900)),
                        interactionModes: []) {
                        Marker(item.title, coordinate: coordinate)
                            .tint(NGColor.gold)
                    }
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .allowsHitTesting(false)
                    .accessibilityLabel("Karte: " + place)
                }
                HStack(spacing: 12) {
                    NGRowIconTile(icon: .pin)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(place)
                            .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                        if let minutes = currentFlow.travelMinutes(item), let leaveAt = currentFlow.leaveAt(item) {
                            Text("\(minutes) min Weg · losgehen \(PremiumFormat.time(leaveAt))")
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func bringCard(_ item: PlannerEvent) -> some View {
        let packs = flow.morningPack.filter { $0.auto && ($0.why?.contains(item.title) ?? false) }
        if !packs.isEmpty, Calendar.current.isDate(item.start, inSameDayAs: flow.day) {
            NGNutritionCard(title: "Mitbringen") {
                VStack(spacing: 0) {
                    ForEach(packs) { pack in
                        NGDayCheckRow(item: NGDayCheck(id: pack.id, text: pack.text, why: "steht morgens in der Packliste"),
                                      done: flow.isDone(pack.id)) { value in
                            planner.update(flow.day) { $0.checks[pack.id] = value }
                        }
                    }
                }
            }
        }
    }

    /// Notiz ohne den Beitreten-Link.
    private func cleanNote(_ item: PlannerEvent) -> String? {
        guard var note = item.notes?.trimmed, !note.isEmpty else { return nil }
        if let link = NGDayFlow.joinURL(item) { note = note.replacingOccurrences(of: link.absoluteString, with: "").trimmed }
        if note.hasPrefix(CalendarService.planMarker) || note.hasPrefix(CalendarService.focusMarker) { return nil }
        return note.count > 600 ? String(note.prefix(600)) + " …" : (note.isEmpty ? nil : note)
    }

    private func eventAction(_ item: PlannerEvent) -> (title: String, icon: NGIconName, run: () -> Void)? {
        if item.kind == .training {
            return (title: "Training öffnen", icon: .run, run: onOpenTraining)
        }
        if let url = NGDayFlow.joinURL(item) {
            return (title: "Beitreten", icon: .video, run: { UIApplication.shared.open(url) })
        }
        guard currentFlow.isAway(item), let place = item.location else { return nil }
        return (title: "Route starten", icon: .route, run: {
            Feedback.ng(.snap)
            if let url = NGDayRoute.url(to: place, event: item, mode: planner.routines.commuteMode) { UIApplication.shared.open(url) }
        })
    }

    private func links(_ item: PlannerEvent) -> some View {
        VStack(spacing: 0) {
            if item.canEdit {
                NGNutritionLinkRow(title: "Bearbeiten", icon: .edit) { editing = true }
                Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                NGNutritionLinkRow(title: "Termin löschen", icon: .trash, danger: true) { confirmDelete = true }
            } else {
                Text(item.calendarItemID == nil ? "Aus dem Wochenplan – ändern im Wochenplan." : "Einladung oder schreibgeschützter Kalender – ändern in der Kalender-App.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, NGSpace.l)
        .ngMaterial()
    }

    private func delete(_ item: PlannerEvent, allFuture: Bool) {
        Task {
            if let snapshot = await calendar.delete(item, allFuture: allFuture) {
                Feedback.ng(.snap)
                onDeleted(snapshot)
            }
        }
    }
}

/// Route in Apple Karten mit dem Verkehrsmittel aus den Routinen.
enum NGDayRoute {
    static func url(to place: String, event: PlannerEvent, mode: CommuteMode?) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        var items = [URLQueryItem(name: "daddr", value: place)]
        if let latitude = event.latitude, let longitude = event.longitude {
            items = [URLQueryItem(name: "daddr", value: "\(latitude),\(longitude)")]
        }
        switch mode {
        case .walk: items.append(URLQueryItem(name: "dirflg", value: "w"))
        case .transit: items.append(URLQueryItem(name: "dirflg", value: "r"))
        case .bike: items.append(URLQueryItem(name: "dirflg", value: "c"))
        case .car: items.append(URLQueryItem(name: "dirflg", value: "d"))
        case nil: break
        }
        components?.queryItems = items
        return components?.url
    }
}

// MARK: - Neu

/// Fenster „Neu“: Termin oder Aufgabe; „Sag oder schreib es einfach“ füllt die Felder (lokal erkannt). Termine gehen in den
/// Kalender, Aufgaben in die Erinnerungen (Liste „Vela“, sonst in die App), „Jeden Tag“ in eine Routine.
struct NGNewEntryView: View {
    @ObservedObject var calendar: CalendarService
    @ObservedObject var planner: PlannerStore
    /// Bestehender Termin (Ändern).
    var editing: PlannerEvent?
    var day: Date = Calendar.current.startOfDay(for: Date())
    var kind: Kind = .event
    let onClose: () -> Void

    enum Kind: Hashable { case event, task }
    private enum When: Hashable { case morning, evening }

    @StateObject private var dictation = SpeechDictation()
    @State private var selectedKind: Kind = .event
    @State private var say = ""
    @State private var title = ""
    @State private var selectedDay = Date()
    @State private var start = 10 * 60
    @State private var end = 11 * 60
    @State private var place = ""
    @State private var remind = 10
    @State private var routine = false
    @State private var when: When = .morning
    @State private var askSpan = false
    @State private var loaded = false
    @State private var saving = false

    private var calendarSystem: Calendar { .current }

    private var days: [(value: Date, label: String)] {
        let today = calendarSystem.startOfDay(for: Date())
        var list = (0..<7).compactMap { offset -> (value: Date, label: String)? in
            guard let date = calendarSystem.date(byAdding: .day, value: offset, to: today) else { return nil }
            let label = offset == 0 ? "Heute" : (offset == 1 ? "Morgen" : PremiumFormat.weekdayShort(date) + " " + PremiumFormat.dayMonth(date))
            return (value: date, label: label)
        }
        let chosen = calendarSystem.startOfDay(for: selectedDay)
        if !list.contains(where: { $0.value == chosen }) {
            list.insert((value: chosen, label: PremiumFormat.weekdayShort(chosen) + " " + PremiumFormat.dayMonth(chosen)), at: 0)
        }
        return list
    }

    var body: some View {
        NGNutritionWindow {
            NGWindowHead(title: editing == nil ? "Neu" : "Termin ändern", onClose: onClose)
            if editing == nil {
                NGSegmented(options: [(value: Kind.event, label: "Termin"), (value: Kind.task, label: "Aufgabe")],
                            selection: $selectedKind, accessibilityLabel: "Art")
                sayField
            }
            NGNutritionField(label: "Titel", placeholder: selectedKind == .event ? "Zum Beispiel: Zahnarzt" : "Zum Beispiel: Paket zur Post",
                             text: $title)
            if !(selectedKind == .task && routine) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tag")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    NGChipRow(options: days.map { (value: $0.value, label: $0.label, icon: NGIconName?.none) },
                              isOn: { calendarSystem.isDate($0, inSameDayAs: selectedDay) }) { value in
                        Feedback.ng(.veryLight)
                        selectedDay = value
                    }
                }
            }
            if selectedKind == .event {
                timesCard
                NGNutritionField(label: "Ort", placeholder: "Adresse, Ort oder Link", text: $place)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Erinnerung")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    NGChipRow(options: [(value: 0, label: "Keine", icon: NGIconName?.none), (value: 10, label: "10 min", icon: nil),
                                        (value: 30, label: "30 min", icon: nil), (value: 60, label: "1 h", icon: nil)],
                              isOn: { $0 == remind }, wrap: true) { value in
                        Feedback.ng(.veryLight)
                        remind = value
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    NGOptionRow(label: "Jeden Tag", sub: "Wird Teil einer Routine") {
                        Toggle("Jeden Tag", isOn: $routine)
                            .toggleStyle(.ng)
                            .labelsHidden()
                    }
                    if routine {
                        NGSegmented(options: [(value: When.morning, label: "Morgens"), (value: When.evening, label: "Abends")],
                                    selection: $when, small: true, accessibilityLabel: "Routine")
                    }
                }
                .padding(NGSpace.l)
                .ngMaterial()
            }
        } dock: {
            NGGoldButton(title: saving ? "Wird gesichert …" : (selectedKind == .event ? "Termin sichern" : "Aufgabe sichern")) {
                if editing?.isRecurring == true {
                    askSpan = true
                } else {
                    save(allFuture: false)
                }
            }
            .disabled(title.trimmed.isEmpty || saving)
            .opacity(title.trimmed.isEmpty ? 0.45 : 1)
        }
        .onAppear(perform: load)
        .onChange(of: dictation.transcript) { _, value in
            if dictation.isRecording, !value.isEmpty { say = value }
        }
        .onChange(of: dictation.isRecording) { _, recording in
            if !recording, !say.trimmed.isEmpty { fill(from: say) }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        .confirmationDialog("Wiederkehrender Termin", isPresented: $askSpan, titleVisibility: .visible) {
            Button("Nur dieser Termin") { save(allFuture: false) }
            Button("Alle folgenden") { save(allFuture: true) }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    private var sayField: some View {
        HStack(spacing: NGSpace.s) {
            TextField("", text: $say, prompt: Text("Sag oder schreib es einfach").foregroundStyle(NGColor.inkMuted))
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .tint(NGColor.gold)
                .submitLabel(.done)
                .onSubmit { fill(from: say) }
                .padding(.horizontal, NGSpace.l)
                .frame(height: 50)
                .ngMaterial(radius: 16)
            if dictation.isAvailable {
                Button {
                    Feedback.ng(.snap)
                    dictation.toggle()
                } label: {
                    Group {
                        if dictation.isRecording {
                            VelaOrb(state: .listening, size: .inline, tint: NGColor.goldLight)
                        } else {
                            NGIcon(name: .mic, size: 19)
                        }
                    }
                    .foregroundStyle(NGColor.ink)
                    .frame(width: 50, height: 50)
                    .ngGlass(in: Circle(), interactive: true)
                    .contentShape(Circle())
                }
                .buttonStyle(.ngGlass)
                .accessibilityLabel(dictation.isRecording ? "Hört zu" : "Sprechen")
            }
        }
    }

    private var timesCard: some View {
        VStack(spacing: 6) {
            NGOptionRow(label: "Beginn") {
                NGStepper(accessibilityName: "Beginn", canDecrement: start > 0, canIncrement: start < 23 * 60 + 45, compact: true,
                          onStep: { direction in
                              let next = max(0, min(23 * 60 + 45, start + direction * 15))
                              end = max(end + (next - start), next + 15)
                              start = next
                              Feedback.ng(.veryLight)
                          }) {
                    Text(Self.clock(start))
                        .font(NGFont.fixed(15, weight: 600))
                        .foregroundStyle(NGColor.ink)
                }
            }
            NGOptionRow(label: "Ende", sub: NGDayFlow.duration(end - start)) {
                NGStepper(accessibilityName: "Ende", canDecrement: end > start + 15, canIncrement: end < 23 * 60 + 59, compact: true,
                          onStep: { direction in
                              end = max(start + 15, min(23 * 60 + 59, end + direction * 15))
                              Feedback.ng(.veryLight)
                          }) {
                    Text(Self.clock(end))
                        .font(NGFont.fixed(15, weight: 600))
                        .foregroundStyle(NGColor.ink)
                }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    static func clock(_ minutes: Int) -> String {
        let value = ((minutes % 1440) + 1440) % 1440
        return "\(value / 60):" + String(format: "%02d", value % 60)
    }

    private func minutes(of date: Date) -> Int {
        let parts = calendarSystem.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        selectedKind = kind
        selectedDay = day
        if let editing {
            title = editing.title
            selectedDay = calendarSystem.startOfDay(for: editing.start)
            start = minutes(of: editing.start)
            end = max(start + 15, minutes(of: editing.end))
            place = editing.location ?? ""
            remind = editing.alarmMinutes ?? 0
        } else {
            let now = minutes(of: Date())
            start = min(23 * 60, ((now + 59) / 60) * 60)
            end = start + 60
        }
    }

    /// Freitext → Felder (lokale Erkennung: Art, Tag, Uhrzeit).
    private func fill(from text: String) {
        guard let item = BrainDumpSorter.local(text, day: calendarSystem.startOfDay(for: Date())).first else { return }
        withAnimation(NGMotion.luxe(0.4)) {
            title = item.text
            if item.kind == .task { selectedKind = .task }
            if item.kind == .event || item.kind == .training { selectedKind = .event }
            if let date = item.date { selectedDay = calendarSystem.startOfDay(for: date) }
            if let minutes = item.minutes {
                start = minutes
                end = minutes + 60
            }
        }
        Feedback.ng(.doubleShort)
    }

    private func date(_ minutes: Int) -> Date {
        calendarSystem.date(byAdding: .minute, value: minutes, to: calendarSystem.startOfDay(for: selectedDay)) ?? selectedDay
    }

    private func save(allFuture: Bool) {
        guard !saving else { return }
        let name = title.trimmed
        guard !name.isEmpty else { return }
        saving = true
        if selectedKind == .task {
            if routine {
                let item = PackItem(icon: "checkmark.circle", label: name)
                if when == .morning {
                    var list = planner.routines.morning ?? NGDayFlow.defaultMorning
                    list.append(item)
                    planner.routines.morning = list
                } else {
                    planner.routines.evening.append(EveningStep(icon: "checkmark.circle", label: name))
                }
                Feedback.ng(.success)
                onClose()
                return
            }
            let due = selectedDay
            Task {
                if RemindersService.shared.access == .granted {
                    await RemindersService.shared.addTask(title: name, due: due)
                } else {
                    planner.update(due) { $0.top3.append(PlannerTask(title: name)) }
                }
                Feedback.ng(.success)
                onClose()
            }
            return
        }
        let trimmedPlace = place.trimmed
        var location: String?
        if !trimmedPlace.isEmpty { location = trimmedPlace }
        var alarmMinutes: Int?
        if remind > 0 { alarmMinutes = remind }
        let draft = CalendarService.EventDraft(
            title: name, start: date(start), end: date(end), location: location,
            notes: editing?.notes, alarmMinutes: alarmMinutes
        )
        Task {
            let ok: Bool
            if let editing {
                ok = await calendar.update(editing, with: draft, allFuture: allFuture)
            } else {
                ok = await calendar.create(draft)
            }
            saving = false
            if ok {
                Feedback.ng(.success)
                onClose()
            }
        }
    }
}

// MARK: - Routinen

/// Routinen: Morgens (Puffer, Wegzeit, Verkehrsmittel, Erledigen, Einpacken, Ergänzt die App, Ergänzungen) und Abends
/// (Ins Bett, Vor dem Schlafen, Ergänzungen, Erinnerungen).
struct NGRoutinesPage: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var preferences: PremiumPreferences
    let sleepPlan: SleepPlan
    let windDown: Date
    let startEvening: Bool
    let onToggleEveningReminder: (Bool) -> Void
    let onToast: (String) -> Void
    let onClose: () -> Void

    private enum Part: Hashable { case morning, evening }

    @State private var part: Part = .morning
    @State private var loaded = false
    @State private var addingRuleCondition: PackCondition = .training

    private var routines: PlannerRoutines { planner.routines }

    var body: some View {
        NGAreaPage(kicker: "Tag", title: "Routinen", foot: "Schlafenszeit und Wecker passend zu deinem Schlafziel", onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGSegmented(options: [(value: Part.morning, label: "Morgens"), (value: Part.evening, label: "Abends")],
                            selection: $part, accessibilityLabel: "Routine")
                if part == .morning {
                    morning
                } else {
                    evening
                }
            }
            .animation(NGMotion.luxe(0.4), value: part)
        } rest: {
            EmptyView()
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            part = startEvening ? .evening : .morning
        }
    }

    // MARK: Morgens

    @ViewBuilder
    private var morning: some View {
        NGNutritionCard(title: "Zeiten") {
            NGOptionRow(label: "Puffer", sub: "Vor dem Weg zum ersten Termin") {
                minuteStepper("Puffer", value: routines.bufferMinutes ?? 10, step: 5, range: 0...60) {
                    planner.routines.bufferMinutes = $0
                }
            }
            NGOptionRow(label: "Wegzeit", sub: "Wenn Apple Karten keinen Weg kennt") {
                minuteStepper("Wegzeit", value: routines.commuteMinutes, step: 5, range: 0...180) {
                    planner.routines.commuteMinutes = $0
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Unterwegs")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                NGChipRow(options: CommuteMode.allCases.map { (value: $0, label: $0.label, icon: NGIconName?.none) },
                          isOn: { $0 == routines.commuteMode }, wrap: true) { mode in
                    Feedback.ng(.veryLight)
                    planner.routines.commuteMode = mode
                }
            }
            NGOptionRow(label: "Erinnerung zum Losgehen", sub: "20 min vorher") {
                Toggle("Erinnerung zum Losgehen", isOn: Binding(get: { planner.routines.remindDeparture },
                                                               set: { planner.routines.remindDeparture = $0; reschedule() }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
        }
        NGNutritionCard(title: "Erledigen") {
            NGEditList(items: (routines.morning ?? NGDayFlow.defaultMorning).map { (id: $0.id, text: $0.label, sub: $0.condition.map { "nur " + $0.shortLabel.lowercased() }) },
                       addLabel: "Neue Gewohnheit") { change in
                var list = planner.routines.morning ?? NGDayFlow.defaultMorning
                apply(change, to: &list) { PackItem(icon: "checkmark.circle", label: $0) }
                planner.routines.morning = list
            }
        }
        NGNutritionCard(title: "Einpacken") {
            NGEditList(items: routines.always.map { (id: $0.id, text: $0.label, sub: $0.subtitle) }, addLabel: "Immer dabei") { change in
                var list = planner.routines.always
                apply(change, to: &list) { PackItem(icon: "bag", label: $0) }
                planner.routines.always = list
            }
        }
        NGNutritionCard(title: "Ergänzt die App") {
            NGEditList(items: routines.rules.map { (id: $0.id, text: $0.label, sub: $0.condition.map { $0.label }) },
                       addLabel: "Wenn …") { change in
                var list = planner.routines.rules
                let condition = addingRuleCondition
                apply(change, to: &list) { PackItem(icon: "bag", label: $0, condition: condition) }
                planner.routines.rules = list
            }
            NGChipRow(options: PackCondition.allCases.map { (value: $0, label: $0.shortLabel, icon: NGIconName?.none) },
                      isOn: { $0 == addingRuleCondition }, wrap: true) { value in
                addingRuleCondition = value
            }
            Text("Neue Einträge gelten für die gewählte Bedingung.")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        }
        supplementsCard
    }

    // MARK: Abends

    @ViewBuilder
    private var evening: some View {
        let suggested = minutes(of: sleepPlan.bedtime)
        NGNutritionCard(title: "Zeiten") {
            NGOptionRow(label: "Ins Bett", sub: "Für \(NGDayFlow.duration(Int(sleepPlan.need / 60))) Schlaf: \(NGNewEntryView.clock(suggested))") {
                minuteStepper("Ins Bett", value: routines.bedMinutes ?? suggested, step: 15, range: 0...1439, clock: true) {
                    planner.routines.bedMinutes = $0
                }
            }
            NGOptionRow(label: "Wecker", sub: "Aus Weckzeit und Schlafziel (Einstellungen → Schlaf)") {
                Text(PremiumFormat.time(sleepPlan.wake))
                    .font(NGFont.fixed(15, weight: 600))
                    .foregroundStyle(NGColor.ink)
            }
            if routines.bedMinutes != nil {
                NGTextButton("Bettzeit aus dem Schlafziel", role: .quiet) { planner.routines.bedMinutes = nil }
            }
        }
        NGNutritionCard(title: "Vor dem Schlafen") {
            NGEditList(items: routines.evening.map { (id: $0.id, text: $0.label, sub: $0.auto.map { Self.autoLabel($0) }) },
                       addLabel: "Neue Gewohnheit") { change in
                var list = planner.routines.evening
                apply(change, to: &list) { EveningStep(icon: "checkmark.circle", label: $0) }
                planner.routines.evening = list
            }
            Text("Dazu kommt beim Richten, was die Termine am nächsten Tag verlangen.")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
        }
        NGNutritionCard(title: "Erinnerungen") {
            NGOptionRow(label: "Abendroutine", sub: "Zu Beginn des Runterfahrens · \(PremiumFormat.time(windDown))") {
                Toggle("Abendroutine", isOn: Binding(get: { preferences.windDownReminder }, set: { onToggleEveningReminder($0) }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
            NGOptionRow(label: "Tag abschließen", sub: "Nach der Abendroutine") {
                Toggle("Tag abschließen", isOn: Binding(get: { planner.routines.remindReview },
                                                       set: { planner.routines.remindReview = $0; reschedule() }))
                    .toggleStyle(.ng)
                    .labelsHidden()
            }
        }
        supplementsCard
    }

    private static func autoLabel(_ auto: EveningAuto) -> String {
        switch auto {
        case .alarm: return "eigener Schritt „Wecker“"
        case .pack: return "beim Richten"
        case .windDown: return "mit Erinnerung"
        }
    }

    private var supplementsCard: some View {
        NGNutritionCard(title: "Ergänzungen") {
            NGEditList(items: routines.supplements.map { (id: $0.id, text: $0.label, sub: $0.morning ? "morgens" : "abends") },
                       addLabel: part == .morning ? "Morgens nehmen" : "Abends nehmen") { change in
                var list = planner.routines.supplements
                let morningPart = part == .morning
                apply(change, to: &list) { Supplement(label: $0, morning: morningPart) }
                planner.routines.supplements = list
            }
        }
    }

    // MARK: Helfer

    private func minutes(of date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private func minuteStepper(_ name: String, value: Int, step: Int, range: ClosedRange<Int>, clock: Bool = false,
                               set: @escaping (Int) -> Void) -> some View {
        NGStepper(accessibilityName: name, canDecrement: clock || value > range.lowerBound, canIncrement: clock || value < range.upperBound,
                  compact: true, onStep: { direction in
                      var next = value + direction * step
                      if clock {
                          next = (next + 1440) % 1440
                      } else {
                          next = min(range.upperBound, max(range.lowerBound, next))
                      }
                      set(next)
                      Feedback.ng(.veryLight)
                  }) {
            Text(clock ? NGNewEntryView.clock(value) : "\(value) min")
                .font(NGFont.fixed(15, weight: 600))
                .foregroundStyle(NGColor.ink)
        }
    }

    private func apply<Item: Identifiable>(_ change: NGEditList.Change, to list: inout [Item], make: (String) -> Item) where Item.ID == UUID {
        switch change {
        case .add(let text):
            list.append(make(text))
        case .remove(let id):
            list.removeAll { $0.id == id }
        case .move(let id, let offset):
            guard let index = list.firstIndex(where: { $0.id == id }) else { return }
            let target = index + offset
            guard list.indices.contains(target) else { return }
            list.swapAt(index, target)
        }
    }

    private func reschedule() {
        let current = planner.routines
        let windDownTime = windDown
        Task {
            let allowed = await PlannerReminders.reschedule(routines: current, windDown: windDownTime)
            if !allowed { onToast("Mitteilungen sind für die App ausgeschaltet") }
        }
    }
}

/// Bearbeitbare Liste: Einträge mit Entfernen (lange drücken: nach oben/unten), unten ein Feld zum Hinzufügen.
struct NGEditList: View {
    enum Change {
        case add(String)
        case remove(UUID)
        case move(UUID, Int)
    }

    let items: [(id: UUID, text: String, sub: String?)]
    let addLabel: String
    let onChange: (Change) -> Void

    @State private var text = ""

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.text)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                        if let sub = item.sub {
                            Text(sub)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                    }
                    Spacer(minLength: 6)
                    Button {
                        Feedback.ng(.veryLight)
                        withAnimation(NGMotion.luxe(0.4)) { onChange(.remove(item.id)) }
                    } label: {
                        NGIcon(name: .close, size: 15, strokeWidth: 2.2)
                            .foregroundStyle(NGColor.inkSoft)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(NGColor.fillSoft))
                            .frame(width: 40, height: NGLayout.hitTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.ngGlass)
                    .accessibilityLabel(item.text + " entfernen")
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .contextMenu {
                    if index > 0 {
                        Button { onChange(.move(item.id, -1)) } label: { Label("Nach oben", systemImage: "arrow.up") }
                    }
                    if index < items.count - 1 {
                        Button { onChange(.move(item.id, 1)) } label: { Label("Nach unten", systemImage: "arrow.down") }
                    }
                }
                Rectangle().fill(NGColor.hairline).frame(height: 0.5)
            }
            HStack(spacing: NGSpace.s) {
                TextField("", text: $text, prompt: Text(addLabel).foregroundStyle(NGColor.inkMuted))
                    .ngFont(.body)
                    .foregroundStyle(NGColor.ink)
                    .tint(NGColor.gold)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .frame(height: 46)
                NGTextButton("Hinzufügen", action: add)
                    .disabled(text.trimmed.isEmpty)
            }
        }
    }

    private func add() {
        let value = text.trimmed
        guard !value.isEmpty else { return }
        Feedback.ng(.snap)
        withAnimation(NGMotion.luxe(0.4)) { onChange(.add(value)) }
        text = ""
    }
}
