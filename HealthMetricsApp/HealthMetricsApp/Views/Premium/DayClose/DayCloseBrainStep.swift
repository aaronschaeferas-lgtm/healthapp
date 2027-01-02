import SwiftUI

/// Teil 22 · "Tag abschließen" Schritt 4 – Kopf leeren: alles diktieren oder tippen, AyriAI sortiert in Zeilen
/// (Symbol + Ziel): Aufgabe mit Tag, Termin, Training → Wochenplan, Notiz. Antippen einer Zeile ändert die
/// Zuordnung. "Nichts mehr im Kopf" geht ohne Eintrag weiter.
struct DayCloseBrainStep: View {
    let label: String
    let day: Date
    @Binding var text: String
    let onApply: ([BrainDumpItem]) -> Void
    let onSkip: () -> Void

    private enum Phase { case input, sorting, sorted }

    @State private var phase: Phase = .input
    @State private var items: [BrainDumpItem] = []
    @State private var sortToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DayCloseHeader(
                        label: label, color: AppPalette.fillSuccess, title: "Kopf leeren",
                        subtitle: phase == .sorted
                            ? "So hat AyriAI sortiert. Antippen ändert die Zuordnung."
                            : "Was geht dir noch durch den Kopf? Alles raus – AyriAI sortiert es für dich."
                    )
                    switch phase {
                    case .input:
                        DayCloseDictationField(text: $text)
                            .padding(.top, 26)
                    case .sorting:
                        sortingCard
                            .padding(.top, 26)
                    case .sorted:
                        VStack(spacing: 8) {
                            ForEach(items) { item in
                                row(item)
                                    .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : 8)))
                            }
                        }
                        .padding(.top, 26)
                    }
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: 6) {
                switch phase {
                case .input:
                    IntroPrimaryButton(title: text.trimmed.isEmpty ? "Nichts mehr im Kopf" : "Sortieren") {
                        if text.trimmed.isEmpty { onSkip() } else { sort() }
                    }
                    if !text.trimmed.isEmpty {
                        IntroSecondaryButton(title: "Nichts mehr im Kopf", action: onSkip)
                    }
                case .sorting:
                    IntroSecondaryButton(title: "Abbrechen") {
                        sortToken += 1
                        withAnimation(.premium(0.3)) { phase = .input }
                    }
                case .sorted:
                    IntroPrimaryButton(title: items.isEmpty ? "Weiter" : "Übernehmen · \(items.count)") {
                        if items.isEmpty { onSkip() } else { onApply(items) }
                    }
                    IntroSecondaryButton(title: "Bearbeiten") {
                        withAnimation(.premium(0.3)) { phase = .input }
                    }
                }
            }
            .padding(.top, 10)
        }
    }

    // MARK: Sortieren

    private func sort() {
        sortToken += 1
        let token = sortToken
        let input = text
        let day = self.day
        withAnimation(.premium(0.3)) { phase = .sorting }
        Task {
            let started = Date()
            let sorted = await BrainDumpSorter.sort(input, day: day)
            // Kurz zeigen, dass AyriAI sortiert (auch wenn es lokal sofort geht).
            let wait = 0.7 - Date().timeIntervalSince(started)
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard token == sortToken else { return }
            Feedback.play(.tick)
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .premium(0.45)) {
                items = sorted
                phase = .sorted
            }
        }
    }

    private var sortingCard: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(AppPalette.fillSuccess)
            Text("AyriAI sortiert …")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(Color(hex: "161A2E").opacity(0.85), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
    }

    // MARK: Zeilen

    private func row(_ item: BrainDumpItem) -> some View {
        let color = Self.color(item.kind)
        return Menu {
            Picker("Art", selection: kindBinding(item.id)) {
                ForEach(BrainDumpItem.Kind.allCases, id: \.self) { kind in
                    Label(kind.label, systemImage: kind.icon).tag(kind)
                }
            }
            if item.kind != .note {
                Picker("Tag", selection: dayBinding(item.id)) {
                    ForEach(dayOptions(for: item), id: \.offset) { option in
                        Text(option.label).tag(option.offset)
                    }
                }
            }
            Button(role: .destructive) {
                withAnimation(.premium(0.3)) { items.removeAll { $0.id == item.id } }
            } label: {
                Label("Entfernen", systemImage: "trash")
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.kind.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.text)
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(target(item))
                        .font(AppPalette.font(12.5, .bold))
                        .foregroundStyle(color)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Zuordnung ändern")
    }

    static func color(_ kind: BrainDumpItem.Kind) -> Color {
        switch kind {
        case .task: return AppPalette.accentBlue
        case .event: return AppPalette.gold
        case .training: return AppPalette.fillSuccess
        case .note: return AppPalette.fillSuccess
        }
    }

    /// "Aufgabe · morgen", "Termin · Fr 09:00", "Training → Wochenplan · Sa", "Notiz für morgen".
    private func target(_ item: BrainDumpItem) -> String {
        let time = item.minutes.map { " " + WeekPlan.timeText($0) } ?? ""
        switch item.kind {
        case .task:
            return "Aufgabe · \(dayText(item))\(time)"
        case .event:
            return "Termin · \(dayText(item))\(item.minutes == nil ? " 09:00" : time)"
        case .training:
            let hasPlan = item.date.flatMap { WeekPlanStore.shared.plan(containing: $0) }?.adoptedAt != nil
            return "Training → \(hasPlan ? "Wochenplan" : "Aufgabe") · \(dayText(item))\(time)"
        case .note:
            return "Notiz für morgen"
        }
    }

    private func dayText(_ item: BrainDumpItem) -> String {
        if item.flexible == true { return "diese Woche" }
        guard let date = item.date else { return "morgen" }
        switch offset(of: date) {
        case 1: return "morgen"
        case 2: return "übermorgen"
        case 3...6: return PremiumFormat.weekdayShort(date)
        default: return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
        }
    }

    // MARK: Zuordnung ändern

    private struct DayOption {
        let offset: Int
        let label: String
    }

    private func offset(of date: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: date)).day ?? 1
    }

    private func date(offset: Int) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: day)) ?? day
    }

    /// Morgen bis in einer Woche und "Diese Woche (flexibel)"; ein späterer Tag bleibt wählbar.
    private func dayOptions(for item: BrainDumpItem) -> [DayOption] {
        var options = (1...7).map { value -> DayOption in
            switch value {
            case 1: return DayOption(offset: 1, label: "Morgen")
            case 2: return DayOption(offset: 2, label: "Übermorgen")
            default: return DayOption(offset: value, label: PremiumFormat.weekdayLong(date(offset: value)))
            }
        }
        if let date = item.date, item.flexible != true {
            let current = offset(of: date)
            if current > 7 {
                options.append(DayOption(offset: current, label: "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"))
            }
        }
        options.append(DayOption(offset: -1, label: "Diese Woche (flexibel)"))
        return options
    }

    private func kindBinding(_ id: UUID) -> Binding<BrainDumpItem.Kind> {
        Binding(
            get: { items.first(where: { $0.id == id })?.kind ?? .task },
            set: { kind in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                withAnimation(.premium(0.25)) {
                    items[index].kind = kind
                    if kind == .note {
                        items[index].date = nil
                        items[index].minutes = nil
                        items[index].flexible = nil
                    } else if items[index].date == nil {
                        items[index].date = date(offset: 1)
                    }
                }
                Feedback.play(.tick)
            }
        )
    }

    private func dayBinding(_ id: UUID) -> Binding<Int> {
        Binding(
            get: {
                guard let item = items.first(where: { $0.id == id }) else { return 1 }
                if item.flexible == true { return -1 }
                return item.date.map { offset(of: $0) } ?? 1
            },
            set: { value in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                if value < 0 {
                    items[index].date = date(offset: 1)
                    items[index].flexible = true
                } else {
                    items[index].date = date(offset: value)
                    items[index].flexible = nil
                }
                Feedback.play(.tick)
            }
        )
    }
}

/// Großes Textfeld mit Diktat-Knopf (pulsiert während der Aufnahme) – das Erkannte wird angehängt.
struct DayCloseDictationField: View {
    @Binding var text: String
    var placeholder = "Mama anrufen, Freitag 9 Uhr Zahnarzt, Samstag laufen …"

    @StateObject private var dictation = SpeechDictation()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var dictationBase = ""
    @State private var pulse = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(AppPalette.textMuted), axis: .vertical)
                .font(AppPalette.font(17))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(4...12)
                .focused($focused)
                .padding(18)
                .padding(.trailing, 44)
                .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            if dictation.isAvailable {
                Button {
                    if !dictation.isRecording { dictationBase = text.trimmed }
                    focused = false
                    dictation.toggle()
                } label: {
                    Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(dictation.isRecording ? AppPalette.accentRed : AppPalette.fillSuccess)
                        .frame(width: 46, height: 46)
                        .background(AppPalette.fillSuccess.opacity(dictation.isRecording ? 0.28 : 0.16), in: Circle())
                        .scaleEffect(pulse ? 1.1 : 1)
                        .animation(pulse ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default, value: pulse)
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
            }
        }
        .background(Color(hex: "161A2E").opacity(0.85), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .onChange(of: dictation.transcript) { _, value in
            guard dictation.isRecording, !value.isEmpty else { return }
            text = dictationBase.isEmpty ? value : dictationBase + "\n" + value
        }
        .onChange(of: dictation.isRecording) { _, recording in
            pulse = recording && !reduceMotion
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
    }
}

// MARK: - Übernehmen

/// Sortierte Gedanken ablegen: Aufgaben bleiben beim Abend-Tag (`DayPlan.brainDump`) und erscheinen an ihrem Tag
/// im Stapel von "Tag planen"; Termine kommen in den Kalender, Trainings in den Wochenplan (ohne Zugriff bzw.
/// Plan jeweils als Aufgabe), Notizen in die Notiz von morgen. Die Gedanken des Tages sind damit sortiert.
@MainActor
enum DayCloseBrain {
    static func apply(_ items: [BrainDumpItem], day: Date, planner: PlannerStore, calendar: CalendarService) async {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: start) ?? start
        planner.update(day) { $0.thoughts = [] }

        var stored: [BrainDumpItem] = []
        var notes: [String] = []
        for original in items {
            var item = original
            switch item.kind {
            case .task:
                break
            case .event:
                let eventDay = cal.startOfDay(for: item.date ?? tomorrow)
                let begin = eventDay.addingTimeInterval(Double(item.minutes ?? 9 * 60) * 60)
                if await calendar.addEvent(title: item.text, start: begin) {
                    item.taken = true
                } else {
                    item.kind = .task
                }
            case .training:
                if addTraining(item, fallbackDay: tomorrow) {
                    item.taken = true
                } else {
                    item.kind = .task
                }
            case .note:
                notes.append(item.text)
                item.taken = true
            }
            stored.append(item)
        }

        if !notes.isEmpty {
            let added = notes.joined(separator: "\n")
            planner.update(tomorrow) { state in
                state.note = state.note.trimmed.isEmpty ? added : state.note + "\n" + added
            }
        }
        DayPlanStore.shared.update(day) { plan in
            plan.brainDump = (plan.brainDump ?? []) + stored
        }
    }

    /// Einheit in den übernommenen Wochenplan des Tages (18:00, 45–60 Min.) – `false` ohne Plan.
    private static func addTraining(_ item: BrainDumpItem, fallbackDay: Date) -> Bool {
        let date = Calendar.current.startOfDay(for: item.date ?? fallbackDay)
        guard var plan = WeekPlanStore.shared.plan(containing: date), plan.adoptedAt != nil else { return false }
        let type = EventClassifier.workoutType(for: item.text)
        plan.sessions.append(WeekPlan.Session(
            date: date,
            startMinutes: item.minutes ?? 18 * 60,
            durationMin: type == .kraft ? 60 : 45,
            type: type,
            template: item.text,
            intensity: .mittel,
            reason: "Aus „Kopf leeren“ am Vorabend."
        ))
        WeekPlanStore.shared.save(plan)
        return true
    }
}
