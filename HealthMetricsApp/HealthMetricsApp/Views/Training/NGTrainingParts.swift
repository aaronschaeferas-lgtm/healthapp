import SwiftUI

// Nachtgold · Bausteine des Trainingsbereichs (bundle.js `TypeIcon`, `SessionShape`, `KeyStats`, `TodayFold`,
// `TodayCard`, `GoalJourney`, `PhaseBar`, `MomentCard`, `WorkoutRow`). Kupfer heißt Training, Gold heißt Bestwert,
// Ziel und heute, Jade heißt erholt und erledigt (Training.md „Regeln für Trainings-Screens“).

// MARK: - Typ

extension WorkoutType {
    /// Eigenes Symbol je Art – die Farbe bleibt Kupfer.
    var ngIcon: NGIconName {
        switch self {
        case .kraft: return .training
        case .laufen: return .run
        case .rad: return .bike
        case .schwimmen: return .swim
        case .hiit: return .bolt
        case .yoga: return .lotus
        case .gehen: return .walk
        case .sonst: return .dots
        }
    }
}

/// Symbol der Trainingsart: 36 pt auf `fill-soft` (Zeilen) bzw. klein ohne Fläche (Kicker).
struct NGTypeIcon: View {
    let type: WorkoutType
    var mini = false

    var body: some View {
        NGIcon(name: type.ngIcon, size: mini ? 15 : 20)
            .foregroundStyle(NGColor.copperLight)
            .frame(width: mini ? 20 : 36, height: mini ? 20 : 36)
            .background {
                if !mini {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(NGColor.fillSoft)
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Kleine Teile

/// Kapsel in einer Tonfarbe („Schlüssel-Einheit“, „Im Plan“).
struct NGToneChip: View {
    let text: String
    var tone: NGTone = .gold
    var height: CGFloat = 30

    var body: some View {
        Text(text)
            .ngFont(.callout)
            .foregroundStyle(tone.light)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(height: height)
            .background(Capsule(style: .continuous).fill(tone.color.opacity(0.18)))
    }
}

/// Kleines Etikett hinter einem Titel („Import“, „Bestwert“).
struct NGBadge: View {
    let text: String
    var tone: NGTone?

    var body: some View {
        Text(text)
            .font(NGFont.fixed(11, weight: 600, tabular: false))
            .foregroundStyle(tone?.light ?? NGColor.inkSoft)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(Capsule(style: .continuous).fill(tone.map { $0.color.opacity(0.18) } ?? NGColor.fillSoft))
    }
}

/// Die eine Aktion in Gold (Fortsetzen, Training starten).
struct NGGoldButton: View {
    let title: String
    var icon: NGIconName?
    var sub: String?
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.snap)
            action()
        } label: {
            HStack(spacing: 8) {
                if let icon {
                    NGIcon(name: icon, size: 16)
                }
                Text(title)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 600, tabular: false)))
                if let sub {
                    Text(sub)
                        .font(NGFont.fixed(15, weight: 400))
                        .opacity(0.7)
                }
            }
            .foregroundStyle(NGColor.onGold)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Capsule(style: .continuous).fill(NGColor.gold))
            .contentShape(Capsule())
        }
        .buttonStyle(.ngCard)
    }
}

/// Kennzahl: Label klein, Wert groß und dünn.
struct NGKeyStat: Identifiable {
    let id = UUID()
    var label: String
    var value: String
    var unit: String?
}

/// Drei Kennzahlen nebeneinander (Start, Dauer, Pace).
struct NGKeyStats: View {
    let items: [NGKeyStat]

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.label)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(item.value)
                            .font(NGFont.fixed(22, weight: 300))
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if let unit = item.unit {
                            Text(unit)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Erholungssatz mit Punkt (ohne Prozentzeichen, Erholung ist ein Score).
struct NGRecoveryLine: Equatable {
    var tone: NGTone
    var text: String

    init?(recovery: Double?) {
        guard let recovery else { return nil }
        if recovery >= 67 {
            tone = .jade
            text = "Erholung hoch, die Intensität passt."
        } else if recovery >= 34 {
            tone = .gold
            text = "Erholung mittel, hör auf deinen Körper."
        } else {
            tone = .copper
            text = "Erholung niedrig, heute lieber locker."
        }
    }

    init(tone: NGTone, text: String) {
        self.tone = tone
        self.text = text
    }
}

struct NGRecoveryLineView: View {
    let line: NGRecoveryLine

    var body: some View {
        HStack(spacing: 8) {
            NGDot(color: line.tone.color)
            Text(line.text)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Form der Einheit

/// Ein Balken der Einheit: Dauer (relativ), Höhe 0–1, Belastung oder Pause.
struct NGShapeSegment {
    var duration: Double
    var level: Double
    var work = false
}

enum NGSessionShapes {
    /// Einlaufen, Belastungen mit Pausen, Auslaufen.
    static func intervals(rounds: Int, workSeconds: Double, restSeconds: Double, edgeSeconds: Double) -> [NGShapeSegment] {
        var result = [NGShapeSegment(duration: edgeSeconds, level: 0.34), NGShapeSegment(duration: 50, level: 0.2)]
        for index in 0..<max(1, rounds) {
            result.append(NGShapeSegment(duration: workSeconds, level: 1, work: true))
            if index < rounds - 1 { result.append(NGShapeSegment(duration: restSeconds, level: 0.2)) }
        }
        result.append(NGShapeSegment(duration: 50, level: 0.2))
        result.append(NGShapeSegment(duration: edgeSeconds, level: 0.3))
        return result
    }

    /// Kraft: drei Sätze je Übung, Höhe nach dem zuletzt bewegten Gewicht; zwischen den Übungen eine Pause.
    static func strength(kgs: [Double]) -> [NGShapeSegment] {
        let peak = max(kgs.max() ?? 20, 1)
        var result: [NGShapeSegment] = []
        for (index, kg) in kgs.enumerated() {
            for _ in 0..<3 { result.append(NGShapeSegment(duration: 70, level: 0.45 + 0.55 * kg / peak, work: true)) }
            if index < kgs.count - 1 { result.append(NGShapeSegment(duration: 50, level: 0.12)) }
        }
        return result
    }

    /// Gleichmäßige Einheit: zwölf Balken mit sanftem Bogen.
    static var steady: [NGShapeSegment] {
        (0..<12).map { index in
            NGShapeSegment(duration: 100, level: 0.42 + 0.2 * sin(Double(index) / 11 * .pi), work: true)
        }
    }
}

/// Die Form einer Einheit als Balken. `charge` (0–1) lässt die Belastungen nacheinander aufglühen (am Schieber).
struct NGSessionShape: View {
    let segments: [NGShapeSegment]
    var charge: CGFloat = 0
    var height: CGFloat = 76
    var accessibilityText = "Ablauf der Einheit"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        let total = max(segments.reduce(0) { $0 + $1.duration }, 0.0001)
        let works = segments.filter(\.work).count
        let lit = Int((Double(charge) * Double(works)).rounded())
        let order = workOrder
        GeometryReader { proxy in
            let gap: CGFloat = 3
            let usable = max(0, proxy.size.width - gap * CGFloat(max(0, segments.count - 1)))
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    let width = max(2, usable * CGFloat(segment.duration / total))
                    let barHeight = max(5, CGFloat(segment.level) * (height - 4))
                    let on = segment.work && order[index] < lit
                    RoundedRectangle(cornerRadius: min(4, width / 2), style: .continuous)
                        .fill(segment.work ? workGradient : restGradient)
                        .opacity(segment.work ? (on ? 1 : 0.62) : 1)
                        .shadow(color: on ? NGColor.copper.opacity(0.75) : .clear, radius: 6)
                        .frame(width: width, height: barHeight)
                        .scaleEffect(x: 1, y: ready ? 1 : 0.02, anchor: .bottom)
                        .animation(reduceMotion ? nil : NGMotion.luxe(0.76).delay(0.12 + Double(index) * 0.026), value: ready)
                        .animation(.easeOut(duration: 0.26), value: on)
                }
            }
            .frame(width: proxy.size.width, height: height, alignment: .bottomLeading)
        }
        .frame(height: height)
        .ngReady($ready, delay: 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// Nummer der Belastung je Balken (Pausen −1).
    private var workOrder: [Int] {
        var count = 0
        return segments.map { segment in
            guard segment.work else { return -1 }
            count += 1
            return count - 1
        }
    }

    private var workGradient: LinearGradient {
        LinearGradient(colors: [NGColor.goldLight, NGColor.copper], startPoint: .top, endPoint: .bottom)
    }

    private var restGradient: LinearGradient {
        LinearGradient(colors: [NGColor.inkSoft.opacity(0.55), NGColor.inkSoft.opacity(0.18)], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Heute (aufklappbar)

/// Was die Heute-Karte für eine geplante oder vorgeschlagene Einheit zeigt.
struct NGTodayPlanData {
    var type: WorkoutType
    var kicker: String
    var isKey = false
    /// Name in `copper-light` vor der Zahl („Intervalle“), sonst nur die Zahl.
    var name: String?
    var number: String
    var summary: String
    var segments: [NGShapeSegment]
    var stats: [NGKeyStat]
    var recovery: NGRecoveryLine?
    /// Bezeichnung des Starts für VoiceOver („Intervalle starten“).
    var actionLabel: String
    var after: String?
    /// Begriffserklärung für ⓘ.
    var info: String?
    var onStart: () -> Void
    var onSwap: (() -> Void)?
    var onOther: () -> Void

    /// „Intervalle 6 × 800 m“ → Name und Zahl.
    static func split(_ title: String) -> (name: String?, number: String) {
        // Name bis vor das erste Wort, das mit einer Ziffer beginnt.
        guard let digit = title.firstIndex(where: { $0.isNumber }), digit != title.startIndex,
              title[title.index(before: digit)] == " " else { return (name: nil, number: title) }
        let name = String(title[..<digit]).trimmingCharacters(in: .whitespaces)
        let number = String(title[digit...]).trimmingCharacters(in: .whitespaces)
        if name.isEmpty || number.isEmpty { return (name: nil, number: title) }
        return (name: name, number: number)
    }
}

/// Heute zugeklappt: Art, Name, Zahl und „18:00 · 50 min · 4:05–4:15 /km“. Ein Tipp klappt auf: Form der Einheit,
/// Start/Dauer/Pace, Bereitschaft, Schieber, „Danach“, ⓘ, Tauschen und „Anderes Training“.
struct NGTodayFold: View {
    let data: NGTodayPlanData
    var startsOpen = false
    var onSlide: ((CGFloat) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open: Bool?
    @State private var charge: CGFloat = 0

    private var isOpen: Bool { open ?? startsOpen }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if isOpen {
                content
                    .transition(.opacity.combined(with: .offset(y: -8)))
            }
        }
        .padding(.horizontal, NGSpace.l)
        .background {
            RadialGradient(colors: [NGColor.copper.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: 260)
                .opacity(isOpen ? 0.35 + Double(charge) * 0.65 : 0)
                .animation(.linear(duration: 0.16), value: charge)
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
        .ngMaterial()
    }

    private var head: some View {
        Button {
            Feedback.ng(.veryLight)
            withAnimation(reduceMotion ? nil : NGMotion.luxe(NGMotion.expand)) {
                open = !isOpen
                if !(open ?? false) { charge = 0 }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    NGTypeIcon(type: data.type, mini: true)
                    Text(data.kicker)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if data.isKey {
                        NGToneChip(text: "Schlüssel-Einheit", tone: .gold, height: 26)
                    }
                    NGIcon(name: .chevron, size: 16)
                        .foregroundStyle(NGColor.inkSoft)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(NGColor.fill))
                        .rotationEffect(.degrees(isOpen ? -90 : 90))
                }
                .frame(minHeight: 26)
                title
                if !isOpen {
                    Text(data.summary)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Heute: " + [data.name, data.number].compactMap { $0 }.joined(separator: " ") + ", " + data.summary)
        .accessibilityHint(isOpen ? "Zuklappen" : "Aufklappen")
    }

    @ViewBuilder
    private var title: some View {
        if isOpen {
            VStack(alignment: .leading, spacing: 0) {
                nameText
                numberText(58)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                nameText
                numberText(34)
            }
        }
    }

    @ViewBuilder
    private var nameText: some View {
        if let name = data.name {
            Text(name)
                .font(Font(NGFont.uiFont(size: 20, weight: 600, tabular: false)))
                .foregroundStyle(NGColor.copperLight)
                .lineLimit(1)
        }
    }

    private func numberText(_ size: CGFloat) -> some View {
        Text(data.number)
            .font(NGFont.fixed(size, weight: 200))
            .tracking(-0.03 * size)
            .foregroundStyle(NGColor.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            NGSessionShape(segments: data.segments, charge: charge, height: 76,
                           accessibilityText: "Ablauf: " + data.summary)
            NGKeyStats(items: data.stats)
            if let recovery = data.recovery {
                NGRecoveryLineView(line: recovery)
            }
            NGSlideToConfirm(label: "Zum Starten schieben", accessibilityLabel: data.actionLabel,
                             onProgress: { value in
                                 charge = value
                                 onSlide?(value)
                             },
                             onConfirm: data.onStart)
                .padding(.top, 2)
            HStack(spacing: 12) {
                if let after = data.after {
                    Text("Danach " + after)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if let info = data.info {
                    PlanTermInfoButton(text: info)
                }
                if let onSwap = data.onSwap {
                    NGTextButton("Tauschen", icon: .swap, action: onSwap)
                }
                NGTextButton("Anderes Training", role: .quiet, action: data.onOther)
            }
        }
        .padding(.bottom, 14)
    }
}

/// Heute-Karte für alles außer Plan/Vorschlag: läuft, krank, erledigt, freier Tag ohne Vorlagen, Event-Tag, Ergebnis.
struct NGTodayStateCard: View {
    enum Kicker {
        case pulse(paused: Bool)
        case check
        case icon(NGIconName, NGTone)
        case plain
    }

    var kicker: Kicker = .plain
    let kickerText: String
    let title: String
    var text: String?
    var recovery: NGRecoveryLine?
    var gold: (title: String, icon: NGIconName?, sub: String?, action: () -> Void)?
    var slide: (label: String, accessibility: String, action: () -> Void)?
    var links: [NGSessionButton] = []
    var onSlide: ((CGFloat) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                kickerMark
                Text(kickerText)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            }
            Text(title)
                .ngFont(.title)
                .foregroundStyle(NGColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let text {
                Text(text)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let recovery {
                NGRecoveryLineView(line: recovery)
            }
            if let gold {
                NGGoldButton(title: gold.title, icon: gold.icon, sub: gold.sub, action: gold.action)
                    .padding(.top, 4)
            }
            if let slide {
                NGSlideToConfirm(label: slide.label, accessibilityLabel: slide.accessibility, onProgress: onSlide,
                                 onConfirm: slide.action)
                    .padding(.top, 4)
            }
            if !links.isEmpty {
                HStack(spacing: NGSpace.l) {
                    ForEach(links) { link in
                        NGTextButton(link.title, role: link.role, action: link.action)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    @ViewBuilder
    private var kickerMark: some View {
        switch kicker {
        case .pulse(let paused):
            NGDot(color: paused ? NGColor.inkMuted : NGColor.copperLight, size: 8)
        case .check:
            NGIcon(name: .check, size: 12, strokeWidth: 2.6)
                .foregroundStyle(NGColor.onGold)
                .frame(width: 18, height: 18)
                .background(Circle().fill(NGColor.jade))
        case .icon(let name, let tone):
            NGIcon(name: name, size: 15)
                .foregroundStyle(tone.light)
        case .plain:
            EmptyView()
        }
    }
}

// MARK: - Ziel

/// Ein Meilenstein auf dem Weg (Testwoche, Rennen).
struct NGJourneyMilestone {
    var week: Int
    var done: Bool
    var race: Bool
}

/// Der Weg von der Start- zur Zielzeit: gegangener Teil von Kupfer nach Gold, Meilensteine mit Haken, das Rennen als
/// Fahne, „W5“ als goldener Punkt (hier bist du). Zeichnet sich beim Öffnen.
struct NGGoalJourney: View {
    let week: Int
    let weeks: Int
    var milestones: [NGJourneyMilestone] = []
    var start: String?
    var target: String
    var height: CGFloat = 92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private var progress: Double {
        let total = Double(max(1, weeks))
        return min(1, max(0.02, Double(week) / total - 0.5 / total))
    }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let p0 = CGPoint(x: 12, y: height - 22)
                let p1 = CGPoint(x: width * 0.38, y: height - 18)
                let p2 = CGPoint(x: width * 0.6, y: 26)
                let p3 = CGPoint(x: width - 18, y: 22)
                let path = Path { path in
                    path.move(to: p0)
                    path.addCurve(to: p3, control1: p1, control2: p2)
                }
                let point: (Double) -> CGPoint = { u in Self.bezier(u, p0, p1, p2, p3) }
                let me = point(progress)
                ZStack(alignment: .topLeading) {
                    path
                        .stroke(NGColor.hairlineStrong, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
                    path
                        .trim(from: 0, to: ready ? progress : 0)
                        .stroke(LinearGradient(colors: [NGColor.copper, NGColor.goldLight], startPoint: .leading, endPoint: .trailing),
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .shadow(color: NGColor.copper.opacity(0.55), radius: 6)
                        .animation(reduceMotion ? nil : NGMotion.luxe(1.4), value: ready)
                    ForEach(Array(milestones.enumerated()), id: \.offset) { _, milestone in
                        let spot = point(min(1, Double(milestone.week) / Double(max(1, weeks))))
                        milestoneView(milestone, last: milestone.race || milestone.week >= weeks)
                            .position(spot)
                    }
                    ZStack {
                        Circle().fill(NGColor.gold.opacity(0.22)).frame(width: 28, height: 28)
                        Circle().fill(NGColor.goldLight).frame(width: 13, height: 13)
                            .overlay(Circle().stroke(NGColor.ground, lineWidth: 2))
                        Text("W\(week)")
                            .font(NGFont.fixed(11, weight: 700))
                            .foregroundStyle(NGColor.goldLight)
                            .fixedSize()
                            .offset(y: -22)
                    }
                    .position(me)
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.6).delay(1), value: ready)
                }
            }
            .frame(height: height)
            HStack {
                Text(start.map { "Start " + $0 } ?? "Start")
                Spacer()
                Text("Ziel " + target)
            }
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
        }
        .ngReady($ready, delay: 0.2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Weg zum Ziel: Woche \(week) von \(weeks), Ziel \(target)")
    }

    @ViewBuilder
    private func milestoneView(_ milestone: NGJourneyMilestone, last: Bool) -> some View {
        let size: CGFloat = last ? 18 : 12
        ZStack {
            Circle()
                .fill(milestone.done ? NGColor.copper : NGColor.surface)
            Circle()
                .stroke(last ? NGColor.goldLight : (milestone.done ? NGColor.copper : NGColor.inkMuted), lineWidth: last ? 2 : 1.6)
            if milestone.done {
                NGIcon(name: .check, size: 8, strokeWidth: 2.4)
                    .foregroundStyle(NGColor.ground)
            } else if last {
                NGIcon(name: .flag, size: 10, strokeWidth: 1.8)
                    .foregroundStyle(NGColor.goldLight)
            }
        }
        .frame(width: size, height: size)
    }

    private static func bezier(_ u: Double, _ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> CGPoint {
        let a = 1 - u
        let x = a * a * a * Double(p0.x) + 3 * a * a * u * Double(p1.x) + 3 * a * u * u * Double(p2.x) + u * u * u * Double(p3.x)
        let y = a * a * a * Double(p0.y) + 3 * a * a * u * Double(p1.y) + 3 * a * u * u * Double(p2.y) + u * u * u * Double(p3.y)
        return CGPoint(x: x, y: y)
    }
}

/// Phasenleiste eines Ziels (Kraft und Eigenes): ein Abschnitt je Phase, vergangene ganz, die laufende bis heute.
struct NGPhaseBar: View {
    let weeks: [GoalPlanWeek]
    let currentWeek: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private struct Segment: Identifiable {
        let id: Int
        let first: Int
        let count: Int
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        var lastPhase: GoalPhase?
        for week in weeks.sorted(by: { $0.n < $1.n }) {
            if let last = result.last, lastPhase == week.phase {
                result[result.count - 1] = Segment(id: last.id, first: last.first, count: last.count + 1)
            } else {
                result.append(Segment(id: result.count, first: week.n, count: 1))
            }
            lastPhase = week.phase
        }
        return result
    }

    private func share(_ segment: Segment) -> Double {
        guard let currentWeek else { return 0 }
        if currentWeek >= segment.first + segment.count { return 1 }
        if currentWeek < segment.first { return 0 }
        return (Double(currentWeek - segment.first) + 0.5) / Double(segment.count)
    }

    var body: some View {
        let list = segments
        let total = max(list.reduce(0) { $0 + $1.count }, 1)
        GeometryReader { proxy in
            let gap: CGFloat = 4
            let usable = max(proxy.size.width - gap * CGFloat(max(list.count - 1, 0)), 0)
            HStack(spacing: gap) {
                ForEach(list) { segment in
                    let width = usable * CGFloat(segment.count) / CGFloat(total)
                    let filled = share(segment)
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous).fill(NGColor.fillStrong)
                        Capsule(style: .continuous)
                            .fill(filled >= 1 ? NGColor.copper : NGColor.copperLight)
                            .frame(width: width * CGFloat(ready ? filled : 0))
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(Double(segment.id) * 0.08), value: ready)
                    }
                    .frame(width: width)
                }
            }
        }
        .frame(height: 6)
        .ngReady($ready, delay: 0.2)
        .accessibilityHidden(true)
    }
}

// MARK: - Moment und Zeilen

/// Ein Moment, der bleiben darf: goldene Medaille, Anlass, Titel und Wert; ein Lichtschein läuft einmal darüber.
struct NGMomentData {
    var kicker: String
    var title: String
    var value: String?
    var sub: String?
    var icon: NGIconName = .trophy
}

struct NGMomentCard: View {
    let moment: NGMomentData
    var onPress: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shine = false

    var body: some View {
        Group {
            if let onPress {
                Button(action: onPress) { card(chevron: true) }
                    .buttonStyle(.ngCard)
            } else {
                card(chevron: false)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func card(chevron: Bool) -> some View {
        HStack(spacing: 14) {
            NGIcon(name: moment.icon, size: 22, strokeWidth: 2)
                .foregroundStyle(NGColor.onGold)
                .frame(width: 48, height: 48)
                .background(
                    Circle().fill(RadialGradient(colors: [NGColor.goldLight, NGColor.gold, NGColor.gold.opacity(0.55)],
                                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 30))
                )
                .shadow(color: NGColor.gold.opacity(0.32), radius: 9, y: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(moment.kicker)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.goldLight)
                Text(moment.title)
                    .font(Font(NGFont.uiFont(size: 17, weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                if let value = moment.value {
                    Text(value)
                        .font(NGFont.fixed(17, weight: 400))
                        .foregroundStyle(NGColor.goldLight)
                }
                if let sub = moment.sub {
                    Text(sub)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                NGIcon(name: .chevron, size: 16)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [NGColor.gold.opacity(0.17), NGColor.gold.opacity(0.04)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(NGColor.gold.opacity(0.26), lineWidth: 1)
        )
        .overlay {
            GeometryReader { proxy in
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.35),
                    .init(color: Color(ngRed: 255, 240, 210, 0.2), location: 0.5),
                    .init(color: .clear, location: 0.65)
                ], startPoint: .leading, endPoint: .trailing)
                .frame(width: proxy.size.width)
                .offset(x: shine ? proxy.size.width * 1.2 : -proxy.size.width * 1.2)
            }
            .allowsHitTesting(false)
            .opacity(reduceMotion ? 0 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onAppear {
            guard !reduceMotion, !shine else { return }
            withAnimation(NGMotion.luxe(1.8).delay(0.5)) { shine = true }
        }
    }
}

/// Eine Workout-Zeile: Symbol, Titel mit Etikett, „Heute, 8:12 · 9,4 km · Ø 124 bpm“, Dauer, Pfeil.
struct NGWorkoutRow: View {
    let entry: WorkoutDisplayEntry
    var isPR = false

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, H:mm"
        return formatter
    }()

    private var whenText: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(entry.date) { return "Heute, " + PremiumFormat.time(entry.date) }
        if calendar.isDateInYesterday(entry.date) { return "Gestern, " + PremiumFormat.time(entry.date) }
        return Self.dayFormatter.string(from: entry.date)
    }

    private var meta: String {
        var parts = [whenText]
        if let distance = entry.distanceKm {
            parts.append(VelaFormat.decimal(distance, 1) + " km")
        } else if entry.exerciseCount > 0 {
            parts.append(entry.exerciseCount == 1 ? "1 Übung" : "\(entry.exerciseCount) Übungen")
        }
        if let hr = entry.avgHeartRate {
            parts.append("Ø \(Int(hr.rounded())) bpm")
        } else if let rpe = entry.rpe {
            parts.append("RPE \(rpe)")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            NGTypeIcon(type: entry.type)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(entry.title)
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    if entry.isImported { NGBadge(text: "Import") }
                    if isPR { NGBadge(text: "Bestwert", tone: .gold) }
                }
                Text(meta)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text("\(entry.durationMinutes) min")
                .font(NGFont.fixed(15, weight: 400))
                .foregroundStyle(NGColor.inkSoft)
                .lineLimit(1)
            NGIcon(name: .chevron, size: 16)
                .foregroundStyle(NGColor.inkMuted)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Zeile „Trainingsentwicklung ›“.
struct NGLinkRow: View {
    let title: String
    var detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                Spacer()
                if let detail {
                    Text(detail)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                NGIcon(name: .chevron, size: 16)
                    .foregroundStyle(NGColor.inkMuted)
            }
            .padding(.vertical, 14)
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngRow)
        .overlay(alignment: .top) { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
    }
}
