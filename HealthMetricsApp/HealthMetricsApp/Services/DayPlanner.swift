import Foundation
import UserNotifications

/// Teil 22 · "Tag planen" – Rechenteil ohne Oberfläche: geschätzte Energie-Kurve, Termine mit Hinweisen,
/// der AyriAI-Satz, die Karten für den Top-3-Stapel und der Tagesvorschlag (Fokuszeit, Essen, Routinen in den
/// Lücken). Alles lokal und sofort – ohne Wartezeit auf eine Antwort.
enum DayPlanner {
    /// Zeitleiste und Kurve laufen von 07 bis 23 Uhr.
    static let firstHour = 7
    static let lastHour = 23

    struct EnergyPoint: Equatable {
        /// Uhrzeit als Kommazahl (9.5 = 09:30).
        let hour: Double
        /// 0 … 1.
        let value: Double
    }

    // MARK: Energie

    /// Grundkurve relativ zur Aufwachzeit: Hoch 2–5 Std. danach, Tief nach 7–8 Std., ein zweites kleineres Hoch,
    /// Abfall ab 2 Std. vor der Schlafenszeit. Die Höhe der Hochs wächst mit der Erholung.
    static func energyCurve(wake: Date, bed: Date, recovery: Double?) -> [EnergyPoint] {
        let wakeHour = clockHour(wake)
        var bedHour = clockHour(bed)
        if bedHour < 12 { bedHour += 24 }
        let amplitude = 0.55 + 0.45 * min(1, max(0, (recovery ?? 60) / 100))
        return stride(from: Double(firstHour), through: Double(lastHour), by: 0.5).map { hour in
            let awake = hour - wakeHour
            var value: Double
            if awake < 0 {
                value = 0.25
            } else {
                let first = 0.5 * gauss(awake - 3.5, 1.6)
                let dip = -0.1 * gauss(awake - 7.5, 1.0)
                let second = 0.3 * gauss(awake - 10.5, 1.6)
                value = 0.4 + amplitude * (first + second) + dip
            }
            if hour > bedHour - 2 {
                value *= max(0.35, 1 - (hour - (bedHour - 2)) / 2 * 0.65)
            }
            return EnergyPoint(hour: hour, value: min(0.98, max(0.06, value)))
        }
    }

    /// Das Hoch als volle Stunden ("Hoch 09–12 Uhr").
    static func high(_ curve: [EnergyPoint]) -> (start: Int, end: Int)? {
        guard let peakIndex = curve.indices.max(by: { curve[$0].value < curve[$1].value }) else { return nil }
        let threshold = curve[peakIndex].value - 0.1
        var lower = peakIndex
        while lower > 0, curve[lower - 1].value >= threshold { lower -= 1 }
        var upper = peakIndex
        while upper < curve.count - 1, curve[upper + 1].value >= threshold { upper += 1 }
        let start = Int(curve[lower].hour.rounded(.down))
        let end = max(start + 1, Int(curve[upper].hour.rounded(.up)))
        return (start: start, end: end)
    }

    static func value(at hour: Double, in curve: [EnergyPoint]) -> Double {
        guard let first = curve.first else { return 0.5 }
        if hour <= first.hour { return first.value }
        for index in 1..<curve.count where curve[index].hour >= hour {
            let a = curve[index - 1]
            let b = curve[index]
            let f = (hour - a.hour) / max(0.0001, b.hour - a.hour)
            return a.value + (b.value - a.value) * f
        }
        return curve.last?.value ?? 0.5
    }

    private static func gauss(_ x: Double, _ sigma: Double) -> Double {
        exp(-(x * x) / (2 * sigma * sigma))
    }

    static func clockHour(_ date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60
    }

    // MARK: Überschrift

    /// ≥ 75 Fokus, 50–74 mit Puffer, < 50 ruhig.
    static func headline(dayForm: Int?) -> String {
        guard let dayForm else { return "Ein normaler Tag – plan mit Puffer." }
        if dayForm >= 75 { return "Ein guter Tag für Fokus." }
        if dayForm >= 50 { return "Ein normaler Tag – plan mit Puffer." }
        return "Ein ruhiger Tag ist heute klüger."
    }

    /// "Tagesform 81 · Erholung 78 % · 7:24 Std. Schlaf".
    static func formLine(dayForm: Int?, recovery: Double?, asleep: TimeInterval?) -> String {
        var parts: [String] = []
        if let dayForm { parts.append("Tagesform \(dayForm)") }
        if let recovery { parts.append("Erholung \(Int(recovery.rounded())) %") }
        if let asleep, asleep > 0 {
            let minutes = Int((asleep / 60).rounded())
            parts.append("\(minutes / 60):\(String(format: "%02d", minutes % 60)) Std. Schlaf")
        }
        return parts.isEmpty ? "Deine Werte von heute laden noch." : parts.joined(separator: " · ")
    }

    // MARK: Termine

    struct EventRow: Identifiable, Equatable {
        let id: String
        let title: String
        let time: String
        let kind: PlannerEvent.Kind
        let start: Date
        /// "Los 13:50" (Termine mit Ort).
        let leave: String?
        /// "knapp nach Pull" (weniger als 45 Min. nach dem Training).
        let tight: String?
        let fromWeekPlan: Bool
    }

    static func eventRows(_ events: [PlannerEvent], commuteMinutes: Int) -> [EventRow] {
        let trainings = events.filter { $0.kind == .training }
        return events.map { event in
            let fromPlan = event.id.hasPrefix("weekplan-")
            var title = fromPlan ? "\(PlannerDayContext.shortTitle(event.title)) · aus dem Wochenplan" : event.title
            if !fromPlan, let location = event.location?.trimmingCharacters(in: .whitespacesAndNewlines), !location.isEmpty {
                title += " · \(location.components(separatedBy: CharacterSet(charactersIn: ",\n")).first ?? location)"
            }
            let duration = event.end.timeIntervalSince(event.start)
            let time = duration >= 15 * 60 && event.kind != .training
                ? "\(PremiumFormat.time(event.start)) – \(PremiumFormat.time(event.end))"
                : PremiumFormat.time(event.start)
            let leave = event.kind == .meeting
                ? "Los \(PremiumFormat.time(event.start.addingTimeInterval(-Double(commuteMinutes) * 60)))" : nil
            let tight = trainings.first { training in
                training.id != event.id && event.start >= training.end && event.start.timeIntervalSince(training.end) < 45 * 60
            }.map { "knapp nach \(PlannerDayContext.shortTitle($0.title))" }
            return EventRow(id: event.id, title: title, time: time, kind: event.kind, start: event.start,
                            leave: leave, tight: tight, fromWeekPlan: fromPlan)
        }
    }

    /// Ein bis zwei Sätze zu Hoch, Tief und Konflikten.
    static func insight(high: (start: Int, end: Int)?, dayForm: Int?, events: [PlannerEvent], commuteMinutes: Int) -> String {
        var sentences: [String] = []
        if let dayForm, dayForm < 50 {
            sentences.append("Deine Erholung ist heute niedrig – zwei Top-Aufgaben reichen, plan Pausen ein.")
        } else if let high {
            let part = high.start < 12 ? "am Vormittag" : (high.start < 17 ? "am Nachmittag" : "am Abend")
            sentences.append("Dein Hoch liegt \(part) – dort passt die wichtigste Aufgabe.")
        }
        let trainings = events.filter { $0.kind == .training }
        if let conflict = events.compactMap({ event -> String? in
            guard let training = trainings.first(where: { $0.id != event.id && event.start >= $0.end && event.start.timeIntervalSince($0.end) < 45 * 60 }) else { return nil }
            let minutes = Int(event.start.timeIntervalSince(training.end) / 60)
            return "Zwischen \(PlannerDayContext.shortTitle(training.title)) und \(PlannerDayContext.shortTitle(event.title)) bleiben nur \(minutes) Min."
        }).first {
            sentences.append(conflict)
        } else if let meeting = events.first(where: { $0.kind == .meeting && $0.start > Date() }) {
            let leave = meeting.start.addingTimeInterval(-Double(commuteMinutes) * 60)
            sentences.append("Für \(PlannerDayContext.shortTitle(meeting.title)) um \(PremiumFormat.time(meeting.start)) musst du um \(PremiumFormat.time(leave)) los.")
        } else if events.count >= 5 {
            sentences.append("Viele Termine heute – lass zwischen ihnen Luft.")
        } else if events.isEmpty {
            sentences.append("Keine Termine – ein guter Tag, um Großes anzupacken.")
        }
        return sentences.prefix(2).joined(separator: " ")
    }

    // MARK: Top-3-Stapel

    /// Karten nach Wichtigkeit: Vorhaben und Verschobenes von gestern Abend, schon eingetragene Aufgaben,
    /// "Kopf leeren" (gestern und heute), überfällige Erinnerungen.
    @MainActor
    static func cards(planner: PlannerStore, today: Date, reminders: [RemindersService.Item]) -> [DayCard] {
        let calendar = Calendar.current
        let state = planner.state(for: today)
        var cards: [DayCard] = []
        for task in state.top3 where !task.done {
            cards.append(DayCard(
                id: "task:" + task.id.uuidString, title: task.title,
                source: task.reminderID != nil ? .reminder : (task.fromYesterday ? .yesterday : .own)
            ))
        }
        var days: [Date] = []
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today) { days.append(yesterday) }
        days.append(today)
        for day in days {
            let key = CheckInDay.key(day)
            for thought in planner.state(for: day).thoughts {
                cards.append(DayCard(id: "thought:\(key)|\(thought.id.uuidString)", title: thought.text, source: .brain))
            }
        }
        // Teil 22: Aufgaben aus "Kopf leeren" (Tag abschließen), die bis heute dran sind.
        for entry in DayPlanStore.shared.brainTasks(dueBy: today) {
            let note = entry.item.flexible == true ? "diese Woche" : nil
            cards.append(DayCard(
                id: "brain:\(CheckInDay.key(entry.day))|\(entry.item.id.uuidString)",
                title: entry.item.text, source: .brain, note: note
            ))
        }
        let linked = Set(state.top3.compactMap(\.reminderID))
        let snoozed = snoozedReminders(on: today)
        for item in reminders where !linked.contains(item.id) && !snoozed.contains(item.id) {
            cards.append(DayCard(id: "reminder:" + item.id, title: item.title, source: .reminder, note: reminderNote(item.due, today: today)))
        }
        // Gleiche Titel nur einmal.
        var seen = Set<String>()
        return cards.filter { seen.insert($0.title.lowercased()).inserted }
    }

    private static func reminderNote(_ due: Date?, today: Date) -> String? {
        guard let due else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: due), to: calendar.startOfDay(for: today)).day ?? 0
        if days <= 0 { return "heute fällig" }
        return days == 1 ? "seit gestern" : "seit \(days) Tagen"
    }

    // Erinnerungen, die "später" sind (ID → bis zu diesem Tag ausgeblendet).
    private static let snoozeKey = "hm.plan.reminderSnooze"

    static func snoozedReminders(on day: Date) -> Set<String> {
        let stored = UserDefaults.standard.dictionary(forKey: snoozeKey) as? [String: Date] ?? [:]
        let start = Calendar.current.startOfDay(for: day)
        return Set(stored.filter { $0.value > start }.map(\.key))
    }

    static func snoozeReminder(_ id: String, until date: Date) {
        var stored = UserDefaults.standard.dictionary(forKey: snoozeKey) as? [String: Date] ?? [:]
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        stored = stored.filter { $0.value > cutoff }
        stored[id] = Calendar.current.startOfDay(for: date)
        UserDefaults.standard.set(stored, forKey: snoozeKey)
    }

    // MARK: Tagesvorschlag

    struct SuggestionInput {
        let now: Date
        let events: [PlannerEvent]
        /// Titel der Top 3 (Platz 1…3).
        let top: [String]
        let wake: Date
        let bed: Date
        let high: (start: Int, end: Int)?
        let morningRoutine: Bool
    }

    /// Top 1 in die längste freie Lücke im Hoch, Top 2/3 in die nächsten Lücken, Mittag 12:00–13:30, Snack
    /// 60–90 Min. vor dem Training, Abendroutine 60 Min. vor dem Bett, Morgenroutine (falls angelegt).
    static func suggestions(_ input: SuggestionInput) -> [DayBlock] {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: input.now)
        func at(_ hour: Double) -> Date { day.addingTimeInterval(hour * 3600) }
        let quarter: TimeInterval = 15 * 60
        let startOfPlan = max(at(Double(firstHour)), Date(timeIntervalSinceReferenceDate: (input.now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter))
        let eveningStart = min(input.bed.addingTimeInterval(-3600), at(Double(lastHour)))
        var busy: [(start: Date, end: Date)] = input.events.map { (start: $0.start, end: $0.end) }
        var result: [DayBlock] = []

        func isFree(_ start: Date, _ end: Date) -> Bool {
            start >= startOfPlan && end <= eveningStart && !busy.contains { $0.start < end && $0.end > start }
        }
        func add(_ start: Date, _ end: Date, _ title: String, _ kind: DayBlock.Kind, slot: Int? = nil) {
            result.append(DayBlock(start: start, end: end, title: title, kind: kind, origin: .ai, accepted: false, slot: slot))
            busy.append((start: start, end: end))
        }
        /// Freie Lücken (≥ `minimum`) im Fenster, früheste zuerst.
        func gaps(from windowStart: Date, to windowEnd: Date, minimum: TimeInterval) -> [(start: Date, end: Date)] {
            let lower = max(windowStart, startOfPlan)
            let upper = min(windowEnd, eveningStart)
            guard upper > lower else { return [] }
            let sorted = busy.filter { $0.end > lower && $0.start < upper }.sorted { $0.start < $1.start }
            var list: [(start: Date, end: Date)] = []
            var cursor = lower
            for item in sorted {
                if item.start > cursor, item.start.timeIntervalSince(cursor) >= minimum { list.append((start: cursor, end: item.start)) }
                cursor = max(cursor, item.end)
            }
            if upper > cursor, upper.timeIntervalSince(cursor) >= minimum { list.append((start: cursor, end: upper)) }
            return list
        }

        // Routinen und Essen zuerst – sie haben feste Zeiten.
        if input.morningRoutine {
            let end = input.wake.addingTimeInterval(30 * 60)
            if end > input.now { add(max(input.wake, input.now), end, "Morgenroutine", .routine) }
        }
        if let training = input.events.filter({ $0.kind == .training && $0.start > input.now }).min(by: { $0.start < $1.start }) {
            let start = training.start.addingTimeInterval(-75 * 60)
            let end = start.addingTimeInterval(quarter)
            if isFree(start, end) { add(start, end, "Snack vor \(PlannerDayContext.shortTitle(training.title))", .snack) }
        }
        if let lunch = gaps(from: at(12), to: at(13.5), minimum: 45 * 60).first {
            add(lunch.start, lunch.start.addingTimeInterval(45 * 60), "Mittag & kurzer Spaziergang", .meal)
        }

        // Top 1 ins Hoch (längste Lücke), sonst in die längste Lücke des Tages.
        if let title = input.top.first {
            let highGaps = input.high.map { gaps(from: at(Double($0.start)), to: at(Double($0.end)), minimum: 30 * 60) } ?? []
            let candidates = highGaps.isEmpty ? gaps(from: startOfPlan, to: eveningStart, minimum: 30 * 60) : highGaps
            if let gap = candidates.max(by: { $0.end.timeIntervalSince($0.start) < $1.end.timeIntervalSince($1.start) }) {
                let length = min(90 * 60, gap.end.timeIntervalSince(gap.start))
                add(gap.start, gap.start.addingTimeInterval(length), "Fokus · \(title)", .focus, slot: 1)
            }
        }
        for (index, title) in input.top.enumerated().dropFirst() {
            if let gap = gaps(from: startOfPlan, to: eveningStart, minimum: 30 * 60).first {
                let length = min(45 * 60, gap.end.timeIntervalSince(gap.start))
                add(gap.start, gap.start.addingTimeInterval(length), title, .focus, slot: index + 1)
            }
        }

        let eveningEnd = input.bed
        if eveningEnd > input.now {
            add(max(input.bed.addingTimeInterval(-3600), input.now), eveningEnd, "Abendroutine · Bett \(PremiumFormat.time(input.bed))", .routine)
        }
        return result.sorted { $0.start < $1.start }
    }

    // MARK: Los-Check

    /// Erster Termin mit Ort, der noch bevorsteht (Los-Zeit aus der Wegzeit).
    @MainActor
    static func losCheck(events: [PlannerEvent], routines: PlannerRoutines, now: Date, bring: (String) -> [String]) -> DayLosCheck? {
        let commute = routines.commuteMinutes
        guard let event = events.filter({ $0.kind == .meeting && $0.start.addingTimeInterval(-Double(commute) * 60) > now })
            .min(by: { $0.start < $1.start }) else { return nil }
        return DayLosCheck(
            eventID: event.id,
            title: event.title,
            start: event.start,
            leaveAt: event.start.addingTimeInterval(-Double(commute) * 60),
            mode: routines.commuteMode,
            minutes: commute,
            bring: bring(event.title)
        )
    }

    private static let losReminderID = "hm.plan.los.today"

    /// Mitteilung 10 Min. vor der Los-Zeit (Antippen öffnet Heute mit dem Planer-Sheet).
    static func scheduleLosReminder(_ los: DayLosCheck?) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [losReminderID])
        guard let los else { return }
        let fireAt = los.leaveAt.addingTimeInterval(-10 * 60)
        guard fireAt > Date(), !PauseCenter.suppresses(.departure, at: fireAt) else { return }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Los in 10 Min."
        var body = "\(PlannerDayContext.shortTitle(los.title)) um \(PremiumFormat.time(los.start))"
        if !los.bring.isEmpty { body += " · Mitnehmen: \(los.bring.joined(separator: ", "))" }
        content.body = body
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireAt)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: losReminderID, content: content, trigger: trigger))
    }
}
