import SwiftUI

// Teil 12 · Frag AyriAI: Blatt von unten mit Leerzustand (Vorschläge passend zur Lage),
// Unterhaltung (Frage rechts, Antwort links mit Mini-Grafik, Ursachen, Quellen, Folgefragen) und
// Eingabeleiste mit Diktieren.

// MARK: - Einstieg

private struct AskSheetItem: Identifiable {
    let id = UUID()
    let topic: AskTopic?
}

/// Legt `\.askAyri` in die Umgebung und zeigt das Blatt. Auf der Startseite und in Vollbild-Seiten, die
/// selbst Einstiege haben (Trainingsentwicklung → Übung), weil ein Blatt nur vom obersten Bildschirm aus
/// erscheinen kann.
private struct AskAyriPresenter: ViewModifier {
    @Environment(\.askAyriModel) private var model
    @State private var item: AskSheetItem?

    func body(content: Content) -> some View {
        content
            .environment(\.askAyri, model == nil ? nil : AskAyriAction { topic in item = AskSheetItem(topic: topic) })
            .sheet(item: $item) { item in
                if let model {
                    AskAyriView(model: model, topic: item.topic)
                }
            }
    }
}

extension View {
    func askAyriPresenter() -> some View {
        modifier(AskAyriPresenter())
    }
}

/// Runder 44-pt-Knopf mit dem AyriAI-Zeichen (Orbit auf Tide-Tint).
struct AskAyriButton: View {
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        VelaAyriButton { askAyri?() }
    }
}

/// Chip am Ende der Detailseiten: "Frag AyriAI zu <Thema>" – der Seiten-Kontext ist vorausgefüllt.
struct AskTopicChip: View {
    let topic: AskTopic
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        if let askAyri {
            Button { askAyri(topic) } label: {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .orbit, size: 18)
                        .foregroundStyle(VelaColor.accentRecovery)
                    Text("Frag AyriAI zu \(topic.title)")
                        .lineLimit(1)
                }
            }
            .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Einschätzung des Tages (erste Nachricht)

/// Die Einschätzung des Tages als erste Nachricht im Chat (Nachtgold `AyriChat`). Kommt aus der Shell über die
/// Umgebung (`\.ayriBriefing`); ohne sie beginnt der Chat mit den Vorschlägen.
struct AyriBriefingMessage {
    enum State {
        case briefing(String)
        case loading
        case failed
        /// Schlüssel vorhanden, aber heute noch keine Einschätzung.
        case offer
        /// Noch kein Schlüssel hinterlegt.
        case setup
    }

    var state: State
    var generatedAt: Date?
    /// Noch nicht gesehen: Markierung „Neu“.
    var isNew = false
    var onGenerate: () -> Void
    var onSetup: () -> Void
}

private struct AyriBriefingKey: EnvironmentKey {
    static let defaultValue: AyriBriefingMessage? = nil
}

extension EnvironmentValues {
    var ayriBriefing: AyriBriefingMessage? {
        get { self[AyriBriefingKey.self] }
        set { self[AyriBriefingKey.self] = newValue }
    }
}

// MARK: - Blatt

/// Nachtgold · AyriAI-Chat (`AyriChat`): Blatt mit Verlauf. Die Einschätzung des Tages steht als erste Nachricht
/// (mit „Neu“), darunter Vorschläge; eigene Fragen rechts in Gold, Antworten links neben dem Orb (mit Mini-Grafik,
/// Ursachen, Quellen und Folgefragen). Unten die Eingabe mit Diktieren und Senden.
struct AskAyriView: View {
    @ObservedObject var model: AskAyriModel
    let topic: AskTopic?

    @StateObject private var dictation = SpeechDictation()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ayriBriefing) private var briefing
    @State private var input = ""
    @State private var topicCleared = false
    @FocusState private var inputFocused: Bool

    private static let bottomID = "ask-bottom"

    /// Seiten-Kontext (Chip „Thema · …“), solange er nicht entfernt wurde.
    private var activeTopic: AskTopic? { topicCleared ? nil : topic }

    var body: some View {
        VStack(spacing: 0) {
            header
            chips
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: NGSpace.s) {
                        if let briefing {
                            briefingRow(briefing)
                        }
                        ForEach(model.messages) { message in
                            messageView(message)
                        }
                        if model.messages.isEmpty {
                            suggestions
                                .padding(.top, NGSpace.xxs)
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .padding(.horizontal, NGSpace.xxl)
                    .padding(.top, NGSpace.s)
                    .padding(.bottom, NGSpace.l)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.messages) { _, _ in
                    withAnimation(NGMotion.luxe(0.42)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
            }
            inputBar
        }
        .onChange(of: dictation.transcript) { _, text in
            if dictation.isRecording { input = text }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        // Im Blatt öffnet ein Druck auf das Zeichen nicht erneut das Blatt.
        .environment(\.askAyri, nil)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(NGRadius.sheet)
        .presentationBackground {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                NGColor.glassSheet
            }
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(spacing: NGSpace.s) {
            NGAiOrb(size: 28)
            Text("AyriAI")
                .ngFont(.title)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            NGRoundButton(label: "Schließen", icon: .close) { dismiss() }
        }
        .padding(.horizontal, NGSpace.xxl)
        .padding(.top, NGSpace.xxl)
    }

    /// „Thema · Erholung ×“ (nur vor der ersten Frage wirksam).
    @ViewBuilder
    private var chips: some View {
        if let activeTopic, model.messages.isEmpty {
            HStack {
                Button {
                    withAnimation(NGMotion.luxe(0.42)) { topicCleared = true }
                } label: {
                    HStack(spacing: NGSpace.xs) {
                        Text("Thema · \(activeTopic.title)")
                        NGIcon(name: .close, size: 12, strokeWidth: 2.2)
                    }
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.goldLight)
                    .padding(.horizontal, NGSpace.l)
                    .frame(height: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.gold.opacity(0.16)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
                .accessibilityLabel("Thema \(activeTopic.title) entfernen")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, NGSpace.xxl)
            .padding(.top, NGSpace.s)
        }
    }

    // MARK: Einschätzung und Vorschläge

    private func briefingRow(_ briefing: AyriBriefingMessage) -> some View {
        aiRow(isNew: briefing.isNew, busy: Self.isLoading(briefing)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if briefing.isNew {
                        Text("Neu")
                            .font(NGFont.fixed(11, weight: 700, tabular: false))
                            .foregroundStyle(NGColor.onGold)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule(style: .continuous).fill(NGColor.gold))
                    }
                    Text(briefingKicker(briefing))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                switch briefing.state {
                case .briefing(let text):
                    Text(text.replacingOccurrences(of: "**", with: ""))
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                case .loading:
                    NGTypingDots()
                        .padding(.vertical, 4)
                        .accessibilityLabel("AyriAI denkt nach")
                case .failed:
                    Text("Die Einschätzung kam gerade nicht an.")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                    NGTextButton("Noch einmal versuchen", action: briefing.onGenerate)
                case .offer:
                    Text("Für heute habe ich noch keine Einschätzung geschrieben.")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                    NGTextButton("Einschätzung holen", action: briefing.onGenerate)
                case .setup:
                    Text("Hinterlege einen Schlüssel, dann schreibe ich dir jeden Morgen, was deine Werte heute heißen.")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                    NGTextButton("AyriAI einrichten") {
                        dismiss()
                        briefing.onSetup()
                    }
                }
            }
        }
    }

    private static func isLoading(_ briefing: AyriBriefingMessage) -> Bool {
        if case .loading = briefing.state { return true }
        return false
    }

    private func briefingKicker(_ briefing: AyriBriefingMessage) -> String {
        guard let date = briefing.generatedAt else { return "Einschätzung · heute" }
        return "Einschätzung · heute " + PremiumFormat.time(date)
    }

    /// Vorschläge als Kapseln (nur vor der ersten eigenen Frage).
    private var suggestions: some View {
        NGFlowLayout(spacing: NGSpace.xs) {
            ForEach(model.suggestions(for: activeTopic)) { suggestion in
                Button { send(suggestion.text) } label: {
                    Text(suggestion.text)
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.ink)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .background(Capsule(style: .continuous).fill(NGColor.fillSoft))
                        .overlay(Capsule(style: .continuous).strokeBorder(NGColor.hairline, lineWidth: 0.5))
                        .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
                .disabled(model.isThinking)
            }
        }
    }

    // MARK: Unterhaltung

    /// Nachricht von AyriAI: Orb links unten, Blase auf `fill-soft` (unten links weniger rund).
    private func aiRow<Content: View>(isNew: Bool = false, busy: Bool = false,
                                      @ViewBuilder content: () -> Content) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 8, bottomTrailingRadius: 20,
                                           topTrailingRadius: 20, style: .continuous)
        return HStack(alignment: .bottom, spacing: NGSpace.xs) {
            NGAiOrb(size: 26)
                .scaleEffect(busy ? 0.92 : 1)
                .padding(.bottom, 4)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, NGSpace.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(shape.fill(NGColor.fillSoft))
                .overlay(shape.strokeBorder(isNew ? NGColor.gold.opacity(0.45) : .clear, lineWidth: 1))
        }
        .transition(.opacity.combined(with: .offset(y: 10)))
    }

    @ViewBuilder
    private func messageView(_ message: AskMessage) -> some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Spacer(minLength: 48)
                Text(message.question)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, NGSpace.s)
                    .background(
                        UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 8,
                                               topTrailingRadius: 20, style: .continuous)
                            .fill(NGColor.gold.opacity(0.22))
                            .background(
                                UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 8,
                                                       topTrailingRadius: 20, style: .continuous)
                                    .fill(NGColor.surface)
                            )
                    )
            }

            aiRow(busy: message.isPending) {
                switch message.state {
                case .thinking:
                    NGTypingDots()
                        .padding(.vertical, 4)
                        .accessibilityLabel("AyriAI schreibt")
                case .streaming(let text):
                    // Text erscheint, während AyriAI schreibt; Grafik, Ursachen und Folgefragen folgen am Ende.
                    (Text(text.replacingOccurrences(of: "**", with: "")) + Text(" ▍").foregroundColor(NGColor.goldLight))
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                case .answer(let answer):
                    AskAnswerView(answer: answer, model: model, onFollowUp: { send($0) })
                case .trainingLog(let log):
                    // Teil 14b: Training nachtragen direkt im Chat.
                    AskTrainingLogCard(
                        log: log,
                        onSave: { model.saveTrainingLog(message.id) },
                        onEdit: { model.editTrainingLogInForm(message.id) },
                        onDiscard: { model.discardTrainingLog(message.id) }
                    )
                case .goal(let suggestion):
                    // Teil 20: Ziel mit Datum → "Ziel anlegen" im Tab Training.
                    AskGoalCard(suggestion: suggestion) {
                        model.createGoal(message.id)
                        dismiss()
                    }
                case .failed(let reason):
                    VStack(alignment: .leading, spacing: NGSpace.xs) {
                        Text("AyriAI ist gerade nicht erreichbar")
                            .ngFont(.headline)
                            .foregroundStyle(NGColor.ink)
                        Text(reason)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                        NGTextButton("Erneut senden") { model.retry(message.id) }
                    }
                }
            }
        }
    }

    // MARK: Eingabe

    private var inputBar: some View {
        HStack(spacing: NGSpace.xs) {
            HStack(spacing: NGSpace.xs) {
                TextField("", text: $input, prompt: Text("Frag AyriAI").foregroundStyle(NGColor.inkMuted))
                    .ngFont(.body)
                    .foregroundStyle(NGColor.ink)
                    .tint(NGColor.gold)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { send(input) }
                if dictation.isAvailable {
                    Button { dictation.toggle() } label: {
                        NGIcon(name: dictation.isRecording ? .stop : .mic, size: 19)
                            .foregroundStyle(dictation.isRecording ? NGColor.copperLight : NGColor.inkSoft)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
                }
            }
            .padding(.leading, NGSpace.l)
            .padding(.trailing, NGSpace.xxs)
            .frame(minHeight: 46)
            .background(Capsule(style: .continuous).fill(NGColor.fillSoft))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(inputFocused ? NGColor.focus : NGColor.hairlineStrong, lineWidth: inputFocused ? 1.5 : 0.5)
            )
            let empty = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isThinking
            Button { send(input) } label: {
                NGIcon(name: .arrow, size: 18, strokeWidth: 2.4)
                    .rotationEffect(.degrees(-90))
                    .foregroundStyle(NGColor.onGold)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(NGColor.gold))
            }
            .buttonStyle(.ngPlay)
            .disabled(empty)
            .opacity(empty ? 0.35 : 1)
            .accessibilityLabel("Senden")
        }
        .padding(.horizontal, NGSpace.xxl)
        .padding(.top, NGSpace.xs)
        .padding(.bottom, NGSpace.s)
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !model.isThinking else { return }
        if dictation.isRecording { dictation.stop() }
        Feedback.ng(.veryLight)
        // Seiten-Kontext gilt für die erste Frage; Folgefragen bauen auf der Unterhaltung auf.
        model.ask(trimmed, topic: model.messages.isEmpty ? activeTopic : nil)
        input = ""
        inputFocused = false
    }
}

/// Drei Punkte, die nacheinander aufleuchten (AyriAI schreibt). Bei „Bewegung reduzieren“ stehen sie.
struct NGTypingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(NGColor.inkSoft).frame(width: 7, height: 7).opacity(0.6)
                }
            }
        } else {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { index in
                        let phase = (t - Double(index) * 0.15).truncatingRemainder(dividingBy: 1)
                        let wave = 0.5 - 0.5 * cos(phase * 2 * Double.pi)
                        Circle()
                            .fill(NGColor.inkSoft)
                            .frame(width: 7, height: 7)
                            .opacity(0.35 + 0.65 * wave)
                            .offset(y: -3 * wave)
                    }
                }
            }
        }
    }
}

// MARK: - Antwort

private struct AskAnswerView: View {
    let answer: AskAnswer
    let model: AskAyriModel
    let onFollowUp: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            // Ohne Einblenden: der Text stand während des Streamings schon da.
            Text(Self.styled(answer.text))
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if !answer.causes.isEmpty {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    ForEach(answer.causes) { cause in
                        HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                            Image(systemName: cause.icon)
                                .font(.subheadline)
                                .foregroundStyle(VelaColor.accentRecovery)
                                .frame(width: 20)
                                .accessibilityHidden(true)
                            Text(Self.styled(cause.text))
                                .font(VelaFont.bodyL)
                                .foregroundStyle(VelaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .fadeUp(1)
            }

            if let closing = answer.closing {
                Text(Self.styled(closing))
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .fadeUp(2)
            }

            if let chart = answer.chart {
                let points = model.series(metric: chart.metric, days: chart.days)
                if points.count >= 2 {
                    AskChartView(chart: chart, points: points)
                        .fadeUp(3)
                }
            }

            if !answer.sources.isEmpty {
                Text("Quellen · " + answer.sources.joined(separator: " · "))
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fadeUp(4)
            }

            if !answer.followups.isEmpty {
                // Folgefragen brechen in die nächste Zeile um, statt seitlich abgeschnitten zu werden.
                FlowLayout(spacing: VelaSpace.s2, lineSpacing: VelaSpace.s2) {
                    ForEach(answer.followups, id: \.self) { question in
                        Button { onFollowUp(question) } label: {
                            Text(question)
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, VelaSpace.s4)
                                .padding(.vertical, VelaSpace.s2)
                                .frame(minHeight: 44)
                                .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
                .fadeUp(5)
            }
        }
    }

    /// `**…**` aus der Antwort hervorgehoben (Chalk, medium) – die wichtigste Zahl.
    static func styled(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var string = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let strong = string.runs.compactMap { run in
            run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true ? run.range : nil
        }
        for range in strong {
            string[range].foregroundColor = VelaColor.textPrimary
            string[range].font = VelaFont.scaled(17, weight: 500, relativeTo: .body)
        }
        return string
    }
}

/// Mini-Grafik: Balken (bis 14 Tage) bzw. Linie, hervorgehobene Tage in Tide.
private struct AskChartView: View {
    let chart: AskAnswer.Chart
    let points: [AskSeriesPoint]

    private var info: (label: String, unit: String, decimals: Int, color: Color) { AskAyriModel.metricInfo(chart.metric) }

    private static let dayKey: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func isHighlighted(_ point: AskSeriesPoint) -> Bool {
        chart.highlight.contains(Self.dayKey.string(from: point.date))
    }

    var body: some View {
        let info = self.info
        let values = points.map(\.value)
        let average = Statistics.mean(values)
        let maxValue = max(values.max() ?? 1, 0.0001)
        let minValue = values.min() ?? 0
        let useBars = chart.kind == .bars && points.count <= 14

        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack {
                Text("\(info.label) · letzte \(chart.days) Tage")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("Ø " + PremiumFormat.fix(average, info.decimals) + (info.unit.isEmpty ? "" : " " + info.unit))
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .monospacedDigit()
            }

            if useBars {
                HStack(alignment: .bottom, spacing: VelaSpace.s2) {
                    ForEach(points.indices, id: \.self) { index in
                        let point = points[index]
                        let highlighted = isHighlighted(point)
                        VStack(spacing: VelaSpace.s1) {
                            RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
                                .fill(highlighted ? VelaColor.accentRecovery : VelaColor.dataNeutral)
                                .frame(height: max(6, 64 * CGFloat(point.value / maxValue)))
                                .growY(delay: Double(index) * 0.03)
                            Text(PremiumFormat.weekdayShort(point.date))
                                .font(VelaFont.micro)
                                .foregroundStyle(highlighted ? VelaColor.textPrimary : VelaColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 86, alignment: .bottom)
            } else {
                GeometryReader { geo in
                    let span = max(maxValue - minValue, 0.0001)
                    let step = geo.size.width / CGFloat(max(points.count - 1, 1))
                    let position: (Int) -> CGPoint = { index in
                        CGPoint(x: CGFloat(index) * step,
                                y: geo.size.height - 6 - (geo.size.height - 12) * CGFloat((points[index].value - minValue) / span))
                    }
                    ZStack {
                        Path { path in
                            for index in points.indices {
                                if index == 0 { path.move(to: position(index)) } else { path.addLine(to: position(index)) }
                            }
                        }
                        .stroke(VelaColor.accentRecovery, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        ForEach(points.indices.filter { isHighlighted(points[$0]) }, id: \.self) { index in
                            Circle()
                                .fill(VelaColor.textPrimary)
                                .frame(width: 8, height: 8)
                                .position(position(index))
                        }
                    }
                }
                .frame(height: 80)
            }
        }
        .padding(VelaSpace.s4)
        .velaSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(info.label), letzte \(chart.days) Tage, Durchschnitt \(PremiumFormat.fix(average, info.decimals)) \(info.unit)")
    }
}

/// Drei ruhig pulsierende Tide-Punkte, solange AyriAI nachdenkt.
private struct ThinkingDots: View {
    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            VelaOrb(state: .breathing, size: .compact, tint: VelaColor.accentRecovery)
            Text("AyriAI denkt nach …")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Training nachtragen (Teil 14b)

/// Entwurf eines nachgetragenen Trainings im Chat: erkannte Daten, Puls aus Google Health (mit Abdeckung),
/// Korrekturen per Nachricht, "Eintragen" / "Formular" / "Verwerfen".
/// Teil 20: "Klingt nach einem Ziel" mit Zusammenfassung und "Ziel anlegen".
private struct AskGoalCard: View {
    let suggestion: AskGoalSuggestion
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Klingt nach einem Ziel! Ich plane dir die Wochen bis dahin – mit Einschätzung, Phasen und Schlüssel-Einheiten.")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .goal, size: 20)
                    .foregroundStyle(VelaColor.textSecondary)
                Text(suggestion.summary)
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VelaSpace.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .velaSurface()
            if suggestion.status == .created {
                Text("✓ Geöffnet im Tab Training")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.stateHighText)
            } else {
                Button("Ziel anlegen") {
                    Feedback.play(.press)
                    onCreate()
                }
                .buttonStyle(VelaButtonStyle(.primary, size: .medium))
            }
        }
    }
}

private struct AskTrainingLogCard: View {
    let log: AskTrainingLog
    let onSave: () -> Void
    let onEdit: () -> Void
    let onDiscard: () -> Void

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, d. MMM"
        return formatter
    }()

    private var draft: TrainingLogDraft { log.draft }

    var body: some View {
        switch log.status {
        case .parsing:
            HStack(spacing: 10) {
                VelaOrb(state: .solving, size: .inline, tint: VelaColor.accentRecovery)
                Text("Ich lese dein Training …")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            .padding(.top, 6)
        case .superseded:
            Text("Entwurf aktualisiert ↓")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
                .padding(.top, 6)
        case .discarded:
            Text("Verworfen.")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textTertiary)
                .padding(.top, 6)
        case .saved:
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(VelaColor.stateHighText)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Eingetragen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(summaryLine)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            .padding(.top, 4)
        case .loadingPulse, .ready:
            card
        }
    }

    private var summaryLine: String {
        let title = draft.name.isEmpty ? draft.type.label : draft.name
        return "\(title) · \(Self.dayFormatter.string(from: draft.start)) · \(PremiumFormat.time(draft.start))–\(PremiumFormat.time(draft.end))"
    }

    private var card: some View {
        let color = draft.type.color
        let beats = log.heartRates.map(\.bpm)
        let minutes = Int((draft.duration / 60).rounded())
        return VStack(alignment: .leading, spacing: 14) {
            Text("So würde ich es eintragen:")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: draft.type.systemImage)
                        .font(.body)
                        .foregroundStyle(color)
                        .frame(width: 40, height: 40)
                        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.name.isEmpty ? draft.type.label : draft.name)
                            .font(VelaFont.titleS)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("\(Self.dayFormatter.string(from: draft.start)) · \(PremiumFormat.time(draft.start))–\(PremiumFormat.time(draft.end)) · \(TrainingMath.clock(draft.duration))")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }
                if let km = draft.distanceKm {
                    detail("Distanz", "\(TrainingMath.decimal(km, 2)) km")
                }
                if !draft.exercises.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(draft.exercises) { exercise in
                            Text("\(exercise.name) · \(exercise.sets) × \(exercise.reps)\(exercise.kg.map { " · \(TrainingMath.kgText($0)) kg" } ?? "")")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                    }
                }
                if let rpe = draft.rpe { detail("Intensität", "RPE \(rpe)") }
                Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
                if log.status == .loadingPulse {
                    HStack(spacing: 8) {
                        VelaOrb(state: .connecting, size: .inline, tint: VelaColor.accentRecovery)
                        Text("Hole Pulswerte aus Google Health …")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                } else if beats.isEmpty {
                    Text("Keine Pulswerte für diesen Zeitraum – du kannst trotzdem eintragen, fehlende Werte lädt die App später nach.")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill").foregroundStyle(VelaColor.accentStrain)
                        Text("Ø \(Int((beats.reduce(0, +) / Double(beats.count)).rounded())) · max \(Int(beats.max() ?? 0)) bpm")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Spacer(minLength: 0)
                        Text(log.fromGoogle ? "Google Health" : "Apple Health")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                    HeartRateLine(points: log.heartRates.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }, now: draft.end)
                        .frame(height: 54)
                    if log.coverage < 0.9 {
                        Text("Puls für ca. \(Int((log.coverage * Double(minutes)).rounded())) von \(minutes) Min. – Google Health hat den Rest evtl. noch nicht synchronisiert. Die App lädt ihn automatisch nach.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.stateLowText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1))

            if let hint = log.hint {
                Text(hint)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }
            Text(draft.isValid
                 ? "Stimmt etwas nicht? Schreib es einfach, z. B. „Ende war 12:30“ oder „es waren 4 Sätze“."
                 : "Der Zeitraum passt noch nicht – schreib mir z. B. „von 10:10 bis 12:10“.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: onSave) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.footnote)
                        Text("Eintragen").font(VelaFont.bodyM)
                    }
                    .foregroundStyle(VelaColor.textInverse)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(VelaColor.actionPrimary, in: Capsule())
                }
                .disabled(log.status != .ready || !draft.isValid)
                .opacity(log.status == .ready && draft.isValid ? 1 : 0.5)
                Button("Formular", action: onEdit)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(VelaColor.bgOverlay, in: Capsule())
                Button("Verwerfen", action: onDiscard)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textTertiary)
                    .padding(.horizontal, 8)
                    .frame(height: 40)
            }
            .buttonStyle(VelaPlainPressStyle())
        }
        .padding(.top, 2)
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
            Spacer()
            Text(value).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
        }
    }
}

