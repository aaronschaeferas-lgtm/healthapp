import SwiftUI

/// Inhalte der Morgen-Tour (Nachtgold, `MorningTour` aus design/nachtgold/components): Sätze in Worten, Werte nur
/// in den Karten. Alles aus denselben Quellen wie Heute (Schlaf/Erholung/Vitalwerte aus `HealthKitDataStore`,
/// Bettzeit aus `SleepPlan`, Tag aus Kalender und Wetter). Wird beim Öffnen der Tour berechnet.
@MainActor
struct NGTourData {
    struct Fact: Identifiable {
        let label: String
        let value: String
        var id: String { label }
    }

    struct Sleep {
        let line: NGBeat
        /// „7:42“ (Stunden:Minuten, die Einheit steht klein daneben).
        let duration: String
        let badge: String?
        let stages: [NGStage]
        let facts: [Fact]
        let hint: String?
    }

    struct Factor: Identifiable {
        let name: String
        let value: String
        /// Füllung des Balkens 0–1.
        let ratio: Double
        let tone: NGTone
        var id: String { name }
    }

    struct Recovery {
        let line: NGBeat
        let score: Int
        let status: String
        let factors: [Factor]
        let vitals: String?
        let vitalsNote: String?
    }

    struct Row: Identifiable {
        let id: String
        let icon: NGIconName
        let tone: NGTone
        let title: String
        let sub: String?
    }

    struct Day {
        let line: NGBeat
        let target: String?
        let targetNote: String
        let rows: [Row]
    }

    let greeting: String
    let sleep: Sleep?
    let recovery: Recovery?
    let day: Day
    /// Was AyriAI unter ihre Einschätzung schreibt (lokal, ohne KI).
    let points: [Row]
    /// Titel der Einschätzung, wenn die KI keinen kurzen ersten Satz liefert (oder nicht verfügbar ist).
    let aiTitle: NGBeat

    // MARK: - Sätze (auch im Auftakt)

    static func sleepBeat(_ night: SleepMetrics) -> NGBeat {
        let short = night.sleepNeed > 0 && night.timeAsleep < night.sleepNeed - 75 * 60
        let score = night.sleepPerformanceScore
        if short { return NGBeat(key: "schlaf", text: "Deine Nacht war kurz.", accent: "kurz", tone: .moon) }
        if score >= 85 { return NGBeat(key: "schlaf", text: "Du hast tief geschlafen.", accent: "tief", tone: .moon) }
        if score >= 70 { return NGBeat(key: "schlaf", text: "Deine Nacht war ruhig.", accent: "ruhig", tone: .moon) }
        return NGBeat(key: "schlaf", text: "Deine Nacht war unruhig.", accent: "unruhig", tone: .moon)
    }

    static func recoveryBeat(_ score: Double) -> NGBeat {
        if score >= 67 { return NGBeat(key: "erholung", text: "Dein Körper ist erholt.", accent: "erholt", tone: .jade) }
        if score >= 34 { return NGBeat(key: "erholung", text: "Du bist solide erholt.", accent: "solide", tone: .jade) }
        return NGBeat(key: "erholung", text: "Dein Körper braucht Ruhe.", accent: "Ruhe", tone: .jade)
    }

    static func loadBeat(_ score: Double) -> NGBeat {
        if score >= 67 { return NGBeat(key: "belastung", text: "Heute ist Platz für mehr.", accent: "mehr", tone: .copper) }
        if score >= 34 { return NGBeat(key: "belastung", text: "Heute lieber moderat.", accent: "moderat", tone: .copper) }
        return NGBeat(key: "belastung", text: "Heute lieber locker.", accent: "locker", tone: .copper)
    }

    // MARK: - Aufbau

    static func make(
        name: String,
        dataStore: HealthKitDataStore,
        sleepPlan: SleepPlan,
        events: [PlannerEvent],
        calendarGranted: Bool,
        weather: DayWeather?,
        planner: PlannerStore,
        now: Date = Date()
    ) -> NGTourData {
        let hour = Calendar.current.component(.hour, from: now)
        let salutation = hour < 11 ? "Guten Morgen" : (hour < 18 ? "Guten Tag" : "Guten Abend")
        let first = name.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").first.map(String.init) ?? ""
        let recoveryValue = dataStore.todayRecovery?.recoveryScore
        let context = PlannerDayContext(date: now, events: events, weather: weather, routines: planner.routines)
        let bedtime = PremiumFormat.time(sleepPlan.bedtime)
        let vitals = vitalsSummary(dataStore.recoveryHistory)
        let training = context.training.map { PlannerDayContext.shortTitle($0.title) }

        return NGTourData(
            greeting: first.isEmpty ? salutation : "\(salutation), \(first)",
            sleep: makeSleep(dataStore.today, bedtime: bedtime),
            recovery: dataStore.todayRecovery.map { makeRecovery($0, night: dataStore.today, history: dataStore.recoveryHistory, vitals: vitals) },
            day: makeDay(recovery: recoveryValue, context: context, calendarGranted: calendarGranted),
            points: makePoints(recovery: recoveryValue, training: training, bedtime: bedtime, vitalsNote: vitals.note),
            aiTitle: makeTitle(recovery: recoveryValue, training: training)
        )
    }

    private static func clock(_ interval: TimeInterval) -> String {
        let minutes = Swift.max(0, Int((interval / 60).rounded()))
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private static func makeSleep(_ night: SleepMetrics?, bedtime: String) -> Sleep? {
        guard let night, night.timeAsleep > 0 else { return nil }
        var facts = [
            Fact(label: "Tiefschlaf", value: clock(night.deepDuration) + " h"),
            Fact(label: "Bedarf", value: clock(night.sleepNeed) + " h")
        ]
        if let start = night.bedTime, let end = night.wakeTime {
            facts.append(Fact(label: "Im Bett", value: "\(PremiumFormat.time(start))–\(PremiumFormat.time(end))"))
        }
        let missing = Int(((night.sleepNeed - night.timeAsleep) / 60).rounded())
        let hint: String
        if missing > 5 {
            hint = "\(missing) Minuten unter deinem Bedarf. Heute um \(bedtime) ins Bett."
        } else {
            hint = "Bedarf gedeckt. Heute um \(bedtime) ins Bett."
        }
        return Sleep(
            line: sleepBeat(night),
            duration: clock(night.timeAsleep),
            badge: "Leistung \(Int(night.sleepPerformanceScore.rounded())) %",
            stages: DashboardView.sleepStages(night),
            facts: facts,
            hint: hint
        )
    }

    private static func makeRecovery(_ recovery: RecoveryMetrics, night: SleepMetrics?, history: [RecoveryMetrics],
                                     vitals: (text: String?, note: String?)) -> Recovery {
        let score = recovery.recoveryScore
        // Abstand zum eigenen Schnitt (letzte 30 Tage ohne heute).
        let past = history.dropLast().suffix(30).map(\.recoveryScore)
        var status = PremiumInsights.recoveryStatus(score)
        if past.count >= 5 {
            let mean = past.reduce(0, +) / Double(past.count)
            let diff = Int((score - mean).rounded())
            if diff >= 2 { status += " · \(diff) über deinem Schnitt" }
            else if diff <= -2 { status += " · \(-diff) unter deinem Schnitt" }
            else { status += " · wie dein Schnitt" }
        }

        var factors: [Factor] = []
        if let hrv = recovery.heartRateVariability {
            let mean = recovery.heartRateVariabilityBaseline ?? hrv
            let percent = mean > 0 ? (hrv - mean) / mean : 0
            factors.append(Factor(name: "HRV", value: "\(Int(hrv.rounded())) ms",
                                  ratio: Statistics.clamp(0.5 + percent * 2.5, 0.08, 1), tone: .gold))
        }
        if let rhr = recovery.restingHeartRate {
            let mean = recovery.rhrBaselineMean ?? rhr
            let percent = mean > 0 ? (rhr - mean) / mean : 0
            factors.append(Factor(name: "Ruhepuls", value: "\(Int(rhr.rounded())) bpm",
                                  ratio: Statistics.clamp(0.55 - percent * 2.5, 0.08, 1), tone: .jade))
        }
        if let night, night.timeAsleep > 0 {
            factors.append(Factor(name: "Schlaf", value: clock(night.timeAsleep) + " h",
                                  ratio: Statistics.clamp(night.sleepPerformanceScore / 100, 0.08, 1), tone: .moon))
        }
        return Recovery(line: recoveryBeat(score), score: Int(score.rounded()), status: status, factors: factors,
                        vitals: vitals.text, vitalsNote: vitals.note)
    }

    /// „5 von 6 Vitalwerten im Normalbereich“ und der erste auffällige Wert („Atemfrequenz erhöht“).
    private static func vitalsSummary(_ history: [RecoveryMetrics]) -> (text: String?, note: String?) {
        guard let today = history.last else { return (text: nil, note: nil) }
        let baseline = Array(history.dropLast().suffix(30))
        var total = 0
        var normal = 0
        var note: String?
        for key in VitalzeichenCard.gridOrder {
            guard let value = today[keyPath: key.keyPath()] else { continue }
            total += 1
            let state = vitalBaselineStatus(values: baseline.compactMap { $0[keyPath: key.keyPath()] })?.state(for: value)
            let bad: Bool
            switch state {
            case .high?: bad = key.higherIsBetter != true
            case .low?: bad = key.higherIsBetter != false
            default: bad = false
            }
            if bad {
                if note == nil {
                    let label = key.label == "Hauttemp." ? "Hauttemperatur" : key.label
                    note = state == .high ? "\(label) erhöht" : "\(label) niedriger"
                }
            } else {
                normal += 1
            }
        }
        guard total > 0 else { return (text: nil, note: nil) }
        let noun = total == 1 ? "Vitalwert" : "Vitalwerten"
        return (text: "\(normal) von \(total) \(noun) im Normalbereich", note: note)
    }

    private static func makeDay(recovery: Double?, context: PlannerDayContext, calendarGranted: Bool) -> Day {
        let training = context.training
        let short = training.map { PlannerDayContext.shortTitle($0.title) }

        let line: NGBeat
        if let recovery, let short {
            if recovery >= 67 {
                line = NGBeat(key: "heute", text: "Heute ist Platz für \(short).", accent: short, tone: .copper)
            } else if recovery >= 34 {
                line = NGBeat(key: "heute", text: "\(short) heute lieber moderat.", accent: "moderat", tone: .copper)
            } else {
                line = NGBeat(key: "heute", text: "\(short) heute lieber locker.", accent: "locker", tone: .copper)
            }
        } else if let recovery {
            line = loadBeat(recovery)
        } else {
            line = NGBeat(key: "heute", text: "Das steht heute an.", accent: "heute", tone: .copper)
        }

        var target: String?
        if recovery != nil {
            let range = PremiumInsights.strainTarget(forRecovery: recovery)
            target = "\(Int(range.lowerBound))–\(Int(range.upperBound))"
        }

        var rows: [Row] = []
        if let training, let short {
            let minutes = Int(training.end.timeIntervalSince(training.start) / 60)
            var sub = PremiumFormat.time(training.start)
            if minutes > 0 { sub += " · \(minutes) min" }
            if training.id.hasPrefix("weekplan-") { sub += " · aus deinem Wochenplan" }
            rows.append(Row(id: "training", icon: .run, tone: .copper, title: short, sub: sub))
        } else if let recovery {
            rows.append(Row(id: "training", icon: .run, tone: .copper, title: "Kein Training geplant",
                            sub: recovery >= 67 ? "Deine Erholung reicht für eine intensive Einheit" : "Ein lockerer Spaziergang tut trotzdem gut"))
        }
        if calendarGranted {
            let meetings = context.timedEvents.filter { $0.kind != .training }
            if let first = meetings.first {
                let title = meetings.count == 1 ? "1 Termin" : "\(meetings.count) Termine"
                rows.append(Row(id: "events", icon: .kalender, tone: .gold, title: title,
                                sub: "der erste um \(PremiumFormat.time(first.start)) · \(PlannerDayContext.shortTitle(first.title))"))
            } else {
                rows.append(Row(id: "events", icon: .kalender, tone: .gold, title: "Keine Termine", sub: "Ein freier Tag im Kalender"))
            }
        }
        if let weather = context.weather {
            if let rain = weather.rainFrom {
                let hourText = Calendar.current.component(.hour, from: rain)
                rows.append(Row(id: "weather", icon: .rain, tone: .moon,
                                title: "\(weather.temperature) °C, ab \(hourText) Uhr Regen", sub: "Jacke oder Schirm einpacken"))
            } else {
                rows.append(Row(id: "weather", icon: .sun, tone: .gold,
                                title: "\(weather.temperature) °C, \(weather.summary)", sub: "Kein Regen in Sicht"))
            }
        }
        return Day(line: line, target: target, targetNote: "dein Ziel für heute", rows: rows)
    }

    private static func makePoints(recovery: Double?, training: String?, bedtime: String, vitalsNote: String?) -> [Row] {
        var points: [Row] = []
        if let recovery {
            let text: String
            if recovery >= 67 {
                text = training.map { "\($0) darf heute intensiv werden." } ?? "Eine intensive Einheit ist heute drin."
            } else if recovery >= 34 {
                text = training.map { "\($0) heute moderat dosieren." } ?? "Heute moderat trainieren."
            } else {
                text = training.map { "\($0) heute locker halten oder verschieben." } ?? "Heute steht Erholung im Vordergrund."
            }
            points.append(Row(id: "training", icon: .run, tone: .copper, title: text, sub: nil))
        }
        points.append(Row(id: "bed", icon: .bed, tone: .moon, title: "Um \(bedtime) ins Bett, dann bleibt der Schlaf im Takt.", sub: nil))
        if let vitalsNote {
            points.append(Row(id: "vital", icon: .heart, tone: .copper, title: "Im Blick: \(vitalsNote).", sub: nil))
        }
        return points
    }

    private static func makeTitle(recovery: Double?, training: String?) -> NGBeat {
        guard let recovery else {
            return NGBeat(key: "ai", text: "Dein Tag kann kommen.", accent: "Tag", tone: .gold)
        }
        if recovery >= 67 {
            if let training {
                return NGBeat(key: "ai", text: "Grünes Licht für \(training).", accent: training, tone: .gold)
            }
            return NGBeat(key: "ai", text: "Grünes Licht für heute.", accent: "Grünes Licht", tone: .gold)
        }
        if recovery >= 34 {
            return NGBeat(key: "ai", text: "Ein guter Tag mit Maß.", accent: "Maß", tone: .gold)
        }
        return NGBeat(key: "ai", text: "Heute zählt Erholung.", accent: "Erholung", tone: .gold)
    }

    // MARK: - Einschätzung der KI

    /// Kurzer erster Satz → Titel (betont das längste Wort), der Rest wird Text; sonst lokaler Titel + ganzer Text.
    func split(_ answer: String) -> (title: NGBeat, text: String) {
        let clean = answer.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        var cut: String.Index?
        var index = clean.startIndex
        while index < clean.endIndex {
            let character = clean[index]
            if character == "." || character == "!" || character == "?" {
                let after = clean.index(after: index)
                if after == clean.endIndex || clean[after] == " " || clean[after] == "\n" {
                    cut = after
                    break
                }
            }
            index = clean.index(after: index)
        }
        if let cut {
            let first = String(clean[..<cut]).trimmingCharacters(in: .whitespaces)
            let rest = String(clean[cut...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if first.count <= 44, !rest.isEmpty, !first.contains(where: \.isNumber) {
                let words = first.split(separator: " ").map { NGFlyLine.bare(String($0)) }
                let accent = words.dropFirst().max { $0.count < $1.count } ?? words.first ?? ""
                return (title: NGBeat(key: "ai", text: first, accent: accent, tone: .gold), text: rest)
            }
        }
        return (title: aiTitle, text: clean)
    }
}
