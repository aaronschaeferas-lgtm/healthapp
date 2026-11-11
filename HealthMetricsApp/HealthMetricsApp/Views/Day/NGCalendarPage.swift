import SwiftUI

/// Nachtgold · Kalender (bundle.js `TgCalendarPage`, `TgPlanner`): „Planen“ zeigt drei Tage von 7 bis 24 Uhr; Termine
/// werden gehalten und gezogen (15-Minuten-Raster, auch auf einen anderen Tag), der untere Rand ändert die Dauer,
/// Überschneidungen stehen nebeneinander, alles mit „Rückgängig“ (E4: nur beschreibbare Termine, bei Wiederholungen
/// Rückfrage). „Monat“ zeigt Punkte je Tag und darunter den gewählten Tag.
struct NGCalendarPage: View {
    @ObservedObject var calendar: CalendarService
    @ObservedObject var planner: PlannerStore
    let start: Date
    let now: Date
    let onOpenEvent: (PlannerEvent) -> Void
    let onToast: (String, (() -> Void)?) -> Void
    let onClose: () -> Void

    private enum Mode: Hashable { case plan, month }

    private struct DragState: Equatable {
        let id: String
        var dayDelta = 0
        var minuteDelta = 0
        var resizing = false
    }

    private struct PendingMove: Identifiable {
        let id = UUID()
        let event: PlannerEvent
        let start: Date
        let end: Date
    }

    @State private var mode: Mode = .plan
    @State private var columnStart = Date()
    @State private var selected = Date()
    @State private var month = Date()
    @State private var loaded = false
    @State private var creatingOn: Date?
    @State private var drag: DragState?
    @State private var pending: PendingMove?
    @State private var revision = 0

    private let hourHeight: CGFloat = 46
    private let firstHour = 7
    private let lastHour = 24
    private let gutter: CGFloat = 30

    private var system: Calendar { .current }
    private var gridHeight: CGFloat { CGFloat(lastHour - firstHour) * hourHeight }

    var body: some View {
        NGAreaPage(kicker: monthTitle(mode == .plan ? columnStart : month), title: "Kalender",
                   foot: mode == .plan ? "Termin halten und ziehen verschiebt ihn, der untere Rand ändert die Dauer."
                                       : "Termine aus deinem Kalender · Training aus deinem Plan",
                   onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                HStack(spacing: NGSpace.s) {
                    NGSegmented(options: [(value: Mode.plan, label: "Planen"), (value: Mode.month, label: "Monat")],
                                selection: $mode, accessibilityLabel: "Ansicht")
                    NGGlassButton(label: "Termin anlegen", icon: .plus, size: 44) {
                        creatingOn = mode == .plan ? columnStart : selected
                    }
                }
                if mode == .plan {
                    plannerCard
                        .transition(.opacity)
                } else {
                    monthCard
                        .transition(.opacity)
                    dayCard
                }
            }
            .animation(NGMotion.luxe(0.4), value: mode)
            .id(revision)
        } rest: {
            EmptyView()
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let day = system.startOfDay(for: start)
            columnStart = day
            selected = day
            month = day
        }
        .sheet(item: Binding(get: { creatingOn.map { NGIdentifiedDate(date: $0) } }, set: { creatingOn = $0?.date })) { item in
            NGNewEntryView(calendar: calendar, planner: planner, day: item.date) { creatingOn = nil }
                .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Wiederkehrender Termin", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                            titleVisibility: .visible, presenting: pending) { move in
            Button("Nur dieser Termin") { perform(move.event, start: move.start, end: move.end, allFuture: false) }
            Button("Alle folgenden") { perform(move.event, start: move.start, end: move.end, allFuture: true) }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    private func monthTitle(_ date: Date) -> String {
        PremiumFormat.monthName(date) + " " + String(system.component(.year, from: date))
    }

    // MARK: Termine

    private func events(on day: Date) -> [PlannerEvent] {
        let begin = system.startOfDay(for: day)
        let end = system.date(byAdding: .day, value: 1, to: begin) ?? begin
        return WeekPlanStorage.merged(calendar.events(from: begin, to: end), on: begin)
    }

    private func minutes(_ date: Date, on day: Date) -> Int {
        Int(date.timeIntervalSince(system.startOfDay(for: day)) / 60)
    }

    private func y(_ minutes: Int) -> CGFloat {
        CGFloat(minutes - firstHour * 60) / 60 * hourHeight
    }

    /// Spuren für Überschneidungen: Spur und Anzahl je Termin.
    private func lanes(_ list: [PlannerEvent]) -> [String: (lane: Int, of: Int)] {
        var result: [String: (lane: Int, of: Int)] = [:]
        var cluster: [PlannerEvent] = []
        var clusterEnd = Date.distantPast
        func flush() {
            var ends: [Date] = []
            var assigned: [(id: String, lane: Int)] = []
            for event in cluster {
                var lane = 0
                while lane < ends.count && ends[lane] > event.start { lane += 1 }
                if lane == ends.count { ends.append(event.end) } else { ends[lane] = event.end }
                assigned.append((id: event.id, lane: lane))
            }
            for item in assigned { result[item.id] = (lane: item.lane, of: ends.count) }
            cluster = []
        }
        for event in list.sorted(by: { $0.start < $1.start }) {
            if !cluster.isEmpty && event.start >= clusterEnd { flush() }
            cluster.append(event)
            clusterEnd = max(clusterEnd, event.end)
        }
        flush()
        return result
    }

    // MARK: Planen

    private var columns: [Date] {
        (0..<3).compactMap { system.date(byAdding: .day, value: $0, to: columnStart) }
    }

    private var plannerCard: some View {
        VStack(spacing: NGSpace.xs) {
            HStack(spacing: 4) {
                navButton(icon: .back, label: "Früher") { shift(-1) }
                ForEach(columns, id: \.self) { day in
                    let isToday = system.isDateInToday(day)
                    VStack(spacing: 1) {
                        Text(PremiumFormat.weekdayShort(day))
                            .ngFont(.meta)
                        Text("\(system.component(.day, from: day))")
                            .font(NGFont.fixed(17, weight: 600))
                    }
                    .foregroundStyle(isToday ? NGColor.goldLight : (day < system.startOfDay(for: now) ? NGColor.inkMuted : NGColor.ink))
                    .frame(maxWidth: .infinity)
                }
                navButton(icon: .chevron, label: "Später") { shift(1) }
            }
            let allDay = columns.map { day in events(on: day).filter(\.isAllDay) }
            if allDay.contains(where: { !$0.isEmpty }) {
                HStack(alignment: .top, spacing: 4) {
                    Color.clear.frame(width: gutter - 4, height: 1)
                    ForEach(Array(allDay.enumerated()), id: \.offset) { item in
                        VStack(spacing: 3) {
                            ForEach(item.element) { event in
                                Button { onOpenEvent(event) } label: {
                                    Text(event.title)
                                        .ngFont(.meta)
                                        .foregroundStyle(NGColor.ink)
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .frame(maxWidth: .infinity, minHeight: 22)
                                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(NGColor.fill))
                                }
                                .buttonStyle(.ngRow)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            GeometryReader { proxy in
                let columnWidth = max(40, (proxy.size.width - gutter) / 3)
                ZStack(alignment: .topLeading) {
                    ForEach(firstHour...lastHour, id: \.self) { hour in
                        HStack(alignment: .center, spacing: 4) {
                            Text(hour < lastHour ? "\(hour):00" : "")
                                .font(NGFont.fixed(10, weight: 500))
                                .foregroundStyle(NGColor.inkMuted)
                                .frame(width: gutter - 4, alignment: .leading)
                            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                        }
                        .offset(y: y(hour * 60) - 6)
                    }
                    ForEach(Array(columns.enumerated()), id: \.offset) { item in
                        column(item.element, index: item.offset, width: columnWidth)
                            .offset(x: gutter + columnWidth * CGFloat(item.offset))
                    }
                }
            }
            .frame(height: gridHeight + 8)
        }
        .padding(NGSpace.s)
        .ngMaterial()
    }

    private func navButton(icon: NGIconName, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.ng(.veryLight)
            action()
        } label: {
            NGIcon(name: icon, size: 16, strokeWidth: 2.2)
                .foregroundStyle(NGColor.ink)
                .frame(width: 32, height: 32)
                .background(Circle().fill(NGColor.fill))
                .frame(width: 40, height: NGLayout.hitTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }

    private func shift(_ days: Int) {
        withAnimation(NGMotion.luxe(0.4)) {
            columnStart = system.date(byAdding: .day, value: days, to: columnStart) ?? columnStart
        }
    }

    private func column(_ day: Date, index: Int, width: CGFloat) -> some View {
        let list = events(on: day).filter { !$0.isAllDay }
        let laneMap = lanes(list)
        let isTarget = drag.map { dragged in
            list.contains { $0.id == dragged.id } ? dragged.dayDelta == 0 : false
        } ?? false
        let nowMinutes = minutes(now, on: day)
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(isTarget ? NGColor.gold.opacity(0.05) : Color.clear)
                .frame(width: width, height: gridHeight)
            if system.isDateInToday(day), nowMinutes >= firstHour * 60, nowMinutes <= lastHour * 60 {
                Rectangle()
                    .fill(NGColor.copperLight)
                    .frame(width: width, height: 1.5)
                    .offset(y: y(nowMinutes))
                Circle()
                    .fill(NGColor.copperLight)
                    .frame(width: 7, height: 7)
                    .offset(x: -3, y: y(nowMinutes) - 2.75)
            }
            ForEach(list) { event in
                let lane = laneMap[event.id] ?? (lane: 0, of: 1)
                eventBlock(event, day: day, width: width, lane: lane)
            }
        }
        .frame(width: width, height: gridHeight, alignment: .topLeading)
    }

    @ViewBuilder
    private func eventBlock(_ event: PlannerEvent, day: Date, width: CGFloat, lane: (lane: Int, of: Int)) -> some View {
        let startMinutes = max(firstHour * 60, minutes(event.start, on: day))
        let endMinutes = min(lastHour * 60, max(startMinutes + 15, minutes(event.end, on: day)))
        let active = drag?.id == event.id ? drag : nil
        let shownStart = startMinutes + ((active?.resizing ?? true) ? 0 : (active?.minuteDelta ?? 0))
        let shownEnd = endMinutes + (active?.minuteDelta ?? 0)
        let height = max(22, y(active == nil ? endMinutes : shownEnd) - y(active == nil ? startMinutes : shownStart) - 2)
        let laneWidth = (width - 4) / CGFloat(max(1, lane.of))
        let past = event.end <= now
        let tint: Color = event.kind == .training ? NGColor.copper : (event.location != nil ? NGColor.dawn : NGColor.gold)
        VStack(alignment: .leading, spacing: 1) {
            Text(event.title)
                .font(Font(NGFont.uiFont(size: 12, weight: 600, tabular: false)))
                .foregroundStyle(NGColor.ink)
                .lineLimit(height >= 40 ? 2 : 1)
            if height >= 34 || active != nil {
                Text(NGNewEntryView.clock(active == nil ? startMinutes : shownStart) + "–" + NGNewEntryView.clock(active == nil ? endMinutes : shownEnd))
                    .font(NGFont.fixed(10, weight: 500))
                    .foregroundStyle(NGColor.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .frame(width: active == nil ? max(10, laneWidth - 2) : width - 4, height: height, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tint.opacity(past ? 0.14 : 0.28))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(active != nil ? NGColor.goldLight : (lane.of > 1 ? NGColor.copper : tint.opacity(0.55)), lineWidth: active != nil ? 1.5 : 1)
        )
        .overlay(alignment: .bottom) {
            if event.canEdit, !past, height >= 28 {
                Capsule()
                    .fill(NGColor.inkSoft.opacity(0.6))
                    .frame(width: 22, height: 3)
                    .padding(.bottom, 3)
                    .frame(maxWidth: .infinity, minHeight: 14, alignment: .bottom)
                    .contentShape(Rectangle())
                    .highPriorityGesture(resizeGesture(event))
                    .accessibilityHidden(true)
            }
        }
        .scaleEffect(active != nil && active?.resizing == false ? 1.03 : 1)
        .shadow(color: .black.opacity(active != nil ? 0.4 : 0), radius: 10, y: 4)
        .offset(x: active == nil ? 2 + laneWidth * CGFloat(lane.lane) : 2 + CGFloat(active?.dayDelta ?? 0) * width,
                y: y(active == nil ? startMinutes : shownStart) + 1)
        .zIndex(active != nil ? 10 : 0)
        .opacity(past && active == nil ? 0.75 : 1)
        .onTapGesture { onOpenEvent(event) }
        .gesture(moveGesture(event, columnWidth: width))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(event.title), \(PremiumFormat.time(event.start)) bis \(PremiumFormat.time(event.end))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpenEvent(event) }
        .accessibilityAction(named: "15 Minuten später") { requestMove(event, dayDelta: 0, minuteDelta: 15, resize: false) }
        .accessibilityAction(named: "15 Minuten früher") { requestMove(event, dayDelta: 0, minuteDelta: -15, resize: false) }
        .accessibilityAction(named: "Einen Tag später") { requestMove(event, dayDelta: 1, minuteDelta: 0, resize: false) }
    }

    // MARK: Ziehen

    private func snapped(_ translation: CGSize, columnWidth: CGFloat) -> (days: Int, minutes: Int) {
        let days = Int((translation.width / columnWidth).rounded())
        let minutes = Int((translation.height / hourHeight * 60 / 15).rounded()) * 15
        return (days: days, minutes: minutes)
    }

    private func moveGesture(_ event: PlannerEvent, columnWidth: CGFloat) -> some Gesture {
        LongPressGesture(minimumDuration: 0.26)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                switch value {
                case .second(true, let maybeDrag):
                    if drag?.id != event.id {
                        Feedback.ng(.snap)
                        drag = DragState(id: event.id)
                    }
                    guard let dragValue = maybeDrag else { return }
                    let step = snapped(dragValue.translation, columnWidth: columnWidth)
                    if step.days != drag?.dayDelta || step.minutes != drag?.minuteDelta {
                        Feedback.ng(.veryLight)
                        drag = DragState(id: event.id, dayDelta: step.days, minuteDelta: step.minutes)
                    }
                default:
                    break
                }
            }
            .onEnded { value in
                defer { drag = nil }
                guard case .second(true, let dragValue?) = value else { return }
                let step = snapped(dragValue.translation, columnWidth: columnWidth)
                guard step.days != 0 || step.minutes != 0 else { return }
                requestMove(event, dayDelta: step.days, minuteDelta: step.minutes, resize: false)
            }
    }

    private func resizeGesture(_ event: PlannerEvent) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let minutesDelta = Int((value.translation.height / hourHeight * 60 / 15).rounded()) * 15
                if drag?.id != event.id || drag?.minuteDelta != minutesDelta {
                    if drag?.minuteDelta != minutesDelta { Feedback.ng(.veryLight) }
                    drag = DragState(id: event.id, minuteDelta: minutesDelta, resizing: true)
                }
            }
            .onEnded { value in
                defer { drag = nil }
                let minutesDelta = Int((value.translation.height / hourHeight * 60 / 15).rounded()) * 15
                guard minutesDelta != 0 else { return }
                requestMove(event, dayDelta: 0, minuteDelta: minutesDelta, resize: true)
            }
    }

    private func requestMove(_ event: PlannerEvent, dayDelta: Int, minuteDelta: Int, resize: Bool) {
        guard event.canEdit else {
            Feedback.ng(.veryLight)
            onToast(event.calendarItemID == nil ? "Training aus dem Plan – ändern im Wochenplan" : "Lässt sich nur in der Kalender-App ändern", nil)
            return
        }
        let shiftedStart = system.date(byAdding: .day, value: dayDelta, to: event.start) ?? event.start
        let newStart = resize ? event.start : shiftedStart.addingTimeInterval(Double(minuteDelta) * 60)
        var newEnd = newStart.addingTimeInterval(event.end.timeIntervalSince(event.start))
        if resize { newEnd = max(event.start.addingTimeInterval(15 * 60), event.end.addingTimeInterval(Double(minuteDelta) * 60)) }
        if event.isRecurring {
            pending = PendingMove(event: event, start: newStart, end: newEnd)
        } else {
            perform(event, start: newStart, end: newEnd, allFuture: false)
        }
    }

    private func perform(_ event: PlannerEvent, start newStart: Date, end newEnd: Date, allFuture: Bool) {
        let oldStart = event.start
        let oldEnd = event.end
        Task {
            guard await calendar.move(event, start: newStart, end: newEnd, allFuture: allFuture) else {
                onToast("Termin ließ sich nicht verschieben", nil)
                return
            }
            Feedback.ng(.doubleShort)
            revision += 1
            let moved = Self.copy(event, start: newStart, end: newEnd)
            let label = PremiumFormat.weekdayShort(newStart) + " " + PremiumFormat.time(newStart)
            onToast("„\(event.title)“ auf \(label)", {
                Task {
                    _ = await calendar.move(moved, start: oldStart, end: oldEnd, allFuture: allFuture)
                    revision += 1
                }
            })
        }
    }

    static func copy(_ event: PlannerEvent, start: Date, end: Date) -> PlannerEvent {
        PlannerEvent(
            id: event.id, title: event.title, start: start, end: end, location: event.location, isAllDay: event.isAllDay,
            kind: event.kind, url: event.url, notes: event.notes, calendarItemID: event.calendarItemID, canEdit: event.canEdit,
            isRecurring: event.isRecurring, latitude: event.latitude, longitude: event.longitude, attendees: event.attendees,
            alarmMinutes: event.alarmMinutes
        )
    }

    // MARK: Monat

    private var monthStart: Date {
        system.date(from: system.dateComponents([.year, .month], from: month)) ?? month
    }

    private var monthCard: some View {
        let first = monthStart
        let count = system.range(of: .day, in: .month, for: first)?.count ?? 30
        let lead = (system.component(.weekday, from: first) + 5) % 7
        let end = system.date(byAdding: .day, value: count, to: first) ?? first
        let all = calendar.events(from: first, to: end)
        var perDay: [Int: Int] = [:]
        for event in all {
            let day = system.component(.day, from: max(event.start, first))
            perDay[day, default: 0] += 1
        }
        let cells: [Int?] = Array(repeating: nil, count: lead) + (1...count).map { Optional($0) }
        return VStack(spacing: NGSpace.s) {
            HStack {
                navButton(icon: .back, label: "Voriger Monat") { shiftMonth(-1) }
                Spacer()
                Text(monthTitle(first))
                    .ngFont(.headline)
                    .foregroundStyle(NGColor.ink)
                Spacer()
                navButton(icon: .chevron, label: "Nächster Monat") { shiftMonth(1) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) { name in
                    Text(name)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { item in
                    if let number = item.element, let date = system.date(byAdding: .day, value: number - 1, to: first) {
                        dayCell(number: number, date: date, count: perDay[number] ?? 0)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    private func dayCell(number: Int, date: Date, count: Int) -> some View {
        let isSelected = system.isDate(date, inSameDayAs: selected)
        let isToday = system.isDateInToday(date)
        let past = date < system.startOfDay(for: now)
        return Button {
            Feedback.ng(.veryLight)
            withAnimation(NGMotion.luxe(0.35)) { selected = date }
        } label: {
            VStack(spacing: 3) {
                Text("\(number)")
                    .font(NGFont.fixed(15, weight: isSelected || isToday ? 600 : 400))
                    .foregroundStyle(isSelected ? NGColor.onGold : (isToday ? NGColor.goldLight : (past ? NGColor.inkMuted : NGColor.ink)))
                HStack(spacing: 2) {
                    ForEach(0..<min(3, count), id: \.self) { _ in
                        Circle()
                            .fill(isSelected ? NGColor.onGold : NGColor.goldLight)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Circle().fill(isSelected ? NGColor.gold : Color.clear).frame(width: 40, height: 40))
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel("\(number). \(PremiumFormat.monthName(date))" + (count > 0 ? ", \(count) Termine" : ""))
    }

    private func shiftMonth(_ delta: Int) {
        withAnimation(NGMotion.luxe(0.4)) {
            month = system.date(byAdding: .month, value: delta, to: monthStart) ?? month
        }
    }

    private var dayCard: some View {
        let list = events(on: selected)
        let title = system.isDateInToday(selected) ? "Heute"
            : (system.isDateInTomorrow(selected) ? "Morgen" : PremiumFormat.weekdayShort(selected) + ", " + PremiumFormat.dayMonth(selected))
        return NGNutritionCard(title: title, action: (title: "Planen", run: {
            columnStart = system.startOfDay(for: selected)
            mode = .plan
        })) {
            if list.isEmpty {
                Text("Keine Termine.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            VStack(spacing: 0) {
                ForEach(list) { event in
                    Button { onOpenEvent(event) } label: {
                        HStack(spacing: 12) {
                            Text(event.isAllDay ? "ganzt." : PremiumFormat.time(event.start))
                                .font(NGFont.fixed(14, weight: 600))
                                .foregroundStyle(NGColor.inkSoft)
                                .frame(width: 48, alignment: .leading)
                            Capsule()
                                .fill(event.kind == .training ? NGColor.copper : (event.location != nil ? NGColor.dawn : NGColor.gold))
                                .frame(width: 3, height: 18)
                            Text(event.title)
                                .ngFont(.body)
                                .foregroundStyle(NGColor.ink)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            NGIcon(name: .chevron, size: 14)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.ngRow)
                }
            }
        }
    }
}

/// Datum als Kennung für `sheet(item:)`.
struct NGIdentifiedDate: Identifiable {
    let date: Date
    var id: TimeInterval { date.timeIntervalSince1970 }
}
