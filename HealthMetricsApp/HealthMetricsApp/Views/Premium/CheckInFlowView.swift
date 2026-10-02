import SwiftUI

/// Morgen-Check-in (Briefing Abschnitt 7): vier kurze Schritte (Körper, Kopf, Gestern, Schlaf) und ein
/// Abschluss mit Serie. Pflichtfragen sperren "Weiter", "Überspringen" geht immer. Gespeichert wird beim
/// Abschluss – ein Eintrag pro Tag, erneutes Ausfüllen überschreibt.
struct CheckInFlowView: View {
    @ObservedObject var store: CheckInStore
    /// Gemessene Werte der letzten Nacht für Schritt 4.
    let sleep: SleepMetrics?
    let onClose: () -> Void
    let onOpenRecovery: () -> Void
    /// "Tag planen ›" auf dem Abschluss-Screen → Planer, Modus Morgen.
    let onPlanDay: (() -> Void)?

    @State private var step = 1
    @State private var answers: CheckInEntry
    @State private var saved: CheckInEntry?

    init(store: CheckInStore, sleep: SleepMetrics?, onClose: @escaping () -> Void, onOpenRecovery: @escaping () -> Void, onPlanDay: (() -> Void)? = nil) {
        self.store = store
        self.sleep = sleep
        self.onClose = onClose
        self.onOpenRecovery = onOpenRecovery
        self.onPlanDay = onPlanDay
        let today = CheckInDay.key(Date())
        _answers = State(initialValue: store.entry(for: Date()) ?? CheckInEntry(day: today, savedAt: Date()))
    }

    var body: some View {
        ZStack {
            ScreenGlow(style: .checkIn)
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                ScrollView {
                    Group {
                        switch step {
                        case 1: bodyStep
                        case 2: mindStep
                        case 3: yesterdayStep
                        case 4: sleepStep
                        default: doneStep
                        }
                    }
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .modifier(active: StepSlide(offset: 24, opacity: 0), identity: StepSlide(offset: 0, opacity: 1)),
                        removal: .modifier(active: StepSlide(offset: -24, opacity: 0), identity: StepSlide(offset: 0, opacity: 1))
                    ))
                    .padding(.horizontal, 20)
                    .padding(.top, 36)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                bottomBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Kopf & Fuß

    private var topBar: some View {
        HStack(spacing: 14) {
            if step <= 4 {
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Check-in schließen", action: onClose)
                HStack(spacing: 6) {
                    ForEach(1...4, id: \.self) { index in
                        Capsule()
                            .fill(index <= step ? AppPalette.fillSuccess : Color.white.opacity(0.1))
                            .frame(height: 4)
                            .animation(.premium(0.32), value: step)
                    }
                }
                Text("\(step) / 4")
                    .font(AppPalette.font(13, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .monospacedDigit()
            } else {
                Spacer()
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen", action: onClose)
            }
        }
        .frame(height: 48)
    }

    private var canContinue: Bool {
        switch step {
        case 1: return answers.fit != nil
        case 2: return answers.mood != nil
        case 4: return answers.sleepFeel != nil
        default: return true
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            if step <= 4 {
                Button {
                    advance()
                } label: {
                    Text(step == 4 ? "Fertig" : "Weiter")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.4)

                Button("Überspringen") { advance() }
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(height: 32)
            } else {
                Button {
                    onClose()
                } label: {
                    Text("Zum Dashboard")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
    }

    private func advance() {
        if step == 4 { finish() }
        withAnimation(.premium(0.32)) { step += 1 }
    }

    private func finish() {
        var entry = answers
        entry.savedAt = Date()
        entry.day = CheckInDay.key(Date())
        let hasAnswers = entry.fit != nil || entry.mood != nil || entry.sleepFeel != nil
            || !entry.sore.isEmpty || !entry.yesterday.isEmpty || !entry.dayAhead.isEmpty || !entry.sleepNotes.isEmpty
        if hasAnswers {
            store.save(entry)
            saved = entry
            Feedback.play(.success)
        }
    }

    // MARK: - Schritte

    private var bodyStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            question(label: "Körper", color: AppPalette.fillSuccess, title: "Wie fit fühlst du dich heute?", subtitle: "Dein Gefühl ist der beste Abgleich zu deinen Messwerten.")
            scale(words: CheckInOptions.fitWords, selection: answers.fit, color: AppPalette.fillSuccess) { answers.fit = $0 }
            chipSection(title: "Muskelkater?", tags: CheckInOptions.sore, selection: answers.sore, color: AppPalette.fillSuccess) { tag in
                answers.sore = toggled(answers.sore, tag, exclusive: CheckInOptions.soreNone)
            }
        }
    }

    private var mindStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            question(label: "Kopf", color: AppPalette.lilac, title: "Wie ist deine Stimmung?", subtitle: "Stimmung und Anspannung fließen in dein Briefing ein.")
            scale(words: CheckInOptions.moodWords, selection: answers.mood, color: AppPalette.lilac) { answers.mood = $0 }
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("Wie angespannt fühlst du dich?")
                FlowLayout {
                    ForEach(CheckInOptions.tensionWords.indices, id: \.self) { index in
                        chip(CheckInOptions.tensionWords[index], selected: answers.tension == index, color: AppPalette.lilac) {
                            answers.tension = answers.tension == index ? nil : index
                        }
                    }
                }
            }
            chipSection(title: "Was steht heute an?", tags: CheckInOptions.dayAhead, selection: answers.dayAhead, color: AppPalette.lilac) { tag in
                answers.dayAhead = toggled(answers.dayAhead, tag, exclusive: nil)
            }
        }
    }

    private var yesterdayStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            question(label: "Gestern", color: AppPalette.fillSuccess, title: "Was trifft auf gestern zu?", subtitle: "Mehrfachauswahl. Deine Auswahl bleibt nur auf deinem Gerät.")
            ForEach(CheckInOptions.yesterdayGroups.indices, id: \.self) { index in
                let group = CheckInOptions.yesterdayGroups[index]
                VStack(alignment: .leading, spacing: 12) {
                    PremiumLabel(text: group.title)
                    FlowLayout {
                        ForEach(group.tags, id: \.self) { tag in
                            chip(tag, selected: answers.yesterday.contains(tag), color: AppPalette.fillSuccess) {
                                answers.yesterday = toggled(answers.yesterday, tag, exclusive: nil)
                            }
                        }
                    }
                }
            }
        }
    }

    private var sleepSubtitle: String {
        guard let sleep, sleep.timeAsleep > 0 else { return "Wie erholsam war die Nacht für dich?" }
        return "Gemessen: \(PremiumFormat.duration(sleep.timeAsleep)) h, \(Int(sleep.sleepPerformanceScore.rounded())) %. Passt das zu deinem Gefühl?"
    }

    private var sleepStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            question(label: "Schlaf", color: AppPalette.accentBlue, title: "Wie hast du geschlafen?", subtitle: sleepSubtitle)
            scale(words: CheckInOptions.sleepWords, selection: answers.sleepFeel, color: AppPalette.accentBlue) { answers.sleepFeel = $0 }
            chipSection(title: "Ist dir etwas aufgefallen?", tags: CheckInOptions.sleepNotes, selection: answers.sleepNotes, color: AppPalette.accentBlue) { tag in
                answers.sleepNotes = toggled(answers.sleepNotes, tag, exclusive: CheckInOptions.sleepNone)
            }
        }
    }

    private var doneStep: some View {
        CheckInDoneView(
            entry: saved,
            streak: store.streak(),
            totalCheckIns: store.entries.count,
            onOpenRecovery: onOpenRecovery,
            onPlanDay: onPlanDay
        )
    }

    // MARK: - Bausteine

    private func question(label: String, color: Color, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: label, color: color, size: 11)
            Text(title)
                .font(AppPalette.font(30, .semibold))
                .tracking(-0.9)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(AppPalette.font(15.5, .bold))
            .foregroundStyle(AppPalette.textPrimary)
    }

    private func scale(words: [String], selection: Int?, color: Color, onSelect: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            ForEach(words.indices, id: \.self) { index in
                let value = index + 1
                let isSelected = selection == value
                Button {
                    withAnimation(.premium(0.25)) { onSelect(value) }
                } label: {
                    VStack(spacing: 6) {
                        Text("\(value)")
                            .font(AppPalette.font(26, isSelected ? .medium : .light))
                            .foregroundStyle(isSelected ? color : AppPalette.textPrimary)
                        Text(words[index])
                            .font(AppPalette.font(11, .bold))
                            .foregroundStyle(isSelected ? AppPalette.textPrimary : AppPalette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 84)
                    .background(isSelected ? color.opacity(0.14) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(isSelected ? color.opacity(0.55) : Color.white.opacity(0.06), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func chipSection(title: String, tags: [String], selection: [String], color: Color, onToggle: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(title)
            FlowLayout {
                ForEach(tags, id: \.self) { tag in
                    chip(tag, selected: selection.contains(tag), color: color) { onToggle(tag) }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.premium(0.25)) { action() }
        } label: {
            HStack(spacing: 8) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                }
                Text(title)
                    .font(AppPalette.font(14.5, .bold))
            }
            .foregroundStyle(selected ? color : AppPalette.textPrimary)
            .padding(.horizontal, 18)
            .frame(height: 44)
            .background(selected ? color.opacity(0.14) : Color.white.opacity(0.035), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? color.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Mehrfachauswahl umschalten; `exclusive` (z.B. "Keiner") schließt alle anderen aus und umgekehrt.
    private func toggled(_ list: [String], _ tag: String, exclusive: String?) -> [String] {
        if list.contains(tag) { return list.filter { $0 != tag } }
        if let exclusive {
            if tag == exclusive { return [tag] }
            return list.filter { $0 != exclusive } + [tag]
        }
        return list + [tag]
    }
}

/// Übergang der Check-in-Schritte: 24 pt seitlich + Ausblenden.
private struct StepSlide: ViewModifier {
    let offset: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .opacity(opacity)
    }
}

/// Abschluss des Check-ins: Häkchen im sich zeichnenden grünen Ring, personalisierter Satz, Serie.
private struct CheckInDoneView: View {
    let entry: CheckInEntry?
    let streak: Int
    let totalCheckIns: Int
    let onOpenRecovery: () -> Void
    let onPlanDay: (() -> Void)?

    @State private var ring: CGFloat = 0
    @State private var checkVisible = false

    var body: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .trim(from: 0, to: ring)
                    .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: AppPalette.fillSuccess.opacity(0.4), radius: 12)
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .scaleEffect(checkVisible ? 1 : 0.4)
                    .opacity(checkVisible ? 1 : 0)
            }
            .frame(width: 88, height: 88)
            .padding(.top, 24)
            .onAppear {
                withAnimation(PremiumMotion.ease(1.2)) { ring = 1 }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.6).delay(0.5)) { checkVisible = true }
            }

            VStack(spacing: 12) {
                Text(entry == nil ? "Check-in übersprungen" : "Check-in gespeichert")
                    .font(AppPalette.font(30, .semibold))
                    .tracking(-0.9)
                    .foregroundStyle(AppPalette.textPrimary)
                Text(entry.map { CheckInText.completionSentence(for: $0) } ?? "Kein Problem – morgen früh fragt die App wieder.")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 300)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if entry != nil {
                streakCard
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var streakCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Serie")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("\(streak) \(streak == 1 ? "Tag" : "Tage")")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }
            HStack(spacing: 6) {
                ForEach(0..<14, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(index < streak ? AppPalette.fillSuccess.opacity(0.8) : Color.white.opacity(0.07))
                        .frame(height: 26)
                        .frame(maxWidth: .infinity)
                }
            }
            Text(PremiumFormat.markdown(influenceText))
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onOpenRecovery) {
                HStack(spacing: 6) {
                    Text("Zur Auswertung")
                        .font(AppPalette.font(15, .bold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(AppPalette.fillSuccess)
                .frame(minHeight: 44)
            }
            .buttonStyle(PlayfulPressStyle())
            if let onPlanDay {
                Button(action: onPlanDay) {
                    HStack(spacing: 6) {
                        Text("Tag planen")
                            .font(AppPalette.font(15, .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.accentBlue)
                    .frame(minHeight: 44)
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .playfulCard()
    }

    private var influenceText: String {
        if totalCheckIns >= CheckInInfluence.minimumCheckIns {
            return "Deine Auswertung **„Dein Einfluss“** unter Erholung basiert jetzt auf \(totalCheckIns) Check-ins."
        }
        let remaining = CheckInInfluence.minimumCheckIns - totalCheckIns
        return "Noch \(remaining) Check-in\(remaining == 1 ? "" : "s") bis zu deiner Auswertung **„Dein Einfluss“** unter Erholung."
    }
}
