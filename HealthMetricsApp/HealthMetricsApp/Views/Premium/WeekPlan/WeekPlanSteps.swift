import SwiftUI

// MARK: - 2 · Wochenplan

/// Je Tag eine Zeitleiste 06–23 Uhr: Termine wachsen grau von links (Tag für Tag 120 ms versetzt), dann
/// fallen die Trainingsblöcke von oben in ihre Lücke (Federkurve + Leuchtimpuls, 220 ms je Tag). Nach
/// einem Wunsch fallen nur die geänderten Blöcke neu ein.
struct WeekPlanPlanStep: View {
    @ObservedObject var model: WeekPlanFlowModel
    @State private var start = Date()

    static let dayStart = 6 * 60
    static let dayLength = 17 * 60

    var body: some View {
        WeekPlanClock(start: start, runsFor: 4.5) { t in
            WeekPlanStepScaffold {
                if let plan = model.plan {
                    content(plan, t: t)
                }
            } footer: {
                WeekPlanPrimaryButton(title: "Warum so?") { model.go(to: .why) }
                    .tourIn(t, model.changedIDs == nil ? 1.9 : 0.2)
            }
        }
    }

    private func content(_ plan: WeekPlan, t: Double) -> some View {
        let animateAll = model.changedIDs == nil
        let base = animateAll ? 0.0 : -10.0
        return VStack(alignment: .leading, spacing: 0) {
            Text(plan.headline)
                .font(AppPalette.headline(24, .bold))
                .pulseHeadline(24)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .tourIn(t, base + 0.1)
            Text(summary(plan))
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .monospacedDigit()
                .padding(.top, 6)
                .tourIn(t, base + 0.2)
            if plan.offline {
                HStack(spacing: 6) {
                    Image(systemName: "wifi.slash").font(.system(size: 11, weight: .semibold))
                    Text("Offline geplant – AyriAI verfeinert, sobald verbunden")
                        .font(AppPalette.font(12))
                }
                .foregroundStyle(AppPalette.accentCoral)
                .padding(.top, 6)
                .tourIn(t, base + 0.25)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 14) {
                    legend(color: Color.white.opacity(0.2), text: "Termine")
                    legend(color: AppPalette.fillSuccess, text: "Training")
                }
                HStack(spacing: 12) {
                    Color.clear.frame(width: 34, height: 1)
                    HStack {
                        Text("06")
                        Spacer()
                        Text("12")
                        Spacer()
                        Text("18")
                        Spacer()
                        Text("23 Uhr")
                    }
                    .font(AppPalette.font(10))
                    .foregroundStyle(AppPalette.textMuted)
                    .monospacedDigit()
                }
            }
            .padding(.top, 16)
            .tourIn(t, base + 0.3)

            VStack(spacing: 0) {
                ForEach(Array(plan.days.enumerated()), id: \.offset) { index, day in
                    dayRow(plan: plan, day: day, index: index, t: t, animateAll: animateAll)
                }
            }
            .padding(.top, 4)
        }
    }

    private func summary(_ plan: WeekPlan) -> String {
        let count = plan.activeSessions.count
        let goal = model.input.sessionsPerWeek
        let goalText = count >= goal ? "Ziel \(goal)× erreicht" : "\(count) von \(goal) Einheiten"
        return "\(PremiumFormat.duration(Double(plan.totalMinutes) * 60)) h Training · \(goalText)"
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 6)
            Text(text)
        }
        .font(AppPalette.font(11.5))
        .foregroundStyle(AppPalette.textSecondary)
    }

    /// Verzögerung des fallenden Blocks; `nil` = schon da (unverändert nach einem Wunsch).
    private func slotDelay(_ session: WeekPlan.Session, index: Int, plan: WeekPlan, animateAll: Bool) -> Double? {
        if animateAll { return 1.5 + Double(index) * 0.22 }
        guard let changed = model.changedIDs, changed.contains(session.id) else { return nil }
        let order = plan.activeSessions.filter { changed.contains($0.id) }.firstIndex { $0.id == session.id } ?? 0
        return 0.3 + Double(order) * 0.22
    }

    private func dayRow(plan: WeekPlan, day: Date, index: Int, t: Double, animateAll: Bool) -> some View {
        let session = plan.sessions(on: day).first
        let busy = model.input.busyDay(day)
        let rowDelay = animateAll ? 0.35 + Double(index) * 0.12 : -10
        let slot = session.flatMap { slotDelay($0, index: index, plan: plan, animateAll: animateAll) }
        let textDelay = session == nil ? rowDelay + 0.2 : (slot.map { $0 + 0.25 } ?? -10)

        return VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(WeekPlan.weekdayShort(day))
                        .font(AppPalette.font(14, .heavy))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(Calendar.current.component(.day, from: day)).")
                        .font(AppPalette.font(11))
                        .foregroundStyle(AppPalette.textMuted)
                        .monospacedDigit()
                }
                .frame(width: 34, alignment: .leading)
                .tourIn(t, rowDelay)

                VStack(alignment: .leading, spacing: 8) {
                    WeekPlanTimeline(busy: busy, session: session, t: t, busyDelay: rowDelay, slotDelay: slot)
                    detail(session: session, day: day, plan: plan)
                        .tourIn(t, textDelay)
                }
            }
            .padding(.vertical, 6)
            .frame(minHeight: 66)
            Rectangle().fill(Color.white.opacity(0.05)).frame(height: 1)
        }
    }

    @ViewBuilder
    private func detail(session: WeekPlan.Session?, day: Date, plan: WeekPlan) -> some View {
        if let session {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: session.icon).font(.system(size: 12, weight: .bold))
                    Text(session.template)
                    Text("\(session.startText) · \(session.durationMin) Min")
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .monospacedDigit()
                }
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(session.type.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                if !session.reason.isEmpty {
                    Text(session.reason)
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("Erholung")
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                Text(restText(plan: plan, day: day))
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func restText(plan: WeekPlan, day: Date) -> String {
        var text = plan.restDay(on: day)?.reason ?? "Erholung"
        if let walk = plan.extras(on: day).first, !text.localizedCaseInsensitiveContains("spazier") {
            text += ", \(walk.durationMin) Min. Spaziergang"
        }
        return text
    }
}

/// Zeitleiste eines Tages (8 pt hoch): graue Termine, darüber der Trainingsblock in Typ-Farbe.
private struct WeekPlanTimeline: View {
    let busy: BusyDay?
    let session: WeekPlan.Session?
    let t: Double
    let busyDelay: Double
    let slotDelay: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.04))
                ForEach(Array((busy?.slots ?? []).enumerated()), id: \.offset) { _, slot in
                    let x = position(slot.start) * width
                    let w = max(3, (position(slot.end) - position(slot.start)) * width)
                    let p = TourMotion.ease(t, delay: busyDelay, duration: 0.6)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.16))
                        .frame(width: w)
                        .scaleEffect(x: max(0.001, p), y: 1, anchor: .leading)
                        .opacity(p)
                        .offset(x: x)
                }
                if let session {
                    slotView(session, width: width)
                }
            }
        }
        .frame(height: 8)
    }

    private func position(_ minutes: Int) -> CGFloat {
        CGFloat(min(max(Double(minutes - WeekPlanPlanStep.dayStart) / Double(WeekPlanPlanStep.dayLength), 0), 1))
    }

    /// slotIn (0,9 s Feder): von −26 pt, Skala .4, Unschärfe 4 → an seinen Platz; Leuchtimpuls 1,2 s.
    private func slotView(_ session: WeekPlan.Session, width: CGFloat) -> some View {
        let x = position(session.startMinutes) * width
        let w = max(7, (position(session.endMinutes) - position(session.startMinutes)) * width)
        let raw = slotDelay.map { TourMotion.progress(t, delay: $0, duration: 0.9) } ?? 1
        let e = TourMotion.spring.solve(raw)
        let opacity = slotDelay == nil ? 1 : min(1, raw / 0.6)
        let blur = slotDelay == nil ? 0 : 4 * max(0, 1 - raw / 0.6)
        let glowRaw = slotDelay.map { TourMotion.progress(t, delay: $0, duration: 1.2) } ?? 1
        let glow = glowRaw < 0.3 ? glowRaw / 0.3 : max(0, 1 - (glowRaw - 0.3) / 0.7)
        return RoundedRectangle(cornerRadius: 4)
            .fill(session.type.color)
            .frame(width: w, height: 14)
            .scaleEffect(0.4 + 0.6 * e)
            .offset(x: x, y: -26 * (1 - e))
            .blur(radius: blur)
            .opacity(raw <= 0 ? 0 : opacity)
    }
}

// MARK: - 3 · Warum so?

struct WeekPlanWhyStep: View {
    @ObservedObject var model: WeekPlanFlowModel
    @State private var start = Date()

    var body: some View {
        WeekPlanClock(start: start, runsFor: 4) { t in
            WeekPlanStepScaffold {
                if let plan = model.plan {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("So ist deine Woche aufgebaut.")
                            .font(AppPalette.headline(24, .bold))
                            .pulseHeadline(24)
                            .foregroundStyle(AppPalette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .tourIn(t, 0.1)
                            .padding(.bottom, 6)
                        loadCard(plan, t: t).tourIn(t, 0.25)
                        balanceCard(plan, t: t).tourIn(t, 0.45)
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(Array(plan.rules.enumerated()), id: \.offset) { index, rule in
                                ruleRow(rule).tourIn(t, 1.6 + Double(index) * 0.1)
                            }
                        }
                        .padding(.top, 8)
                    }
                }
            } footer: {
                WeekPlanPrimaryButton(title: "Anpassen & übernehmen") { model.go(to: .adjust) }
                    .tourIn(t, 1.9)
            }
        }
    }

    // Belastung: 110 pt hoch ≙ 14 Punkte; gestrichelter Zielbereich 8–12 für harte Tage.
    private static let chartHeight: CGFloat = 110
    private static let scale: CGFloat = 110 / 14

    private func loadCard(_ plan: WeekPlan, t: Double) -> some View {
        let loads = plan.plannedLoad.count == 7 ? plan.plannedLoad : Array(repeating: 0, count: 7)
        let total = loads.reduce(0, +)
        var sumText = "Σ \(PremiumFormat.fix(total))"
        if let last = model.input.lastWeekLoad { sumText += " · letzte Woche \(PremiumFormat.fix(last))" }
        let allDay = plan.days.compactMap { day -> String? in
            guard let title = model.input.busyDay(day)?.allDayTitles.first else { return nil }
            return "\(title) am \(WeekPlan.weekdayShort(day))"
        }.first

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Geplante Belastung")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer(minLength: 8)
                Text(sumText)
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(AppPalette.accentCoral.opacity(0.08))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(AppPalette.accentCoral.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .frame(height: 4 * Self.scale)
                    .offset(y: Self.chartHeight - 12 * Self.scale)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(0..<7, id: \.self) { index in
                        bar(plan: plan, index: index, value: loads[index], t: t)
                    }
                }
            }
            Text("Gestrichelt: Zielbereich für harte Tage · grau: Alltag" + (allDay.map { " (\($0))" } ?? ""))
                .font(AppPalette.font(12))
                .foregroundStyle(AppPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .playfulCard(padding: 0)
    }

    private func bar(plan: WeekPlan, index: Int, value: Double, t: Double) -> some View {
        let day = plan.days.indices.contains(index) ? plan.days[index] : plan.weekStart
        let session = plan.sessions(on: day).first
        let p = TourMotion.ease(t, delay: 0.5 + Double(index) * 0.08, duration: 1)
        let height = max(8, min(Self.chartHeight, CGFloat(value) * Self.scale))
        return VStack(spacing: 6) {
            VStack {
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(session?.type.color ?? AppPalette.textMuted)
                    .opacity(session == nil ? 0.35 : 1)
                    .frame(width: 24, height: height)
                    .scaleEffect(x: 1, y: max(0.001, p), anchor: .bottom)
            }
            .frame(height: Self.chartHeight)
            Text(WeekPlan.weekdaySymbols[index])
                .font(AppPalette.font(11))
                .foregroundStyle(AppPalette.textMuted)
        }
        .frame(maxWidth: .infinity)
    }

    private func balanceCard(_ plan: WeekPlan, t: Double) -> some View {
        let rows = WeekPlanner.balance(plan, input: model.input)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Balance")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                let color: Color = row.area == .endurance ? AppPalette.accentCoral : (row.area == .mobility ? AppPalette.accentBlue : AppPalette.fillSuccess)
                let p = TourMotion.ease(t, delay: 1.1 + Double(index) * 0.1, duration: 1.2)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(row.area.rawValue)
                            .font(AppPalette.font(13.5, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer(minLength: 8)
                        Text(row.detail)
                            .font(AppPalette.font(13.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.06))
                            Capsule()
                                .fill(color)
                                .frame(width: proxy.size.width * CGFloat(row.fraction) * CGFloat(p))
                        }
                    }
                    .frame(height: 6)
                }
                .tourIn(t, 1.0 + Double(index) * 0.1)
            }
        }
        .padding(18)
        .playfulCard(padding: 0)
    }

    private func ruleRow(_ rule: String) -> some View {
        let style = Self.ruleStyle(rule)
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: style.icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(style.color)
                .frame(width: 30, height: 30)
                .background(style.color.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            Text(rule)
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    /// Symbol je Begründung aus Stichworten (Belastung, Kalender, Schritte, Gewicht).
    static func ruleStyle(_ rule: String) -> (icon: String, color: Color) {
        let text = rule.lowercased()
        if ["hart", "hintereinander", "erholung", "abstand", "48"].contains(where: { text.contains($0) }) { return ("bolt", AppPalette.accentCoral) }
        if ["schritt", "spazier"].contains(where: { text.contains($0) }) { return ("figure.walk", AppPalette.accentBlue) }
        if ["gewicht", "kg", "muskel"].contains(where: { text.contains($0) }) { return ("scalemass", AppPalette.fillSuccess) }
        if ["termin", "kalender", "frei", "abend", "puffer"].contains(where: { text.contains($0) }) { return ("calendar", AppPalette.age) }
        return ("sparkle", AppPalette.lilac)
    }
}

// MARK: - 4 · Anpassen

struct WeekPlanAdjustStep: View {
    @ObservedObject var model: WeekPlanFlowModel
    @State private var start = Date()
    @State private var editing: WeekPlan.Session?

    var body: some View {
        WeekPlanClock(start: start, runsFor: 2.5) { t in
            WeekPlanStepScaffold {
                if let plan = model.plan {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Passt alles?")
                                .font(AppPalette.headline(24, .bold))
                                .pulseHeadline(24)
                                .foregroundStyle(AppPalette.textPrimary)
                            Text("Ziehen zum Tauschen – AyriAI prüft Abstände und Termine.")
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(AppPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .tourIn(t, 0.1)

                        sessionList(plan).tourIn(t, 0.25)
                        wishChips.tourIn(t, 0.4)
                        toggles(plan).tourIn(t, 0.55)
                    }
                }
            } footer: {
                WeekPlanPrimaryButton(title: "Woche übernehmen", icon: "checkmark", busy: model.adopting) {
                    Task { await model.adopt() }
                }
                .tourIn(t, 0.7)
            }
        }
        .sheet(item: $editing) { session in
            WeekPlanSessionEditor(model: model, session: session)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }

    private func sessionList(_ plan: WeekPlan) -> some View {
        let sessions = plan.activeSessions
        return VStack(spacing: 0) {
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                if index > 0 { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1) }
                sessionRow(session)
            }
        }
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func sessionRow(_ session: WeekPlan.Session) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                Image(systemName: session.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(session.type.color)
                    .frame(width: 40, height: 40)
                    .background(session.type.color.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(session.type.color.opacity(0.3), lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.template)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text("\(WeekPlan.weekdayShort(session.date)) \(Calendar.current.component(.day, from: session.date)). · \(session.startText) · \(session.durationMin) Min")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 6)
                if session.isLockedKey {
                    // Teil 20: Schlüssel-Einheit aus dem Ziel-Plan – fest.
                    Label("Ziel · fest", systemImage: "lock.fill")
                        .font(AppPalette.font(12, .bold))
                        .foregroundStyle(AppPalette.accentCoral)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(AppPalette.accentCoral.opacity(0.1), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                } else {
                    Button("Ändern") { editing = session }
                        .font(AppPalette.font(13, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        .buttonStyle(PlayfulPressStyle())
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 24, height: 44)
                        .accessibilityHidden(true)
                }
            }
            if let issue = model.issues[session.id] {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10, weight: .bold))
                    Text(issue).font(AppPalette.font(12))
                }
                .foregroundStyle(AppPalette.accentCoral)
                .padding(.leading, 54)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        // Ziehen auf eine andere Einheit tauscht die Tage.
        .draggable(session.id.uuidString) {
            Text(session.template)
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(session.type.color.opacity(0.3), in: Capsule())
        }
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let id = UUID(uuidString: raw) else { return false }
            model.swapDays(id, session.id)
            return true
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Ändern") { if !session.isLockedKey { editing = session } }
    }

    private var wishChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(WeekPlanWish.allCases) { wish in
                    Button { model.apply(wish) } label: {
                        HStack(spacing: 6) {
                            if model.pendingWish == wish {
                                ProgressView().controlSize(.mini).tint(AppPalette.lilac)
                            } else if wish == .replan {
                                Image(systemName: "sparkle")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppPalette.lilac)
                            }
                            Text(wish.label)
                                .font(AppPalette.font(13, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(Color.white.opacity(0.05), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .disabled(model.pendingWish != nil)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func toggles(_ plan: WeekPlan) -> some View {
        let walks = plan.extras.count
        let calendarText = "\(plan.activeSessions.count) Termine" + (walks > 0 ? " + \(walks) \(walks == 1 ? "Spaziergang" : "Spaziergänge")" : "")
        return VStack(spacing: 0) {
            toggleRow("In Kalender eintragen", calendarText, isOn: $model.writesCalendar)
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
            toggleRow("Erinnerung 30 Min. vorher", "mit Vorlage zum direkten Starten", isOn: $model.reminds)
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
            toggleRow("Planer & Los-Check vorbereiten", "Sporttasche an Trainingstagen", isOn: $model.preparesPlanner)
        }
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func toggleRow(_ title: String, _ subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .tint(AppPalette.fillSuccess)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

/// "Ändern": Tag, Zeit (freie Lücken aus dem Kalender als Vorschläge), Dauer und Vorlage.
private struct WeekPlanSessionEditor: View {
    @ObservedObject var model: WeekPlanFlowModel
    @State private var session: WeekPlan.Session
    @Environment(\.dismiss) private var dismiss

    init(model: WeekPlanFlowModel, session: WeekPlan.Session) {
        self.model = model
        _session = State(initialValue: session)
    }

    private var startDate: Binding<Date> {
        Binding(
            get: { session.start },
            set: { newValue in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                session.startMinutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
            }
        )
    }

    private var templateOptions: [WeekPlanInput.Template] {
        var options = model.input.templates
        if !options.contains(where: { $0.name == session.template }) {
            options.insert(WeekPlanInput.Template(name: session.template, type: session.type, exerciseNames: []), at: 0)
        }
        return options
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Einheit ändern")
                    .font(AppPalette.headline(20, .bold))
                    .pulseHeadline(20)
                    .foregroundStyle(AppPalette.textPrimary)

                section("Tag") {
                    HStack(spacing: 6) {
                        ForEach(model.plan?.days ?? [], id: \.self) { day in
                            let selected = Calendar.current.isDate(day, inSameDayAs: session.date)
                            Button {
                                session.date = day
                            } label: {
                                VStack(spacing: 2) {
                                    Text(WeekPlan.weekdayShort(day)).font(AppPalette.font(13, .bold))
                                    Text("\(Calendar.current.component(.day, from: day)).").font(AppPalette.font(11))
                                }
                                .foregroundStyle(selected ? AppPalette.bgApp : AppPalette.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(selected ? AppPalette.textPrimary : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                section("Zeit") {
                    let suggestions = model.freeStarts(on: session.date, duration: session.durationMin, excluding: session.id)
                    if !suggestions.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(suggestions, id: \.self) { minutes in
                                Button(WeekPlan.timeText(minutes)) { session.startMinutes = minutes }
                                    .font(AppPalette.font(13.5, .bold))
                                    .foregroundStyle(session.startMinutes == minutes ? AppPalette.bgApp : AppPalette.fillSuccess)
                                    .padding(.horizontal, 12)
                                    .frame(height: 36)
                                    .background(session.startMinutes == minutes ? AppPalette.fillSuccess : AppPalette.fillSuccess.opacity(0.12), in: Capsule())
                                    .buttonStyle(.plain)
                            }
                        }
                        Text("Freie Lücken aus deinem Kalender")
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    DatePicker("Startzeit", selection: startDate, displayedComponents: .hourAndMinute)
                        .environment(\.locale, Locale(identifier: "de_DE"))
                        .font(AppPalette.font(15))
                }

                section("Dauer") {
                    Stepper(value: $session.durationMin, in: 10...150, step: 5) {
                        Text("\(session.durationMin) Min")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .monospacedDigit()
                    }
                }

                section("Vorlage") {
                    Picker("Vorlage", selection: $session.template) {
                        ForEach(templateOptions, id: \.name) { template in
                            Text(template.name).tag(template.name)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(AppPalette.fillSuccess)
                    .onChange(of: session.template) { _, name in
                        if let template = templateOptions.first(where: { $0.name == name }) {
                            session.type = template.type
                            session.intensity = template.type == .kraft ? .hoch : .locker
                        }
                    }
                }

                WeekPlanPrimaryButton(title: "Speichern", icon: "checkmark") {
                    model.update(session)
                    dismiss()
                }
                .padding(.top, 4)
            }
            .padding(24)
        }
        .background(AppPalette.surface.ignoresSafeArea())
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: title)
            content()
        }
    }
}
