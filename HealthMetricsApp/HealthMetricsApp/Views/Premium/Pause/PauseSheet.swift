import SwiftUI

/// Öffnet "Pause einlegen" – neu (mit Art, optional Zeitraum aus dem Kalender) oder zum Bearbeiten.
struct PauseSheetRequest: Identifiable {
    let id = UUID()
    var type: PauseType = .vacation
    var editing: Pause?
    /// Vorgeschlagener Zeitraum (erster und letzter Tag).
    var start: Date?
    var end: Date?
    /// Kalendertreffer ("Mallorca"), der den Zeitraum geliefert hat.
    var calendarHint: String?
}

/// Teil 19 · "Pause einlegen" (`1_urlaub_starten.png`) und Wochenend-Modus (`2_wochenende.png`): Art-Kacheln,
/// Zeitraum als wischbarer Tage-Streifen, "Was pausiert" mit Schaltern (Standard je Art aus
/// `PauseEffects.defaults`) und der Start-Button in Akzentfarbe.
struct PauseSheet: View {
    let request: PauseSheetRequest
    let onClose: () -> Void
    /// Gespeichert, gestartet oder beendet – Text für den Hinweis auf der Startseite.
    let onDone: (String) -> Void

    @ObservedObject private var store = PauseStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var type: PauseType
    @State private var effects: PauseEffects
    @State private var startDay: Date
    @State private var endDay: Date
    @State private var pickingEnd = false
    @State private var openEnded: Bool
    @State private var name: String
    @State private var weekend: WeekendSchedule
    @State private var confirmingEnd = false

    private static let stripLength = 60
    private static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    init(request: PauseSheetRequest, onClose: @escaping () -> Void, onDone: @escaping (String) -> Void) {
        self.request = request
        self.onClose = onClose
        self.onDone = onDone
        let calendar = Calendar.current
        let editing = request.editing
        let type = editing?.type ?? request.type
        let weekend = PauseCenter.current.weekend
        let start = calendar.startOfDay(for: editing?.start ?? request.start ?? Date())
        let suggestedEnd = calendar.date(byAdding: .day, value: type == .vacation ? 6 : 2, to: start) ?? start
        let end = editing?.end.map { calendar.startOfDay(for: $0.addingTimeInterval(-1)) }
            ?? request.end.map { calendar.startOfDay(for: $0) }
            ?? suggestedEnd
        _type = State(initialValue: type)
        _weekend = State(initialValue: weekend)
        _effects = State(initialValue: editing?.effects ?? Self.suggested(type, weekend: weekend))
        _startDay = State(initialValue: start)
        _endDay = State(initialValue: max(end, start))
        _openEnded = State(initialValue: editing.map { $0.end == nil } ?? false)
        _name = State(initialValue: editing?.name ?? "")
    }

    private static func suggested(_ type: PauseType, weekend: WeekendSchedule) -> PauseEffects {
        type == .weekend && weekend.enabled ? weekend.effects : PauseEffects.defaults(for: type)
    }

    private var isEditing: Bool { request.editing != nil }
    /// Laufende Pause: Beginn liegt fest, nur das Ende lässt sich verschieben.
    private var startLocked: Bool { request.editing.map { $0.start <= Date() } ?? false }
    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var dayCount: Int {
        (Calendar.current.dateComponents([.day], from: startDay, to: endDay).day ?? 0) + 1
    }

    var body: some View {
        ZStack {
            ScreenGlow(colors: (type.color.opacity(0.14), type.color.opacity(0.05)))
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    intro
                    if !isEditing { typeTiles }
                    switch type {
                    case .weekend: weekendSection
                    case .sick: sickNote
                    case .vacation, .custom: rangeSection
                    }
                    effectsSection
                    actions
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .animation(reduceMotion ? nil : .premium(0.3), value: type)
        .confirmationDialog(endQuestion, isPresented: $confirmingEnd, titleVisibility: .visible) {
            Button(endConfirmTitle, role: type == .sick ? nil : .destructive, action: endPause)
            Button("Abbrechen", role: .cancel) {}
        }
    }

    // MARK: Kopf

    private var header: some View {
        ZStack {
            Text("Pause")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "xmark", label: "Schließen", action: onClose)
                Spacer()
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(isEditing ? "\(request.editing?.title ?? type.title) bearbeiten" : (type == .weekend ? "Wochenend-Modus" : "Pause einlegen"))
                .font(AppPalette.headline(24, .bold))
                .pulseHeadline(24)
                .foregroundStyle(AppPalette.textPrimary)
            Text(introText)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
    }

    private var introText: String {
        switch type {
        case .weekend: return "Jede Woche automatisch – an diesen Tagen wird die App ruhiger."
        case .sick: return "Erholung zuerst. Ziele und Trainingsvorschläge ruhen, bis du wieder fit bist."
        case .vacation, .custom: return "Ziele, Erinnerungen und Vorschläge machen Pause. Gemessen wird weiter – nur ohne Druck."
        }
    }

    // MARK: Art

    private var typeTiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(PauseType.allCases) { item in
                Button { select(item) } label: { tile(item) }
                    .buttonStyle(PlayfulPressStyle(scale: 0.97))
                    .accessibilityAddTraits(item == type ? .isSelected : [])
            }
        }
    }

    private func tile(_ item: PauseType) -> some View {
        let selected = item == type
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Image(systemName: item.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(item.color)
                .frame(width: 40, height: 40)
                .background(item.color.opacity(0.16), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                .padding(.bottom, 12)
            Text(item.title)
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Text(item == .weekend && weekend.enabled ? "aktiv · \(weekend.summary)" : item.subtitle)
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(selected ? item.color.opacity(0.1) : Color.white.opacity(0.04), in: shape)
        .overlay(shape.strokeBorder(selected ? item.color.opacity(0.85) : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1))
        .contentShape(shape)
    }

    private func select(_ item: PauseType) {
        guard item != type else { return }
        Feedback.play(.select)
        type = item
        effects = Self.suggested(item, weekend: weekend)
        pickingEnd = false
        if item != .custom { openEnded = false }
    }

    // MARK: Zeitraum

    private var rangeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Zeitraum")
                    .font(AppPalette.font(19, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                if !openEnded {
                    Text("\(dayCount) Tag\(dayCount == 1 ? "" : "e")")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(type.color)
                        .monospacedDigit()
                }
            }
            if type == .custom {
                TextField("Name (optional)", text: $name)
                    .font(AppPalette.font(16, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            dayStrip
            HStack {
                Text(PauseText.day(startLocked ? (request.editing?.start ?? startDay) : startDay))
                Spacer()
                Text("bis").foregroundStyle(AppPalette.textMuted)
                Spacer()
                Text(openEnded ? "offen" : PauseText.day(endDay))
            }
            .font(AppPalette.font(15, .medium))
            .foregroundStyle(AppPalette.textPrimary)
            Text(stripHint)
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
            if type == .custom {
                Toggle(isOn: $openEnded.animation(.premium(0.25))) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Offen lassen").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
                        Text("läuft, bis du sie beendest").font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textSecondary)
                    }
                }
                .tint(type.color)
            }
            if let hint = request.calendarHint {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "calendar")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(type.color)
                    Text("Im Kalender gefunden: „\(hint)“ · übernommen")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .nutritionCard(padding: 18)
    }

    private var stripHint: String {
        if startLocked { return "Läuft seit \(PauseText.day(request.editing?.start ?? startDay)) – tippe auf den letzten Tag." }
        if openEnded { return "Tippe auf den ersten Tag." }
        return pickingEnd ? "Jetzt den letzten Tag antippen." : "Tippe auf den ersten Tag, dann auf den letzten."
    }

    private var stripDays: [Date] {
        let calendar = Calendar.current
        let first = min(today, startDay)
        return (0..<Self.stripLength).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    private var dayStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(stripDays, id: \.self) { day in
                        dayCell(day).id(day)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onAppear {
                let calendar = Calendar.current
                let anchor = calendar.date(byAdding: .day, value: -1, to: startDay) ?? startDay
                proxy.scrollTo(max(anchor, stripDays.first ?? anchor), anchor: .leading)
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let calendar = Calendar.current
        let last = openEnded ? startDay : endDay
        let inRange = day >= startDay && day <= last
        let isStart = calendar.isDate(day, inSameDayAs: startDay)
        let isEnd = calendar.isDate(day, inSameDayAs: last)
        let selectable = day >= today
        return Button { tap(day) } label: {
            VStack(spacing: 6) {
                Text(WeekPlan.weekdayShort(day))
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(inRange ? type.color.opacity(0.9) : AppPalette.textMuted)
                Text("\(calendar.component(.day, from: day))")
                    .font(AppPalette.font(15.5, .bold))
                    .monospacedDigit()
                    .foregroundStyle(isStart || isEnd ? AppPalette.bgApp : (inRange ? AppPalette.textPrimary : AppPalette.textSecondary))
                    .frame(width: 32, height: 32)
                    .background(isStart || isEnd ? type.color : .clear, in: Circle())
            }
            .frame(width: 42, height: 70)
            .background {
                if inRange {
                    UnevenRoundedRectangle(
                        topLeadingRadius: isStart ? 16 : 0, bottomLeadingRadius: isStart ? 16 : 0,
                        bottomTrailingRadius: isEnd ? 16 : 0, topTrailingRadius: isEnd ? 16 : 0,
                        style: .continuous
                    )
                    .fill(type.color.opacity(0.14))
                }
            }
            .opacity(selectable ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!selectable)
        .accessibilityLabel(PauseText.day(day))
    }

    private func tap(_ day: Date) {
        Feedback.play(.select)
        withAnimation(reduceMotion ? nil : .premium(0.25)) {
            if startLocked {
                endDay = max(day, today)
            } else if openEnded || !pickingEnd || day < startDay {
                startDay = day
                if endDay < day { endDay = day }
                pickingEnd = !openEnded
            } else {
                endDay = day
                pickingEnd = false
            }
        }
    }

    // MARK: Krank

    private var sickNote: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "heart.text.square")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(type.color)
            Text("Startet sofort und läuft, bis du „Wieder fit“ tippst. Gemessen wird weiter – Ziele und Training ruhen.")
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .nutritionCard(padding: 18, tint: type.color)
    }

    // MARK: Wochenende

    private var weekendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Wann")
                .font(AppPalette.font(19, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack(spacing: 6) {
                ForEach(Self.weekdayOrder, id: \.self) { weekday in
                    let on = weekend.days.contains(weekday)
                    Button { toggleDay(weekday) } label: {
                        Text(WeekendSchedule.dayNames[weekday - 1])
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(on ? AppPalette.bgApp : AppPalette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(on ? type.color : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle(scale: 0.94))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack(spacing: 10) {
                timeTile("Beginnt", day: weekend.startDayName, minutes: $weekend.startMinutes)
                timeTile("Endet", day: weekend.endDayName, minutes: $weekend.endMinutes)
            }
            HStack(spacing: 10) {
                Image(systemName: "moon")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(type.color)
                Text("Weckzeit am Wochenende")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer(minLength: 4)
                DatePicker("Weckzeit", selection: dateBinding($weekend.wakeMinutes), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(type.color)
            }
            Text("Bettzeit, Planer-Phasen und Abend-Intro rechnen damit.")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
        }
        .nutritionCard(padding: 18)
    }

    private func timeTile(_ label: String, day: String, minutes: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label)
            HStack(spacing: 6) {
                Text(day)
                    .font(AppPalette.font(18, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                DatePicker(label, selection: dateBinding(minutes), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(type.color)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func dateBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(minutes.wrappedValue) * 60) },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (components.hour ?? 0) * 60 + (components.minute ?? 0)
            }
        )
    }

    /// Mindestens ein, höchstens sechs Tage (ein Block braucht einen Vorabend).
    private func toggleDay(_ weekday: Int) {
        if let index = weekend.days.firstIndex(of: weekday) {
            guard weekend.days.count > 1 else { return }
            weekend.days.remove(at: index)
        } else {
            guard weekend.days.count < 6 else { return }
            weekend.days.append(weekday)
        }
        Feedback.play(.select)
    }

    // MARK: Was pausiert

    private var effectsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                PremiumLabel(text: type == .weekend ? "Was ändert sich" : "Was pausiert")
                Spacer()
                Text(effectsNote)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.horizontal, 4)
            VStack(spacing: 0) {
                let rows = PauseEffectRow.rows(for: type)
                ForEach(Array(rows.enumerated()), id: \.element) { index, row in
                    if index > 0 {
                        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 56)
                    }
                    effectToggle(row)
                }
            }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.075), lineWidth: 1))
        }
    }

    private var effectsNote: String {
        if type == .custom { return "einzeln wählbar" }
        return effects == PauseEffects.defaults(for: type) ? "Vorschlag für \(type.title)" : "angepasst"
    }

    private func effectToggle(_ row: PauseEffectRow) -> some View {
        HStack(spacing: 14) {
            Image(systemName: row.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(row.color)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title(for: type))
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.detail(for: type, isOn: effects[keyPath: row.keyPath], wakeMinutes: weekend.wakeMinutes))
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle(row.title(for: type), isOn: Binding(
                get: { effects[keyPath: row.keyPath] },
                set: { value in
                    effects[keyPath: row.keyPath] = value
                    Feedback.play(.tick)
                }
            ))
            .labelsHidden()
            .tint(type.color)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 64)
    }

    // MARK: Aktionen

    private var actions: some View {
        VStack(spacing: 12) {
            Button(action: save) {
                HStack(spacing: 10) {
                    Image(systemName: isEditing || type == .weekend ? "checkmark" : type.icon)
                        .font(.system(size: 16, weight: .bold))
                    Text(primaryTitle)
                        .font(AppPalette.font(17, .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(type.color, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())

            if let footnote {
                Text(footnote)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            if isEditing || (type == .weekend && store.weekend.enabled) {
                Button { confirmingEnd = true } label: {
                    Text(secondaryTitle)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(type == .sick ? type.color : AppPalette.accentRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 6)
    }

    private var plansAhead: Bool { !isEditing && startDay > today && (type == .vacation || type == .custom) }

    private var primaryTitle: String {
        if isEditing { return "Änderungen speichern" }
        switch type {
        case .weekend: return "Wochenend-Modus speichern"
        case .sick: return "Krank-Pause starten"
        case .vacation, .custom:
            guard plansAhead else { return "Pause starten" }
            return "\(type == .vacation ? "Urlaub" : "Pause") planen · ab \(PauseText.day(startDay))"
        }
    }

    private var footnote: String? {
        if plansAhead { return "Beginnt automatisch. Du kannst jederzeit beenden." }
        if type == .weekend { return "Läuft jede Woche automatisch. Der Sonntag behält die Wochenplanung." }
        if !isEditing { return "Du kannst jederzeit beenden." }
        return nil
    }

    private var secondaryTitle: String {
        if type == .weekend { return isEditing ? "Pause beenden" : "Wochenend-Modus ausschalten" }
        guard let pause = request.editing else { return "Pause beenden" }
        if pause.start > Date() { return "Geplante Pause löschen" }
        return pause.type == .sick ? "Wieder fit" : "Pause jetzt beenden"
    }

    private var endQuestion: String {
        if type == .weekend && !isEditing { return "Wochenend-Modus ausschalten?" }
        guard let pause = request.editing else { return "Pause beenden?" }
        if pause.start > Date() { return "Geplante Pause löschen?" }
        return pause.type == .sick ? "Wieder fit?" : "\(pause.title) beenden?"
    }

    private var endConfirmTitle: String {
        if type == .weekend && !isEditing { return "Ausschalten" }
        if let pause = request.editing, pause.start > Date() { return "Löschen" }
        return type == .sick ? "Ich bin wieder fit" : "Jetzt beenden"
    }

    private func save() {
        let calendar = Calendar.current
        let now = Date()
        if type == .weekend {
            var schedule = weekend
            schedule.enabled = true
            schedule.effects = effects
            schedule.skippedUntil = nil
            store.saveWeekend(schedule)
            Feedback.play(.success)
            onDone("Wochenend-Modus aktiv · \(schedule.summary)")
            return
        }
        var pause = request.editing ?? Pause(type: type, start: now, effects: effects)
        pause.type = type
        pause.effects = effects
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        pause.name = type == .custom && !trimmed.isEmpty ? trimmed : nil
        if type == .sick {
            pause.end = nil
        } else {
            if !startLocked {
                pause.start = startDay <= today ? now : startDay
            }
            pause.end = openEnded ? nil : calendar.date(byAdding: .day, value: 1, to: endDay)
        }
        store.save(pause)
        Feedback.play(.success)
        if isEditing {
            onDone("\(pause.title) aktualisiert")
        } else if pause.start > now {
            onDone("\(pause.title) geplant · ab \(PauseText.day(pause.start))")
        } else {
            onDone(type == .sick ? "Gute Besserung – die App fährt runter." : "\(pause.title) gestartet – genieß die Pause.")
        }
    }

    private func endPause() {
        if type == .weekend && !isEditing {
            var schedule = weekend
            schedule.enabled = false
            store.saveWeekend(schedule)
            Feedback.play(.soft)
            onDone("Wochenend-Modus ausgeschaltet")
            return
        }
        guard let pause = request.editing else { return }
        let planned = pause.start > Date()
        store.end(pause.id)
        Feedback.play(.success)
        if planned {
            onDone("Geplante Pause gelöscht")
        } else {
            onDone(pause.type == .sick ? "Schön, dass du wieder fit bist." : "\(pause.title) beendet – willkommen zurück.")
        }
    }
}

/// Zeilen von "Was pausiert" je Art (Reihenfolge wie im Design).
enum PauseEffectRow: Hashable {
    case trainingGoal, calorieGoal, adaptiveTdee, reminders, sleepTimes, detection, tour, trends

    static func rows(for type: PauseType) -> [PauseEffectRow] {
        switch type {
        case .weekend: return [.reminders, .sleepTimes, .calorieGoal, .trainingGoal]
        case .vacation, .custom: return [.trainingGoal, .calorieGoal, .adaptiveTdee, .reminders, .detection, .tour, .trends]
        case .sick: return [.trainingGoal, .calorieGoal, .adaptiveTdee, .reminders, .sleepTimes, .detection, .tour, .trends]
        }
    }

    var keyPath: WritableKeyPath<PauseEffects, Bool> {
        switch self {
        case .trainingGoal: return \.trainingGoal
        case .calorieGoal: return \.calorieGoal
        case .adaptiveTdee: return \.adaptiveTdee
        case .reminders: return \.reminders
        case .sleepTimes: return \.sleepTimes
        case .detection: return \.detection
        case .tour: return \.tour
        case .trends: return \.trends
        }
    }

    var icon: String {
        switch self {
        case .trainingGoal: return "dumbbell"
        case .calorieGoal: return "drop"
        case .adaptiveTdee: return "chart.line.flattrend.xyaxis"
        case .reminders: return "bell"
        case .sleepTimes: return "alarm"
        case .detection: return "scope"
        case .tour: return "sun.max"
        case .trends: return "chart.bar"
        }
    }

    var color: Color {
        switch self {
        case .trainingGoal: return AppPalette.fillSuccess
        case .calorieGoal: return AppPalette.accentCoral
        case .adaptiveTdee: return AppPalette.gold
        case .reminders: return AppPalette.accentBlue
        case .sleepTimes: return AppPalette.age
        case .detection: return AppPalette.lilac
        case .tour: return AppPalette.age
        case .trends: return AppPalette.textSecondary
        }
    }

    func title(for type: PauseType) -> String {
        switch self {
        case .trainingGoal: return type == .weekend ? "Training" : "Trainingsziel & Wochenplan"
        case .calorieGoal: return "Kalorienziel"
        case .adaptiveTdee: return "Lernender Verbrauch"
        case .reminders: return type == .weekend ? "Los-Check & Morgen-Erinnerung" : "Erinnerungen"
        case .sleepTimes: return "Eigene Schlafzeiten"
        case .detection: return "Trainingserkennung"
        case .tour: return "Morgen-Tour"
        case .trends: return "Trends & AyriAge"
        }
    }

    func detail(for type: PauseType, isOn: Bool, wakeMinutes: Int) -> String {
        switch self {
        case .trainingGoal:
            if type == .weekend { return isOn ? "Wochenziel ausgesetzt · Training zählt trotzdem" : "bleibt aktiv · Sonntag weiter mit Wochenplanung" }
            return type == .sick ? "Wochenziel ausgesetzt · keine Trainingserinnerungen" : "Wochenziel ausgesetzt · Training zählt trotzdem"
        case .calorieGoal:
            switch type {
            case .weekend: return "Wochenschnitt zählt · Tagesziel nur als Richtwert"
            case .sick: return "Erhaltung statt Defizit · Protein-Fokus"
            case .vacation, .custom: return "nur protokollieren, ohne Tagesziel"
            }
        case .adaptiveTdee:
            return "Tage fließen nicht in den gelernten Verbrauch ein"
        case .reminders:
            switch type {
            case .weekend: return "aus · Morgen-Tour startet erst beim Öffnen"
            case .sick: return "alle aus – Erholung zuerst"
            case .vacation, .custom: return "Los-Check, Training, Wochenplanung aus · Abendroutine bleibt"
            }
        case .sleepTimes:
            if type == .sick { return "Bettzeit 30 Min. früher" }
            return "Planer-Phasen und Abend-Intro nach Weckzeit \(WeekPlan.timeText(wakeMinutes))"
        case .detection:
            return type == .sick ? "aus – kein Nachfragen" : "erkennt weiter, fragt aber nur still nach"
        case .tour:
            return type == .sick ? "Krank-Karte statt Tour" : "kurz, ohne Fragen"
        case .trends:
            return type == .sick ? "Tage werden markiert und ausgenommen" : "Tage werden markiert, Mittelwerte ohne \(type == .vacation ? "Urlaub" : "Pause")"
        }
    }
}
