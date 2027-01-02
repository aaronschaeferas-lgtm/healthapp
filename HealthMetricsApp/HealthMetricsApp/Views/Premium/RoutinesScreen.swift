import SwiftUI

/// Planer-Einstellungen ("Routinen & Listen", Teil 3, Abschnitt 5): Abfahrt & Wegzeit,
/// Immer dabei, automatische Regeln, Abendroutine, Supplements und Erinnerungen. Antippen eines Eintrags
/// öffnet den Editor (Name, Details, Symbol, Bedingung bzw. Zeitpunkt, Löschen); im Sortieren-Modus lassen
/// sich Einträge mit ↑/↓ verschieben und direkt löschen.
struct RoutinesScreen: View {
    @ObservedObject var planner: PlannerStore
    /// Abendroutine-Erinnerung: derselbe Schalter wie in den Einstellungen und auf der Abend-Seite.
    @ObservedObject var preferences: PremiumPreferences
    let windDown: Date
    let onToggleEveningReminder: (Bool) -> Void
    let onToast: (String) -> Void
    let onClose: () -> Void

    @State private var editing = false
    @State private var editor: PlannerEditorTarget?
    @State private var confirmingReset = false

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
                    Text("Einstellungen")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                HStack {
                    IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück", action: onClose)
                    Spacer()
                    Button(editing ? "Fertig" : "Sortieren") {
                        withAnimation(.premium(0.35)) { editing.toggle() }
                    }
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                }
            }
            .frame(minHeight: 48)

            Text("Tippe auf einen Eintrag, um ihn zu bearbeiten oder zu löschen. Mit „Sortieren“ änderst du die Reihenfolge.")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)

            departureCard.fadeUp(0)
            alwaysSection.fadeUp(1)
            rulesSection.fadeUp(2)
            eveningSection.fadeUp(3)
            supplementsSection.fadeUp(4)
            remindersSection.fadeUp(5)
            resetButton.fadeUp(6)
        }
        .sheet(item: $editor) { target in
            PlannerItemEditor(
                kind: target.kind,
                isNew: target.itemID == nil,
                initial: draft(for: target),
                autoHint: autoHintText(for: target),
                onSave: { save($0, for: target) },
                onDelete: target.itemID == nil ? nil : { delete(target) }
            )
            .presentationDetents(target.kind == .supplement ? [.medium] : [.large])
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
        .confirmationDialog("Alle Listen auf die Standardeinträge zurücksetzen?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Zurücksetzen", role: .destructive) {
                withAnimation(.premium(0.35)) {
                    planner.routines.always = PlannerRoutines.default.always
                    planner.routines.rules = PlannerRoutines.default.rules
                    planner.routines.evening = PlannerRoutines.default.evening
                    planner.routines.supplements = PlannerRoutines.default.supplements
                }
                onToast("Listen zurückgesetzt")
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Abfahrt, Wegzeit und Erinnerungen bleiben unverändert.")
        }
    }

    private var resetButton: some View {
        Button { confirmingReset = true } label: {
            Text("Listen auf Standard zurücksetzen")
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.accentRed)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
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
            commuteModeRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    /// Teil 22: Verkehrsmittel für den Los-Check ("16 Min. mit dem Rad").
    private var commuteModeRow: some View {
        HStack(spacing: 12) {
            Text("Unterwegs mit")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            Menu {
                ForEach(CommuteMode.allCases) { mode in
                    Button {
                        planner.routines.commuteMode = mode
                    } label: {
                        Label(mode.label, systemImage: mode.icon)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    if let mode = planner.routines.commuteMode {
                        Image(systemName: mode.icon).font(.system(size: 13, weight: .semibold))
                    }
                    Text(planner.routines.commuteMode?.label ?? "Wählen")
                        .font(AppPalette.font(15, .bold))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(AppPalette.accentBlue)
                .frame(minHeight: 44)
            }
        }
        .frame(minHeight: 56)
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
                        delete: { planner.routines.always.remove(at: index) },
                        open: { editor = PlannerEditorTarget(kind: .always, itemID: item.id) })
                }
                addRow("Gegenstand") { editor = PlannerEditorTarget(kind: .always, itemID: nil) }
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
                        delete: { planner.routines.rules.remove(at: index) },
                        open: { editor = PlannerEditorTarget(kind: .rule, itemID: item.id) })
                }
                addRow("Regel") { editor = PlannerEditorTarget(kind: .rule, itemID: nil) }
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
                        delete: { planner.routines.evening.remove(at: index) },
                        open: { editor = PlannerEditorTarget(kind: .evening, itemID: step.id) })
                }
                addRow("Schritt") { editor = PlannerEditorTarget(kind: .evening, itemID: nil) }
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
                        delete: { planner.routines.supplements.remove(at: index) },
                        open: { editor = PlannerEditorTarget(kind: .supplement, itemID: supplement.id) })
                }
                addRow("Supplement") { editor = PlannerEditorTarget(kind: .supplement, itemID: nil) }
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
        index: Int, count: Int, move: @escaping (Int) -> Void, delete: @escaping () -> Void,
        open: @escaping () -> Void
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
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 58)
        .contentShape(Rectangle())
        .onTapGesture { if !editing { open() } }
        .accessibilityAddTraits(editing ? [] : .isButton)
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
        Button(action: action) {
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

    // MARK: Bearbeiten & Hinzufügen

    private func draft(for target: PlannerEditorTarget) -> PlannerItemDraft {
        let routines = planner.routines
        switch target.kind {
        case .always:
            if let item = routines.always.first(where: { $0.id == target.itemID }) {
                return PlannerItemDraft(name: item.label, subtitle: item.subtitle ?? "", icon: item.icon)
            }
            return PlannerItemDraft(icon: "tag")
        case .rule:
            if let item = routines.rules.first(where: { $0.id == target.itemID }) {
                return PlannerItemDraft(name: item.label, subtitle: item.subtitle ?? "", icon: item.icon, condition: item.condition ?? .training)
            }
            return PlannerItemDraft(icon: Self.ruleIcon(.training), condition: .training)
        case .evening:
            if let step = routines.evening.first(where: { $0.id == target.itemID }) {
                return PlannerItemDraft(name: step.label, icon: step.icon)
            }
            return PlannerItemDraft(icon: "checkmark.circle")
        case .supplement:
            if let supplement = routines.supplements.first(where: { $0.id == target.itemID }) {
                return PlannerItemDraft(name: supplement.label, icon: "pills", morning: supplement.morning)
            }
            return PlannerItemDraft(icon: "pills")
        }
    }

    private func autoHintText(for target: PlannerEditorTarget) -> String? {
        guard target.kind == .evening,
              let step = planner.routines.evening.first(where: { $0.id == target.itemID }) else { return nil }
        switch step.auto {
        case .alarm: return "Automatisch: Die Weckzeit wird aus deinem Schlafbedarf berechnet und im Planer angezeigt."
        case .pack: return "Automatisch: Zeigt im Planer die Packliste für morgen."
        case .windDown: return "Automatisch: Zeigt die Runterfahr-Zeit aus deiner Abend-Karte."
        case nil: return nil
        }
    }

    private func save(_ draft: PlannerItemDraft, for target: PlannerEditorTarget) {
        let name = draft.name.trimmed
        guard !name.isEmpty else { return }
        let subtitle = draft.subtitle.trimmed.isEmpty ? nil : draft.subtitle.trimmed
        var routines = planner.routines
        switch target.kind {
        case .always:
            if let index = routines.always.firstIndex(where: { $0.id == target.itemID }) {
                routines.always[index].label = name
                routines.always[index].subtitle = subtitle
                routines.always[index].icon = draft.icon
            } else {
                routines.always.append(PackItem(icon: draft.icon, label: name, subtitle: subtitle))
            }
        case .rule:
            if let index = routines.rules.firstIndex(where: { $0.id == target.itemID }) {
                routines.rules[index].label = name
                routines.rules[index].subtitle = subtitle
                routines.rules[index].icon = draft.icon
                routines.rules[index].condition = draft.condition
            } else {
                routines.rules.append(PackItem(icon: draft.icon, label: name, subtitle: subtitle, condition: draft.condition))
            }
        case .evening:
            if let index = routines.evening.firstIndex(where: { $0.id == target.itemID }) {
                routines.evening[index].label = name
                routines.evening[index].icon = draft.icon
            } else {
                routines.evening.append(EveningStep(icon: draft.icon, label: name))
            }
        case .supplement:
            if let index = routines.supplements.firstIndex(where: { $0.id == target.itemID }) {
                routines.supplements[index].label = name
                routines.supplements[index].morning = draft.morning
            } else {
                routines.supplements.append(Supplement(label: name, morning: draft.morning))
            }
        }
        withAnimation(.premium(0.3)) { planner.routines = routines }
        editor = nil
        onToast(target.itemID == nil ? "\(name) hinzugefügt" : "Gespeichert")
    }

    private func delete(_ target: PlannerEditorTarget) {
        guard let id = target.itemID else { return }
        withAnimation(.premium(0.3)) {
            switch target.kind {
            case .always: planner.routines.always.removeAll { $0.id == id }
            case .rule: planner.routines.rules.removeAll { $0.id == id }
            case .evening: planner.routines.evening.removeAll { $0.id == id }
            case .supplement: planner.routines.supplements.removeAll { $0.id == id }
            }
        }
        editor = nil
        onToast("Gelöscht")
    }

    static func ruleIcon(_ condition: PackCondition) -> String {
        switch condition {
        case .training: return "bag"
        case .rain: return "umbrella"
        case .meeting: return "briefcase"
        case .travel: return "airplane"
        }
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
                            isOn: Binding(get: { preferences.windDownReminder }, set: { onToggleEveningReminder($0) }))
                GroupDivider(inset: 52)
                reminderRow(icon: "book.closed", title: "Tagesrückblick", subtitle: "nach der Abendroutine",
                            isOn: Binding(get: { planner.routines.remindReview }, set: { planner.routines.remindReview = $0; reschedule() }))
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
