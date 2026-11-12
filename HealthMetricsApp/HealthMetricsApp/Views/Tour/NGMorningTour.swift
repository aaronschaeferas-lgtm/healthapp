import SwiftUI

/// Nachtgold · Morgen-Tour (`MorningTour` aus design/nachtgold/components, Ablaeufe.md): sechs Blicke auf den Morgen,
/// jeder mit einem großen Satz. Nacht (moon) · Körper (jade) · Kopf (dawn) · Gestern (gold) · Heute (copper) ·
/// AyriAI (gold). Nichts läuft von selbst weiter. Antworten werden bei jeder Änderung gespeichert (Check-in mit
/// Quelle „tour“); Schließen verliert nichts. AyriAI schreibt, sobald „Heute“ erreicht ist. Im Urlaub (`skipQuestions`)
/// vier Blicke ohne Fragen.
struct NGMorningTour: View {
    let data: NGTourData
    let initialCheckIn: CheckInEntry?
    let skipQuestions: Bool
    /// KI nutzbar (ein Schlüssel ist hinterlegt); sonst endet die Tour mit den lokalen Hinweisen.
    let hasAI: Bool
    let onSaveCheckIn: (CheckInEntry) -> Void
    let onQuestionsSeen: () -> Void
    let generate: () async throws -> String
    /// `completed`: „In den Tag“ oder „Nachfragen“; `ask`: danach den Chat öffnen.
    let onClose: (_ completed: Bool, _ ask: Bool) -> Void

    enum Chapter: String {
        case nacht, koerper, kopf, gestern, heute, ayri

        var tone: NGTone {
            switch self {
            case .nacht: return .moon
            case .koerper: return .jade
            case .kopf: return .dawn
            case .gestern: return .gold
            case .heute: return .copper
            case .ayri: return .gold
            }
        }
    }

    enum AIState: Equatable {
        case idle, busy, failed, local
        case done(String)
    }

    @State private var index = 0
    @State private var direction: CGFloat = 1
    @State private var seq = 0
    @State private var entry: CheckInEntry
    @State private var ai: AIState = .idle
    @State private var questionsMarked = false
    @State private var closing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(data: NGTourData, initialCheckIn: CheckInEntry?, skipQuestions: Bool, hasAI: Bool,
         onSaveCheckIn: @escaping (CheckInEntry) -> Void, onQuestionsSeen: @escaping () -> Void,
         generate: @escaping () async throws -> String, onClose: @escaping (_ completed: Bool, _ ask: Bool) -> Void) {
        self.data = data
        self.initialCheckIn = initialCheckIn
        self.skipQuestions = skipQuestions
        self.hasAI = hasAI
        self.onSaveCheckIn = onSaveCheckIn
        self.onQuestionsSeen = onQuestionsSeen
        self.generate = generate
        self.onClose = onClose
        _entry = State(initialValue: initialCheckIn ?? CheckInEntry(day: CheckInDay.key(Date()), savedAt: Date()))
    }

    private var chapters: [Chapter] {
        skipQuestions ? [.nacht, .koerper, .heute, .ayri] : [.nacht, .koerper, .kopf, .gestern, .heute, .ayri]
    }

    private var chapter: Chapter {
        chapters[Swift.min(index, chapters.count - 1)]
    }

    private var isLast: Bool { index == chapters.count - 1 }

    private var aiReady: Bool { ai != .idle && ai != .busy }

    var body: some View {
        ZStack {
            NGColor.ground
                .ignoresSafeArea()
            NGPlasma(tone: chapter.tone, speed: 0.8, intensity: 0.7, opacity: 0.9, interactive: false)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    page
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, 64)
                .padding(.bottom, 100)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(seq)
            .mask(fadeMask)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                foot
            }
        }
        .accessibilityAddTraits(.isModal)
        .onChange(of: chapter) { _, value in
            if value == .heute || value == .ayri { startAIIfNeeded() }
        }
    }

    // MARK: Kopf und Fuß

    private var topBar: some View {
        HStack(spacing: 14) {
            if index > 0 {
                NGGlassButton(label: "Zurück", icon: .back, size: 44) { go(index - 1) }
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            HStack(spacing: 5) {
                ForEach(Array(chapters.enumerated()), id: \.element) { item in
                    Capsule(style: .continuous)
                        .fill(segmentColor(item.offset))
                        .frame(width: item.offset == index ? 34 : 22, height: 3)
                }
            }
            .frame(maxWidth: .infinity)
            .animation(reduceMotion ? nil : NGMotion.luxe(0.48), value: index)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Blick \(index + 1) von \(chapters.count)")
            NGGlassButton(label: "Morgen-Tour schließen", icon: .close, size: 44) { close(completed: false, ask: false) }
        }
        .padding(.horizontal, NGLayout.margin)
    }

    private func segmentColor(_ position: Int) -> Color {
        if position == index { return chapter.tone.light }
        if position < index { return NGColor.inkSoft }
        return NGColor.fillStrong
    }

    private var foot: some View {
        HStack(spacing: 10) {
            if isLast {
                Button { finish(ask: true) } label: {
                    HStack(spacing: 8) {
                        NGAiOrb(size: 20)
                        Text("Nachfragen")
                            .font(Font(NGFont.uiFont(size: NGFont.size(.callout), weight: 600, tabular: false)))
                    }
                    .foregroundStyle(NGColor.ink)
                    .padding(.leading, 16)
                    .padding(.trailing, 20)
                    .frame(height: 58)
                    .ngGlass(in: Capsule(style: .continuous), interactive: true)
                }
                .buttonStyle(.ngGlass)
                .disabled(!aiReady)
                .opacity(aiReady ? 1 : 0.4)
                .accessibilityHint("Öffnet den Chat mit AyriAI")
            }
            Button {
                if isLast { finish(ask: false) } else { go(index + 1) }
            } label: {
                HStack(spacing: 8) {
                    Text(isLast ? "In den Tag" : "Weiter")
                        .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 600, tabular: false)))
                    if !isLast {
                        NGIcon(name: .arrow, size: 18)
                    }
                }
                .foregroundStyle(NGColor.onGold)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(Capsule(style: .continuous).fill(NGColor.gold))
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.ngCard)
            .disabled(isLast && !aiReady)
            .opacity(isLast && !aiReady ? 0.4 : 1)
        }
        .padding(.horizontal, NGLayout.margin)
    }

    /// Inhalt blendet unter Kopf und Fuß weich aus.
    private var fadeMask: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 25)
            LinearGradient(colors: [Color.clear, Color.black], startPoint: .top, endPoint: .bottom).frame(height: 34)
            Color.black
            LinearGradient(colors: [Color.black, Color.clear], startPoint: .top, endPoint: .bottom).frame(height: 36)
            Color.clear.frame(height: 58)
        }
    }

    // MARK: Blicke

    @ViewBuilder
    private var page: some View {
        switch chapter {
        case .nacht: nacht
        case .koerper: koerper
        case .kopf: kopf
        case .gestern: gestern
        case .heute: heute
        case .ayri: ayri
        }
    }

    @ViewBuilder
    private var nacht: some View {
        Text(data.greeting)
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkSoft)
            .padding(.horizontal, 6)
            .padding(.bottom, -6)
            .ngTourRise(0, direction: direction)
        if let sleep = data.sleep {
            NGSayLine(beat: sleep.line)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .bottom, spacing: 12) {
                    NGTourNumber(value: sleep.duration, unit: "h")
                    Spacer(minLength: 0)
                    if let badge = sleep.badge {
                        Text(badge)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(Capsule(style: .continuous).fill(NGColor.fillSoft))
                    }
                }
                NGStageBar(stages: sleep.stages, height: 10, delay: 0.42)
                HStack(alignment: .top, spacing: 10) {
                    ForEach(sleep.facts) { fact in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(fact.label)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                            Text(fact.value)
                                .font(NGFont.fixed(NGFont.size(.callout), weight: 600))
                                .foregroundStyle(NGColor.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                if let hint = sleep.hint {
                    NGTourHint(icon: .bed, text: hint)
                }
            }
            .ngTourCard()
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Schlaf")
            .ngTourRise(2, direction: direction)
        } else {
            NGSayLine(beat: NGBeat(key: "schlaf", text: "Von heute Nacht gibt es keine Daten.", accent: "keine", tone: .moon))
        }
        if !skipQuestions {
            NGTourQuestion(title: "Wie erholt bist du aufgewacht?", tone: .moon, options: CheckInOptions.sleepWords,
                           value: entry.sleepFeel.map { $0 - 1 },
                           onChange: { value in update { $0.sleepFeel = value + 1 } }) {
                NGTourChips(options: CheckInOptions.sleepNotes, selected: entry.sleepNotes) { tag in
                    update { $0.sleepNotes = Self.toggled($0.sleepNotes, tag) }
                }
            }
            .ngTourRise(3, direction: direction)
        }
    }

    @ViewBuilder
    private var koerper: some View {
        if let recovery = data.recovery {
            NGSayLine(beat: recovery.line)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .bottom, spacing: 12) {
                    NGTourNumber(value: "\(recovery.score)")
                    VStack(alignment: .leading, spacing: 4) {
                        NGEyebrow("Erholung", tone: .jade)
                        Text(recovery.status)
                            .ngFont(.callout)
                            .foregroundStyle(NGTone.jade.light)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.bottom, 5)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                if !recovery.factors.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(recovery.factors.enumerated()), id: \.element.id) { item in
                            NGTourFactor(factor: item.element, delay: 0.42 + Double(item.offset) * 0.09)
                        }
                    }
                }
                if let vitals = recovery.vitals {
                    NGTourHint(icon: .heart, text: vitals, note: recovery.vitalsNote)
                }
            }
            .ngTourCard()
            .ngTourRise(1, direction: direction)
        } else {
            NGSayLine(beat: NGBeat(key: "erholung", text: "Für deine Erholung fehlen noch Daten.", accent: "fehlen", tone: .jade))
        }
        if !skipQuestions {
            NGTourQuestion(title: "Wie fühlt sich dein Körper an?", tone: .jade, options: CheckInOptions.fitWords,
                           value: entry.fit.map { $0 - 1 },
                           onChange: { value in update { $0.fit = value + 1 } }) {
                NGTourChips(title: "Muskelkater?", options: CheckInOptions.sore, selected: entry.sore) { tag in
                    update { $0.sore = Self.toggled($0.sore, tag, exclusive: CheckInOptions.soreNone) }
                }
            }
            .ngTourRise(2, direction: direction)
        }
    }

    @ViewBuilder
    private var kopf: some View {
        NGSayLine(beat: NGBeat(key: "kopf", text: "Und wie geht es dir im Kopf?", accent: "Kopf", tone: .dawn))
        NGTourQuestion(kicker: "Stimmung", title: "Wie ist deine Stimmung heute?", tone: .dawn,
                       options: CheckInOptions.moodWords, value: entry.mood.map { $0 - 1 },
                       onChange: { value in update { $0.mood = value + 1 } }) { EmptyView() }
            .ngTourRise(1, direction: direction)
        NGTourQuestion(kicker: "Anspannung", title: "Fühlst du dich angespannt?", tone: .dawn,
                       options: CheckInOptions.tensionWords, value: entry.tension,
                       onChange: { value in update { $0.tension = value } }) { EmptyView() }
            .ngTourRise(2, direction: direction)
    }

    @ViewBuilder
    private var gestern: some View {
        NGSayLine(beat: NGBeat(key: "gestern", text: "War gestern etwas anders?", accent: "anders", tone: .gold))
        VStack(alignment: .leading, spacing: 12) {
            ForEach(CheckInOptions.yesterdayGroups, id: \.title) { group in
                NGTourChips(title: group.title, options: group.tags, selected: entry.yesterday,
                            display: CheckInOptions.shortTag) { tag in
                    update { $0.yesterday = Self.toggled($0.yesterday, tag) }
                }
            }
        }
        .ngTourCard()
        .ngTourRise(1, direction: direction)
        Text(entry.yesterday.isEmpty ? "Nichts davon? Dann einfach weiter." : "AyriAI rechnet das in deine Einschätzung ein.")
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
            .padding(.horizontal, 6)
            .ngTourRise(2, direction: direction)
    }

    @ViewBuilder
    private var heute: some View {
        NGSayLine(beat: data.day.line)
        VStack(alignment: .leading, spacing: 14) {
            if let target = data.day.target {
                HStack(alignment: .bottom, spacing: 12) {
                    NGTourNumber(value: target)
                    VStack(alignment: .leading, spacing: 4) {
                        NGEyebrow("Belastung heute", tone: .copper)
                        Text(data.day.targetNote)
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.inkSoft)
                    }
                    .padding(.bottom, 5)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            if !data.day.rows.isEmpty {
                NGTourRows(rows: data.day.rows)
            }
        }
        .ngTourCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Dein Tag")
        .ngTourRise(1, direction: direction)
    }

    @ViewBuilder
    private var ayri: some View {
        HStack(spacing: 12) {
            NGTourOrb(busy: ai == .busy)
            NGEyebrow("AyriAI · deine Einschätzung", tone: .gold)
        }
        .padding(.horizontal, 6)
        .ngTourRise(0, direction: direction)
        switch ai {
        case .idle, .busy:
            NGSayLine(beat: NGBeat(key: "ai-busy", text: "Ich schaue mir alles an.", accent: "alles", tone: .gold))
                .id("ai-busy")
            NGTypingDots()
                .padding(.horizontal, 22)
                .frame(height: 64)
                .ngMaterial(radius: NGRadius.card)
                .accessibilityLabel("AyriAI schreibt")
                .ngTourRise(2, direction: direction)
        case .done(let answer):
            let parts = data.split(answer)
            NGSayLine(beat: parts.title)
                .id("ai-done")
            aiCard(text: parts.text)
                .ngTourRise(2, direction: direction)
            saidBlock
                .ngTourRise(3, direction: direction)
        case .local:
            NGSayLine(beat: data.aiTitle)
                .id("ai-local")
            aiCard(text: "Für eine persönliche Einschätzung braucht AyriAI einen Schlüssel – das geht in den Einstellungen. Bis dahin das Wichtigste aus deinen Werten:")
                .ngTourRise(2, direction: direction)
        case .failed:
            NGSayLine(beat: data.aiTitle)
                .id("ai-failed")
            VStack(alignment: .leading, spacing: 16) {
                Text("Die Einschätzung kam gerade nicht an.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                NGTextButton("Noch einmal versuchen") { startAI() }
                NGTourRows(rows: data.points, strong: false)
            }
            .ngTourCard()
            .ngTourRise(2, direction: direction)
        }
    }

    private func aiCard(text: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(text)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
            if !data.points.isEmpty {
                NGTourRows(rows: data.points, strong: false)
            }
        }
        .ngTourCard()
    }

    @ViewBuilder
    private var saidBlock: some View {
        let list = said
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Das ist eingeflossen")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                NGFlowLayout(spacing: 8) {
                    ForEach(list, id: \.self) { text in
                        Text(text)
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(Capsule(style: .continuous).fill(NGColor.fillFaint))
                    }
                    Button { go(0) } label: {
                        NGChip(text: "Ändern", style: .tone(.gold))
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityHint("Zurück zur ersten Frage")
                }
            }
            .padding(.horizontal, 6)
        }
    }

    /// Antworten in Worten für „Das ist eingeflossen“.
    private var said: [String] {
        var list: [String] = []
        if let value = entry.sleepFeel, CheckInOptions.sleepWords.indices.contains(value - 1) {
            list.append("Schlaf: " + CheckInOptions.sleepWords[value - 1])
        }
        if let value = entry.fit, CheckInOptions.fitWords.indices.contains(value - 1) {
            list.append("Körper: " + CheckInOptions.fitWords[value - 1])
        }
        if let value = entry.mood, CheckInOptions.moodWords.indices.contains(value - 1) {
            list.append("Stimmung: " + CheckInOptions.moodWords[value - 1])
        }
        if let value = entry.tension, value > 0, CheckInOptions.tensionWords.indices.contains(value) {
            list.append("Anspannung: " + CheckInOptions.tensionWords[value])
        }
        for tag in entry.sore where tag != CheckInOptions.soreNone {
            list.append("Muskelkater: " + tag)
        }
        for tag in entry.sleepNotes + entry.yesterday {
            list.append(CheckInOptions.shortTag(tag))
        }
        return list
    }

    // MARK: Ablauf

    private func go(_ next: Int) {
        guard next >= 0, next < chapters.count, next != index else { return }
        Feedback.ng(.veryLight)
        direction = next > index ? 1 : -1
        index = next
        seq += 1
        let reached = chapters[next]
        if !questionsMarked, reached == .heute || reached == .ayri {
            questionsMarked = true
            onQuestionsSeen()
        }
    }

    /// Antwort ändern: sofort speichern; eine fertige Einschätzung wird beim nächsten „Heute“ neu geschrieben.
    private func update(_ change: (inout CheckInEntry) -> Void) {
        var next = entry
        change(&next)
        next.savedAt = Date()
        next.source = "tour"
        entry = next
        onSaveCheckIn(next)
        if ai != .idle && ai != .busy { ai = .idle }
    }

    private func startAIIfNeeded() {
        guard ai == .idle else { return }
        startAI()
    }

    private func startAI() {
        guard hasAI else {
            ai = .local
            return
        }
        ai = .busy
        Task { @MainActor in
            do {
                let answer = try await generate()
                ai = .done(answer)
            } catch {
                ai = .failed
            }
        }
    }

    private func finish(ask: Bool) {
        Feedback.ng(.success)
        close(completed: true, ask: ask)
    }

    private func close(completed: Bool, ask: Bool) {
        guard !closing else { return }
        closing = true
        onClose(completed, ask)
    }

    static func toggled(_ list: [String], _ tag: String, exclusive: String? = nil) -> [String] {
        var result = list
        if let position = result.firstIndex(of: tag) {
            result.remove(at: position)
            return result
        }
        if let exclusive, tag == exclusive { return [tag] }
        if let exclusive { result.removeAll { $0 == exclusive } }
        result.append(tag)
        return result
    }
}

/// AyriAI-Zeichen im letzten Blick: pulsiert, solange AyriAI schreibt.
private struct NGTourOrb: View {
    let busy: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if busy && !reduceMotion {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let wave = 0.5 - 0.5 * cos(t * 2 * Double.pi / 1.4)
                NGAiOrb(size: 40)
                    .scaleEffect(0.94 + 0.1 * wave)
                    .opacity(0.8 + 0.2 * wave)
            }
            .frame(width: 44, height: 44)
        } else {
            NGAiOrb(size: 40)
                .frame(width: 44, height: 44)
        }
    }
}
