import SwiftUI

// MARK: - 1 · Energie & Termine

/// Titel aus der Tagesform, die geschätzte Energie-Kurve (07–23 Uhr) mit den Terminen als Punkten, die
/// Termin-Liste mit Hinweisen ("Los 13:50", "knapp nach Pull") und ein Satz von AyriAI.
struct DayPlanEnergyStep: View {
    @ObservedObject var model: DayPlanFlowModel
    let onNext: () -> Void

    @State private var connecting = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    DayPlanHeader(step: 1, title: model.headline, subtitle: model.formLine)
                    energySection
                        .dayAppear(0.6)
                    eventsSection
                    if !model.insight.isEmpty {
                        insightCard
                            .dayAppear(1.4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            WeekPlanPrimaryButton(title: "Weiter", icon: nil, action: onNext)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
    }

    private var energySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                DayPlanLabel(text: "Deine Energie heute · geschätzt")
                Spacer()
                if let high = model.highText {
                    Text(high)
                        .font(AppPalette.font(11, .bold))
                        .monospacedDigit()
                        .foregroundStyle(DayPlanFlowView.peach)
                }
            }
            EnergyChart(curve: model.curve, high: model.high, markers: markers)
                .frame(height: 146)
            HStack {
                ForEach(["07", "12", "17", "23"], id: \.self) { hour in
                    Text(hour)
                    if hour != "23" { Spacer() }
                }
            }
            .font(AppPalette.font(10))
            .monospacedDigit()
            .foregroundStyle(AppPalette.textMuted)
        }
    }

    private var markers: [EnergyChart.Marker] {
        model.events.compactMap { event in
            let hour = DayPlanner.clockHour(event.start)
            guard hour >= Double(DayPlanner.firstHour), hour <= Double(DayPlanner.lastHour) else { return nil }
            return EnergyChart.Marker(
                id: event.id, hour: hour, value: DayPlanner.value(at: hour, in: model.curve),
                color: DayPlanColors.event(event.kind, title: event.title),
                label: PlannerDayContext.shortTitle(event.title)
            )
        }
    }

    private var eventsSection: some View {
        let rows = model.eventRows
        return VStack(alignment: .leading, spacing: 4) {
            DayPlanLabel(text: rows.isEmpty ? "Keine Termine heute" : "\(rows.count) Termin\(rows.count == 1 ? "" : "e") heute")
                .padding(.bottom, 4)
                .dayAppear(0.9)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                eventRow(row)
                    .dayAppear(1.0 + 0.12 * Double(index))
            }
            if model.calendar.access != .granted {
                Button {
                    connecting = true
                    Task {
                        await model.refreshEvents()
                        connecting = false
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "calendar.badge.plus")
                            .foregroundStyle(AppPalette.accentBlue)
                        Text(connecting ? "Kalender wird gelesen …" : "Kalender verbinden – Termine einbeziehen")
                            .font(AppPalette.font(13.5, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(connecting)
                .padding(.top, 6)
            }
        }
    }

    private func eventRow(_ row: DayPlanner.EventRow) -> some View {
        let color = DayPlanColors.event(row.kind, title: row.title)
        return HStack(spacing: 12) {
            Image(systemName: row.kind == .training ? "dumbbell" : "calendar")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 32, height: 32)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(color.opacity(0.2), lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(row.time)
                    .font(AppPalette.font(11.5))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textMuted)
            }
            Spacer(minLength: 6)
            if let tight = row.tight {
                pill(tight, color: AppPalette.age, background: AppPalette.age.opacity(0.14))
            } else if let leave = row.leave {
                pill(leave, color: AppPalette.textSecondary, background: Color.white.opacity(0.06))
            }
        }
        .frame(minHeight: 46)
    }

    private func pill(_ text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(AppPalette.font(11, .bold))
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(background, in: Capsule())
    }

    private var insightCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkle")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppPalette.fillSuccess)
                .padding(.top, 2)
            Text(model.insight)
                .font(AppPalette.font(12.5))
                .lineSpacing(2)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AppPalette.fillSuccess.opacity(0.10), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.22), lineWidth: 1))
    }
}

/// Kleine Großbuchstaben-Zeile ("DEINE TOP 3").
struct DayPlanLabel: View {
    let text: String
    var color: Color = AppPalette.textSecondary

    var body: some View {
        Text(text.uppercased())
            .font(AppPalette.font(9.5, .bold))
            .tracking(1.3)
            .foregroundStyle(color)
    }
}

/// Farben von Terminen, Quellen und Vorschlägen.
enum DayPlanColors {
    static func event(_ kind: PlannerEvent.Kind, title: String) -> Color {
        if kind == .training { return AppPalette.fillSuccess }
        let lower = title.lowercased()
        if lower.contains("essen") || lower.contains("dinner") || lower.contains("lunch") { return AppPalette.age }
        return AppPalette.accentBlue
    }

    static func source(_ source: DayCard.Source) -> Color {
        switch source {
        case .yesterday: return AppPalette.accentBlue
        case .brain: return AppPalette.fillSuccess
        case .reminder: return AppPalette.textMuted
        case .own: return AppPalette.accentCoral
        }
    }

    static func sourceText(_ card: DayCard) -> String {
        switch card.source {
        case .yesterday: return "Von gestern Abend"
        case .brain: return "Aus „Kopf leeren“"
        case .reminder: return card.note.map { "Erinnerung · \($0)" } ?? "Erinnerung"
        case .own: return "Für heute notiert"
        }
    }
}

/// Geschätzte Energie 07–23 Uhr: Linie zeichnet sich (1,6 s), Fläche mit Verlauf, das Hoch als helles Band,
/// Termine als Punkte auf der Kurve mit Beschriftung darunter.
struct EnergyChart: View {
    struct Marker: Identifiable {
        let id: String
        let hour: Double
        let value: Double
        let color: Color
        let label: String
    }

    let curve: [DayPlanner.EnergyPoint]
    let high: (start: Int, end: Int)?
    let markers: [Marker]

    @State private var drawn: CGFloat = 0
    @State private var areaShown = false
    @State private var markersShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let chartHeight: CGFloat = 120
    private static let peach = AppPalette.accentCoral

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = Self.chartHeight
            ZStack(alignment: .topLeading) {
                if let high {
                    let start = x(Double(high.start), width)
                    RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous)
                        .fill(Self.peach.opacity(0.10))
                        .frame(width: max(0, x(Double(high.end), width) - start), height: height)
                        .offset(x: start)
                        .opacity(areaShown ? 1 : 0)
                }
                areaPath(width, height)
                    .fill(LinearGradient(colors: [Self.peach.opacity(0.35), Self.peach.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .opacity(areaShown ? 1 : 0)
                linePath(width, height)
                    .trim(from: 0, to: drawn)
                    .stroke(Self.peach, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                ForEach(Array(markers.enumerated()), id: \.element.id) { index, marker in
                    let point = CGPoint(x: x(marker.hour, width), y: y(marker.value, height))
                    ZStack(alignment: .topLeading) {
                        Path { path in
                            path.move(to: CGPoint(x: point.x, y: height - 4))
                            path.addLine(to: CGPoint(x: point.x, y: point.y + 6))
                        }
                        .stroke(marker.color.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        Circle()
                            .fill(marker.color)
                            .overlay(Circle().stroke(AppPalette.bgApp, lineWidth: 2))
                            .frame(width: 10, height: 10)
                            .scaleEffect(markersShown ? 1 : 0.4)
                            .position(point)
                        Text(marker.label)
                            .font(AppPalette.font(10, .bold))
                            .foregroundStyle(marker.color)
                            .lineLimit(1)
                            .fixedSize()
                            .position(x: min(max(point.x, 18), width - 18), y: height + 14)
                    }
                    .opacity(markersShown ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6).delay(0.15 * Double(index)), value: markersShown)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(high.map { "Geschätzte Energie, Hoch von \($0.start) bis \($0.end) Uhr" } ?? "Geschätzte Energie")
        .onAppear(perform: animateIn)
    }

    private func animateIn() {
        guard drawn == 0 else { return }
        if reduceMotion {
            drawn = 1
            areaShown = true
            markersShown = true
            return
        }
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.6).delay(0.5)) { drawn = 1 }
        withAnimation(.easeOut(duration: 0.7).delay(1.2)) { areaShown = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { markersShown = true }
    }

    private func x(_ hour: Double, _ width: CGFloat) -> CGFloat {
        let span = Double(DayPlanner.lastHour - DayPlanner.firstHour)
        return CGFloat((hour - Double(DayPlanner.firstHour)) / span) * width
    }

    private func y(_ value: Double, _ height: CGFloat) -> CGFloat {
        CGFloat(1 - value) * height
    }

    private func linePath(_ width: CGFloat, _ height: CGFloat) -> Path {
        Path { path in
            for (index, point) in curve.enumerated() {
                let target = CGPoint(x: x(point.hour, width), y: y(point.value, height))
                if index == 0 { path.move(to: target) } else { path.addLine(to: target) }
            }
        }
    }

    private func areaPath(_ width: CGFloat, _ height: CGFloat) -> Path {
        var path = linePath(width, height)
        guard let last = curve.last, let first = curve.first else { return path }
        path.addLine(to: CGPoint(x: x(last.hour, width), y: height))
        path.addLine(to: CGPoint(x: x(first.hour, width), y: height))
        path.closeSubpath()
        return path
    }
}

// MARK: - 2 · Top 3 wischen

/// Kartenstapel (3 sichtbar, versetzt): nach rechts → Stempel "Top 3", die Karte landet im nächsten freien
/// Platz; nach links → "Später" (morgen wieder im Stapel; lange drücken: Datum wählen). Darunter die drei
/// Plätze und die Quellen als Chips; "+ Eigene" als letzte Karte.
struct DayPlanTop3Step: View {
    @ObservedObject var model: DayPlanFlowModel
    let onNext: () -> Void

    @State private var drag: CGSize = .zero
    @State private var ownText = ""
    @State private var dateCard: DayCard?
    @State private var dateChoice = Date()
    @State private var fullHint = false
    @FocusState private var ownFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let threshold: CGFloat = 100

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    DayPlanHeader(step: 2, title: "Was muss heute passieren?", subtitle: "Nach rechts wischen für Top 3, nach links für später.")
                    stackArea
                        .frame(height: 196)
                        .dayAppear(0.6)
                    slots
                        .dayAppear(0.9)
                    chips
                        .dayAppear(1.0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 30)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            WeekPlanPrimaryButton(
                title: model.picked.isEmpty ? "Weiter" : "Weiter · \(model.picked.count) von 3",
                icon: nil, action: onNext
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .task { await model.loadReminders() }
        .sheet(item: $dateCard) { card in
            dateSheet(card)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }

    // MARK: Stapel

    @ViewBuilder
    private var stackArea: some View {
        let visible = Array(model.stack.prefix(3))
        ZStack(alignment: .top) {
            if visible.isEmpty {
                ownCard
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                ForEach(Array(visible.enumerated().reversed()), id: \.element.id) { index, card in
                    let isTop = index == 0
                    cardView(card, isTop: isTop)
                        .scaleEffect(isTop ? 1 : 1 - 0.05 * CGFloat(index), anchor: .top)
                        .offset(y: CGFloat(index) * 10)
                        .offset(x: isTop ? drag.width : 0, y: isTop ? drag.height * 0.15 : 0)
                        .rotationEffect(.degrees(isTop ? Double(drag.width / 22) : 0))
                        .zIndex(Double(10 - index))
                        .gesture(swipe(card), including: isTop ? .all : .none)
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                                guard isTop else { return }
                                Feedback.play(.soft)
                                dateChoice = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                                dateCard = card
                            },
                            including: isTop ? .all : .none
                        )
                        .accessibilityAction(named: "Top 3") { commit(card, right: true) }
                        .accessibilityAction(named: "Später") { commit(card, right: false) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func cardView(_ card: DayCard, isTop: Bool) -> some View {
        let color = DayPlanColors.source(card.source)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(DayPlanColors.sourceText(card))
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(card.title)
                .font(AppPalette.headline(22, .bold))
                .pulseHeadline(22)
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .padding(.trailing, 70)
            Spacer(minLength: 8)
            HStack {
                Text("← später")
                Spacer()
                Text("Top 3 →")
            }
            .font(AppPalette.font(12))
            .foregroundStyle(AppPalette.textMuted)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 168)
        .background(
            LinearGradient(colors: [Color(hex: "1D1D25"), Color(hex: "131318")], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            if isTop { stamp("Top 3", color: AppPalette.fillSuccess, angle: -8).opacity(Double(max(0, drag.width / Self.threshold))) }
        }
        .overlay(alignment: .topLeading) {
            if isTop { stamp("Später", color: AppPalette.textSecondary, angle: 8).opacity(Double(max(0, -drag.width / Self.threshold))) }
        }
    }

    private func stamp(_ text: String, color: Color, angle: Double) -> some View {
        Text(text)
            .font(AppPalette.font(14, .heavy))
            .tracking(0.6)
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(color, lineWidth: 2))
            .rotationEffect(.degrees(angle))
            .padding(18)
            .allowsHitTesting(false)
    }

    private func swipe(_ card: DayCard) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                let crossed = abs(value.translation.width) > Self.threshold
                if crossed != (abs(drag.width) > Self.threshold) { Feedback.play(.tick) }
                drag = value.translation
            }
            .onEnded { value in
                let x = value.predictedEndTranslation.width
                if x > Self.threshold * 1.4 || value.translation.width > Self.threshold {
                    commit(card, right: true)
                } else if x < -Self.threshold * 1.4 || value.translation.width < -Self.threshold {
                    commit(card, right: false)
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { drag = .zero }
                }
            }
    }

    /// Karte rausfliegen lassen, dann auf einen Platz bzw. "später".
    private func commit(_ card: DayCard, right: Bool) {
        if right && !model.canPick {
            Feedback.play(.error)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                drag = .zero
                fullHint = true
            }
            return
        }
        Feedback.play(.tick)
        guard !reduceMotion else {
            drag = .zero
            if right { model.pick(card) } else { model.postpone(card) }
            return
        }
        withAnimation(.easeIn(duration: 0.22)) {
            drag = CGSize(width: right ? 520 : -520, height: drag.height)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { drag = .zero }
            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.5)) {
                if right { model.pick(card) } else { model.postpone(card) }
            }
        }
    }

    /// "+ Eigene" als letzte Karte.
    private var ownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Circle().fill(AppPalette.accentCoral).frame(width: 7, height: 7)
                Text(model.picked.count == 3 ? "Top 3 steht" : "+ Eigene")
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(AppPalette.accentCoral)
            }
            TextField("Was muss noch passieren?", text: $ownText)
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .focused($ownFocused)
                .submitLabel(.done)
                .onSubmit(addOwn)
            HStack {
                Spacer()
                Button(action: addOwn) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                        Text(model.canPick ? "Zu den Top 3" : "Auf den Stapel").font(AppPalette.font(13.5, .bold))
                    }
                    .foregroundStyle(AppPalette.bgApp)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(AppPalette.accentCoral, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(ownText.trimmed.isEmpty)
                .opacity(ownText.trimmed.isEmpty ? 0.45 : 1)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 168)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
    }

    private func addOwn() {
        guard !ownText.trimmed.isEmpty else { return }
        Feedback.play(.tick)
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.5)) { model.addOwn(ownText) }
        ownText = ""
    }

    // MARK: Plätze & Quellen

    private var slots: some View {
        VStack(alignment: .leading, spacing: 8) {
            DayPlanLabel(text: "Deine Top 3")
                .padding(.horizontal, 4)
            ForEach(0..<3, id: \.self) { index in
                let card: DayCard? = index < model.picked.count ? model.picked[index] : nil
                Button {
                    guard let card else { return }
                    Feedback.play(.soft)
                    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.45)) {
                        model.unpick(card)
                        fullHint = false
                    }
                } label: {
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(AppPalette.font(13, .heavy))
                            .foregroundStyle(AppPalette.bgApp)
                            .frame(width: 26, height: 26)
                            .background(AppPalette.accentCoral, in: Circle())
                        if let card {
                            Text(card.title)
                                .font(AppPalette.font(14.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .lineLimit(1)
                                .transition(.opacity)
                        } else {
                            Text("frei")
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(AppPalette.textMuted)
                                .transition(.opacity)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(card == nil)
                .accessibilityLabel(card.map { "Platz \(index + 1): \($0.title), antippen zum Freigeben" } ?? "Platz \(index + 1) frei")
            }
            if fullHint {
                Text("Top 3 ist voll – tipp einen Platz an, um ihn freizugeben.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 4)
                    .transition(.opacity)
            }
        }
    }

    private var chips: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            let yesterday = model.count(.yesterday)
            let brain = model.count(.brain)
            let reminders = model.count(.reminder)
            if yesterday > 0 { chip("moon", AppPalette.accentBlue, "Gestern · \(yesterday)") }
            if brain > 0 { chip("brain", AppPalette.fillSuccess, "Kopf leeren · \(brain)") }
            if reminders > 0 { chip("alarm", AppPalette.age, "Erinnert · \(reminders)") }
            if model.reminderAccess == .unknown {
                Button {
                    Task { await model.connectReminders() }
                } label: {
                    chip("plus", AppPalette.age, "Erinnerungen einbeziehen", dashed: true)
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
    }

    private func chip(_ icon: String, _ color: Color, _ text: String, dashed: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
            Text(text)
                .font(AppPalette.font(13, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 13)
        .frame(height: 36)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(dashed ? 0.18 : 0.08), style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }

    // MARK: Später mit Datum

    private func dateSheet(_ card: DayCard) -> some View {
        let tomorrow = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
        return VStack(alignment: .leading, spacing: 16) {
            Text("Später – an welchem Tag?")
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Text(card.title)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
            DatePicker("", selection: $dateChoice, in: tomorrow..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(AppPalette.accentCoral)
                .environment(\.locale, Locale(identifier: "de_DE"))
            Spacer(minLength: 0)
            WeekPlanPrimaryButton(title: "Auf \(PremiumFormat.weekdayShort(dateChoice)), \(PremiumFormat.dayMonth(dateChoice)) verschieben", icon: nil) {
                let date = dateChoice
                dateCard = nil
                withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.5)) { model.postpone(card, until: date) }
            }
        }
        .padding(20)
        .background(AppPalette.surface.ignoresSafeArea())
    }
}
