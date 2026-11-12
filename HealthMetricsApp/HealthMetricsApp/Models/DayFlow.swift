import Foundation

// Nachtgold · Rechnung des Tabs „Tag“ (Tag.md „Rechnung“, E4/E5/E24): Tageszeit nach Losgehen und Terminen,
// Losgehen = Beginn − Weg − Puffer, die Listen des Morgens und Abends, die große Zeit im Tagesring.

enum NGDayPhase: String, Equatable {
    case morning, day, evening, night

    var tone: NGTone {
        switch self {
        case .morning: return .dawn
        case .day: return .gold
        case .evening, .night: return .moon
        }
    }

    var greeting: String {
        switch self {
        case .morning: return "Guten Morgen"
        case .day: return "Dein Tag"
        case .evening: return "Guten Abend"
        case .night: return "Gute Nacht"
        }
    }

    var stepsTitle: String {
        switch self {
        case .morning: return "Bevor du losgehst"
        case .day: return "Termine heute"
        case .evening, .night: return "Bis zur Nacht"
        }
    }

    var order: Int {
        switch self {
        case .morning: return 0
        case .day: return 1
        case .evening: return 2
        case .night: return 3
        }
    }
}

/// Ein Eintrag einer Liste (Erledigen, Einpacken, Richten, Vor dem Schlafen).
struct NGDayCheck: Identifiable, Equatable {
    /// Schlüssel im Tageszustand (`checks` bzw. `sup:<id>` für Ergänzungen).
    let id: String
    let text: String
    var why: String?
    /// Von der App ergänzt (Termin, Training, Wetter).
    var auto = false
}

/// Die große Zeit im Tagesring.
struct NGDayHero: Equatable {
    var value: String
    var label: String
    var sub: String?
    var subTone: NGTone?
    var lead: String?
}

struct NGDayFlow {
    /// Stimmung des Tages (1–5) für Rückblick und Journal.
    static let moodWords = ["Schwer", "Mäßig", "Okay", "Gut", "Super"]

    let now: Date
    let info: PlannerPhaseInfo
    /// Weckzeit und Bettzeit in Minuten seit Mitternacht.
    let wakeMinutes: Int
    let bedMinutes: Int
    let context: PlannerDayContext
    let tomorrow: PlannerDayContext
    let state: PlannerDayState
    /// Gestellter Wecker (`WakeAlarm.scheduledAt`).
    let alarmAt: Date?
    /// Wege zu Terminen in Minuten (aus Apple Karten, E5); fehlt einer, gilt die feste Wegzeit.
    var travel: [String: Int] = [:]

    private var calendar: Calendar { .current }
    var routines: PlannerRoutines { context.routines }
    var day: Date { info.logicalDay }

    func onDay(_ minutes: Int) -> Date {
        calendar.date(byAdding: .minute, value: minutes, to: day) ?? day
    }

    var wake: Date { onDay(wakeMinutes) }
    var bed: Date { onDay(bedMinutes <= wakeMinutes ? bedMinutes + 1440 : bedMinutes) }
    /// Wecker für morgen: gestellt oder aus der Weckzeit.
    var alarm: Date { alarmAt ?? onDay(wakeMinutes + 1440) }
    var bufferMinutes: Int { routines.bufferMinutes ?? 10 }
    var alarmSet: Bool { alarmAt.map { $0 > now && $0.timeIntervalSince(now) < 20 * 3600 } ?? false }

    // MARK: Termine

    var events: [PlannerEvent] { context.events }
    var timed: [PlannerEvent] { context.timedEvents.sorted { $0.start < $1.start } }
    var allDay: [PlannerEvent] { context.events.filter(\.isAllDay) }

    /// Online-Termin (Teams/Zoom/Meet/Webex im Ort, Link oder Notiz) – zählt nicht für Losgehen (E24).
    static func isOnline(_ event: PlannerEvent) -> Bool {
        joinURL(event) != nil || (event.location?.lowercased() ?? "").contains("online")
    }

    /// Link zum Beitreten aus Link, Ort oder Notiz.
    static func joinURL(_ event: PlannerEvent) -> URL? {
        let hosts = ["teams.microsoft", "teams.live", "zoom.us", "meet.google", "webex", "whereby", "gotomeeting"]
        if let url = event.url, hosts.contains(where: { url.absoluteString.lowercased().contains($0) }) { return url }
        for text in [event.location, event.notes].compactMap({ $0 }) {
            guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            for match in detector.matches(in: text, options: [], range: range) {
                if let url = match.url, hosts.contains(where: { url.absoluteString.lowercased().contains($0) }) { return url }
            }
        }
        return nil
    }

    /// Termin außer Haus: mit Ort, nicht online, keine Reise.
    func isAway(_ event: PlannerEvent) -> Bool {
        !event.isAllDay && event.location != nil && event.kind != .travel && !Self.isOnline(event)
    }

    func travelMinutes(_ event: PlannerEvent) -> Int? {
        guard isAway(event) else { return nil }
        return travel[event.id] ?? routines.commuteMinutes
    }

    /// Losgehen für einen Termin außer Haus.
    func leaveAt(_ event: PlannerEvent) -> Date? {
        guard let minutes = travelMinutes(event) else { return nil }
        return event.start.addingTimeInterval(-Double(minutes + bufferMinutes) * 60)
    }

    /// Erster Termin außer Haus nach dem Aufstehen.
    var leave: (at: Date, event: PlannerEvent)? {
        guard let event = timed.first(where: { isAway($0) && $0.start > wake }), let at = leaveAt(event) else { return nil }
        return (at: at, event: event)
    }

    var morningEnd: Date { leave?.at ?? wake.addingTimeInterval(2 * 3600) }

    /// Abends ab 19:30 bzw. 30 min nach dem letzten Termin, der vor 20 Uhr beginnt.
    var eveningFrom: Date {
        let standard = onDay(19 * 60 + 30)
        let eight = onDay(20 * 60)
        let lastEnd = timed.filter { $0.start < eight }.map(\.end).max()
        guard let lastEnd else { return standard }
        return max(standard, lastEnd.addingTimeInterval(30 * 60))
    }

    var phase: NGDayPhase {
        if info.phase == .night { return .night }
        if state.departedAt == nil && now < morningEnd { return .morning }
        if now < eveningFrom { return .day }
        return alarmSet ? .night : .evening
    }

    var current: PlannerEvent? { timed.first { $0.start <= now && now < $0.end } }
    var next: PlannerEvent? { timed.first { $0.start > now } }

    // MARK: Listen

    /// Erledigen: eigene Morgenliste (mit Bedingungen) und Ergänzungen für morgens.
    var morningTodo: [NGDayCheck] {
        var items: [NGDayCheck] = []
        for item in routines.morning ?? Self.defaultMorning {
            if let condition = item.condition, reason(condition, in: context) == nil { continue }
            let why = item.condition.flatMap { reason($0, in: context) }
            items.append(NGDayCheck(id: "m:" + item.id.uuidString, text: item.label, why: why ?? item.subtitle))
        }
        for supplement in routines.supplements where supplement.morning {
            items.append(NGDayCheck(id: "sup:" + supplement.id.uuidString, text: supplement.label, why: "Ergänzung"))
        }
        return items
    }

    /// Morgenliste, solange in den Routinen noch keine eigene angelegt ist (feste Kennungen für die Haken).
    static let defaultMorning: [PackItem] = [
        PackItem(id: UUID(uuidString: "6E0C3A10-0000-4000-8000-000000000001") ?? UUID(), icon: "drop", label: "Ein Glas Wasser"),
        PackItem(id: UUID(uuidString: "6E0C3A10-0000-4000-8000-000000000002") ?? UUID(), icon: "bed.double", label: "Bett machen"),
        PackItem(id: UUID(uuidString: "6E0C3A10-0000-4000-8000-000000000003") ?? UUID(), icon: "umbrella", label: "Regenjacke raushängen",
                 condition: .rain)
    ]

    /// Einpacken: immer dabei plus das, was Termine, Training und Wetter verlangen.
    var morningPack: [NGDayCheck] {
        var items = routines.always.map { NGDayCheck(id: $0.id.uuidString, text: $0.label, why: $0.subtitle) }
        for item in routines.rules {
            guard let condition = item.condition, let why = reason(condition, in: context) else { continue }
            items.append(NGDayCheck(id: item.id.uuidString, text: item.label, why: why, auto: true))
        }
        return items
    }

    /// Begründung einer Bedingung („für Pull um 18:00“) bzw. `nil`, wenn sie heute nicht zutrifft.
    func reason(_ condition: PackCondition, in source: PlannerDayContext) -> String? {
        switch condition {
        case .training:
            guard let training = source.training else { return nil }
            return "für \(PlannerDayContext.shortTitle(training.title)) um \(PremiumFormat.time(training.start))"
        case .rain:
            guard let rain = source.weather?.rainFrom else { return nil }
            return "Regen ab \(calendar.component(.hour, from: rain)) Uhr"
        case .meeting:
            guard let away = source.timedEvents.first(where: { isAway($0) }) else { return nil }
            return "für \(away.title) um \(PremiumFormat.time(away.start))"
        case .travel:
            guard let trip = source.travel else { return nil }
            return "für \(trip.title)"
        }
    }

    /// Für morgen richten: was die Termine von morgen brauchen.
    var eveningPrep: [NGDayCheck] {
        var items: [NGDayCheck] = []
        for item in routines.rules {
            guard let condition = item.condition, let why = reason(condition, in: tomorrow) else { continue }
            items.append(NGDayCheck(id: "p:" + item.id.uuidString, text: item.label + " bereitlegen", why: why, auto: true))
        }
        if let training = tomorrow.training, calendar.component(.hour, from: training.start) < 11 {
            items.append(NGDayCheck(id: "p:train-clothes", text: "Sportsachen rauslegen",
                                    why: "für \(PlannerDayContext.shortTitle(training.title)) um \(PremiumFormat.time(training.start))", auto: true))
        }
        for step in routines.evening where step.auto == .pack {
            items.append(NGDayCheck(id: "e:" + step.id.uuidString, text: step.label))
        }
        return items
    }

    /// Vor dem Schlafen: Abendroutine (ohne Wecker und Packen) und Ergänzungen für abends.
    var eveningRoutine: [NGDayCheck] {
        var items = routines.evening
            .filter { $0.auto != .alarm && $0.auto != .pack }
            .map { NGDayCheck(id: "e:" + $0.id.uuidString, text: $0.label) }
        for supplement in routines.supplements where !supplement.morning {
            items.append(NGDayCheck(id: "sup:" + supplement.id.uuidString, text: supplement.label, why: "Ergänzung"))
        }
        return items
    }

    func isDone(_ id: String) -> Bool {
        if id.hasPrefix("sup:") { return state.supplements[String(id.dropFirst(4))] == true }
        return state.checks[id] == true
    }

    func count(_ items: [NGDayCheck]) -> (done: Int, total: Int) {
        (done: items.filter { isDone($0.id) }.count, total: items.count)
    }

    func marked(_ key: String) -> Bool { state.checks[key] == true }

    // MARK: Große Zeit

    private static func inText(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded(.up))
        if minutes <= 0 { return "jetzt" }
        return "in " + duration(minutes)
    }

    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        return "\(minutes / 60):" + String(format: "%02d", minutes % 60) + " h"
    }

    var hero: NGDayHero {
        func time(_ date: Date) -> String { PremiumFormat.time(date) }
        switch phase {
        case .morning:
            guard let leave else {
                return NGDayHero(value: time(wake), label: "aufstehen", sub: "Kein Weg heute")
            }
            let left = leave.at.timeIntervalSince(now)
            return NGDayHero(value: time(leave.at), label: "losgehen", sub: left > 0 ? Self.inText(left) : "jetzt",
                             subTone: left <= 600 ? .copper : .dawn, lead: "\(leave.event.title) um \(time(leave.event.start))")
        case .evening, .night:
            let sleep = Int(alarm.timeIntervalSince(bed) / 60)
            if alarmSet {
                let first = tomorrow.timedEvents.first
                return NGDayHero(value: time(alarm), label: "Wecker", sub: "Schlaf gut", subTone: .moon,
                                 lead: first.map { "Morgen \(time($0.start)) \($0.title)" })
            }
            let left = bed.timeIntervalSince(now)
            return NGDayHero(value: time(bed), label: "ins Bett", sub: left > 0 ? Self.inText(left) : "jetzt",
                             subTone: left <= 1800 ? .moon : nil,
                             lead: "Wecker \(time(alarm)) · \(Self.duration(max(0, sleep))) Schlaf")
        case .day:
            if let current {
                return NGDayHero(value: time(current.end), label: "läuft bis",
                                 sub: "noch " + Self.duration(Int(current.end.timeIntervalSince(now) / 60)), subTone: .jade,
                                 lead: current.title)
            }
            guard let next else {
                return NGDayHero(value: time(eveningFrom), label: "Feierabend", sub: "ab da frei")
            }
            if let leaveAt = leaveAt(next) {
                if let departed = state.departedAt, departed >= leaveAt.addingTimeInterval(-3600), departed < next.start {
                    return NGDayHero(value: time(next.start), label: "unterwegs", sub: Self.inText(next.start.timeIntervalSince(now)),
                                     subTone: .jade, lead: next.title)
                }
                if now < leaveAt {
                    let left = leaveAt.timeIntervalSince(now)
                    return NGDayHero(value: time(leaveAt), label: "losgehen", sub: Self.inText(left),
                                     subTone: left <= 600 ? .copper : nil, lead: "\(next.title) um \(time(next.start))")
                }
                return NGDayHero(value: time(next.start), label: "beginnt", sub: "Jetzt losgehen", subTone: .copper,
                                 lead: next.title + (travelMinutes(next).map { " · \($0) min Weg" } ?? ""))
            }
            return NGDayHero(value: time(next.start), label: Self.isOnline(next) ? "beitreten" : "beginnt",
                             sub: Self.inText(next.start.timeIntervalSince(now)), lead: next.title)
        }
    }

    // MARK: Ring

    /// Lage einer Zeit auf dem Ring (Aufstehen 0 … Bett 1).
    func ringPosition(_ date: Date) -> Double {
        let span = max(3600, bed.timeIntervalSince(wake))
        return min(1, max(0, date.timeIntervalSince(wake) / span))
    }
}
