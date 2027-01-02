import Foundation

/// Plan-Begriffe verständlich machen: Erklärungen für die ⓘ-Hinweise (Steigerungen, Zone 2, Tempolauf …)
/// und die Steigerungen einer lockeren Einheit ("mit 4 Steigerungen") als Vorgabe für Cardio-Live.
enum PlanTerms {
    struct Term: Identifiable, Equatable {
        let id: String
        let title: String
        let text: String
    }

    /// Reihenfolge = Anzeige-Reihenfolge; `keys` werden klein geschrieben im Text gesucht.
    private static let glossary: [(keys: [String], term: Term)] = [
        (["steigerung"], Term(id: "strides", title: "Steigerungen",
                              text: "Kurze Läufe von etwa 20 s: locker anfangen und bis auf ca. 85–90 % deines Tempos beschleunigen – zügig und entspannt, kein Sprint. Dazwischen etwa 1 Min. locker traben. Sie schulen Laufstil und Schrittfrequenz, ohne müde zu machen. Vela sagt sie nach der lockeren Strecke an und zeigt einen Timer.")),
        (["zone 2"], Term(id: "zone2", title: "Zone 2",
                          text: "Ruhiges Tempo bei etwa 60–70 % deines Maximalpulses – du kannst dich noch in ganzen Sätzen unterhalten. Baut die Grundlagenausdauer auf und macht den größten Teil deines Trainings aus.")),
        (["langer lauf"], Term(id: "long", title: "Langer Lauf",
                               text: "Die längste Einheit der Woche, ruhig in Zone 2. Lieber etwas zu langsam als zu schnell – es geht um die Zeit auf den Beinen.")),
        (["tempolauf"], Term(id: "tempo", title: "Tempolauf",
                             text: "Zügig, aber kontrolliert – etwa das Tempo, das du eine Stunde lang halten könntest. Anstrengend, aber nicht am Limit.")),
        (["× 1 min", "× 1.000", "x 1.000", "intervall", "schnell"], Term(id: "intervals", title: "Intervalle",
                             text: "Mehrere schnelle Abschnitte mit lockeren Pausen dazwischen. Vela führt mit Timer durch die Runden und sagt nach jeder Wiederholung, ob die Pace passt.")),
        (["trab"], Term(id: "jog", title: "Trabpause",
                        text: "Zwischen den schnellen Abschnitten nicht stehen bleiben, sondern ganz locker weitertraben – so erholst du dich aktiv und der Puls sinkt trotzdem.")),
        (["testlauf"], Term(id: "test", title: "Testlauf",
                            text: "Die Strecke so schnell, wie du sie heute gleichmäßig schaffst. Das Ergebnis aktualisiert deine Prognose und die Vorgaben im Plan.")),
        (["zielpace", "pace "], Term(id: "pace", title: "Pace",
                                     text: "Minuten pro Kilometer, z. B. 5:30 /km. Die Zielpace ist das Tempo, mit dem du dein Ziel am Wettkampftag erreichst.")),
    ]

    /// Alle erklärbaren Begriffe in einem Plan-Text (Titel + Detail).
    static func terms(in text: String) -> [Term] {
        let lower = text.lowercased()
        return glossary.filter { entry in entry.keys.contains { lower.contains($0) } }.map(\.term)
    }

    // MARK: Steigerungen

    /// Vorlauf zwischen Ansage und erster Steigerung (Sekunden).
    static let strideLeadIn: Double = 15

    /// Steigerungen aus dem Plan-Text, z. B. "Zone 2 · mit 4 Steigerungen", "4 × 20 s Steigerungen",
    /// "6 Steigerungen à 15 s, 45 s locker". Fehlen Angaben: 4 × 20 s mit 60 s locker.
    static func stridePlan(in text: String) -> CardioStrides? {
        let lower = text.lowercased()
        guard lower.contains("steigerung") else { return nil }
        var plan = CardioStrides()
        if let groups = firstMatch(#"(\d+)\s*[×x]\s*(\d+)\s*s(?:ek\w*)?\s+steigerung"#, in: lower), groups.count == 2 {
            plan.count = Int(groups[0]) ?? plan.count
            plan.seconds = Int(groups[1]) ?? plan.seconds
        } else {
            if let groups = firstMatch(#"(\d+)\s+(?:\w+\s+)?steigerung"#, in: lower), let count = groups.first.flatMap({ Int($0) }) {
                plan.count = count
            }
            if let groups = firstMatch(#"steigerung\w*\s*(?:à|a|je|zu|über|von|\(|:)?\s*(?:(\d+)\s*[×x]\s*)?(\d+)\s*s(?:ek\w*)?\b"#, in: lower),
               let seconds = groups.last.flatMap({ Int($0) }) {
                // "(5 × 15 s)": ungenutzte Gruppen fehlen in `groups`, zwei Werte = Anzahl und Dauer.
                if groups.count == 2, let count = Int(groups[0]) { plan.count = count }
                plan.seconds = seconds
            }
        }
        if let groups = firstMatch(#"(\d+)\s*s(?:ek\w*)?\s+(?:locker|trab|geh|pause)"#, in: lower), let seconds = groups.first.flatMap({ Int($0) }) {
            plan.easySeconds = seconds
        } else if let groups = firstMatch(#"(\d+)\s*min\w*\s+(?:locker|trab|geh|pause)"#, in: lower), let minutes = groups.first.flatMap({ Int($0) }) {
            plan.easySeconds = minutes * 60
        }
        plan.count = min(max(plan.count, 1), 10)
        plan.seconds = min(max(plan.seconds, 8), 40)
        plan.easySeconds = min(max(plan.easySeconds, 20), 180)
        return plan
    }

    /// Abschnitt der Steigerungen; `elapsed` zählt ab der ersten Steigerung (davor negativ = Vorlauf).
    enum StridePhase: Equatable {
        case leadIn(remaining: Int)
        case stride(number: Int, remaining: Int)
        case easy(next: Int, remaining: Int)
        case done

        /// Wechselt nur beim Übergang in einen neuen Abschnitt (für Ansage und Haptik).
        var key: String {
            switch self {
            case .leadIn: return "lead"
            case .stride(let number, _): return "s\(number)"
            case .easy(let next, _): return "e\(next)"
            case .done: return "done"
            }
        }
    }

    static func stridePhase(elapsed: TimeInterval, plan: CardioStrides) -> StridePhase {
        if elapsed < 0 { return .leadIn(remaining: Int((-elapsed).rounded(.up))) }
        let state = TrainingMath.intervalState(activeSeconds: elapsed, work: plan.seconds, rest: plan.easySeconds, rounds: plan.count)
        if state.finished { return .done }
        if state.isWork { return .stride(number: state.round, remaining: state.remaining) }
        return .easy(next: state.round + 1, remaining: state.remaining)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).compactMap { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }
}
