import SwiftUI

/// Teil 22 · Leiste "Als Nächstes" auf Heute: direkt unter der Begrüßung, 56 pt hoch, Radius 28, scrollt nicht
/// mit. Sie folgt dem Tag – höchste Priorität zuerst: Pause → Los-Check (ab 30 Min. vor dem Losgehen) → Tag
/// planen (Morgen-Phase, Tag noch nicht geplant) → Tag abschließen bzw. Nach Abschluss (Abend-Phase) → Als
/// Nächstes (nächster Termin) → Nichts mehr heute. Antippen öffnet meist den Planer als Sheet.
struct NextUpState: Equatable {
    enum Kind: Equatable { case pause, losCheck, planDay, closeDay, next, afterClose, nothing }
    /// Was das Antippen öffnet.
    enum Action: Equatable { case sheet, planDay, closeDay, pause }

    var kind: Kind
    var action: Action
    var icon: String
    /// Kleine Großbuchstaben-Zeile über dem Titel ("Als Nächstes · in 25 Min.").
    var label: String?
    var title: String
    var subtitle: String?
    /// Los-Check: Abfahrtszeit rechts, groß in Rot.
    var trailingTime: String?
    /// Ring rechts (Top-3-Fortschritt).
    var ringDone: Int?
    var ringTotal = 3

    /// Wechselt der Inhalt, blendet die Leiste über.
    var key: String { "\(kind)|\(label ?? "")|\(title)|\(subtitle ?? "")|\(trailingTime ?? "")|\(ringDone ?? -1)" }

    /// Minuten vor dem Losgehen, ab denen der Los-Check alles andere verdrängt.
    static let losLead: TimeInterval = 30 * 60

    static func make(
        now: Date,
        phase: PlannerPhaseInfo,
        pause: ActivePause?,
        dayState: PlannerDayState,
        todayState: PlannerDayState,
        context: PlannerDayContext,
        tomorrow: PlannerDayContext,
        sleepPlan: SleepPlan,
        planned: Bool
    ) -> NextUpState {
        // Teil 19: Pause (nicht der Wochenend-Modus) – die Leiste zeigt nur die Pause.
        if let pause, pause.type != .weekend {
            return pauseState(pause, now: now)
        }
        if !PauseCenter.suppresses(.departure, at: now), let los = losCheck(now: now, state: todayState, context: context) {
            return los
        }
        let tasks = dayState.top3
        let done = tasks.filter(\.done).count
        switch phase.phase {
        case .morning where !planned:
            var parts: [String] = []
            let events = context.timedEvents.filter { $0.end > now }
            if !events.isEmpty { parts.append("\(events.count) Termin\(events.count == 1 ? "" : "e")") }
            if let training = context.training, training.end > now {
                parts.append("\(PlannerDayContext.shortTitle(training.title)) \(PremiumFormat.time(training.start))")
            }
            let open = todayState.top3.filter { !$0.done }.count
            if open > 0 { parts.append("\(open) offene Aufgabe\(open == 1 ? "" : "n")") }
            return NextUpState(
                kind: .planDay, action: .planDay, icon: "sun.max",
                title: "Tag planen · 1 Min.",
                subtitle: parts.isEmpty ? "Termine, Top 3, Tagesvorschlag" : parts.joined(separator: " · ")
            )
        case .evening, .night:
            let bed = "Bett um \(PremiumFormat.time(sleepPlan.bedtime))"
            if dayState.closed {
                return NextUpState(
                    kind: .afterClose, action: .sheet, icon: "moon",
                    label: "Tag abgeschlossen",
                    title: routineLine(dayState: dayState, context: context, bed: bed)
                )
            }
            return NextUpState(
                kind: .closeDay, action: .closeDay, icon: "moon",
                title: "Tag abschließen · 2 Min.",
                subtitle: tasks.isEmpty ? bed : "Top 3: \(done) von \(tasks.count) · \(bed)"
            )
        default:
            break
        }
        if let next = context.timedEvents.filter({ $0.end > now }).min(by: { $0.start < $1.start }) {
            let label = next.start <= now
                ? "Jetzt · bis \(PremiumFormat.time(next.end))"
                : "Als Nächstes · in \(PremiumFormat.longDuration(next.start.timeIntervalSince(now)))"
            return NextUpState(
                kind: .next, action: .sheet, icon: next.kind == .training ? "dumbbell" : "calendar",
                label: label,
                title: "\(PremiumFormat.time(next.start)) \(next.title)",
                ringDone: tasks.isEmpty ? nil : done,
                ringTotal: max(3, tasks.count)
            )
        }
        var parts: [String] = []
        if !tasks.isEmpty { parts.append("Top 3: \(done) von \(tasks.count)") }
        if let first = tomorrow.timedEvents.min(by: { $0.start < $1.start }) {
            parts.append("morgen \(PremiumFormat.time(first.start)) \(PlannerDayContext.shortTitle(first.title))")
        }
        if parts.isEmpty { parts.append("Bett um \(PremiumFormat.time(sleepPlan.bedtime))") }
        return NextUpState(
            kind: .nothing, action: .sheet, icon: "checkmark",
            label: "Nichts mehr heute",
            title: parts.joined(separator: " · ")
        )
    }

    /// Nächstes Losgehen: Termine mit Ort (Wegzeit aus den Routinen) und – solange "Los" noch nicht gedrückt
    /// ist – die Abfahrt des Los-Checks. Aktiv ab 30 Min. vorher bis 2 Min. danach.
    private static func losCheck(now: Date, state: PlannerDayState, context: PlannerDayContext) -> NextUpState? {
        let commute = Double(context.routines.commuteMinutes) * 60
        var candidates: [(leave: Date, event: PlannerEvent?)] = context.timedEvents
            .filter { $0.kind == .meeting && $0.start > now }
            .map { event -> (leave: Date, event: PlannerEvent?) in (event.start.addingTimeInterval(-commute), event) }
        if state.departedAt == nil, !context.allEntries.isEmpty {
            let departure = context.departure
            if !candidates.contains(where: { abs($0.leave.timeIntervalSince(departure)) < 60 }) {
                candidates.append((departure, nil))
            }
        }
        guard let next = candidates
            .filter({ now >= $0.leave.addingTimeInterval(-losLead) && now < $0.leave.addingTimeInterval(120) })
            .min(by: { $0.leave < $1.leave }) else { return nil }
        let remaining = next.leave.timeIntervalSince(now)
        var parts: [String] = []
        if let event = next.event {
            parts.append("\(PlannerDayContext.shortTitle(event.title)) \(PremiumFormat.time(event.start))")
        } else {
            let open = context.allEntries.filter { state.checks[$0.id.uuidString] != true }.count
            parts.append(open == 0 ? "Alles dabei" : "Los-Check · \(open) offen")
        }
        if let weather = context.weather {
            parts.append(weatherText(weather))
        }
        return NextUpState(
            kind: .losCheck, action: .sheet, icon: context.routines.commuteMode?.icon ?? "figure.walk",
            title: remaining >= 60 ? "Los in \(PremiumFormat.longDuration(remaining))" : "Los jetzt",
            subtitle: parts.joined(separator: " · "),
            trailingTime: PremiumFormat.time(next.leave)
        )
    }

    /// "14° trocken" bzw. "14° · Regen ab 16 Uhr".
    static func weatherText(_ weather: DayWeather) -> String {
        if let rain = weather.rainFrom {
            return "\(weather.temperature)° · Regen ab \(Calendar.current.component(.hour, from: rain)) Uhr"
        }
        return "\(weather.temperature)° trocken"
    }

    private static func routineLine(dayState: PlannerDayState, context: PlannerDayContext, bed: String) -> String {
        let steps = context.routines.evening
        guard !steps.isEmpty else { return bed }
        let done = steps.filter { dayState.checks["e:" + $0.id.uuidString] == true }.count
        return "\(bed) · Abendroutine \(done)/\(steps.count)"
    }

    private static func pauseState(_ pause: ActivePause, now: Date) -> NextUpState {
        let title: String
        if let end = pause.end {
            title = "\(pause.title) · bis \(PremiumFormat.weekdayShort(end.addingTimeInterval(-1)))."
        } else {
            title = pause.type == .sick ? "\(pause.title) · bis du fit bist" : pause.title
        }
        return NextUpState(
            kind: .pause, action: .pause, icon: pause.type.icon,
            title: title,
            subtitle: PauseText.bandTitle(pause, now: now)
        )
    }
}

struct NextUpStrip: View {
    let state: NextUpState
    /// Farbe der Pause (nur im Pausen-Zustand).
    var pauseColor: Color = AppPalette.accentBlue
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let peach = AppPalette.accentCoral
    private static let sky = AppPalette.accentBlue
    private static let red = AppPalette.accentRed

    var body: some View {
        Button {
            Feedback.play(.press)
            action()
        } label: {
            ZStack {
                content
                    .id(state.key)
                    .transition(.opacity)
            }
            .frame(height: 56)
            .frame(maxWidth: .infinity)
            .contentShape(Capsule())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state.key)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([state.label, state.title, state.subtitle, state.trailingTime.map { "Los um \($0)" }]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
    }

    private var accent: Color {
        switch state.kind {
        case .losCheck: return Self.red
        case .planDay: return Self.peach
        case .closeDay, .next: return Self.sky
        case .afterClose: return AppPalette.lilac
        case .nothing: return AppPalette.fillSuccess
        case .pause: return pauseColor
        }
    }

    private var content: some View {
        HStack(spacing: 12) {
            iconCircle
            VStack(alignment: .leading, spacing: 1) {
                if let label = state.label {
                    Text(label.uppercased())
                        .font(AppPalette.font(11, .bold))
                        .tracking(0.9)
                        .foregroundStyle(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Text(state.title)
                    .font(AppPalette.font(state.label == nil ? 15 : 14.5, state.label == nil ? .heavy : .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let subtitle = state.subtitle {
                    Text(subtitle)
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            trailing
        }
        .padding(.leading, 8)
        .padding(.trailing, state.kind == .losCheck ? 14 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(background)
        .overlay(Capsule().strokeBorder(border, lineWidth: 1))
        .modifier(StripShimmer(active: state.kind == .planDay || state.kind == .closeDay))
        .shadow(color: state.kind == .planDay ? Self.peach.opacity(0.35) : .clear, radius: 17, y: 14)
    }

    private var iconCircle: some View {
        Image(systemName: state.icon)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: 40, height: 40)
            .background(accent.opacity(iconFill), in: Circle())
            .overlay {
                if state.kind == .losCheck { LosPulse(color: Self.red) }
            }
    }

    private var iconFill: Double {
        switch state.kind {
        case .planDay: return 0.22
        case .losCheck, .closeDay: return 0.18
        default: return 0.14
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if let time = state.trailingTime {
            Text(time)
                .font(AppPalette.font(20, .light))
                .tracking(-0.4)
                .monospacedDigit()
                .foregroundStyle(Self.red)
        } else {
            HStack(spacing: 10) {
                if let done = state.ringDone {
                    TopRing(done: done, total: state.ringTotal)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(state.kind == .planDay || state.kind == .closeDay ? AppPalette.textPrimary : AppPalette.textMuted)
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        switch state.kind {
        case .planDay:
            Capsule().fill(LinearGradient(colors: [Self.peach.opacity(0.24), AppPalette.age.opacity(0.10)], startPoint: .leading, endPoint: .trailing))
        case .losCheck:
            Capsule().fill(LinearGradient(colors: [Self.red.opacity(0.20), Color.white.opacity(0.04)], startPoint: .leading, endPoint: .trailing))
        case .closeDay:
            Capsule().fill(LinearGradient(colors: [Self.sky.opacity(0.20), AppPalette.lilac.opacity(0.14)], startPoint: .leading, endPoint: .trailing))
        case .pause:
            Capsule().fill(LinearGradient(colors: [pauseColor.opacity(0.16), Color.white.opacity(0.04)], startPoint: .leading, endPoint: .trailing))
        default:
            // Fast deckend statt Milchglas – die Leiste steht über scrollendem Inhalt.
            Capsule().fill(Color(red: 22 / 255, green: 22 / 255, blue: 29 / 255).opacity(0.94))
        }
    }

    private var border: Color {
        switch state.kind {
        case .planDay: return Self.peach.opacity(0.35)
        case .losCheck: return Self.red.opacity(0.32)
        case .closeDay: return Self.sky.opacity(0.32)
        case .pause: return pauseColor.opacity(0.28)
        default: return Color.white.opacity(0.09)
        }
    }
}

/// Kleiner Fortschrittsring (30 pt) mit "1/3".
private struct TopRing: View {
    let done: Int
    let total: Int

    var body: some View {
        let fraction = total > 0 ? min(1, Double(done) / Double(total)) : 0
        ZStack {
            Circle().stroke(Color.white.opacity(0.12), lineWidth: 3)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(AppPalette.accentCoral, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(done)/\(total)")
                .font(AppPalette.font(10, .heavy))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
        }
        .frame(width: 30, height: 30)
    }
}

/// Los-Check: Ring um das Icon pulsiert (1,8 s), nur bei sichtbarer Startseite und ohne "Bewegung reduzieren".
private struct LosPulse: View {
    let color: Color
    @State private var expanded = false
    @Environment(\.decorativeMotion) private var decorativeMotion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .strokeBorder(color.opacity(0.45), lineWidth: 2)
            .scaleEffect(expanded ? 1.3 : 1)
            .opacity(expanded ? 0 : 1)
            .allowsHitTesting(false)
            .opacity(decorativeMotion && !reduceMotion ? 1 : 0)
            .onAppear {
                guard decorativeMotion, !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { expanded = true }
            }
    }
}

/// Glanz, der alle 3,2 s über "Tag planen" bzw. "Tag abschließen" streicht (Start nach 1 s).
private struct StripShimmer: ViewModifier {
    let active: Bool
    @State private var position: CGFloat = -1
    @Environment(\.decorativeMotion) private var decorativeMotion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if active && decorativeMotion && !reduceMotion {
                GeometryReader { proxy in
                    LinearGradient(colors: [.clear, Color.white.opacity(0.14), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: proxy.size.width * 0.45)
                        .offset(x: position * proxy.size.width)
                }
                .clipShape(Capsule())
                .allowsHitTesting(false)
                .task {
                    try? await Task.sleep(for: .seconds(1))
                    while !Task.isCancelled {
                        position = -0.5
                        try? await Task.sleep(for: .milliseconds(40))
                        withAnimation(.easeInOut(duration: 1.9)) { position = 1.05 }
                        try? await Task.sleep(for: .seconds(3.2))
                    }
                }
            }
        }
    }
}
