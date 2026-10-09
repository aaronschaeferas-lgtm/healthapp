import SwiftUI

/// Teil 20 · Plan übernehmen, ab dem Haken (`4b`, `4c`, `Ziel-Plan-Uebernehmen.dc.html`): Der Wochenstreifen
/// Mo–So fährt ein (Kraft-Tage stehen schon drin), die Einheiten dieser Woche fliegen im Bogen in ihren Tag
/// (je 140 ms versetzt, 800 ms; Start und Ziel werden zur Laufzeit gemessen), landen mit Pfirsich-Ring und
/// Schloss, die Zeile wechselt auf "eingeplant". Danach wächst die Wochen-Leiste, die Gold-Flagge ploppt und
/// "Plan steht." erscheint; nach 3,85 s (bzw. per Tipp) ist der Ablauf fertig. Bei reduzierter Bewegung kein
/// Flug – alles blendet nur ein.
struct GoalAdoptStage: View {
    let goal: TrainingGoal
    let plan: GoalPlan
    let strengthDays: [Int]
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stripShown = false
    @State private var flights: [UUID: Double] = [:]
    @State private var landed: Set<UUID> = []
    @State private var frames: [String: CGRect] = [:]
    @State private var barShown = false
    @State private var flagShown = false
    @State private var textShown = false

    private static let peach = AppPalette.accentCoral
    private static let space = "goal-adopt"

    /// Plan-Woche, die gerade läuft (vor dem Start: Woche 1).
    private var week: GoalPlanWeek? {
        let n = goal.planWeek(for: Date()) ?? 1
        return plan.weeks.first { $0.n == n } ?? plan.weeks.first
    }

    /// Es fliegen nur die Einheiten dieser Woche (höchstens 4).
    private var flying: [GoalPlanSession] { Array((week?.sessions ?? []).prefix(4)) }

    var body: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 24) {
                    strip
                    progressLine
                    weekCard
                    closing
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 32)
                flightLayer
            }
            .coordinateSpace(name: Self.space)
            .onPreferenceChange(AdoptFramesKey.self) { frames = $0 }
        }
        .scrollIndicators(.hidden)
        .task { await run() }
    }

    // MARK: Wochenstreifen

    private var strip: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PremiumLabel(text: "Dein Wochenplan · W\(week?.n ?? 1)")
                Spacer()
                Label(lockText, systemImage: "lock")
                    .font(AppPalette.font(12.5, .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { day in
                    dayCell(day)
                }
            }
        }
        .opacity(stripShown ? 1 : 0)
        .offset(y: stripShown || reduceMotion ? 0 : -16)
    }

    private var lockText: String {
        switch goal.kind {
        case .run: return "Läufe fest"
        case .strength: return "Topsätze fest"
        case .custom: return "Einheiten fest"
        }
    }

    private func dayCell(_ day: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let session = flying.first { $0.weekday == day && landed.contains($0.id) }
        let strength = goal.kind == .run && strengthDays.contains(day)
        return VStack(spacing: 6) {
            Text(GoalPlanSession.weekdayNames[day - 1])
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            ZStack {
                if let session {
                    tile(icon: session.icon, color: session.color, size: 30)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else if strength {
                    tile(icon: "dumbbell.fill", color: AppPalette.fillSuccess, size: 30)
                }
            }
            .frame(width: 30, height: 30)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: AdoptFramesKey.self, value: ["day-\(day)": proxy.frame(in: .named(Self.space))])
            })
            ZStack {
                if session != nil {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Self.peach)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .frame(height: 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.03), in: shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        .overlay {
            if session != nil && !reduceMotion { LandingFlash(shape: shape) }
        }
    }

    private func tile(icon: String, color: Color, size: CGFloat) -> some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(color.opacity(0.3), lineWidth: 1))
    }

    // MARK: Wochen-Leiste

    private var progressLine: some View {
        let weeks = plan.weeks
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(countText)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Text("bis \(GoalFormat.dateShort(goal.date))")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                        Capsule()
                            .fill(week.phase.color)
                            .frame(height: 8)
                            .scaleEffect(x: barShown || reduceMotion ? 1 : 0.001, y: 1, anchor: .leading)
                            .animation(reduceMotion ? nil : .premium(0.45).delay(Double(index) * 0.07), value: barShown)
                    }
                }
                ZStack {
                    if flagShown && !reduceMotion { LandingRing(color: AppPalette.gold) }
                    Image(systemName: "flag")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 30, height: 30)
                        .background(
                            RadialGradient(colors: [Color(hex: "#FFE7A8"), AppPalette.gold, Color(hex: "#A87F22")],
                                           center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 30),
                            in: Circle()
                        )
                        .shadow(color: AppPalette.gold.opacity(0.55), radius: 12)
                        .scaleEffect(flagShown ? 1 : 0.2)
                        .opacity(flagShown ? 1 : 0)
                }
                .frame(width: 30, height: 30)
            }
        }
        .opacity(barShown ? 1 : 0)
    }

    private var countText: String {
        let weeks = plan.weeks.count
        let count = plan.weeks.reduce(0) { $0 + $1.sessions.count }
        let noun: String
        switch goal.kind {
        case .run: noun = count == 1 ? "Lauf" : "Läufe"
        case .strength: noun = count == 1 ? "Topsatz" : "Topsätze"
        case .custom: noun = count == 1 ? "Einheit" : "Einheiten"
        }
        return "\(weeks) Woche\(weeks == 1 ? "" : "n") · \(count) \(noun) eingeplant"
    }

    // MARK: Diese Woche

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Diese Woche · \(week?.phase.title ?? "")")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer(minLength: 8)
                if goal.kind == .run, let week {
                    Text("\(GoalFormat.number(week.volume)) km")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            ForEach(week?.sessions ?? []) { session in
                row(session)
            }
        }
        .playfulCard(padding: 18)
    }

    private func row(_ session: GoalPlanSession) -> some View {
        let departed = flights[session.id] != nil || landed.contains(session.id)
        let isLanded = landed.contains(session.id)
        return HStack(spacing: 12) {
            tile(icon: session.icon, color: session.color, size: 36)
                .opacity(departed ? 0.32 : 1)
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: AdoptFramesKey.self, value: ["icon-\(session.id.uuidString)": proxy.frame(in: .named(Self.space))])
                })
            VStack(alignment: .leading, spacing: 2) {
                Text("\(session.dayName) · \(session.title)")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if !session.detail.isEmpty {
                    Text(session.detail)
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if isLanded {
                Label("eingeplant", systemImage: "checkmark")
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(Self.peach)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Self.peach.opacity(0.12), in: Capsule())
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            } else if session.key {
                Text("Schlüssel")
                    .font(AppPalette.font(11, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(AppPalette.fillSuccess.opacity(0.1), in: Capsule())
            }
        }
        .frame(minHeight: 56)
    }

    // MARK: Abschluss

    private var closing: some View {
        VStack(spacing: 8) {
            Text("Plan steht.")
                .font(AppPalette.font(30, .bold))
                .tracking(-0.75)
                .foregroundStyle(AppPalette.textPrimary)
            Text(summary)
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .opacity(textShown ? 1 : 0)
        .offset(y: textShown || reduceMotion ? 0 : 12)
    }

    /// "Erster Lauf Dienstag · Kraft bleibt Mo, Mi, Fr. Dein Ziel findest du jetzt im Tab Training."
    private var summary: String {
        let noun: String
        switch goal.kind {
        case .run: noun = "Erster Lauf"
        case .strength: noun = "Erster Topsatz"
        case .custom: noun = "Erste Einheit"
        }
        let today = Calendar.current.startOfDay(for: Date())
        var first: Date?
        for week in plan.weeks {
            for session in week.sessions {
                let day = goal.day(of: session, week: week.n)
                if day >= today, first.map({ day < $0 }) ?? true { first = day }
            }
            if first != nil { break }
        }
        var parts: [String] = []
        if let first {
            let when: String
            if Calendar.current.isDateInToday(first) {
                when = "heute"
            } else if WeekPlan.weekStart(of: first) == WeekPlan.weekStart(of: Date()) {
                when = GoalFormat.weekdayLong[GoalMath.mondayIndex(first) - 1]
            } else {
                when = "am \(GoalFormat.dayShort(first))"
            }
            parts.append("\(noun) \(when)")
        }
        if goal.kind == .run, !strengthDays.isEmpty {
            parts.append("Kraft bleibt " + strengthDays.map { GoalPlanSession.weekdayNames[$0 - 1] }.joined(separator: ", "))
        }
        let lead = parts.isEmpty ? "" : parts.joined(separator: " · ") + ". "
        return lead + "Dein Ziel findest du jetzt im Tab Training."
    }

    // MARK: Flug

    @ViewBuilder
    private var flightLayer: some View {
        ForEach(flying) { session in
            if let progress = flights[session.id], !landed.contains(session.id),
               let from = frames["icon-\(session.id.uuidString)"], let to = frames["day-\(session.weekday)"] {
                FlyingTile(progress: progress, from: from, to: to, icon: session.icon, color: session.color)
                    .allowsHitTesting(false)
            }
        }
    }

    private func run() async {
        let begin = Date()
        func wait(until seconds: Double) async {
            let delay = seconds - Date().timeIntervalSince(begin)
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
        }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.3)) {
                stripShown = true
                landed = Set(flying.map(\.id))
                barShown = true
                flagShown = true
                textShown = true
            }
            await wait(until: 2.6)
            if !Task.isCancelled { onFinished() }
            return
        }

        withAnimation(.premium(0.6)) { stripShown = true }
        await wait(until: 0.2)
        // Flüge: erst an den Start setzen, dann im Bogen in ihren Tag.
        for session in flying { flights[session.id] = 0 }
        await wait(until: 0.24)
        for (index, session) in flying.enumerated() {
            withAnimation(.timingCurve(0.5, 0, 0.2, 1, duration: 0.8).delay(Double(index) * 0.14)) {
                flights[session.id] = 1
            }
        }
        for (index, session) in flying.enumerated() {
            await wait(until: 0.24 + Double(index) * 0.14 + 0.8)
            if Task.isCancelled { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { _ = landed.insert(session.id) }
            Feedback.play(.tick)
        }
        await wait(until: 1.05)
        withAnimation(.premium(0.4)) { barShown = true }
        await wait(until: 1.85)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.55)) { flagShown = true }
        Feedback.play(.press)
        await wait(until: 2.25)
        withAnimation(.premium(0.6)) { textShown = true }
        await wait(until: 3.85)
        if !Task.isCancelled { onFinished() }
    }
}

// MARK: - Bausteine

private struct AdoptFramesKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Icon im Bogen vom Start zum Ziel: hebt 46 pt über die gerade Linie an, dreht −6°, landet auf 78 %.
private struct FlyingTile: View, Animatable {
    var progress: Double
    let from: CGRect
    let to: CGRect
    let icon: String
    let color: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let p = CGFloat(progress)
        let start = CGPoint(x: from.midX, y: from.midY)
        let end = CGPoint(x: to.midX, y: to.midY)
        let control = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2 - 92)
        let u = 1 - p
        let x = u * u * start.x + 2 * u * p * control.x + p * p * end.x
        let y = u * u * start.y + 2 * u * p * control.y + p * p * end.y
        Image(systemName: icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: from.width, height: from.height)
            .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
            .scaleEffect(1 - 0.22 * p)
            .rotationEffect(.degrees(-6 * Double(sin(.pi * p))))
            .position(x: x, y: y)
    }
}

/// Pfirsich-Ring, der beim Landen in der Tag-Zelle aufblitzt (0,7 s).
private struct LandingFlash<S: InsettableShape>: View {
    let shape: S
    @State private var faded = false

    var body: some View {
        shape
            .strokeBorder(AppPalette.accentCoral.opacity(faded ? 0 : 0.9), lineWidth: faded ? 1 : 2)
            .shadow(color: AppPalette.accentCoral.opacity(faded ? 0 : 0.6), radius: faded ? 14 : 4)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.7)) { faded = true }
            }
    }
}

/// Ring, der von einem Punkt nach außen läuft (Gold-Flagge, 1,4 s).
struct LandingRing: View {
    let color: Color
    @State private var expanded = false

    var body: some View {
        Circle()
            .stroke(color, lineWidth: 2)
            .frame(width: 30, height: 30)
            .scaleEffect(expanded ? 2.6 : 0.6)
            .opacity(expanded ? 0 : 0.8)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.4)) { expanded = true }
            }
    }
}

/// 14 Punkte in Phasenfarben fliegen radial weg (70–110 pt, 0,9 s).
struct GoalConfetti: View {
    let colors: [Color]
    @State private var progress: Double = 0

    var body: some View {
        ConfettiDots(progress: progress, colors: colors)
            .onAppear {
                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.9)) { progress = 1 }
            }
    }
}

private struct ConfettiDots: View, Animatable {
    var progress: Double
    let colors: [Color]

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { index in
                let angle = Double(index) / 14 * 2 * .pi + (index.isMultiple(of: 2) ? 0.12 : -0.08)
                let distance = 70 + Double(index % 3) * 20
                Circle()
                    .fill(colors.isEmpty ? AppPalette.accentCoral : colors[index % colors.count])
                    .frame(width: index % 3 == 0 ? 7 : 5, height: index % 3 == 0 ? 7 : 5)
                    .offset(x: CGFloat(cos(angle) * distance * progress), y: CGFloat(sin(angle) * distance * progress))
                    .opacity(progress < 0.6 ? 1 : max(0, (1 - progress) / 0.4))
                    .scaleEffect(1 - 0.4 * progress)
            }
        }
        .frame(width: 1, height: 1)
    }
}
