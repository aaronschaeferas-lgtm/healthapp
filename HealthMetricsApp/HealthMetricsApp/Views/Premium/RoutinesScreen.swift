import SwiftUI

/// "Routinen & Listen" (Teil 3, Abschnitt 5): Abfahrt & Wegzeit, Immer dabei, automatische Regeln,
/// Abendroutine, Supplements, Wasserziel und Erinnerungen. Im Bearbeiten-Modus lassen sich Einträge mit
/// ↑/↓ sortieren und löschen.
struct RoutinesScreen: View {
    @ObservedObject var planner: PlannerStore
    let windDown: Date
    let onToast: (String) -> Void
    let onClose: () -> Void

    @State private var editing = false
    @State private var addTarget: AddTarget?
    @State private var newName = ""
    @State private var newCondition: PackCondition = .training
    @State private var newSupplementMorning = true

    private enum AddTarget: Identifiable {
        case always, rule, evening, supplement
        var id: Int { hashValue }
    }

    private var departureBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(byAdding: .minute, value: planner.routines.departureMinutes, to: Calendar.current.startOfDay(for: Date())) ?? Date()
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                planner.routines.departureMinutes = (components.hour ?? 7) * 60 + (components.minute ?? 45)
                reschedule()
            }
        )
    }

    var body: some View {
        PremiumScreenScaffold(glow: .plannerMorning, onClose: onClose) {
            ZStack {
                VStack(spacing: 3) {
                    PremiumLabel(text: "Planer", size: 10)
                    Text("Routinen & Listen")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                HStack {
                    IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück", action: onClose)
                    Spacer()
                    Button(editing ? "Fertig" : "Bearbeiten") {
                        withAnimation(.premium(0.35)) { editing.toggle() }
                    }
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                }
            }
            .frame(minHeight: 48)

            departureCard.fadeUp(0)
            alwaysSection.fadeUp(1)
            rulesSection.fadeUp(2)
            eveningSection.fadeUp(3)
            supplementsSection.fadeUp(4)
            remindersSection.fadeUp(5)
        }
        .sheet(item: $addTarget) { target in
            addSheet(target)
                .presentationDetents([.height(target == .rule || target == .supplement ? 360 : 260)])
                .preferredColorScheme(.dark)
        }
    }

    // MARK: Abfahrt

    private var departureCard: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Abfahrt", systemImage: "figure.walk.departure")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                DatePicker("", selection: departureBinding, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
            }
            .frame(minHeight: 52)
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
            stepperRow(title: "Wegzeit zum ersten Termin", value: "\(planner.routines.commuteMinutes) Min.") { delta in
                planner.routines.commuteMinutes = max(0, min(120, planner.routines.commuteMinutes + delta * 5))
            }
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
            stepperRow(title: "Wasserziel", value: "\(PremiumFormat.fix(Double(planner.routines.waterGoalMl) / 1000)) l") { delta in
                planner.routines.waterGoalMl = max(1000, min(5000, planner.routines.waterGoalMl + delta * 250))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func stepperRow(title: String, value: String, change: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            stepButton("minus") { change(-1) }
            Text(value)
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.accentBlue)
                .monospacedDigit()
                .frame(minWidth: 64)
            stepButton("plus") { change(1) }
        }
        .frame(minHeight: 56)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.07), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle())
    }

    // MARK: Listen

    private var alwaysSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Immer dabei")
            GroupList {
                ForEach(Array(planner.routines.always.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { GroupDivider(inset: 52) }
                    row(icon: item.icon, title: item.label, subtitle: item.subtitle, subtitleColor: AppPalette.textMuted,
                        index: index, count: planner.routines.always.count,
                        move: { offset in move(&planner.routines.always, index, offset) },
                        delete: { planner.routines.always.remove(at: index) })
                }
                addRow("Gegenstand") { addTarget = .always }
            }
        }
    }

    private static func conditionColor(_ condition: PackCondition) -> Color {
        switch condition {
        case .training: return AppPalette.fillSuccess
        case .rain: return AppPalette.accentBlue
        case .meeting: return AppPalette.age
        case .travel: return AppPalette.lilac
        }
    }

    private var rulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Automatisch ergänzen")
            GroupList {
                ForEach(Array(planner.routines.rules.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { GroupDivider(inset: 52) }
                    let condition = item.condition ?? .training
                    row(icon: item.icon, title: item.label, subtitle: condition.label, subtitleColor: Self.conditionColor(condition),
                        index: index, count: planner.routines.rules.count,
                        move: { offset in move(&planner.routines.rules, index, offset) },
                        delete: { planner.routines.rules.remove(at: index) })
                }
                addRow("Regel") { addTarget = .rule }
            }
            Text("Die App liest deinen Tag (Kalender, Training, Wetter) und packt passende Dinge automatisch in den Los-Check. Trainings erkennt sie an Wörtern wie „Training“, „Laufen“ oder den Namen deiner Vorlagen, Termine außer Haus an einem hinterlegten Ort.")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    private static func autoHint(_ auto: EveningAuto?) -> String? {
        switch auto {
        case .alarm: return "Uhrzeit aus deinem Schlafbedarf"
        case .pack: return "zeigt die Packliste von morgen"
        case .windDown: return "Zeit aus deiner Abend-Karte"
        case nil: return nil
        }
    }

    private var eveningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Abendroutine")
            GroupList {
                ForEach(Array(planner.routines.evening.enumerated()), id: \.element.id) { index, step in
                    if index > 0 { GroupDivider(inset: 52) }
                    row(icon: step.icon, title: step.label, subtitle: Self.autoHint(step.auto), subtitleColor: AppPalette.accentBlue,
                        index: index, count: planner.routines.evening.count,
                        move: { offset in move(&planner.routines.evening, index, offset) },
                        delete: { planner.routines.evening.remove(at: index) })
                }
                addRow("Schritt") { addTarget = .evening }
            }
        }
    }

    private var supplementsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Supplements")
            GroupList {
                ForEach(Array(planner.routines.supplements.enumerated()), id: \.element.id) { index, supplement in
                    if index > 0 { GroupDivider(inset: 52) }
                    row(icon: "pills", title: supplement.label, subtitle: supplement.morning ? "morgens" : "abends", subtitleColor: AppPalette.textMuted,
                        index: index, count: planner.routines.supplements.count,
                        move: { offset in move(&planner.routines.supplements, index, offset) },
                        delete: { planner.routines.supplements.remove(at: index) })
                }
                addRow("Supplement") { addTarget = .supplement }
            }
        }
    }

    private func move<T>(_ array: inout [T], _ index: Int, _ offset: Int) {
        let target = index + offset
        guard array.indices.contains(index), array.indices.contains(target) else { return }
        withAnimation(.premium(0.3)) { array.swapAt(index, target) }
    }

    private func row(
        icon: String, title: String, subtitle: String?, subtitleColor: Color,
        index: Int, count: Int, move: @escaping (Int) -> Void, delete: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(AppPalette.font(12.5, .semibold))
                        .foregroundStyle(subtitleColor)
                }
            }
            Spacer(minLength: 6)
            if editing {
                HStack(spacing: 2) {
                    smallButton("arrow.up", enabled: index > 0) { move(-1) }
                    smallButton("arrow.down", enabled: index < count - 1) { move(1) }
                    smallButton("trash", enabled: true, color: AppPalette.accentRed) {
                        withAnimation(.premium(0.3)) { delete() }
                    }
                }
                .transition(.opacity)
            } else {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppPalette.textMuted)
                    .onTapGesture { withAnimation(.premium(0.35)) { editing = true } }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 58)
    }

    private func smallButton(_ icon: String, enabled: Bool, color: Color = AppPalette.textPrimary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(enabled ? color : AppPalette.textMuted.opacity(0.4))
                .frame(width: 36, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func addRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            newName = ""
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.system(size: 16, weight: .bold))
                Text(title).font(AppPalette.font(15.5, .bold))
                Spacer()
            }
            .foregroundStyle(AppPalette.fillSuccess)
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Hinzufügen

    private func addSheet(_ target: AddTarget) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(sheetTitle(target))
                .font(AppPalette.font(18, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            TextField("Name", text: $newName)
                .font(AppPalette.font(16))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            if target == .rule {
                Picker("Bedingung", selection: $newCondition) {
                    ForEach(PackCondition.allCases) { condition in
                        Text(condition.shortLabel).tag(condition)
                    }
                }
                .pickerStyle(.segmented)
            }
            if target == .supplement {
                Picker("Zeitpunkt", selection: $newSupplementMorning) {
                    Text("Morgens").tag(true)
                    Text("Abends").tag(false)
                }
                .pickerStyle(.segmented)
            }
            Button {
                add(target)
            } label: {
                Text("Hinzufügen")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(newName.trimmed.isEmpty)
            .opacity(newName.trimmed.isEmpty ? 0.4 : 1)
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppPalette.surface.ignoresSafeArea())
    }

    private func sheetTitle(_ target: AddTarget) -> String {
        switch target {
        case .always: return "Gegenstand hinzufügen"
        case .rule: return "Regel hinzufügen"
        case .evening: return "Schritt hinzufügen"
        case .supplement: return "Supplement hinzufügen"
        }
    }

    private static func ruleIcon(_ condition: PackCondition) -> String {
        switch condition {
        case .training: return "bag"
        case .rain: return "umbrella"
        case .meeting: return "briefcase"
        case .travel: return "airplane"
        }
    }

    private func add(_ target: AddTarget) {
        let name = newName.trimmed
        guard !name.isEmpty else { return }
        switch target {
        case .always:
            planner.routines.always.append(PackItem(icon: "tag", label: name))
        case .rule:
            planner.routines.rules.append(PackItem(icon: Self.ruleIcon(newCondition), label: name, condition: newCondition))
        case .evening:
            planner.routines.evening.append(EveningStep(icon: "checkmark.circle", label: name))
        case .supplement:
            planner.routines.supplements.append(Supplement(label: name, morning: newSupplementMorning))
        }
        addTarget = nil
        onToast("\(name) hinzugefügt")
    }

    // MARK: Erinnerungen

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Erinnerungen")
            GroupList {
                reminderRow(icon: "bell", title: "Los-Check", subtitle: "20 Min. vor Abfahrt (Standard \(PremiumFormat.time(departureBinding.wrappedValue)))",
                            isOn: Binding(get: { planner.routines.remindDeparture }, set: { planner.routines.remindDeparture = $0; reschedule() }))
                GroupDivider(inset: 52)
                reminderRow(icon: "moon", title: "Abendroutine", subtitle: "zu Beginn des Runterfahrens · \(PremiumFormat.time(windDown))",
                            isOn: Binding(get: { planner.routines.remindEvening }, set: { planner.routines.remindEvening = $0; reschedule() }))
                GroupDivider(inset: 52)
                reminderRow(icon: "book.closed", title: "Tagesrückblick", subtitle: "nach der Abendroutine",
                            isOn: Binding(get: { planner.routines.remindReview }, set: { planner.routines.remindReview = $0; reschedule() }))
                GroupDivider(inset: 52)
                reminderRow(icon: "drop", title: "Wasser-Erinnerung", subtitle: "alle 2 Std. zwischen 9 und 19 Uhr",
                            isOn: Binding(get: { planner.routines.remindWater }, set: { planner.routines.remindWater = $0; reschedule() }))
            }
        }
    }

    private func reminderRow(icon: String, title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer(minLength: 6)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppPalette.fillSuccess)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 64)
    }

    private func reschedule() {
        let routines = planner.routines
        let windDown = self.windDown
        Task {
            let allowed = await PlannerReminders.reschedule(routines: routines, windDown: windDown)
            if !allowed { onToast("Mitteilungen sind für die App ausgeschaltet") }
        }
    }
}
