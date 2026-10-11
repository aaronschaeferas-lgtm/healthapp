import SwiftUI

// MARK: - 3 · Tagesvorschlag

/// Zeitleiste 07–23 Uhr: fest stehen Kalender (blau) und Wochenplan-Training (grün) mit Farbstrich, die
/// Jetzt-Linie in Rot; AyriAIs Vorschläge gleiten nacheinander ein (gestrichelt, je 280 ms versetzt). Haken =
/// angenommen, Antippen öffnet "Ändern" (Zeit verschieben, Länge, entfernen).
struct DayPlanTimelineStep: View {
    @ObservedObject var model: DayPlanFlowModel
    let onNext: () -> Void

    @State private var editingID: UUID?
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let hourHeight: CGFloat = 32
    private static let labelWidth: CGFloat = 34

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DayPlanHeader(step: 3, title: "Dein Tag, sortiert.", subtitle: "AyriAI legt Fokuszeit, Essen und Pausen in die Lücken. Tippen zum Ändern.")
                        .padding(.horizontal, 4)
                    timeline
                    legend
                }
                .padding(.horizontal, 16)
                .padding(.top, 30)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            buttons
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .sheet(isPresented: Binding(get: { editingID != nil }, set: { if !$0 { editingID = nil } })) {
            if let editingID {
                DayPlanBlockEditor(model: model, blockID: editingID) { self.editingID = nil }
                    .presentationDetents([.height(380)])
                    .presentationDragIndicator(.visible)
                    .preferredColorScheme(.dark)
            }
        }
        .onAppear {
            guard !shown else { return }
            if reduceMotion { shown = true } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { shown = true } }
        }
    }

    // MARK: Zeitleiste

    private var dayStart: Date {
        Calendar.current.startOfDay(for: model.inputs.now).addingTimeInterval(Double(DayPlanner.firstHour) * 3600)
    }

    private func y(_ date: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(dayStart) / 3600) * Self.hourHeight
    }

    private var totalHeight: CGFloat {
        CGFloat(DayPlanner.lastHour - DayPlanner.firstHour) * Self.hourHeight
    }

    private var fixedEvents: [PlannerEvent] {
        let end = dayStart.addingTimeInterval(Double(DayPlanner.lastHour - DayPlanner.firstHour) * 3600)
        return model.events.filter { $0.end > dayStart && $0.start < end }
    }

    private var timeline: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(stride(from: DayPlanner.firstHour, through: DayPlanner.lastHour, by: 2)), id: \.self) { hour in
                HStack(spacing: 8) {
                    Text(String(format: "%02d", hour))
                        .font(AppPalette.font(10))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: Self.labelWidth - 8, alignment: .leading)
                    Rectangle().fill(Color.white.opacity(0.05)).frame(height: 1)
                }
                .offset(y: CGFloat(hour - DayPlanner.firstHour) * Self.hourHeight - 6)
            }
            ForEach(fixedEvents) { event in
                fixedBlock(event)
            }
            nowLine
            ForEach(Array(model.blocks.enumerated()), id: \.element.id) { index, block in
                suggestion(block)
                    .opacity(shown ? 1 : 0)
                    .offset(x: shown || reduceMotion ? 0 : 30)
                    .animation(reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.6).delay(0.28 * Double(index)), value: shown)
            }
        }
        .frame(height: totalHeight + 12, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fixedBlock(_ event: PlannerEvent) -> some View {
        let color = DayPlanColors.event(event.kind, title: event.title)
        let top = max(0, y(event.start))
        let height = max(20, y(event.end) - top)
        return HStack(spacing: 0) {
            Rectangle().fill(color).frame(width: 3)
            Text(event.kind == .training ? PlannerDayContext.shortTitle(event.title) : event.title)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, 10)
            Spacer(minLength: 0)
        }
        .frame(height: height)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.leading, Self.labelWidth + 8)
        .offset(y: top)
    }

    @ViewBuilder
    private var nowLine: some View {
        let now = Date()
        let top = y(now)
        if top >= 0, top <= totalHeight {
            HStack(spacing: 0) {
                Circle().fill(AppPalette.accentRed).frame(width: 8, height: 8)
                Rectangle().fill(AppPalette.accentRed).frame(height: 2)
            }
            .padding(.leading, Self.labelWidth - 4)
            .offset(y: top - 4)
            .allowsHitTesting(false)
            .zIndex(5)
        }
    }

    private func suggestion(_ block: DayBlock) -> some View {
        let style = Self.style(block)
        let top = max(0, y(block.start))
        let height = max(24, y(block.end) - top)
        return HStack(spacing: 7) {
            Image(systemName: style.icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(style.color)
            Text(block.title)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if block.slot != nil {
                Text("TOP")
                    .font(AppPalette.font(9.5, .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .padding(.horizontal, 7)
                    .frame(height: 18)
                    .background(AppPalette.accentCoral, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            Button {
                Feedback.play(.tick)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { model.toggle(block.id) }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(Color.white.opacity(block.accepted ? 0 : 0.3), lineWidth: 1.5)
                    if block.accepted {
                        Circle().fill(AppPalette.fillSuccess)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(AppPalette.bgApp)
                    }
                }
                .frame(width: 20, height: 20)
                .frame(width: 36, height: max(24, min(36, height)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(block.accepted ? "\(block.title) angenommen" : "\(block.title) annehmen")
        }
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .frame(height: height)
        .background(style.color.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(style.color.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture {
            Feedback.play(.press)
            editingID = block.id
        }
        .padding(.leading, Self.labelWidth + 8)
        .offset(y: top)
        .zIndex(2)
    }

    static func style(_ block: DayBlock) -> (color: Color, icon: String) {
        switch block.kind {
        case .focus: return (AppPalette.accentCoral, "flag")
        case .meal: return (AppPalette.fillSuccess, "fork.knife")
        case .snack: return (AppPalette.accentRed, "fork.knife")
        case .routine:
            if DayPlanner.clockHour(block.start) >= 15 { return (AppPalette.lilac, "moon") }
            return (AppPalette.textSecondary, "sun.max")
        case .training: return (AppPalette.fillSuccess, "dumbbell")
        case .event: return (AppPalette.accentBlue, "calendar")
        }
    }

    private var legend: some View {
        HStack(spacing: 18) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 3).fill(AppPalette.accentBlue.opacity(0.5)).frame(width: 16, height: 10)
                Text("fest")
            }
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(AppPalette.accentCoral, style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
                    .frame(width: 16, height: 12)
                Text("Vorschlag von AyriAI")
            }
        }
        .font(AppPalette.font(12.5))
        .foregroundStyle(AppPalette.textSecondary)
        .padding(.horizontal, 4)
    }

    // MARK: Tasten

    private var buttons: some View {
        VStack(spacing: 4) {
            if model.blocks.isEmpty {
                WeekPlanPrimaryButton(title: "Weiter", icon: nil, action: onNext)
            } else if model.adjusting {
                WeekPlanPrimaryButton(
                    title: model.acceptedCount == 0 ? "Ohne Vorschläge weiter" : "Übernehmen · \(model.acceptedCount) von \(model.blocks.count)",
                    icon: nil, action: onNext
                )
                secondary("Alle übernehmen") {
                    model.acceptAll()
                    onNext()
                }
            } else {
                WeekPlanPrimaryButton(title: "Alle übernehmen", icon: nil) {
                    model.acceptAll()
                    onNext()
                }
                secondary("Einzeln anpassen") {
                    Feedback.play(.press)
                    withAnimation(.easeInOut(duration: 0.25)) { model.adjusting = true }
                }
            }
        }
    }

    private func secondary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(15, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Vorschlag ändern: früher/später, kürzer/länger, annehmen, entfernen.
struct DayPlanBlockEditor: View {
    @ObservedObject var model: DayPlanFlowModel
    let blockID: UUID
    let onClose: () -> Void

    private var block: DayBlock? { model.blocks.first { $0.id == blockID } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let block {
                HStack(alignment: .firstTextBaseline) {
                    Text(block.title)
                        .font(AppPalette.font(19, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(2)
                    Spacer()
                    Button("Fertig", action: onClose)
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(minHeight: 44)
                        .buttonStyle(.plain)
                }
                Text("\(PremiumFormat.time(block.start)) – \(PremiumFormat.time(block.end)) · \(block.minutes) Min.")
                    .font(AppPalette.font(15, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textSecondary)
                HStack(spacing: 10) {
                    step("Früher", "arrow.up") { model.shift(blockID, minutes: -15) }
                    step("Später", "arrow.down") { model.shift(blockID, minutes: 15) }
                }
                HStack(spacing: 10) {
                    step("Kürzer", "minus") { model.resize(blockID, minutes: -15) }
                    step("Länger", "plus") { model.resize(blockID, minutes: 15) }
                }
                Toggle(isOn: Binding(get: { block.accepted }, set: { _ in model.toggle(blockID) })) {
                    Text("Übernehmen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .tint(AppPalette.fillSuccess)
                Button(role: .destructive) {
                    onClose()
                    model.remove(blockID)
                } label: {
                    Text("Vorschlag entfernen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.accentRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.surface.ignoresSafeArea())
    }

    private func step(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.tick)
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(title).font(AppPalette.font(14, .bold))
            }
            .foregroundStyle(AppPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.97))
    }
}

// MARK: - 4 · Dein Tag steht

/// Pfirsich-Kugel mit Haken ploppt auf, zwei Ringe laufen nach außen; Karte Top 3 mit geplanten Uhrzeiten
/// und Los-Check für den ersten Termin mit Ort (Los-Zeit, Verkehrsmittel, Dauer, Wetter, Mitnehmen).
struct DayPlanDoneStep: View {
    @ObservedObject var model: DayPlanFlowModel
    let onFinish: () -> Void

    @State private var popped = false
    @State private var ringA = false
    @State private var ringB = false
    @State private var addingItem = false
    @State private var newItem = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let red = AppPalette.accentRed

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 12) {
                        orb
                        DayPlanLabel(text: "Tag planen · fertig", color: DayPlanFlowView.peach)
                            .dayAppear(0.6)
                        Text("Dein Tag steht.")
                            .font(AppPalette.font(30, .semibold))
                            .tracking(-0.9)
                            .foregroundStyle(AppPalette.textPrimary)
                            .dayAppear(0.7)
                    }
                    .padding(.top, 30)
                    top3Card
                        .dayAppear(1.0)
                    if let los = model.losCheck {
                        losCard(los)
                            .dayAppear(1.6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            DayPlanPeachButton(title: "Los geht’s", action: onFinish)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .dayAppear(1.2)
        }
        .onAppear(perform: animateIn)
        .alert("Mitnehmen", isPresented: $addingItem) {
            TextField("z. B. Laptop", text: $newItem)
            Button("Hinzufügen") {
                let item = newItem.trimmed
                newItem = ""
                guard let los = model.losCheck, !item.isEmpty, !los.bring.contains(item) else { return }
                model.setBring(los.bring + [item])
            }
            Button("Abbrechen", role: .cancel) { newItem = "" }
        } message: {
            Text("Wird für diese Art Termin gemerkt.")
        }
    }

    private func animateIn() {
        guard !popped else { return }
        if reduceMotion {
            popped = true
            return
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.55).delay(0.3)) { popped = true }
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.4).delay(0.5)) { ringA = true }
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.4).delay(0.8)) { ringB = true }
    }

    private var orb: some View {
        ZStack {
            Circle()
                .strokeBorder(DayPlanFlowView.peach, lineWidth: 2)
                .scaleEffect(ringA ? 2.2 : 0.5)
                .opacity(ringA ? 0 : (popped && !reduceMotion ? 0.8 : 0))
            Circle()
                .strokeBorder(AppPalette.age, lineWidth: 2)
                .scaleEffect(ringB ? 2.2 : 0.5)
                .opacity(ringB ? 0 : (popped && !reduceMotion ? 0.8 : 0))
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: "FFE3C4"), DayPlanFlowView.peach, Color(hex: "C9773F")],
                    center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 64
                ))
                .shadow(color: DayPlanFlowView.peach.opacity(0.55), radius: 25)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(AppPalette.bgApp)
                )
                .scaleEffect(popped ? 1 : 0.6)
                .opacity(popped ? 1 : 0)
        }
        .frame(width: 84, height: 84)
        .accessibilityHidden(true)
    }

    private var top3Card: some View {
        VStack(alignment: .leading, spacing: 2) {
            DayPlanLabel(text: "Top 3")
                .padding(.bottom, 6)
            if model.picked.isEmpty {
                Text("Heute ohne Top 3 – du kannst sie im Planer jederzeit ergänzen.")
                    .font(AppPalette.font(14))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }
            ForEach(Array(model.picked.enumerated()), id: \.element.id) { index, card in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .font(AppPalette.font(12, .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 24, height: 24)
                        .background(DayPlanFlowView.peach, in: Circle())
                    Text(card.title)
                        .font(AppPalette.font(14.5, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text(model.timeText(slot: index + 1))
                        .font(AppPalette.font(12))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textMuted)
                }
                .frame(minHeight: 40)
                .dayAppear(1.1 + 0.12 * Double(index))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard(padding: 0)
    }

    private func losCard(_ los: DayLosCheck) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(Self.red).frame(width: 8, height: 8)
                    DayPlanLabel(text: "Los-Check", color: Self.red)
                }
                Spacer()
                Text("Erinnerung 10 Min. vorher")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 14) {
                Image(systemName: los.mode?.icon ?? "figure.walk")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Self.red)
                    .frame(width: 44, height: 44)
                    .background(Self.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Self.red.opacity(0.2), lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Los um \(PremiumFormat.time(los.leaveAt))")
                        .font(AppPalette.font(18, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(PlannerDayContext.shortTitle(los.title)) \(PremiumFormat.time(los.start)) · \(los.minutes) Min.\(los.mode.map { " " + $0.phrase } ?? "")")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if let weather = model.inputs.weather {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(weather.temperature)°")
                            .font(AppPalette.font(16, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(weather.rainFrom == nil ? "trocken" : "Regen")
                            .font(AppPalette.font(11))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
            }
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(los.bring, id: \.self) { item in
                    Text(item)
                        .font(AppPalette.font(12, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .padding(.horizontal, 13)
                        .frame(height: 30)
                        .background(Color.white.opacity(0.05), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                        .contextMenu {
                            Button(role: .destructive) {
                                model.setBring(los.bring.filter { $0 != item })
                            } label: { Label("Entfernen", systemImage: "trash") }
                        }
                }
                Button {
                    addingItem = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                        Text(los.bring.isEmpty ? "Mitnehmen" : "Mehr").font(AppPalette.font(12, .semibold))
                    }
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(16)
        .background(
            LinearGradient(colors: [Self.red.opacity(0.10), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Self.red.opacity(0.22), lineWidth: 1))
    }
}
